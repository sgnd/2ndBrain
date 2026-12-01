# Concurrency linting and testing

Read this when a linter flags a concurrency pattern, when you must decide between fixing and suppressing a warning, when you write tests for async code, or when an async test is flaky or hangs. Adapted from AvdLee/Swift-Concurrency-Agent-Skill (MIT, pin 3b1580d8398e), changed by us. See `SOURCES.md`. `concurrency.md` ("Testing") has the short rules (prefer Swift Testing, no sleeping to synchronise, test cancellation). Process and the general rules of tests: `test-code`.

## Contents

- Linting: what the checks flag
- Reading `async_without_await`
- Fix or suppress
- Writing a suppression
- Testing: the framework choice
- Waiting for callbacks
- Setup and teardown
- Flaky tests
- Common test shapes
- Leak and lifetime tests
- Troubleshooting
- Checklist

## Linting: what the checks flag

The tool named here is SwiftLint. A lint rule is a style and safety hint from a tool, not a compiler diagnostic: the question is "what is the intent of the rule", and the answer decides whether you change the code or suppress the rule. Rules that touch concurrency:

| Rule | Default | What it flags | Why it matters |
|---|---|---|---|
| `async_without_await` | opt-in, warning | An `async` declaration that never awaits | Callers pay for a suspension point they do not need, and the `async` is a promise the body does not keep |
| `unowned_variable_capture` | opt-in, warning | `unowned` in a closure capture | If the object is gone when a long-lived task runs, the app crashes. Weak is safer for tasks |
| `class_delegate_protocol` | warning | A delegate protocol that is not class-bound | A non-class delegate cannot be held weakly |
| `weak_delegate` | warning | A delegate property that is not `weak` | Retain cycle with the owner |

The defaults and the rule list change between tool versions: read the project's lint configuration and the tool's own rule list for what is on. A compiler warning is a different thing: use `concurrency.md` and `concurrency-migration.md` for those.

## Reading `async_without_await`

The rule says: a declaration should not be `async` if it never awaits. Do not satisfy it with a fake suspension (`await Task.yield()`, `await Task { ... }.value`). That adds a meaningless suspension point and hides the real question. `Task.yield()` is fine in a test or in scheduling code that really wants to yield, but not as a way to quiet the linter.

First find why the declaration is `async`:

| Cause | What to do |
|---|---|
| A protocol requirement is `async` | The signature is forced. Keep `async` and suppress narrowly (typical for mocks and stubs) |
| An overridden base method is `async` | Same |
| The function is `@concurrent` | It stays `async` without an `await`, because that is how it leaves the caller's actor. Suppress narrowly |
| It is `async` by accident or history | Remove `async` and fix the call sites |

Order of fixes:

1. Remove `async` when no caller needs it.
2. If you own the protocol or base class, ask whether it can be non-async.
3. If it cannot change, keep `async` and suppress the rule on that declaration with a reason.

## Fix or suppress

| Fix | Suppress |
|---|---|
| The warning names a real data-race risk | A protocol or base class forces the signature |
| The fix is small (add `Sendable`, adjust isolation) | Third-party code forces the pattern |
| The code is new or still being changed | A migration is under way and the item is tracked with a written reason |

A suppression is a decision, so it carries a note. A suppression that turns the compiler's checking off (not only a lint rule) needs more: see below.

## Writing a suppression

Keep the scope as small as possible.

```swift
// swiftlint:disable:next async_without_await
func fetch() async { perform() }
```

For compiler-level escape hatches (`@preconcurrency import`, `nonisolated(unsafe)`, `@unchecked Sendable`) write three things next to it:

1. Why it is needed.
2. What invariant makes it safe (for example: "every mutation holds `lock`").
3. When it can go, with a link to the issue that tracks it.

```swift
/// Safe because every access to `storage` holds `lock`.
/// Remove when this type becomes an actor (see the linked issue).
final class ThreadSafeCache: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [String: Data] = [:]
}
```

A locked class like this is correct only while the lock is never held across an `await`.

## Testing: the framework choice

Prefer Swift Testing for new tests. It uses `@Test`, `#expect`, structs for suites, no `test` prefix, and it works with async functions directly. Keep XCTest for legacy suites and for UI tests that need it. A test touching main-actor code is marked `@MainActor`; a test of an actor just `await`s its methods.

| XCTest | Swift Testing |
|---|---|
| `XCTestCase` subclass | `@Suite` struct, or free `@Test` functions |
| `XCTAssertEqual(a, b)` | `#expect(a == b)` |
| `expectation` and `fulfillment(of:)` | `confirmation` |
| `setUp` and `tearDown` (async allowed) | `init`, `deinit` (sync only, and only in a class or actor suite, not a struct), or a scoping trait for async teardown |
| `wait(for:)` | Not available in async contexts: use `await fulfillment(of:)` or a confirmation |

Do not keep two versions of the same test in both frameworks unless one shows a migration step.

## Waiting for callbacks

- **Structured async code:** `await confirmation { confirm in ... }`. Await the async work inside the block, or the confirmation is checked before it can fire.
- **Unstructured tasks started by the code under test:** bridge with `withCheckedContinuation`, resume from a change callback (for example `withObservationTracking`), then assert after the await. Resume exactly once.
- **XCTest:** `await fulfillment(of: [expectation], timeout:)`. Never `wait(for:)` in an async test: it can deadlock.
- Prefer an event you can await to a fixed sleep. A sleep passes when the machine is fast and fails when it is slow.

## Setup and teardown

- `init` of a Swift Testing suite can be `async throws`; `deinit` cannot await, so it is for synchronous cleanup only, and it needs a suite that is a class or an actor (a struct has no `deinit`).
- For async teardown use a scoping trait: it receives the test, runs setup, calls the test body, then runs async cleanup. Share per-test values (a database, a clock) through a task-local that the trait binds for the duration of the test. Apply the trait to a suite or to one test.
- XCTest: `setUp() async throws` and `tearDown() async throws`.

## Flaky tests

The usual cause is asserting an intermediate state right after starting a task. The task may not have started, so `isLoading == true` passes sometimes. Fix the ordering, not the timing:

1. Make the work awaitable (return the task, or expose an async function) and await it.
2. Inject the delay source: a controllable clock instead of `Task.sleep`. Tests then advance time without waiting.
3. If you must observe state between task start and finish, control scheduling: a package that runs async work on a serial main executor (for example Point-Free's concurrency extras) lets a test `Task.yield()` to hand control to the task and then assert. Adding a package follows rule 4 of `SKILL.md`: show the exact change with a pinned version first. Check the version you pin, because the package relies on runtime behaviour that newer toolchains may change.
4. If you use a serial executor, mark the suite `.serialized`: it does not work with tests that run in parallel.

Also: do not reach into private state. Test through the public behaviour.

## Common test shapes

| Subject | Shape |
|---|---|
| Main-actor view model | `@Test @MainActor func ...() async { await model.load(); #expect(...) }` |
| Actor | `await store.insert(item); #expect(await store.count() == 1)` |
| Cancellation | Start a `Task`, call `cancel()`, await its value inside `do`/`catch`, expect `CancellationError`, record an issue if it returned normally |
| Task group | Run the code, collect results, expect the count and the content. Order from a task group is not fixed: compare as sets, or sort |
| Debounce | Inject the clock, send several inputs, advance time once, expect one search |
| Throwing path | Expect the specific error, not "anything thrown" |

## Leak and lifetime tests

```swift
@Test func modelIsReleased() async {
    var model: Model? = Model()
    weak var weakModel = model
    model?.startWork()
    model = nil
    // let queued work finish: yield a few times instead of sleeping a fixed time
    for _ in 0..<10 { await Task.yield() }
    #expect(weakModel == nil)
}
```

A fixed sleep before the check makes the test slow and still timing-dependent. For a task that never ends the test fails for the right reason: the object is held. Retain-cycle patterns and fixes are in `concurrency-memory-and-performance.md`.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| The test hangs | An expectation or continuation never fires | Add a timeout; check that the observed property really changes |
| Flaky pass and fail | A race with an unstructured task | Await the work; inject the clock; control scheduling |
| Deadlock in an async XCTest | `wait(for:)` | `await fulfillment(of:)` |
| A confirmation fails | The async work inside the block was not awaited | Add `await` |
| Isolation error in the test | The test lacks the actor of the subject | Mark the test `@MainActor` or the right actor |
| Intermittent failures only in CI | Parallel tests sharing state, or a serial executor in a parallel suite | Isolate state per test; `.serialized` |

## Checklist

- [ ] The linter's intent was read before any suppression was written.
- [ ] No fake `await` was added to satisfy a rule.
- [ ] Every compiler-level escape hatch has an invariant, a removal condition and an issue link.
- [ ] Tests carry the isolation of what they test.
- [ ] No `Task.sleep` and no `wait(for:)` in async tests.
- [ ] Cancellation has a test.
- [ ] Lifetime of long-lived objects has a test.
- [ ] A new test package was shown first with a pinned version.
