# Async sequences, streams and the async algorithms

Read this when you iterate values that arrive over time, bridge a delegate or a repeating callback, choose a buffering policy, need debounce, throttle, merge or combine-latest, or replace Combine operators. Adapted from AvdLee/Swift-Concurrency-Agent-Skill (MIT, pin 3b1580d8398e), changed by us. See `SOURCES.md`. `concurrency.md` ("Streams") has the short rules: use a sequence for values over time, pick a buffering policy on purpose, do not let an endless loop keep `self` alive. This file has the depth. Operator names and signatures below are from memory of the package at its 1.x line: read the declarations of the version the project pins before you write a call, and mark what you could not check.

## Contents

- Pick the right shape
- `AsyncSequence` in your own types
- `AsyncStream` and `AsyncThrowingStream`
- Bridging callbacks and delegates
- Lifecycle, cancellation and cleanup
- Back-pressure and buffering
- One consumer only
- The async algorithms package
- Operators
- Combine operator mapping
- Mistakes
- Checklist

## Pick the right shape

| Need | Use |
|---|---|
| One value, once | A plain `async` (or `async throws`) function. Do not wrap one result in a stream |
| Values over time from a delegate or a repeating callback | `AsyncStream` or `AsyncThrowingStream` |
| A reusable sequence type with its own iteration rules | Your own `AsyncSequence`. Rare in app code |
| Polling a call at an interval | A stream built with `init(unfolding:onCancel:)`, or a timer sequence |
| Time-based operators, combining streams, several producers | The async algorithms package |
| UI state | `@Observable` and SwiftUI, not a stream |

## `AsyncSequence` in your own types

Iteration is `for await value in sequence`. The standard operators `map`, `filter`, `contains` and the like exist, and they wait for elements to arrive. A custom iterator ends by returning `nil` from `next()`, and it should also return `nil` when `Task.isCancelled` is true, so cancellation ends the loop.

## `AsyncStream` and `AsyncThrowingStream`

- Create with a closure that receives a continuation. `yield` sends a value, `finish()` ends the stream, `finish(throwing:)` ends a throwing stream with an error. `yield(with:)` takes a `Result`.
- `AsyncStream.makeStream(of:)` gives you the stream and its continuation as a pair. It replaces the habit of copying the continuation out of the creation closure into a property.
- `yield` returns a result that says whether the value was enqueued, dropped or refused because the stream already ended. Read it when you care about loss.
- Values yielded after `finish()` are lost. A stream that never calls `finish()` never ends, and its `for await` loop hangs for ever.

```swift
let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
continuation.yield(1)
continuation.finish()
for await n in stream { print(n) }
```

## Bridging callbacks and delegates

| Source | How |
|---|---|
| Progress callback plus completion callback | One `AsyncThrowingStream<Event, Error>` with an event enum (`.progress(Float)`, `.finished(Data)`). Yield progress, yield the result, then `finish`; a failure calls `finish(throwing:)` |
| Delegate with repeating updates (location, peripherals) | Create the stream with `makeStream`, keep the continuation in the delegate object, yield from each delegate method, finish on the error method |
| A dispatch source or file-system watcher | Build the stream with a newest-only buffer, yield from the handler, cancel the source in `onTermination` |
| System notifications | `NotificationCenter.default.notifications(named:)` is already a sequence |
| A Combine publisher | Its `values` property is already a sequence |
| Repeated async call | `AsyncStream { try? await Task.sleep(for: interval); return await poll() } onCancel: { ... }`: each pass returns the next element, returning `nil` ends it |

Keep the work that feeds a stream structured where you can. A stream creation closure that starts an unstructured `Task` must handle that task's cancellation and errors: store it and cancel it in `onTermination`.

## Lifecycle, cancellation and cleanup

- `continuation.onTermination` runs when the stream ends: finished, failed, or cancelled. Remove observers, close sources, cancel feeding tasks there. A bridge without it leaks the resource.
- The stream has no `cancel()`. Cancel the task that iterates it. The termination callback then runs with a cancelled reason.
- Abandoning the stream object also ends it, but do not rely on that for cleanup of work that must stop at a known point.
- The consumer owns the loop: the loop ends when the task is cancelled or the stream finishes.
- Add a log line in `onTermination` while you debug a leak; remove it afterwards.

## Back-pressure and buffering

Back-pressure is the consumer's pace limiting the producer. Know which parts have it.

| Part | What happens when the consumer is slow |
|---|---|
| `AsyncStream` with the default buffer | Nothing blocks. `yield` never waits, and the buffer grows without limit |
| `AsyncStream` with `bufferingNewest(n)` | The oldest buffered values are dropped. The consumer sees the latest ones. Right for state updates, positions, file changes |
| `AsyncStream` with `bufferingOldest(n)` | The newest values are dropped once the buffer is full. The consumer sees the first ones |
| `bufferingNewest(0)` | Only values yielded while someone is awaiting are delivered |
| `AsyncChannel` (package) | `send` suspends until a consumer takes the value. The producer waits for the consumer |
| Operators such as `map` and `filter` | Pull-based: they ask for the next element only when the loop asks |

Choose the policy by the data. If every value matters (a log, a transaction list), use the unbounded buffer and make sure the consumer is not slower for long, or use a channel so the producer waits. If only the latest value matters, use newest-only with one element. Say which in a comment next to the stream.

To find drops in a test, make the consumer slow and compare what was yielded with what arrived.

## One consumer only

An `AsyncStream` is for one consumer at a time. Two tasks iterating the same stream split the values between them unpredictably. There is no built-in broadcast.

| Need | Use |
|---|---|
| Several readers each need every value | One stream per reader (make the source create a new one on request), or a broadcast operator if the package version has one |
| Several producers, one or more consumers, with waiting | `AsyncChannel`. Each value goes to exactly one consumer |
| Share one expensive source | Fan out yourself from one iterating task into per-reader continuations |

## The async algorithms package

A separate Apple package that adds time-based operators, ways to combine sequences and a channel type. The standard library does not include it. A request that names it is the yes to adding it: show the exact change with the pinned version and what changes in `Package.swift` and `Package.resolved` first (rule 4 of `SKILL.md`). Use the standard library for bridging callbacks, plain iteration, single values and `map`, `filter`, `contains`. Use the package for time and combination.

## Operators

| Operator | What it does | Typical use |
|---|---|---|
| `debounce(for:tolerance:clock:)` | Emits a value only after a quiet period | Search field input |
| `throttle(for:clock:reducing:)` | At most one value per interval; the `reducing` closure picks or merges the values in between (the default keeps the latest; keeping the first or summing are other choices) | Repeated button taps, scroll or drag events |
| `AsyncTimerSequence` | Emits the time at a regular interval | Periodic refresh. Replaces a hand-made sleep loop |
| `merge` | Interleaves several sequences of the same element type as values arrive | Independent sources of the same kind (several chat rooms) |
| `combineLatest` | A tuple of the latest value of each input, emitted when any input emits | Form validation that depends on several fields |
| `zip` | Pairs elements in order; waits for all inputs; ends when the shortest ends | Matching an image with its metadata |
| `chain` | Plays one sequence fully, then the next | Cache first, then network |
| `removeDuplicates()` | Drops adjacent equal values | Search text that did not change |
| `chunks` and `chunked(by:)` | Groups values by count or by time | Batch writes |
| `compacted()` | Drops `nil` | Optional streams |
| `adjacentPairs()` | Pairs each value with the previous one | Differences |
| `AsyncChannel`, `AsyncThrowingChannel` | Send with back-pressure; the throwing one can finish with an error | Producer and consumer with flow control |

Notes:

- `merge`, `combineLatest` and `zip` take a small fixed number of inputs (two or three at the time of writing). For a list of streams of unknown length, run a task group and read from each child. Do not assume a method form on an array.
- Iterating a throwing channel needs `for try await`.
- Cancelling the consuming task cancels the whole operator chain.
- Elements crossing an operator may cross isolation domains: they must be `Sendable`.
- A debounced search that receives text on the main actor:

```swift
@MainActor @Observable
final class ArticleSearcher {
    private(set) var results: [Article] = []
    private let (queries, input) = AsyncStream.makeStream(of: String.self)

    func search(_ query: String) { input.yield(query) }

    func run() async {                      // call from .task { }, so it ends with the view
        for await query in queries.debounce(for: .milliseconds(500)).removeDuplicates() {
            results = (try? await api.search(query)) ?? []
        }
    }
}
```

It is better than a sleeping task per keystroke: no pile of tasks, no out-of-order results, and the view's `.task` owns cancellation.

For a single debounce, a stored `Task` that you cancel and restart before each input is an acceptable small form (`concurrency-migration.md`). For two or more operators, use the package.

## Combine operator mapping

| Combine | Swift concurrency |
|---|---|
| `debounce`, `throttle` | The package operators of the same name |
| `merge`, `combineLatest`, `zip` | The package functions of the same name |
| `append` or `concat` | `chain` |
| `removeDuplicates` | `removeDuplicates()` |
| `Timer.publish` | `AsyncTimerSequence` |
| `share` | No match in the standard library. A multi-consumer share exists in newer versions of the package: check the pinned version. Otherwise one stream per reader |
| `flatMap` (parallel) | A task group. The semantics differ: do not try to rebuild `flatMap` as a sequence operator |
| `receive(on:)` | `@MainActor` or the isolation of the receiving type |
| `eraseToAnyPublisher()` | `any AsyncSequence<Element, Failure>`, where your compiler supports the primary associated types |
| `@Published` with `sink` | `@Observable`, or an observation sequence (`concurrency-observation.md`) |
| A one-shot publisher | A plain `async` function |

## Mistakes

| Mistake | Instead |
|---|---|
| A stream for a single value | `async` function |
| No `finish()` | Finish on every end path |
| Reading after `finish()` | A finished stream yields nothing |
| Two consumers on one stream | One stream per consumer, or a channel |
| No `onTermination` on a bridge | Clean up there |
| Unbounded buffer on a fast producer | A newest-only buffer, or a channel |
| Feeding task never cancelled | Store it, cancel in `onTermination` |
| A `Task.sleep` per input as debounce | Cancel the old task, or `debounce` |
| Hand-written timer loop | `AsyncTimerSequence` |

## Checklist

- [ ] A one-value result is an `async` function, not a stream.
- [ ] The buffering policy matches the data and is written next to the stream.
- [ ] Every stream ends: `finish` on each path, and `onTermination` cleans up.
- [ ] One consumer per stream.
- [ ] The consuming task is owned: `.task`, or a stored task that is cancelled.
- [ ] Operators were checked against the declarations of the pinned package version.
- [ ] A new package dependency was shown first with a pinned version.
