# Writing good tests

Read this when you write or change a test, add a mock, or build a fixture.

Two rules cover most of it:

1. Every test names the break it catches.
2. Every test exercises the real thing.

Writing the test first and watching it fail against real code gives you both almost for free: the test has already shown it can fail, and it only earns a mock when the real dependency is slow or external.

## Rule 1: name the break

Before you write the body, answer: what change to production code should make this test fail, and is that change a bug or a decision? A test earns its place by catching a wrong branch, a missing side effect, a wrong argument, a boundary case or a broken contract.

### Expected values

Derive them without the code under test. Use literals and hand-checked fixtures. A table with literal expected values is the best shape.

```text
// Mirror: both sides come from the same function, so this is always true
expected = buildSearchQuery(tag = "urgent")
assert buildSearchQuery(tag = "urgent") == expected

// Hand-derived literal
assert buildSearchQuery(tag = "urgent") == 'tag:"urgent"'
```

Also avoid:

- expected values hidden behind loops, builders or helpers that share logic with the code;
- setup and assertion on the same object, so equality is guaranteed.

### No change detectors

If only an intentional decision can make a test fail (a constant's value, the wording of a message, a private structure), it fires when someone redesigns and sleeps through bugs. Test the behavior that depends on the decision. Instead of "the retry limit constant is 5", write "a failing call is tried five times and no sixth attempt is made".

### Behavior, not text

Asserting that a script, a configuration or a document contains an exact line proves only that the source is the source. Run the script on controlled input and assert on output, side effects or the exit code. Instructions for agents are tested by what the agent does with them, and prose for people needs no test.

Exact comparison is right when the output itself is the contract: a wire format, a stored format, a golden file, a generated source file.

### Your code, not the framework

Test the contract your code makes at its edges: the route you register, the query you build, the payload you send. A framework's own mechanics are the maintainers' tests. If upstream behavior really surprised you, write one narrow characterization test that names the assumption.

### Gate

```text
Before writing the body:
  Name the production change that would make this test fail.
  Cannot name one              -> redesign around an observable behavior.
  The answer is "source text"  -> run the artifact and assert its effects.
  Only decisions can fail it   -> it is a change detector; test the behavior that depends on the decision.
  Is the expected value derived without the code under test? If not, replace it with a literal.
```

## Rule 2: exercise the real thing

**A mock earns no assertions.** An assertion on a mock passes when the mock is present and fails when it is absent. It says nothing about the component. Assert on the real component, or delete the assertion.

```text
// Real behavior
assert page has element with role "navigation"

// Mock existence: says nothing about the real navigation
assert page has element with id "sidebar-mock"
```

**Mock at the right level.** Learn every side effect of the real method before you replace it. Mock the slow or external operation and keep what your test depends on real. If unsure, run the test against the real implementation first and see what must happen.

Example: a discovery step writes a configuration file as a side effect, and the duplicate check reads that file. If you mock the whole discovery step, the write disappears and the duplicate check passes or fails for the wrong reason. Mock only the slow server start and leave the configuration write real.

**Make doubles specific.** When arguments, counts or ordering are part of the contract, assert them. A fake that accepts anything verifies nothing. Give each branch (success, error, malformed answer) its own fixture or spy, so the wrong branch cannot satisfy the expectation.

**Mirror real data completely.** A fake response should have every documented field, not only the ones your test reads. A partial fake passes while real integration breaks on the missing field.

**One function per external operation.** Where your code meets an outside system, write a named function for each operation instead of one generic call with branches inside.

```text
// Each operation can be doubled on its own: one function, one answer shape
api = { getUser(id), getOrders(userId), createOrder(data) }

// The double needs a condition on the address to know which answer to give
api = { request(address, options) }
```

With one function per operation, each double returns one shape, the test setup holds no conditions, and a reader sees which operations the test uses.

**Production classes carry production methods only.** Cleanup that only tests need goes in a test helper, not as a method on the production class. Ask: is this method called only from tests? Does this class own this resource's lifecycle? If the answers are yes and no, move it.

**Prefer real components over elaborate mocks.** When mock setup outgrows the test logic, the mock misses methods the real part has, or tests break when the mock changes, switch to an integration test with real components.

### Gate

```text
Before adding a mock or a test helper:
  List the real method's side effects. Keep real the ones the test depends on.
  Mock the slow or external level below them.
  Make the mock's responses as complete as the real structure.
  A method only tests call goes in test utilities.
  About to assert on the mock itself? Unmock it or delete the assertion.
```

## What a good test looks like

| Quality | Good | Bad |
|---|---|---|
| Minimal | One behavior. "and" in the name means split it | `validates email and domain and whitespace` |
| Clear | The name describes the behavior | `test1` |
| Shows intent | Shows the API as a caller wants it | Hides what the code should do |
| Honest | Fails when the code is wrong | Passes whatever the code does |

Examples in a neutral language:

Good: one behavior, real code, the result and the attempt count asserted.

```text
test "a failing operation is retried until the third try":
  attempts = 0
  operation = function: attempts += 1; if attempts < 3 then fail; return "ok"
  result = retry(operation)
  assert result == "ok"
  assert attempts == 3
```

Bad: a vague name and an assertion on the mock only.

```text
test "retry works":
  mock = fake that fails twice and then returns "ok"
  retry(mock)
  assert mock.callCount == 3
```

Simplest code to pass the first test is a loop of three tries. A configuration object with backoff options and callbacks is more than the test asks for. Add it when a test needs it.

## Tests ship with the implementation

The cycle of failing test, minimal code and refactor is what "complete" means. Ship the tests the behavior needs and only those. Trivial code and prose for people earn none. A test written to satisfy a process costs maintenance forever.

When you are stuck:

| Problem | Try |
|---|---|
| You do not know how to test it | Write the call you wish you had. Write the assertion first. |
| The test is too complicated | The design is too complicated. Simplify the interface. |
| You must mock everything | The code is too coupled. Inject the dependencies. |
| Setup is huge | Extract helpers. If it is still huge, simplify the design. |

## Rationalizations and what they cost

| Excuse | What is true |
|---|---|
| "Too simple to test" | Simple code breaks. The test takes half a minute. (Pure copy or a mechanical edit is different: see the value bar.) |
| "I will add the test after" | A test written after passes at once, so it proves nothing about whether it can fail. It tends to check what the code does, not what it should do. |
| "I already tested it by hand" | A manual run leaves no record, cannot be repeated and misses the cases you forgot. |
| "Deleting my hours of work is wasteful" | The time is spent either way. The question is whether you trust the code. Write the tests now and prove each can fail. |
| "The test is hard to write" | Often the interface is hard to use. Listen to the test. |
| "Test-first is slower" | It catches the bug before the commit. Debugging in production is slower. |

## Warning signs

- The test can only fail through a crash or a missing selector.
- It fails on every intentional change and never on accidental breakage.
- Expected values come from a loop, a builder or a helper.
- It greps source text, or asserts that a removed name stays removed.
- It would still matter if only the framework were left.
- It exists for coverage and checks no outcome or side effect.
- An assertion checks a test id that ends in "mock", or fails if you remove the mock.
- A method is called only from test files.
- Mock setup is more than half of the test and you cannot say why the mock is needed.
- You mock "just to be safe".
- The double has to look at the address or the options of the call to decide what to return.
- All the tests are written before any of the code (see the slices in step 2 of the main skill).

## Verification checklist before you finish a test file

- [ ] Each test has a name that states a behavior.
- [ ] I watched each fail for the right reason before the code existed.
- [ ] The code is the smallest that passes.
- [ ] The wider suite is green and the output has no warnings.
- [ ] Doubles are only for slow or external parts and are as complete as real data.
- [ ] Edge cases and error paths for this behavior are covered: empty, zero, missing, malformed, unauthorized, boundary.
- [ ] I ran the mutation check from the main skill.
