> **License notice.** This file is adapted from the `mutation-testing` skill of Trail of Bits (repository `trailofbits/skills`, commit 149d7b21f4067765b82e67029730b42d228ef4b4), which is licensed under Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0, https://creativecommons.org/licenses/by-sa/4.0/). This file is therefore also licensed under CC BY-SA 4.0. Changes we made: the text was rewritten to be tool-neutral and shorter; the smart-contract and blockchain material, the tool-specific configuration chapters and the report template were removed or condensed; examples were replaced with general ones; the order of sections was changed. Nothing here implies that Trail of Bits endorses this text. The rest of the `test-code` skill is MIT; this file is not mixed into it, and anyone who reuses this file must keep this notice and the CC BY-SA 4.0 license.

# Mutation testing

Read this when you set up a mutation testing campaign, read its results, decide whether a surviving mutant is a real gap, or use the survivors to hunt for bugs.

## What it is

A mutation tool makes small changes to source code (flip a comparison, delete a statement, replace a value with an error) and runs the tests on each changed copy, called a mutant. If a test fails, the mutant is killed: the tests noticed. If all tests still pass, the mutant survived: either the tests miss that behavior, or the change did not alter behavior at all (an equivalent mutant).

Line coverage says that a line ran. Mutation testing says whether any test would notice if the line were wrong.

Use it on code where a missed bug costs the most (authorization, input validation, money, parsing, storage), or on the code a change just touched. Do not chase a global score. A rate is a summary of one campaign with a stated denominator, not proof that the tests are adequate.

Ask the person before you install a mutation tool, and name the exact version you propose. Tool options include mewt or muton, mutmut, cargo-mutants, mull and others; use what the project already has. Check the tool's own help for its commands, because flags change between versions.

## Reading results

| Status | Meaning |
|---|---|
| Killed (a test failed) | The tests noticed. Good. |
| Survived (uncaught) | No test noticed. Decide: testing gap, or equivalent mutant? |
| Timeout | The tests took too long. Inconclusive, not evidence of coverage. |
| Skipped | The tool skipped it (for example a milder mutant on a line where a stronger one already survived). Not evidence either way. |

Rules for numbers: state the denominator of every rate. Account for timeouts, skips and unresolved survivors separately. Report a raw rate and an equivalence-adjusted rate only when the data supports both.

## Setting up a campaign

1. **Choose targets.** Include only source code you own: the source folders. Exclude tests, mocks, vendored dependencies and generated code. The most common mistake is mutating files that are not source (mocks, tests, generated code); check the list of files actually mutated before you run.
2. **Generate mutants without running tests** and read the count and its spread by folder and by severity.
3. **Time the test command** by itself. Worst-case campaign time is about mutant count times test time (500 mutants at 10 seconds is about 1.4 hours). It is usually quicker because many mutants die fast.
4. **Decide.** Under about an hour: run it. One to sixteen hours: ask whether it can run overnight or whether to trim. Over sixteen hours: trim first.
5. **Trim, in this order:**
   - fix the target list (usually the biggest win);
   - run critical components first, and widen after review;
   - limit to the mutation types that matter (error replacement, statement removal, condition replacement) before the low-value operator shuffles;
   - run only the tests that cover the mutated file (a two-phase run: a narrow run, then a wider run for survivors).
   Changing the targets or the types may need regeneration. Saved results are deleted by a purge, so keep what you need and confirm that discarding is allowed.
6. **Set the timeout** from a warm run of the tests, not a cold one. For compiled languages where rebuilding dependents dominates, measure the test time after touching a source file and set the timeout at about twice that. A default of twice the plain test time is fine for most others.
7. **Check before you run:** the configuration is valid, the mutant count matches what you expect, only intended files are mutated, the test command works unmodified, and the time estimate is acceptable.

## Deciding whether a survivor is a real gap

For every survivor, read the code at the mutation site. Severity and equivalence both depend on what the code does and what types are involved, and you cannot classify without reading it.

### Equivalent mutants

An equivalent mutant produces the same behavior as the original, so no test can kill it. Before you call one equivalent, complete five checks:

1. **Type context.** What are the types? Unsigned integers, booleans and enumerations each have their own equivalences.
2. **Reachability.** Can the changed code run at all? A change in unreachable code is trivially equivalent.
3. **Consumption.** Is the changed value ever read afterwards? If not, nothing observable changes.
4. **Semantic comparison.** Do the original and the mutant give the same result for every input the types allow?
5. **A distinguishing test.** Try to build an input that behaves differently. If you find one, the mutant is not equivalent: describe the input as the test to add. If you try boundaries, type extremes and domain edge cases and find none, that supports equivalence.

Equivalence is proved from types and control flow, never assumed. If a check is uncertain, keep the mutant unresolved and say what evidence is missing. Uncertainty alone does not make it a testing gap.

Patterns that really are equivalent:

- `x > 0` changed to `x != 0` for an unsigned integer;
- `!(!c)` changed to `c`;
- `x >= 0` changed to `true` for an unsigned integer, when evaluating `x` has no side effect (but changing it to `x > 0` is not equivalent, because zero is reachable);
- any change inside code that no input can reach (there is a difference between "no test reaches it", which is a real gap, and "no input can reach it", which is equivalent);
- a change to a variable that is never read afterwards;
- swapping the operands of `+` or `*` on built-in integers with pure operands (check overloaded operators and floating-point details separately).

Patterns that look equivalent and are not:

- `>` changed to `>=`: the boundary value behaves differently. It is a real finding unless the boundary is provably unreachable. "No test reaches it" is not proof.
- `i < n` changed to `i <= n` in a loop: one extra iteration, possibly out of bounds.
- a removed event, log or metric: not an execution change, but monitoring and integrations may depend on it. Count it as a low-severity gap, not as equivalent.
- swapped operands of subtraction, division or modulo.
- in languages with undefined behavior, a change to a bounds check or arithmetic that introduces it: output may be the same today and differ under another compiler or setting.

### Severity of a surviving gap

The tier ranks testing work. It does not say the original code is vulnerable. Classify by what the mutated code does, not by the mutation operator. A low-severity operator in a fee calculation outranks a high-severity operator in a log line.

| Tier | Code it applies to | What a survivor means |
|---|---|---|
| 1 Critical | Who may call what (authorization), identity and credential checks, signature and cryptographic checks, validation of external input at a boundary, privilege paths, comparison that must take constant time | Tests did not notice a change to a security rule |
| 2 High | Moving or computing money and value, balances, fees, interest, quotas, state transitions with financial effect, limits, deadlines | Tests do not check that value or state is handled correctly |
| 3 Medium | Business rules, data structure handling, configuration checks, error handling on non-security paths, callbacks, caches | Functional correctness is not fully tested |
| 4 Low | Logging, metrics, display-only getters, error message text, documentation constants | Missing assertions; lowest priority |

Ambiguous cases:

- a setting that controls a security limit (number of signers, lock timeout) is Tier 1;
- error handling on a call that moves value is Tier 2; on other calls, Tier 3;
- a getter whose result feeds a state change (a price lookup, a permission check) is Tier 2, not Tier 4;
- an event or log that consumers depend on (an indexer, an integration, a standard) is Tier 3;
- to separate Tier 2 from 3 ask: if this were wrong in production, would money or accounting be wrong? If yes, Tier 2.

State uncertain impact as uncertain. Do not raise a tier automatically.

### Close the gap

For each real survivor:

1. Find the test file that should cover it (follow the language's conventions: a `_test` file next to the source, a `test_` file, a `tests` folder, an in-file test module; otherwise search for imports of the mutated module).
2. Read the tests that touch the code and find the case that should have caught it.
3. Say why it did not: a missing assertion, an unexecuted branch, a missing edge case, too little input variety, or a test that runs the code without checking its output. If no test touches it, say so: that is a stronger finding.
4. State the fix concretely: which assertion, which input, which branch.

Work in tier order, so that the most valuable analysis is finished if you run out of time. Analyze every survivor individually; do not skip or batch them.

## Hunting for bugs with the survivors

A missing test is not a bug. It is a place to look. The result you want is a confirmed bug with a reproduction, not a list of coverage gaps.

1. **Find the risky code.** Look at files with survivors and cross them with how sensitive the code is. Rank: critical code with a low score first, then critical code at any score, then core logic with a low score, then the rest. Recently changed code with a low score deserves the most attention.
2. **Order the survivors within a file.** Look first at error-replacement survivors in authorization, cryptography, parsing and validation; runs of consecutive such survivors; both "condition forced true" and "condition forced false" surviving on one line in security code; a removed statement on an authorization check. Next: error-handling paths, complex conditionals, state changes, functions with several survivors. Last: isolated operator changes, utilities and dead code (dead code is cleanup, not a bug).
3. **Investigate.** Read the original code, not the mutant. A bug introduced by the tool is not evidence that the original has one. Work out why it is untested: dead code, new code, an edge case no test triggers, an error path behind happy-path tests, or a gap between unit and integration tests. Ask whether outside input can reach it, what happens if it is wrong and whether it sits on a security boundary.
4. **Reproduce.** Write a small test that shows the wrong behavior, run it, and confirm the effect. A suspicion you could not reproduce is a likely bug, not a confirmed one.
5. **Classify.** Confirmed (reproduced), likely (strong evidence, not reproduced), dead code (remove it), or not a bug (correct code, weak tests). Keep the last two out of the bug list.

Patterns that tend to mean something:

- A run of consecutive error-replacement survivors can mean an unexecuted block or tests that tolerate errors. Check both execution and assertions.
- Both condition-forced-true and condition-forced-false surviving on one line means the tests do not tell the outcomes apart. Either the condition never runs or both branches run with no assertion on the difference.
- Survivors in catch blocks and error returns mean the failure modes are not validated at all. Ask which errors can happen, whether an attacker can cause them, and whether they leak information or crash.
- Many mixed survivors in one security-sensitive file mean broadly weak coverage. Review that logic by hand.

Work on one file at a time and on the top 10 to 20 mutants. If you find no bugs, report that with its scope and the unresolved cases. It does not show the area is free of bugs.

Example finding, in short: an authentication token check had its comparison inverted. The error path was never tested, so the mutant that removed it survived. A test with a token that expired an hour ago passed verification, which proved the bug. Fix: reverse the comparison, and keep the test.

## Rationalizations to reject

| Excuse | Reply |
|---|---|
| "The kill rate is over 80 percent, so the tests are good." | Averages hide single critical gaps. One survivor in access control outweighs a hundred kills in logging. |
| "It is probably an equivalent mutant." | Equivalence is proved from types and control flow. A missing distinguishing test is not proof. |
| "Boundary changes are always equivalent." | Only if the boundary is provably unreachable. A reachable boundary is a real finding. |
| "The suite catches this in practice even though the mutant survived." | If it survived, the suite does not catch it. That is what surviving means. |
| "Only the top tier is worth reporting." | Lower tiers are still concrete test improvements. |
| "I can classify it without reading the source." | Severity and equivalence both depend on the code at the mutation site. |

## Report skeleton

When a formal report is wanted, keep it short and proportionate to the number of findings:

1. Scope: project, tool and version, date, targets, what was not mutated.
2. Numbers: generated, killed, survived, equivalent, real survivors, unresolved, skipped or timed out, with denominators.
3. Equivalent mutants: file, line, change, reason.
4. Findings by tier. For each: file and line, the change, what the code does, the responsible test file and case, why it was not caught, and the test to add (described in words).
5. Recommendations grouped by test file.
6. Unresolved cases and the evidence needed to decide them.

Tiers with no findings can be left out. Do not repeat a finding in a summary.
