# Swift 6 migration walk-through

Read this when you move a codebase toward Swift 6 language mode or complete strict concurrency, or when a migration stalls. Adapted from AvdLee/Swift-Concurrency-Agent-Skill (MIT, pin 3b1580d8398e), changed by us. See `SOURCES.md`. Compiler behaviour changes between releases: confirm what your toolchain does before you rely on a detail here. `concurrency.md` has the short eight-step list, the settings table ("Step zero") and the diagnostics table. This file is the long version: habits, order, module by module, tools, and the usual traps.

## Contents

- What Swift 6 changes
- Settings to check first
- Habits that keep a migration small
- Order of work, module by module
- Tools that move code for you
- Dependencies that are not ready
- Leaving Combine and RxSwift
- Common warnings and the fixes
- Traps agents fall into
- Checklist

## What Swift 6 changes

Swift 6 language mode enforces rules that already existed. Many warnings become errors, and complete checking is on. You can turn on the checks while the code still compiles in Swift 5 mode, so there is no day on which everything must flip.

Expect the "rabbit hole": you fix 50 diagnostics, rebuild, and 80 new ones appear, because a fixed isolation in one place exposes the next place. That is normal. The remedy is small steps, not a bigger step.

## Settings to check first

Read them before you read any diagnostic (the table of where they live is in `concurrency.md`, "Step zero"). For a migration you also need to know:

| Setting | Why it matters for a migration |
|---|---|
| Language mode of each target | Targets can differ. A package may be in Swift 6 mode while the app is not |
| Strict concurrency level | Three levels: minimal (checks only code that already uses concurrency features), targeted (also checks types that adopt them), complete (the whole module, the Swift 6 behaviour) |
| Default actor isolation | Set to main actor, it removes most noise in an app target. It changes what the same code means, so make it its own change |
| The upcoming feature that keeps nonisolated async functions on the caller's actor | Changes where such functions run. Turn it on alone and run the tests |
| The approachable-concurrency bundle | Turns on several upcoming features at once. Do not flip it on an existing project first. Move through the features one at a time, then take the bundle |

If any value is unknown, ask the person. A newly created project often starts with main-actor default isolation, but that is a likely default and not a confirmed setting.

## Habits that keep a migration small

1. **Work in iterations.** A short session each day beats one long push. It is fine to drop strict checking back a level to make progress elsewhere, and to raise it again later.
2. **New types are `Sendable` from the start.** A `struct` of immutable `Sendable` fields costs nothing now and saves a retrofit later.
3. **New code and new packages start in Swift 6 mode.** You can also turn it on for one new module in an old project, so the scope does not grow.
4. **Do not refactor beside the migration.** No architecture changes, no API modernisation, no style changes in the same change. Write each as a separate item.
5. **Small changes.** One class or one module at a time gives checkpoints. Split a large change into parts that can be reviewed and rolled back one by one. Commit only when the person asks.
6. **Do not put `@MainActor` on everything.** Ask whether the code is UI-bound, whether a custom actor fits, or whether `nonisolated` is right. For an app target (not a framework), main-actor default isolation is the honest way to say "most of this is UI".

## Order of work, module by module

1. **Find an isolated piece.** A standalone package, a leaf module, a single file with few callers. Fewer dependencies means less rabbit hole.
2. **Update dependencies** that have concurrency-annotated releases, in a separate change before the concurrency work. A version change follows rule 4 of `SKILL.md`: the exact change is shown first.
3. **Add async alternatives next to callbacks.** Keep the old method, mark it deprecated with a pointer to the new one, and let callers move over before you rewrite the inside. The new method wraps the old one in a checked continuation. A continuation resumes exactly once on every path, including every error path (`concurrency.md`, "Bridging old code").
4. **Set default isolation for the target.** Main actor for an app target, none for a library. Rebuild and run the tests.
5. **Raise strict checking** from minimal to targeted to complete, one level per change, fixing the diagnostics of each level.
6. **Add `Sendable`** to types that will cross isolation boundaries, even where the compiler is quiet.
7. **Upcoming features, one at a time.** Rebuild and run the tests after each. Do not take the bundle first.
8. **Language mode last.** If the earlier steps are done, few new errors remain. For a package, raising the tools version of the manifest changes its default mode and needs a toolchain that every contributor and CI image has: check that first. Reading the mode of a target is still done from its settings.

Per step: build, fix one category, rebuild, run the tests, then move on. If a fix adds warnings, clear them before the next one. Move to the next module only when this module builds clean.

### Rewriting a closure API by hand

A closure that wraps a data task becomes a plain `async throws` function: call the async form of the framework API, check the result, throw a typed error on a bad result. Less code, no nesting, errors propagate by themselves. Xcode offers refactorings (add async wrapper, add async alternative, convert to async). The wrapper option is the safest first step. The refactoring can be unreliable on complex methods: if it fails, simplify the method or write the wrapper by hand.

## Tools that move code for you

- **Upcoming-feature migration mode.** Some upcoming features can be set to a "migrate" mode in Xcode: the build then reports warnings with fix-its that you apply one by one. Check whether the feature you want has it in your toolchain.
- **A package migration command.** `swift package migrate --to-feature <Feature>` applies the fix-its for one feature and updates the manifest, for all targets or for one with `--target`. It edits many files and the manifest: run it on a clean branch, read the diff, and keep it as its own change. Which features it supports depends on the toolchain.
- Both only move syntax. They do not decide isolation for you.

## Dependencies that are not ready

| Option | Use it when |
|---|---|
| Update the package | A newer release has concurrency annotations. Do it first |
| `@preconcurrency import SomeLibrary` | The library predates concurrency and you cannot change it. It silences Sendable diagnostics from that module, so thread safety becomes your responsibility |
| A wrapper type of your own | You want one place that owns the library's non-Sendable types. Keep them inside one actor and expose `Sendable` values |
| A fix upstream | The library is open source and the fix is small |

Rules for `@preconcurrency`: add it only where the compiler suggests it; write why, and name the version of the library you checked; put a removal condition next to it ("remove when the library ships Sendable support"). The compiler warns when the attribute is no longer needed, so keep an eye on that warning.

## Leaving Combine and RxSwift

Do not look for a one-to-one operator pipeline. Many pipelines get simpler without an operator chain. The operator mapping (debounce, merge, combine-latest and the rest) is in `concurrency-async-sequences.md`.

- **Observation.** Replace `ObservableObject` and `@Published` with `@Observable`. Streams of changes: see `concurrency-observation.md`.
- **Debounce.** A cancelled and restarted `Task` that sleeps first is a small debounce: cancel the previous task, start a new one that sleeps, then searches. For more than one operator, use a stream operator instead (see `concurrency-async-sequences.md`). A bare "sleep then act" task per keystroke, without cancelling the old one, runs every search and returns results out of order.
- **Notifications and actor isolation.** A Combine `sink` closure does not respect actor isolation at compile time. A main-actor method called from a `sink` can run off the main actor if the notification is posted from a background thread, because observers run on the posting thread. Fix: iterate the notification sequence in a task (`for await _ in NotificationCenter.default.notifications(named:)`) and call the main-actor method with `await`, or as a stop-gap hop with `Task { @MainActor in ... }` inside the `sink`.
- **Typed notifications.** Newer SDKs have typed notification messages: a main-actor message is delivered on the main actor, an async message on arbitrary isolation, with no `Any` casting. Use them only if the deployment target has them.
- **Fan-out.** A Combine `flatMap` that starts parallel work becomes a task group. A `receive(on:)` becomes `@MainActor` on the receiver.

## Common warnings and the fixes

`concurrency.md` has the diagnostics table. These are the others that come up in a migration.

| Warning | What it means | Fixes, in order |
|---|---|---|
| Capture of `self` (non-Sendable) in a `@Sendable` closure, for example in `Task { self.doWork() }` | The closure may run in another isolation domain, and `self` is not safe to share | 1. Make the type `Sendable` if it truly is. 2. Isolate it to `@MainActor` if it is UI. 3. Capture only `Sendable` values, not `self`. 4. `@unchecked Sendable` with a written invariant, last |
| Non-Sendable type returned by an implicitly async call, for example from an actor | The result crosses a boundary | 1. Return a `Sendable` type. 2. Return a projection (ids, copies). 3. Keep the processing inside the actor |
| Main-actor-isolated property used from a nonisolated context | Caller and property are in different domains | 1. Mark the caller `@MainActor`. 2. `await` the access, or `MainActor.run` for a one-off. 3. Ask whether the property should be main-actor at all |
| Static or global mutable variable is not concurrency-safe | Shared mutable state with no owner | Make it a constant, isolate it to an actor, or protect it with a mutex type. `nonisolated(unsafe)` only with an invariant and a removal plan |
| A requirement of a protocol is isolated, the conforming type is not | Isolation of the protocol and the type disagree | Isolated conformance when the requirement is main-actor work; otherwise remove the isolation from the type |
| `@preconcurrency` is unused | The module now has annotations | Remove the attribute |

## Traps agents fall into

| Trap | Instead |
|---|---|
| `@MainActor` on everything to silence errors | Say why the code is UI-bound; use default isolation if most of the target is |
| Mixing migration with a refactor | Separate change |
| `@unchecked Sendable` as the first answer | Immutable value types or an actor first; the escape hatch needs an invariant and a removal plan |
| Advice about where a `nonisolated` async function runs without checking the feature set | Read the upcoming-feature setting first |
| Turning on the approachable-concurrency bundle before going feature by feature | One feature at a time, with tests |
| A debounce made from a sleeping task per input | Cancel the old task, or use a stream operator |

## Checklist

- [ ] Settings of each target were read and written down in the change description.
- [ ] One module or one category of diagnostic per change.
- [ ] Dependencies were updated in their own change.
- [ ] Every `@preconcurrency`, `@unchecked Sendable` and `nonisolated(unsafe)` has an invariant and a removal condition.
- [ ] Tests ran after each step, not only at the end.
- [ ] No unrelated refactor is in the same change.
- [ ] The public API did not change behaviour without being named in the change.
