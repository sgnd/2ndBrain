# Concurrency glossary

Read this when a term in a diagnostic or in another reference file is unfamiliar. Definitions are short and ours; adapted in structure from AvdLee/Swift-Concurrency-Agent-Skill (MIT, pin 3b1580d8398e). See `SOURCES.md`. Terms marked "newer toolchains" depend on the compiler: check what yours has.

## Isolation and checking

| Term | Meaning |
|---|---|
| Isolation domain | A region that guards mutable state: the main actor, a global actor, or one actor instance. Crossing it takes `await` |
| Actor isolation | The compiler rule that actor state is touched only from the actor's own code. Outside access is `await`ed |
| Global actor | A shared isolation domain named by an attribute, such as `@MainActor` or your own `@globalActor` |
| Default actor isolation | A per-target setting that decides the isolation of declarations that have none written. Apps often choose the main actor. It changes what code means |
| Strict concurrency checking | How hard the compiler checks `Sendable` and isolation: minimal, targeted or complete |
| Upcoming feature | A language change you can switch on before it becomes the default of a language mode |
| `nonisolated` | A declaration not isolated to the enclosing actor. Safe only if it touches no isolated mutable state |
| `nonisolated(nonsending)` | Newer toolchains. A nonisolated async function that runs on the caller's isolation and does not send its arguments across a boundary |
| `@concurrent` | Newer toolchains. An async function or task body that explicitly leaves the caller's actor and runs concurrently |
| Isolated conformance | A protocol conformance whose requirements run on a named actor, such as `extension T: @MainActor P` |
| `@preconcurrency` | Silences `Sendable` diagnostics that come from a module written before concurrency. Safety becomes your job |
| `assumeIsolated` | A runtime assertion that you are already on an actor. It crashes if you are not |

## Safe sharing

| Term | Meaning |
|---|---|
| `Sendable` | A marker for types whose values may cross isolation boundaries safely |
| `@Sendable` | A marker on a closure that may run concurrently. Its captures must be `Sendable` or copied |
| `@unchecked Sendable` | You promise it is safe and the compiler stops checking. Needs a written invariant |
| Region-based isolation | Compiler analysis that lets a non-`Sendable` value move to another domain when nothing else still refers to it |
| `sending` | A parameter or result marker that says the value is handed over and not used again by the sender |
| Reentrancy | Another call may enter an actor while one of its methods is suspended at `await`. State can change across it |

## Tasks and time

| Term | Meaning |
|---|---|
| Task | A unit of asynchronous work. Not a thread |
| Structured concurrency | Child tasks live inside the scope that made them (`async let`, task groups): they end before the scope does, and cancellation flows down |
| Unstructured task | `Task { }` or a detached task: it is not bound to the scope that started it |
| Task group | A scope that runs a dynamic number of child tasks and collects their results |
| Suspension point | An `await` where the task may pause and resume later, possibly on another thread |
| Synchronous prefix | The code of a task body before its first `await` |
| Cooperative thread pool | The runtime's small set of threads that tasks share. Tasks yield them at suspension points, so blocking calls starve the pool |
| Executor | What decides where and when actor or task code runs |
| Task-local | A value bound for the duration of a task and inherited by its children |
| Cancellation | A cooperative signal: the task checks `Task.isCancelled` or calls `Task.checkCancellation()` and returns early |
| Priority | A hint about the kind of work. Not an order |
| Continuation | The bridge object that turns a callback into an `await`. A checked one reports missing or double resumes; an unsafe one does not |

## Streams

| Term | Meaning |
|---|---|
| `AsyncSequence` | A sequence read with `for await`: elements may arrive over time |
| `AsyncStream`, `AsyncThrowingStream` | A concrete sequence you feed by hand with `yield` and end with `finish`. One consumer |
| Buffering policy | What a stream does with values nobody has read yet: keep all, keep the newest n, or keep the oldest n |
| Back-pressure | The consumer's pace limiting the producer |
| Debounce | Emit only after a quiet period |
| Throttle | Emit at most one value per interval |
| Merge | Interleave several sequences as values arrive |
| Combine-latest | Emit a tuple of the latest value of each input whenever one changes |
| Zip | Pair elements in order and wait for all inputs |
| Channel (`AsyncChannel`) | A sequence whose `send` waits for a consumer. Several producers and consumers; each value goes to one consumer |
| Timer sequence | A sequence that emits at a regular interval |
