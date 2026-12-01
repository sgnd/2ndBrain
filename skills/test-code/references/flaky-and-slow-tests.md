# Flaky and slow tests

Read this when a test passes sometimes, when a test waits on time, or when the suite is slow.

## First: what is a flake?

The definition of flaky is in one place: `ship-releases/references/ci-pipelines.md`, section 7 (a red run and a green rerun of the same commit). A flaky test has a cause, and the cause is one of:

- a guess about timing (a sleep, a deadline) that is wrong on a slow or busy machine;
- shared state (a global, a file, a database row, a port) that another test or a previous run leaves behind;
- an ordering dependency (the test only passes after another one ran, or only in a certain order);
- a leaked resource (a process, a timer, a connection) from an earlier test;
- a real race in the product;
- a different environment (time zone, locale, case-folding file system, operating system, library version).

A retry that turns it green hides the cause. Find the cause.

A product race and a test timing guess need different fixes. Decide which it is before you edit: if the product can reach the bad state at run time, the product is wrong and the test is right.

## Steps

1. **Measure the rate.** Run the test many times (for example 20 to 100) in the same way CI runs it. Write down how many failed. Run it alone and with the whole suite, in parallel and in series.
2. **Read the first failure.** The first error in a failed run is usually the cause. See the `fix-bugs` skill.
3. **Classify** using the list above. Check the failing environment against your machine: versions, time zone, load, parallelism, file system.
4. **Fix the cause.** Options by cause:
   - timing guess: wait on the condition (next section);
   - shared state: give each test its own private state, reset it, and assert the cleanup;
   - ordering: make the test set up what it needs; run the suite in random order to find others;
   - leak: close what the test opens, and prove that nothing can act after the test ends (timers, listeners, streams, child processes, pending promises, queues);
   - environment: pin it in the test (clock, locale, time zone), or make the product independent of it.
5. **Show the result.** Run the many-run loop again. Report the rate before and after.

A test-only change that makes a flake pass (a longer timeout, a retry, a looser check, a skip) must state how likely the test is to fail when the code is actually broken, before and after, measured by breaking the code on purpose in a copy. Without both numbers it relaxes the gate and is not a fix.

## Wait for a condition, not for time

Guessing at timing makes tests pass on a fast machine and fail under load or in CI.

```text
// Before: a guess
sleep 50 ms
result = getResult()
assert result is not empty

// After: wait for what you need
result = waitFor(() => getResult() is not empty, description = "first result", timeout = 5 s)
assert result is not empty
```

Common conditions: an event of a type, a state value, a count reaching a number, a file existing, a combined condition.

A helper needs four things:

- poll often enough to be quick and rarely enough not to burn CPU (about every 10 ms is typical for in-process checks);
- a timeout, with an error that says what was awaited and for how long;
- a fresh read of the value on each poll (a value read once before the loop is stale);
- no endless loop.

Mistakes to avoid:

- polling every millisecond (wastes CPU);
- no timeout (hangs the suite);
- caching state before the loop.

A fixed delay is correct only when the delay is the behavior under test (a debounce, a throttle interval, a tick of known length). Then:

1. wait for the triggering condition first;
2. base the delay on known timing, not a guess;
3. say in a comment why that number is right (for example "two ticks of 100 ms").

## Time-limit assertions

An assertion that compares elapsed time with a bound ("finishes in under 400 ms") or sleeps a set time and asserts, depends on the machine. Prefer to assert the outcome, use an injected clock, force a deadline, or poll with a deadline. If a literal deadline is the real promise of the product (a timeout the user is told about), keep a test for it and make the limit explicit. If a test fails at a literal deadline on a slow host, remove the literal and wait on the condition instead of raising the number.

Tests that press a key N times to reach an element and then assert on whatever has focus encode today's page order. Find the element by role, label or test id, and assert on focus or selection. A counted loop stays only when the count is itself the behavior.

## Reruns and quarantine

- A red check is rerun once at most, to test one stated guess that the failure was transient. A second red is a bug. A green rerun does not show the cause is gone.
- Never recommend "just rerun it" for a failure you did not compare with the base branch.
- Quarantining a test needs the person's yes (an explicit request that names the test is that yes) and: the reason, an owner, a replacement guard that protects the same risk, and a condition or date to restore it. A quarantined test is not a pass, and the report says so.
- Do not skip, delete or weaken a failing test to get a check green.

## Slow suites

Cost includes time to run, time to investigate false alarms, fixture upkeep, blocked refactors and reruns. Look at measured bottlenecks and frequent false alarms before you look at test counts.

- Select by risk. Daily feedback: affected behavior and its regressions. Expanded checks: consumers of shared code, integration. Platform and delivery checks: real browsers, operating systems, installers, packaging. Full run: infrastructure changes, uncertain impact and releases.
- When you change how affected tests are selected, test new files, renames, deletions, shared dependencies and unknown paths. A path that cannot be classified must run everything, not skip.
- Reuse expensive setup only when isolation holds: reset storage, globals, timers, network and files between cases, and start rejection cases from clean inputs.
- Do not claim a speedup from one run. Compare equivalent work (same commit, same tests, same skips), control cache state and machine load, and separate setup, execution and waiting. A parallel pipeline's critical path is not the sum of its parts.
- Do not shrink coverage to gain speed. A faster run that skips a case or weakens an assertion is not faster, it is weaker.
- Do not start a second full run because the first looks slow. Track the process you started and wait for it.

## What not to do

- No blanket retry count in the test runner.
- No bigger timeout as the only change.
- No `skip` without an owner and a restore condition.
- No deletion of a flaky test unless its protection is replaced.
