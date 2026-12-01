# Concurrency: memory, threads and performance

Read this when a task or stream keeps an object alive, when you must explain where async code runs, or when async code is slower than expected or hangs the UI. Adapted from AvdLee/Swift-Concurrency-Agent-Skill (MIT, pin 3b1580d8398e), changed by us. See `SOURCES.md`. `concurrency.md` has the short rules for task entry isolation, `@concurrent`, cancellation and "Memory and lifetime". This file does not repeat them. For SwiftUI rendering performance read `performance.md`, which is a different subject.

## Contents

- Memory: how tasks keep objects alive
- Memory: the patterns and the fixes
- Memory: finding a leak
- Threads: what to know
- Threads: GCD to isolation
- Performance: method
- Performance: where the cost comes from
- Performance: reducing suspensions
- Performance: parallelism and its costs
- Reading Instruments
- Checklists

## Memory: how tasks keep objects alive

A `Task` closure captures like any closure. Swift does not stop a cycle between a task and its owner, and concurrency hides leaks because tasks live longer than the code that started them.

| Case | What happens | Risk |
|---|---|---|
| Task captures `self`, `self` stores the task, task never ends | Cycle: `self` holds the task, the task holds `self` | Leak. The owner is never freed |
| Task captures `self`, `self` does not store it, task ends | One-way hold: `self` lives until the task finishes, then is freed | Fine for short tasks. A delayed free for slow ones |
| Task iterates an endless sequence and captures `self` | The sequence never ends, so the task never ends | Leak, with no stored task needed |
| Task captured `self` weakly and the owner is gone | The task sees `nil` and can stop | Safe if the loop checks |

One-way hold, in order: the task starts, the last outside reference goes away, the object is still alive, the task finishes, then the object is freed. Acceptable for "save then update the label". Not acceptable for polling or observing.

## Memory: the patterns and the fixes

| Pattern | Fix |
|---|---|
| Long-lived polling loop that stores its task | `Task { [weak self] in while let self { ...; try await Task.sleep(...) } }`, plus a `stop()` that cancels |
| Endless `for await` over notifications or a stream | `[weak self]` and `guard let self else { return }` inside the loop, and cancel the stored task on teardown |
| Task stored in a property and never cancelled | Cancel it in `deinit` or on disappear |
| Cleanup needed on the actor in `deinit` | An isolated `deinit` on newer compilers, to cancel from the right actor. Check your toolchain |
| A task per key in a dictionary | Remove the entry when the task ends, and cancel all in a `cancelAll()` |

Cautions:

- `while let self = self` makes `self` strong for the whole iteration, including the sleep. After the last outside reference goes, the object lives until that iteration ends, up to one interval. If that is too long, cancel explicitly: it is prompter than relying on `nil`.
- `isolated deinit` and `deinit` do not break a cycle. If a cycle exists, `deinit` never runs, so the cancel in it never runs. Remove the cycle first.
- Prefer cancelling over weak capture where you have a clear owner and a clear stop point: the lifetime is then visible in the code.
- `try?` around `Task.sleep` inside a loop swallows the cancellation error, so the loop keeps running after cancel. Check `Task.isCancelled` in the loop condition, or let the error propagate.
- Nested captures: an inner closure in a task closure can capture `self` strongly again even if the outer one is weak.

Decision order for a task that uses `self`:

1. Does it finish soon? A strong capture is fine.
2. Does `self` own the task? Then it is a cycle risk: cancel it on teardown, and capture weakly if it can run long.
3. Is it an endless sequence? Weak capture and a guard, plus cancel.
4. Does a caller control the lifetime (`.task` in SwiftUI)? Nothing to store.

## Memory: finding a leak

| Tool | Use |
|---|---|
| A `deinit` log line while you debug | If it never prints, something holds the object. Remove it afterwards |
| A unit test with a weak reference | Create, start the work, drop, assert nil (`concurrency-linting-and-testing.md`) |
| The memory graph debugger | Shows what holds the object. Run the app, open the memory graph, follow the retain edges from the object |
| The Leaks instrument | Finds cycles at run time |

Checklist for an object that will not free: strong `self` in a task; a task that is stored and never cancelled; an endless loop or sequence; `self` owning the task; nested captures; a missing cleanup in the termination callback of a stream.

## Threads: what to know

- A task is not a thread. Tasks run on a cooperative pool with about as many threads as CPU cores. At an `await`, the task suspends and the thread is free for other work. The task may resume on a different thread.
- `await` marks a possible suspension, not a certain one. If the callee is in the same isolation and finishes at once, nothing suspends.
- Each suspension is a point where state can change. For actors this is reentrancy: another call can run while one is suspended. Finish related state changes before the `await`, and re-check after it (`concurrency.md`, "Actors and `@MainActor`").
- Why `Sendable` matters: a value held across an `await` may be on another thread when the task resumes.
- Do not read `Thread.current` in async code. Under Swift 6 mode it is unavailable there. Reason about isolation, and use the debugger and Instruments to see where code runs. A wrapper that hides the compile error only hides the question: leave it out.
- Task priority is a hint about the kind of work, not an order. Higher priority tasks tend to be scheduled first, and a high priority task waiting on a low one can raise it.

Wrong ideas that cost time:

| Idea | In fact |
|---|---|
| Each `Task` gets a new thread | Tasks share a small pool |
| `await` blocks the thread | It suspends the task and frees the thread |
| Tasks run in the order they were created | Order is not promised: await to order |
| The same task stays on the same thread | It can resume elsewhere |
| A blocking call in async code is harmless | It holds a pool thread and can starve other tasks. Use async APIs, or move blocking work to a dedicated queue-backed type |

Fewer threads means less switching and no thread explosion. That is the point of the pool, so do not force thread switching by hand.

## Threads: GCD to isolation

| GCD habit | Swift concurrency |
|---|---|
| `DispatchQueue.main.async { }` | A `@MainActor` function, or `await MainActor.run` |
| `DispatchQueue.global().async { }` | An `async` function; `@concurrent` if it must leave the caller's isolation |
| A private serial queue protecting state, with `sync` | An `actor`, or a mutex type for short synchronous sections |
| A serial queue for ordering | An actor (serial access) |
| `DispatchSemaphore` or a lock held across work that awaits | Never in async code: it blocks a pool thread. Use an actor |

## Performance: method

1. Measure first. Without a baseline you cannot say you improved anything.
2. Start synchronous. Go to async only when there is a reason, then to parallel only when async is not enough.

| Step | Move on when |
|---|---|
| Synchronous | Instruments show a main thread hang, users report sluggishness, or the work grows with input |
| Asynchronous | The work touches storage or network, parses large data, or has been shown slow |
| Parallel | Several independent operations, time to first result matters, work grows with collection size, and profiling shows a gain |

A rough check: count how many of these are true. Blocks the main actor visibly (longer than a frame), cost grows with data, involves I/O, benefits from combining operations, called often. Two or more is a reason for async or parallel. It is a heuristic, not a law.

Smooth beats fast. A 100 ms job that keeps the UI moving feels better than an 80 ms job that freezes a frame. Show progress for long work.

## Performance: where the cost comes from

| Problem | Sign in a trace | Fix |
|---|---|---|
| Heavy work on the main actor | Long main-thread hang, no parallelism | Move it to a function that runs off the main actor (`concurrent` guidance in `concurrency.md`), return a value, assign on the main actor |
| Everything funnelled through one actor | The actor's queue never exceeds one, work runs one at a time | If the work shares no state, do not put it in an actor: a `@concurrent` function that takes and returns values runs in parallel |
| Too many suspensions | Many short suspended states, thread hops | See next section |
| Too many tiny tasks | Thousands of tasks for trivial work | Batch the work, or fewer tasks |
| Actor contention | Tasks waiting for the actor | Shorter actor methods, batch calls, split state across actors |

## Performance: reducing suspensions

Suspension surface area is the code between suspension points. The larger it is, the harder it is to reason about invariants, hops and reentrancy. The aim: do work before you cross, cross once, finish the job there, cross again only when needed.

1. **Do not mark a function `async` if it does not suspend.** A synchronous helper called from an async function adds no suspension.
2. **Finish actor state changes before you leave the actor.** Put the `await` (for example logging) after the state changes, not between them.
3. **Inherit the caller's isolation** for a helper that does not need to hop: a nonisolated async function that stays on the caller's actor (`nonisolated(nonsending)`, or the default under the upcoming feature in `concurrency.md`). It still needs `await`, but no executor hop and no `Sendable` requirement for its arguments.
4. **Check cancellation without ceremony.** `Task.isCancelled` is a plain read. `try Task.checkCancellation()` is also synchronous and does not suspend. Do not write `await` where none is needed.
5. **Batch independent calls.** Three awaited calls in a row become three `async let`s awaited together.
6. **Do synchronous work in one hop.** Generate in a function that runs off the main actor without awaiting each step, then hop to the main actor once to store the result.

```swift
// two hops: one to get the data, one back to the main actor to store it
Task {
    let data = await generate()
    self.items.append(data)
}
// one hop: heavy work off the main actor, one hop to store
Task { @concurrent in
    let data = generate()                  // synchronous version
    await MainActor.run { self.items.append(data) }
}
```

Capture rules for the second form are in `concurrency.md` ("Tasks"). Name tasks (`Task(name:)`) so they can be found in a trace.

## Performance: parallelism and its costs

Parallel work can finish sooner on CPU-bound jobs and uses cores better. It also costs memory, scheduling, battery and heat, and it can saturate the machine. A thousand `Task { await light(i) }` for trivial work is slower than a loop. Use a task group with a bounded width for big collections (start a few children, add one as one ends), or process in chunks.

Sequential awaits in a loop over independent items is the other mistake: use a task group (`concurrency.md`, "Tasks").

## Reading Instruments

Running Instruments is the person's decision: name what you want captured and ask first. Write traces to a scratch folder.

- Use the Swift Concurrency template (template names can change between Xcode releases). It has a lane for tasks and one for actors.
- Task states: creating, running, suspended, ending. Look at suspended time, and open the extended detail of a state to jump to the code that caused it.
- Actor lane: queue size and execution time. A queue size that never goes above one means serial work through one actor.
- Main thread lane: hangs and blocked time. For hang thresholds see `performance.md`.
- A task's state sequence predicts its hops: running, suspended while switching to a background executor, running there, suspended while switching to the main actor, running there. Fewer switches, fewer suspensions.
- Red flags: main thread blocked longer than a frame; actor queue always one; high suspension counts; tasks created but not running; a thousand or more tasks for small jobs.
- The simulator can mislead. Profile on a device in a release build for real numbers.

Workflow: profile, find the hang, check parallelism, check actor queues, check suspensions, open the code, change one thing, profile again.

## Checklists

Memory:

- [ ] No long-lived task holds `self` strongly.
- [ ] Stored tasks are cancelled on teardown.
- [ ] Endless loops check cancellation or `self`.
- [ ] A test or a `deinit` log shows the object is freed.

Performance:

- [ ] A trace or a number showed the problem before the change.
- [ ] Start synchronous; async and parallel each have a reason.
- [ ] No needless `async`, no state changes after an avoidable `await` in an actor.
- [ ] Task count is bounded.
- [ ] The result was measured again.
