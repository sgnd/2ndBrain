---
name: test-code
description: Use when writing, changing, reviewing or deleting tests, when practising test-first development, when a test is flaky or slow, or when you need to know whether a test is worth keeping. It covers test-first, real versus mocked dependencies, properties, mutation testing and what a test is worth.
---

# test-code

A test is a bet that one specific mistake will be caught. This skill is about making sure the bet can win: the test fails when the code is wrong, passes when it is right, costs less than the mistake it prevents, and was seen to fail before it was trusted.

Some files in `references/` are licensed CC BY-SA 4.0 (see `SOURCES.md`). Everything else is MIT.

## 1. When to read this skill

Read it when you are about to:

- add or change a test, a fixture, a mock or a golden file;
- build a feature or a fix test-first;
- decide whether a change needs a test at all;
- investigate a test that is flaky, slow, redundant or brittle;
- decide whether to delete a test;
- judge whether a green run means anything.

## 2. Principles

1. Every test names the mistake it would catch. If you cannot name a production change that should make it fail, redesign it around something observable.
2. Every test is seen to fail first, for the right reason. A test that has only ever passed has not proved it can catch anything.
3. Tests run real code. A mock is used only where the real thing is slow, external or dangerous, and the mock is never what you assert on.
4. Expected values come from outside the code under test: a requirement, a public contract, a hand-checked literal, a real failure. When the same author or the same model writes the code and the test, check that they do not share the same wrong assumption.
5. A green run says only what it ran. Say what it did not run.

## 3. The method

### Step 1: Decide whether a test is needed and where it lives

Before writing, answer four questions (the "value bar"). If you cannot answer them, extend an existing test or write none.

1. What behavior, rule or contract does it protect, as seen by a user or a caller?
2. What realistic change would make it fail (a wrong branch, a missing side effect, a wrong argument, a boundary, a broken contract)? Is that change a bug or a decision?
3. Why does an existing test, type check or other check not already catch it? Prefer one more row in an existing table over a near copy.
4. Does it need a hook that production code does not need (an export, flag, wrapper, injection point)? If yes, test at the real boundary instead.

Then choose the layer: the cheapest layer that can see the mistake. Pure rules and fault injection suit fast unit tests. Real file names, case folding, a browser's layout, process lifecycles and packaged paths need a layer that has them. Do not send every rule through the whole user interface.

| Situation | Decision |
|---|---|
| A worthwhile failure is not covered | Add a test at the cheapest layer that exposes it |
| An existing test already fails for this mistake | Reuse or extend it |
| A test freezes output that is not a contract (an automatic layout, a message wording, a private structure) | Assert the properties that matter, with justified tolerance |
| Several tests guard the same mistake on the same path | Merge them and name the one that survives |
| The same rules table is repeated at several entry points | Test the rules once through the shared code, and test each entry point's wiring |
| A slow test guards a different risk | Keep it; make the fixture cheaper or run it by risk |
| A feature or contract was removed on purpose | Retire its tests after you check that nothing still uses it |
| Who owns the protection, or what is right, is unclear | Keep the test and say what evidence is missing |

Not every edit needs a new test. A copy change, a mechanical edit or a change that existing tests already cover may need none. Test-first applies to new behavior, changed behavior and bug fixes. Say in your report when you chose not to add one, and why.

### Step 2: Write one test and watch it fail

Red, green, refactor, in small steps:

1. **Red.** Write one test for one behavior, with a name that states the behavior. Run it. Confirm it fails (it does not error), that the message is the one you expect, and that it fails because the behavior is missing, not because of a typing mistake or a missing import. If it passes at once, it tests something that already works: fix the test.
2. **Green.** Write the simplest code that passes. Do not add options, features or cleanups the test does not ask for.
3. **Check the rest.** Run the project's wider suite, not only your file. A green run of your own test is not a green suite. Name any failure you see, even if you did not cause it.
4. **Refactor on green.** Remove duplication, improve names, extract helpers, add no behavior. Run again.

**Cut the work in vertical slices.** When a feature has several behaviors, list them first, then take them one at a time: one test, the code that passes it, then the next test. Each test is a tracer bullet: the thinnest check that goes through the whole path, written after you saw what the last cycle taught. Do not write every test first and all the code after. Tests written in bulk describe the behavior you imagined, fix a test structure before you understand the code, and stay green when the real behavior changes.

If code already exists before its test, write the test now, then prove it can fail: undo the change in a private copy, run the test, and see it fail for the right reason. Restore, run, see it pass. That red run is the value; a ritual of deleting code is not.

For a bug fix the first test is the reduced reproduction from `fix-bugs`. A bug that recurred or reached users always gets its regression test in the project's own suite.

**Remove what the change replaces.** When a fix or a change gives a behavior one new owner, remove the copies, fallbacks, aliases, wrappers and tests that it replaces, in the same change, after you check who still uses them. Version control keeps the history. Keep the coverage of malformed input, cancellation, cleanup, permissions, capacity and target identity: move it to the new owner if it lived only in a replaced test. Name every removed test in the change description, so the review sees it.

Starting a prototype or exploring is fine without tests. Throw the exploration away and start the real work test-first.

### Step 3: Derive the expected value independently

- Use literals and hand-checked fixtures. Table-driven tests with literal expected values are the preferred shape.
- A value computed by the code under test, or by its helpers, passes whatever that code does. `expect(build(x)).toBe(build(x))` can never fail.
- Do not copy the production algorithm into the test to generate expectations.
- For tests an agent writes alongside code the same agent wrote, take the expectation from a user example, a compatibility fixture or a separate calculation.

### Step 4: Real code, honest doubles

Details and examples are in `references/writing-good-tests.md`. The short rules:

- A mock assertion passes when the mock exists and fails when it does not. Assert on the real component, or delete the assertion.
- Before replacing a method, learn what it does as a side effect, and mock only the slow or external layer under it, so the parts your test depends on stay real.
- Make doubles specific. If arguments, counts or order are part of the contract, assert them. Give each branch (success, error, malformed) its own fixture, so the wrong branch cannot satisfy the test.
- Mirror real data completely. A partial mock passes while real integration breaks.
- A method that only tests call does not belong on the production class. Put it in a test helper.
- When mock setup is more than half of the test, switch to an integration test with real parts.
- Test your boundary, not the framework's. Constructors, getters, constants and plain forwarding earn tests only when they validate, normalize, default, derive, enforce or cause a side effect.
- Assert every setup call, and make each matcher name the key fact the bug would break. A setup step that failed quietly, or an `expect.any(...)` matcher, lets the test pass for the wrong reason.

### Step 5: Look for a rule that must hold for every input

Some code carries a rule that holds whatever the input is: decoding what was encoded returns the original, running a cleanup twice gives the same result as running it once, a fast version agrees with a slow reference, a result comes back sorted. For such code, state the rule once and let a generator try many inputs, instead of picking a few by hand.

Where you find no such rule, a few well-chosen example tests are the right tool. In that case, write in your report that you looked for a rule and chose examples.

How to choose rules, shape the generators, judge whether a failing run is a bug in the code or in the rule, and rearrange code so a rule can be tested: `references/property-based-testing-cc-by-sa.md` (under CC BY-SA 4.0, see the top of that file). Adding a property-testing library follows the install rule under mutation testing tools below.

### Step 6: Check that the test can fail

Do this before you call the test done.

**Mental mutation check.** Imagine each realistic mutation of the production code. At least one test should fail for each:

- a wrong constant or argument;
- the wrong branch taken;
- a missing state change or side effect;
- an empty or default return;
- a missing check for zero, empty, null, unauthorized or malformed input;
- a flipped comparison at a boundary.

A mutation nothing catches means the behavior is unprotected or the test says nothing.

**Real experiment for risky code.** Invert one condition the change adds (drop a negation, swap and for or) in a private copy, run the tests, restore the file from the copy. A mutation that stays green names the missing test case.

**Mutation testing tools** automate this at scale. Use them on the code that matters (authorization, money, parsing, storage), not as a score to push up. A request that names a tool is the yes to adding it. Before the install runs, show the exact command with the pinned version and what changes in the project files (the manifest and the lockfile, for example). If the person gave that exact command with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes. See `references/mutation-testing-cc-by-sa.md`; where that file says to ask before installing a tool, the rule in this paragraph applies.

Scope a mutation run to the files or functions the change touched. A run over the whole codebase is the person's decision, because it can take hours. For how to plan the run (count the mutants, time the tests, read each survivor) follow "Setting up a campaign" in `references/mutation-testing-cc-by-sa.md`.

The method of a campaign, in short:

1. Aim at source code you own only, and count the mutants and the test time before you run. A long estimate is trimmed before the run, not after.
2. Read every survivor at its mutation site. It is either a gap in the tests, a change that cannot alter behavior (an equivalent mutant, proved from types and control flow, never assumed), or unresolved with a stated missing fact.
3. Rank the gaps by what the mutated code does (security, money, business rule, logging), not by the mutation operator.
4. For each real gap name the test that should have caught it, say why it did not, and say what to add.
5. When the question is whether the code behind the survivors is wrong, treat survivors as places to look and reproduce the bug before you call it one.

Where each part lives:

| Part of the campaign | File |
|---|---|
| Plan, results, equivalence, short tiers, excuses to reject | `references/mutation-testing-cc-by-sa.md` |
| Tool settings and the checks before a run (mewt, muton) | `references/mutation-configuration-cc-by-sa.md` |
| A campaign that is too long: what to trim and how | `references/mutation-optimization-cc-by-sa.md` |
| The procedure for analyzing a set of results | `references/mutation-analyzing-results-cc-by-sa.md` |
| The long tier criteria and the layout of a written report | `references/mutation-report-and-severity-cc-by-sa.md` |
| Hunting real bugs behind the survivors | `references/mutation-bug-hunter-cc-by-sa.md` |

The mewt and muton files name commands that may be out of date, so check the tool's own help. Run a campaign on a copy of the code, not on the live checkout.

Also try:

- a relaxed assertion: a valid alternative should pass and the original bad result should fail;
- a negative assertion ("output must not contain X") needs a matching positive case in the same test, or it passes forever on something that was never emitted;
- a test that asserts a removed name stays removed, or greps source text, is not a behavior test (see section 5).

### Step 7: Make sure the right tests ran

- Read which tests ran: filters, name patterns, skipped cases, a count of zero selected. A green command with no relevant test is not evidence.
- Check for pristine output: no warnings and no unexpected errors.
- Reuse earlier results only when the commit, inputs, environment and coverage still apply, and say that you reused them.
- Focused runs, the whole suite, a real browser, a real operating system and a packaged install are different claims. Report each separately.
- Before a release or a deploy, the suites are not enough: walk every real user flow on that head and try a written edge-case list, and record both (`ship-releases`, section 4, row 11).

## 4. Platform lessons

- **A test that passes on one operating system proves nothing about another.** Examples that bite: a temporary folder that is inside the home folder on one system and outside it on another (so "outside the home folder" logic is not tested); file systems that fold letter case and others that do not; path separators; line endings; locale and time zone; how symbolic links resolve. A mocked file system success does not show a platform is supported.
- When a change depends on any of these, say which systems the test ran on, and leave the rest to a real run in CI or a named person.
- Do not let a platform matrix shrink without separating "runs on every runtime" from "behaves differently per platform". A runner command list shows dispatch, not native behavior.
- **Generated files follow their source.** Goldens, snapshots, catalogs and schemas are regenerated when the text or code they are built from changes, and the diff is read. Regenerating shows only that the file matches the code. It does not show that the output is right, so keep one independent expectation. Exact byte comparison is right when the output is the contract (a wire format, a stored format, a prompt, a generated source file).
- Time, random numbers, network, the file system and ordering are inputs. Pin them or inject them.

## 5. Tests that cost more than they protect

A test is a liability when it breaks on every intentional change and sleeps through bugs. Common signs (full catalog in `references/auditing-tests.md`):

- it asserts a constant's value or an exact message that is a decision, not a contract;
- it greps source text instead of running the code;
- it compares a value with itself, or with a copy made by the same code;
- it only exists to keep a test-only hook alive;
- the same contract is tested at several entry points through the same shared code;
- it has no assertion, or can fail only through a crash;
- it pins a bug as the expected value, so the fix turns it red (change it in the same change as the fix).

A list of known failures or gaps is keyed by root cause. A new failure fails the suite, and an entry the code no longer produces fails as stale, so every fix shrinks the list.

Do not delete such a test on suspicion. Delete it with evidence: what it detects, who else calls the code it protects, what stronger test remains, what history says about why it exists. Do not delete anything reachable from the public entry point of a package, because users of that package may depend on what the test guards, and do not delete tests as a side effect of another task, because nobody reviews them there. The one exception is a test that your own change replaces (step 2, "Remove what the change replaces"): it goes in the same change and is named in its description. Fill in the retirement card first (see the audit reference). An explicit request that names the tests is the yes to delete those tests: run the checks, say in one line what you are about to delete, delete them and report the result. A general request such as "delete the redundant ones" is wider than named: list the candidates with their cards and ask. Apart from the tests your change replaces, never delete a test that nobody asked you to delete.

Do not weaken a check to make a result green, because the check was the only thing between a bug and the release: no bulk skips, no wider tolerances, no refreshed snapshots, no longer timeouts, no retries that hide a failure. If a threshold must move, point to a measurement or a decision.

## 6. Flaky and slow tests

Summary (full text in `references/flaky-and-slow-tests.md`):

- A flaky test has a cause: a timing guess, shared state, an ordering dependency, a leaked resource or a real race. Find it. Retrying until green is not a fix.
- Replace sleeps with a wait on the condition you need, with a timeout and a message that names what was awaited.
- A test-only fix for a flake (a bigger timeout, a retry, a looser check) must state how likely the test is to fail when the code is broken, before and after. Without both numbers it is a relaxation of a gate.
- A red check is rerun once at most. A second red is a bug.
- A flaky test outside your change (a neighbour you did not write or touch): do not fix it inside this change, do not skip it and do not rerun until green. Show two things. It is flaky: the failing test name and the run counts, a red run and a green rerun of the same commit. It is not yours: the same test fails for the same cause on the default branch, so the failure was there before your change. A same-cause failure on the default branch does not make it "not flaky"; it means it existed before you and its owner must fix or quarantine it. Then report it to the person with that evidence and propose an owner (the author of the test, or the owner of the code it covers, from the history). Say in the report that the check was red for a reason outside the change, and let the person decide to merge, wait or fix it in its own change.
- Quarantine needs the person's yes (an explicit request that names the test is that yes), a reason, an owner, a replacement guard and a date to restore. It is not a pass.
- Claim a speedup only from comparable measurements.

## 7. Checks before saying "done"

- [ ] I named the mistake each new test catches, and it is a bug, not a decision.
- [ ] I watched each new test fail for the right reason, then pass.
- [ ] Expected values do not come from the code under test.
- [ ] Mocks are limited to slow or external parts, and I did not assert on a mock.
- [ ] I ran the mental mutation check and, for risky code, a real mutation.
- [ ] I ran the project's wider suite and read which tests ran; I named every failure I saw, and for each flaky one outside my change I gave the evidence and proposed an owner.
- [ ] Generated files and goldens that depend on changed text are regenerated and their diff read.
- [ ] I stated which operating systems and environments the run covered and which it did not.
- [ ] I did not weaken any gate to get green.
- [ ] What my change replaces (copies, fallbacks, aliases, wrappers and their tests) is removed in the same change and named in its description.
- [ ] The report says what was not run.

### Standards this serves

- Serves: ISO/IEC/IEEE 29119 parts 2 to 4; ISO/IEC 27001 Annex A 8.29 and 8.33 (security testing, test data); IEEE 1012; ISO 9001 8.3.4.
- Leaves: test evidence (the CI run and the test summary per release) and the test column of the traceability table, linked from the evidence register.
- How a standard maps to this work, and what an auditor asks for: `meet-standards`.

## 8. What this skill does not cover

| Need | Skill |
|---|---|
| Finding why something fails, root cause, a red CI check | `fix-bugs` |
| Reading a change and judging whether its tests are enough | `review-code` |
| Asking for a review, answering review comments | `get-reviewed` |
| Test layout for one language or a user interface framework | `write-go`, `write-swift`, `write-web` |
| Security testing, fuzzing for vulnerabilities, supply chain | `audit-security` |
| Pipeline configuration and release gates | `ship-releases` |
| Database test data, migrations tests | `use-postgres` |

## 9. Reference files

| File | Read it when |
|---|---|
| `references/writing-good-tests.md` | You write or change a test, add a mock, or build a fixture |
| `references/property-based-testing-cc-by-sa.md` | The code has an inverse, invariant, oracle or order; or you review a property test; or one failed |
| `references/mutation-testing-cc-by-sa.md` | You set up mutation testing or read its results |
| `references/mutation-configuration-cc-by-sa.md` | You configure a mewt or muton campaign and check it before it runs |
| `references/mutation-optimization-cc-by-sa.md` | The campaign estimate is too long, or the person wants it faster |
| `references/mutation-analyzing-results-cc-by-sa.md` | You are given campaign results and must separate real gaps from equivalent mutants |
| `references/mutation-report-and-severity-cc-by-sa.md` | You rank survivors in detail, or the person wants a written report |
| `references/mutation-bug-hunter-cc-by-sa.md` | You use the survivors to find real bugs, with a reproduction |
| `references/flaky-and-slow-tests.md` | A test fails sometimes, waits on time, or the suite is slow |
| `references/auditing-tests.md` | You judge existing tests, plan to delete some, or audit a suite or CI for false greens and cost |
