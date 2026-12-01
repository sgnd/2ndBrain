# Observation with concurrency

Read this when an `@Observable` model meets actors or tasks: data-race diagnostics on observed properties, a stream of property changes, or a model that must cross an isolation boundary. Adapted from AvdLee/Swift-Concurrency-Agent-Skill (MIT, pin 3b1580d8398e), changed by us. See `SOURCES.md`. `concurrency.md` ("`@Observable` and isolation") has the four short rules. `state-and-data-flow.md` owns who owns the state; this file is about isolation only.

## Contents

- Isolate the whole class
- Models for background work
- Reading and writing from async code
- A sequence of property changes
- Crossing isolation boundaries
- Choosing a strategy
- Diagnostics
- Checklist

## Isolate the whole class

Put `@MainActor` on the class, not on single properties. Partial isolation splits access across two domains and gives confusing diagnostics.

```swift
@MainActor @Observable
final class CounterModel {
    var count = 0
    func increment() { count += 1 }
    func load() async { count = await fetchCount() }   // resumes on the main actor
}
```

All stored properties and synchronous methods then run on the main actor. An async method resumes on the main actor after each `await`. A model whose single property is `@MainActor` while its methods are not fails with "main-actor-isolated property used from a nonisolated context".

## Models for background work

A model that does not belong to the UI can sit on a custom global actor (declare it with `@globalActor`), or own an actor for its internal state.

- Reading it from another domain needs `await`, including its initialiser if the class is isolated.
- Do not put a model on a custom actor just to keep it off the main actor if the view reads it: the view would have to `await` every read. Keep the observed model on the main actor and offload the heavy part.

## Reading and writing from async code

- **Sequential:** await the call, then assign. After the `await` you are back on the main actor.
- **Parallel:** start the calls with `async let`, await them together, then assign the results.
- **Heavy work:** call a function that runs off the main actor (`@concurrent`, or an actor method), return a value, assign on the main actor. `Task.detached` is the last choice: it drops actor context, priority and task-locals (`concurrency.md`, "Tasks").

## A sequence of property changes

| Option | Notes |
|---|---|
| An observation sequence over a closure that reads the properties | Newer SDKs. It yields a new value after the properties change, and it batches changes made without an `await` between them, so a reader sees consistent snapshots. It is not back-ported: check the deployment target |
| `withObservationTracking` plus an `AsyncStream` | Works on older systems. The tracking callback fires once per change, so it must start tracking again each time |

```swift
// the fallback: re-register on every change
let stream = AsyncStream<String> { continuation in
    func track() {
        withObservationTracking {
            _ = self.query
        } onChange: {
            Task { @MainActor in
                continuation.yield(self.query)
                track()
            }
        }
    }
    track()
}
```

This is a sketch. Finish the continuation when the owner goes away, or the tracking keeps running; stop re-registering once the stream has ended (`onTermination`); and check that your compiler accepts the capture of `self` under strict checking.

Lifecycle for both: the consumer loop owns cancellation (cancel the enclosing task to end it). Add a debounce with the async algorithms package when the source is text (`concurrency-async-sequences.md`).

## Crossing isolation boundaries

`@Observable` does not make a class `Sendable`. A class isolated to a global actor is implicitly `Sendable`, because the actor guards its state. So:

- **Pass the model and read with `await`.** Safe for a main-actor model: `let theme = await settings.theme`.
- **Pass a snapshot.** When the receiver needs its own copy and not live state, copy the values into a `Sendable` struct on the owning actor and pass that.
- **A non-isolated `@Observable` that must cross:** a snapshot, or wrap it in an actor. `@unchecked Sendable` only with a written invariant and a removal plan.

Adding `@unchecked Sendable` to a main-actor class is unnecessary.

A task group that captures a non-isolated `@Observable` fails: the closure is `@Sendable`. The fix is an isolation domain for the class, not a silenced warning.

## Choosing a strategy

| Scenario | Strategy | Why |
|---|---|---|
| UI-bound model | `@MainActor` on the class | Simple. All access is safe |
| Model that processes in the background | A custom global actor on the class | Keeps its work off the main actor |
| Read and write from several domains | Main-actor class, with an actor or a `@concurrent` method for the heavy part | The main actor owns the state; heavy work stays off it, and no detached task is needed |
| High-contention counter or accumulator | A private actor inside, a main-actor surface | The actor serialises writes; the main actor publishes the result |

## Diagnostics

| Diagnostic | Cause | Fix |
|---|---|---|
| Main-actor-isolated property used from a nonisolated context | Access without `await`, or the caller is in another domain | `await`, or isolate the caller to the same actor |
| Capture of non-`Sendable` type in a `@Sendable` closure (passing the model into `Task` or a task group) | The class has no isolation | `@MainActor` or a global actor on the class |
| Actor-isolated property cannot be mutated from a `Sendable` closure (in a detached task) | Write from the wrong domain | Read and write through `await` on the owning actor |
| Sending a non-`Sendable` model risks data races | A shared, nonisolated model crosses a boundary | Pass a `Sendable` snapshot |
| Reference to a property in a closure requires explicit `self` | Ordinary capture rule, not about concurrency | Write `self.` |

## Checklist

- [ ] UI models are `@MainActor` as a whole class.
- [ ] No single-property isolation on an `@Observable` class.
- [ ] Heavy work leaves the main actor and returns a value.
- [ ] Models cross a boundary as an isolated reference read with `await`, or as a snapshot.
- [ ] A change stream has an owner that cancels it.
- [ ] The deployment target was checked before an observation sequence was used.
