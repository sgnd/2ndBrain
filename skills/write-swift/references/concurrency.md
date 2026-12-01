# Swift concurrency

Read this when you write or fix code with `async`/`await`, tasks, actors, `@MainActor`, `Sendable`, or when the compiler reports a concurrency diagnostic. Adapted from AvdLee/Swift-Concurrency-Agent-Skill (MIT, pin 3b1580d8398e; the settings table, the task entry rule, the escape-hatch rule and the diagnostics table follow it); changed by us. See `SOURCES.md`. Compiler behaviour changes between Swift releases: confirm what your compiler does before you rely on a detail here.

## Contents

- Step zero: read the project settings
- Mindset: isolation, not threads
- Choosing a tool
- Tasks
- Actors and `@MainActor`
- Sendable
- Bridging old code
- Streams
- `@Observable` and isolation
- Core Data and other framework types
- Memory and lifetime
- Testing
- Migration to strict concurrency
- Diagnostics table
- Hard rules
- Checklist
- Deeper files

## Deeper files

This file is the short version. Each topic below has a file with the long version.

| Topic | File |
|---|---|
| Swift 6 migration: habits, order, tools, common warnings | `concurrency-migration.md` |
| Core Data with actors and tasks | `concurrency-core-data.md` |
| Streams, buffering, back-pressure, the async algorithms, Combine mapping | `concurrency-async-sequences.md` |
| Lint rules and async tests | `concurrency-linting-and-testing.md` |
| Retain cycles in tasks, threads, performance of async code | `concurrency-memory-and-performance.md` |
| `@Observable` with actors, streams of property changes | `concurrency-observation.md` |
| Terms | `concurrency-glossary.md` |

## Step zero: read the project settings

The same code means different things under different settings. Before you read a diagnostic or choose a fix, find:

| Setting | Where |
|---|---|
| Swift language mode | Xcode: Swift Language Version. SwiftPM: `swiftLanguageVersions` in older package tools versions, `swiftLanguageModes` in newer ones (check the tools version of `Package.swift`), or the `-swift-version` flag. The `swift-tools-version` comment is not a reliable proxy |
| Strict concurrency level | Xcode: `SWIFT_STRICT_CONCURRENCY`. SwiftPM: the strict concurrency feature flag |
| Default actor isolation | Xcode: `SWIFT_DEFAULT_ACTOR_ISOLATION`. SwiftPM: `defaultIsolation` |
| Upcoming features | Xcode: `SWIFT_UPCOMING_FEATURE_*`. SwiftPM: `enableUpcomingFeature`. A feature that changes how non-isolated async functions run is the most important one |
| Approachable concurrency | Xcode build setting that bundles some of the above |

If any are unknown, ask the person. Do not guess, even for a new project: new templates often set main-actor default isolation, but that is a likely default and not a confirmed setting.

## Mindset: isolation, not threads

Think about which isolation domain code belongs to: the main actor, a custom actor, one actor instance, or none (`nonisolated`). A task is not a thread. The runtime moves tasks between threads of a cooperative pool, and a suspension point (`await`) is where the task may resume elsewhere. Debugging by "which thread am I on" is the wrong tool. Reason about isolation and use the debugger and Instruments.

## Choosing a tool

| Need | Tool | Note |
|---|---|---|
| One async step after another | `async`/`await` | Default |
| A fixed number of parallel steps | `async let` | Cancelled automatically if the scope throws |
| A dynamic number of parallel steps | `withTaskGroup` or `withThrowingTaskGroup` | Structured: children end with the scope |
| Start async work from sync code | `Task { }` | Inherits the actor. `Task.detached` only with a stated reason |
| Shared mutable state | `actor` | Keep isolated sections small |
| UI-owned state | `@MainActor` | Only for code that really belongs to the UI |
| Lock-protected state in a sync API | A mutex type | Not inside async code that awaits while holding it |

Prefer structured concurrency (`async let`, task groups) over unstructured `Task`. Do not use semaphores or `DispatchQueue` for new code, and never block with a semaphore inside async code.

### `@concurrent` or `nonisolated`

Both leave an `async` function without an actor of its own. They differ in where it runs. Choose in this order:

| Question | Answer | Use |
|---|---|---|
| Does the function read or write state that belongs to an actor, or to the main actor? | Yes | Keep it isolated to that actor. Pass in only the values it needs if the heavy part can be split out |
| Is it an `async` function that must run off the caller's actor (heavy computation, parsing, file or image work), and does your compiler have `@concurrent`? | Yes | `@concurrent`. Its arguments and result cross an isolation boundary, so they must be `Sendable` values (copy them in) |
| Is it `async`, and must it run off the caller's actor, but there is no `@concurrent` in your compiler? | Yes | `nonisolated`, and only where the upcoming feature that keeps nonisolated async functions on the caller's actor is off (step zero). With that feature on, move the work into an actor or a Sendable helper instead |
| Is it a small synchronous function, or one that must stay on the caller's actor, that touches no isolated state? | Yes | Plain `nonisolated` (and no `@concurrent`) |
| Is it a protocol requirement that really is main-actor work? | Yes | An isolated conformance, not `nonisolated` |

A function that is `@concurrent` and is called from the main actor makes the caller wait at an `await` without blocking the UI. Do not add `@concurrent` to a function that is cheap, or to one that touches non-Sendable values you would have to copy at a cost that is larger than the work. Measure before you move work off the main actor for speed. If you cannot tell which case applies, say so and ask.

## Tasks

- **Entry isolation.** Look at the part of the task body before its first `await` (the synchronous prefix). If that part needs the main actor (it touches UI state), start on the main actor. If it needs nothing from the main actor, start off it (an `@concurrent` task or function in recent compilers) and hop back for the one UI update. A trivial non-UI line next to UI work is not worth a second hop.
- **Cancellation is cooperative.** Check `Task.isCancelled` or call `try Task.checkCancellation()` in long loops and before expensive steps. Cancelling a parent cancels its structured children. A cancelled task still has to return.
- **`.task` in SwiftUI** is cancelled when the view disappears. `.task(id:)` restarts when the value changes. Prefer it to `onAppear` plus an unstructured `Task`.
- **Errors.** A `Task` that throws and nobody awaits swallows its error. Handle errors inside the task or keep the handle and read its value.
- **Delays and retries.** Separate waiting from the UI change. The sleep belongs off the main actor, the state change on it. Use `Task.sleep(for:)`, not the nanoseconds form.
- **`Task.detached`** drops actor context, priority and task locals. Use it rarely, and say why.
- **Discarding task groups** (`withDiscardingTaskGroup`) for fire-and-forget children that you do not collect (for example several notification streams).

```swift
await withTaskGroup(of: Item.self) { group in
    for input in inputs { group.addTask { await process(input) } }
    for await item in group { results.append(item) }
}
```

## Actors and `@MainActor`

- An actor serialises access to its state. Calls from outside are `await`ed. Inside, access is direct.
- **Reentrancy.** An actor method that awaits can be re-entered while it is suspended, so state may change across the `await`. Make decisions on state after the last `await`, or re-check. Do not assume an `if` before an `await` still holds after it.
- `@MainActor` is not a blanket fix for diagnostics. Say why the code is UI-bound. A model that does network and parsing should not be main-actor isolated just to silence a warning.
- `MainActor.assumeIsolated` is an assertion that you are already there. It crashes if you are not. Use it only when an old API guarantees it.
- Isolated conformances (`extension Foo: @MainActor Protocol`) say a protocol requirement runs on the main actor. They are a recent compiler feature: check that your compiler has them. Prefer them to marking things `nonisolated` when the requirement really is main-actor work.
- `nonisolated` on a method removes actor isolation. It may only touch immutable state or call other nonisolated code.
- Isolated parameters (`isolation: isolated (any Actor)? = #isolation`) let a generic async function run on the caller's actor.
- If the project sets main-actor default isolation, `MainActor.run` is often unnecessary. Check before you add it.

## Sendable

A value is `Sendable` when it can cross an isolation boundary safely.

| Type | Sendable when |
|---|---|
| Struct or enum | All stored properties are Sendable (often inferred inside a module; explicit for public types) |
| Final class | All stored properties are immutable and Sendable, or the class is isolated to an actor |
| Actor | Always |
| Closure | Marked `@Sendable`, captures only Sendable values; capture mutable values by copy with a capture list |

- Prefer immutable values and clear boundaries to escape hatches.
- `@unchecked Sendable`, `nonisolated(unsafe)` and `@preconcurrency` each need a written invariant (what makes it safe) and a plan to remove them. Without both, do not add them.
- A non-Sendable value can move across a boundary when the compiler can prove no other reference remains (region-based isolation). If it complains, either keep use inside one domain or copy the data into a Sendable value type.
- Some closures are not main-actor isolated and may be called off the main thread, even in UI code: `Shape.path(in:)`, `visualEffect`, `Layout` methods, the transform of `onGeometryChange`. They need `Sendable` captures; copy the values you need into the capture list.

## Bridging old code

- Callback API to async: `withCheckedContinuation` or `withCheckedThrowingContinuation`. Resume exactly once on every path. A missing resume hangs the caller; a double resume crashes.
- Delegate or repeating callback to a stream: `AsyncStream` or `AsyncThrowingStream`, with a termination handler that removes the observer.
- When an API offers both a closure and an `async` form, use the `async` one.
- Replace `DispatchQueue.main.async` with a `@MainActor` function or `await MainActor.run`. Replace `DispatchQueue.global()` work with an `async` function that runs off the main actor: mark it `@concurrent`, or `nonisolated` where the project has not turned on the upcoming feature that makes nonisolated async functions run on the caller's actor (see step zero). With that feature on, a plain `nonisolated` async function stays on the caller's actor.
- The synchronous `XCTest` wait (`wait(for:)`) is unavailable in async contexts: use `await fulfillment(of:)` or Swift Testing.

## Streams

- `AsyncSequence` for values over time, a plain `async` function for one value.
- Pick a buffering policy for `AsyncStream` on purpose: unbounded is the default and can grow without limit; `bufferingNewest(n)` keeps the latest n and is right for state updates.
- An infinite sequence consumed in a task that captures `self` strongly keeps the object alive. Cancel the task in `deinit` or on disappear, or capture `self` weakly and check it each iteration.
- Time-based operators (debounce, throttle, merge, combine-latest) are in the async algorithms package. Adding it follows rule 4 of `SKILL.md`.

## `@Observable` and isolation

- A UI-facing model is `@MainActor @Observable`. Read and write it from the main actor.
- To work with it from another isolation domain, `await` the read, or pass a Sendable snapshot (a struct), not the model.
- Offload the heavy part to a function that runs off the main actor (`@concurrent`, or `nonisolated` where the project has not turned on the feature described under "Bridging old code"), return a value, and assign on the main actor.
- Where a stream of changes of observable properties is needed, newer SDKs give an `Observations` sequence. Otherwise combine `withObservationTracking` with an `AsyncStream`.
- Migration from `ObservableObject`: replace `@Published` with plain properties, `@StateObject` with `@State`, and `@ObservedObject` with a plain parameter or `@Bindable`.

## Core Data and other framework types

- `NSManagedObject` is not Sendable. Pass `NSManagedObjectID` across contexts or actors, or copy into a Sendable struct. Run context work inside `perform`.
- For other framework types that are not Sendable, keep them inside one actor and expose Sendable values.

## Memory and lifetime

- A `Task` closure captures like any closure. A long-lived task that strongly captures `self` can keep `self` alive. A short-lived task is fine.
- For a long-lived task: capture `self` weakly, guard at the top of each iteration, and cancel the task in `deinit` or on disappear. Newer compilers allow isolated `deinit`; check before you rely on it.
- Verify lifetime in tests: create the object, drop it, assert a weak reference is nil. Add temporary `deinit` logging when you hunt a leak.

## Testing

- Prefer Swift Testing for new tests. Mark main-actor code with `@MainActor` on the test. Use `confirmation` or a continuation to await callbacks.
- Do not use `Task.sleep` as a synchronisation tool in tests. Await the thing, or inject a clock.
- Test cancellation: start the work, cancel it, assert it stopped and cleaned up.
- Flaky concurrent tests often need serial execution of the suite or a controlled executor. Fix the ordering assumption first.
- Process and the general rules of testing: `test-code`.

## Migration to strict concurrency

Work in small steps, one category of diagnostic at a time. The goal is the smallest safe change, not an architecture rewrite.

1. Pick an isolated piece of code (a module, a package, one feature).
2. Update dependencies that have concurrency-annotated versions. A version change follows rule 4 of `SKILL.md`: the exact change is shown first, and made when the person gave it with a pinned version or says yes to it.
3. Add `async` alternatives next to callback APIs, then move callers over.
4. Decide the default actor isolation of the target (main actor for an app target, none for a library) and set it.
5. Turn on strict concurrency in "targeted" mode, fix, then raise it to "complete".
6. Add `Sendable` conformances where types cross boundaries.
7. Turn on upcoming features one at a time, rebuilding after each.
8. Switch the language mode last.

The loop for each step: build, fix one category, rebuild, run the tests, and only then move on. If a fix adds new warnings, resolve them before you continue. Keep each commit small and reviewable. Do not mark everything `@MainActor` to make errors disappear.

## Diagnostics table

| Diagnostic | First question | Smallest safe fix |
|---|---|---|
| Main-actor-isolated value used from a nonisolated context | Is this code really UI-bound? | Isolate the caller to `@MainActor`, or `await` the call. Use `MainActor.run` only when main-actor ownership is right |
| Actor-isolated type does not conform to protocol | Must the requirement run on the actor? | Isolated conformance; `nonisolated` only for truly nonisolated requirements |
| Sending a non-Sendable value risks a data race | Which boundary does it cross? | Keep it in one domain, or pass an immutable value or a Sendable snapshot |
| Concurrency warning from a lint rule such as "async without await" | Is `async` required by a protocol or override? | Remove `async`, or use a narrow suppression with a reason. Never add a fake `await` |
| `Thread.current` unavailable in async context | Are you debugging by thread? | Reason about isolation; use the debugger |
| Core Data objects crossing contexts | Which objects cross? | Pass object ids or Sendable copies |
| `@Observable` isolation or Sendable error | Which actor owns the class? | `@MainActor` for UI state; Sendable snapshots across boundaries |
| Conformance requirement with a Sendable metatype and an isolated conformance | Does the conformance carry actor isolation? | Remove isolation from the conformance or do not pass the metatype across the boundary |

## Hard rules

- Do not recommend `@MainActor` as a blanket fix.
- Do not add `@unchecked Sendable`, `nonisolated(unsafe)` or `@preconcurrency` without a written invariant and a removal plan.
- Do not use `DispatchQueue`, `Task.sleep(nanoseconds:)`, semaphores or locks held across `await` in new code.
- Do not change public API behaviour or unrelated architecture during a migration.
- Always confirm project settings first.

## Checklist

- [ ] Project settings were read, not guessed.
- [ ] Each task has a reason for its entry isolation.
- [ ] Long loops check for cancellation.
- [ ] State shared between tasks is behind an actor, the main actor, or immutable.
- [ ] Every continuation resumes exactly once.
- [ ] No escape hatch without an invariant and a removal plan.
- [ ] Build, tests and (for performance claims) Instruments were run, one category at a time.
