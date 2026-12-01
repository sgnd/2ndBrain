License of this file: CC BY-SA 4.0

Author of the source text: Trail of Bits. Source: https://github.com/trailofbits/skills, files `references/severity-classification.md` and `references/report-template.md` in `plugins/mutation-testing/skills/mutation-testing/`, commit 149d7b21f406. License: https://creativecommons.org/licenses/by-sa/4.0/

This file is adapted from that text and stays under CC BY-SA 4.0. Changes we made: the two source files were merged into one; the criteria and examples were made general (the smart-contract, token and ledger-on-a-chain examples were replaced with ordinary application code, and the reentrancy, signature-recovery and documentation-comment items were left out); the template is shown as one block with its rules beside it; the blog link and the tool-branded method line were removed. Nothing here implies that Trail of Bits endorses this text. The rest of the `test-code` skill is MIT; this file is not mixed into it, and anyone who reuses this file must keep this notice and the CC BY-SA 4.0 license.

# Severity of surviving mutants, and the report

Read this when you must rank surviving mutants in detail, or when the person wants a written report of a mutation campaign. The short form of the tiers is in `mutation-testing-cc-by-sa.md`; this file has the criteria and the examples.

## Severity: the rule

- Severity depends on what the mutated code does, not on the mutation operator. The same change ranks differently in an access check and in a log line.
- The tiers rank testing work. They do not say the original code is vulnerable. That needs its own investigation (see `mutation-bug-hunter-cc-by-sa.md`).
- When the impact is uncertain, say it is uncertain. Do not raise the tier to be safe.

## The four tiers

### Tier 1: Critical (security-sensitive code)

A survivor here means the tests missed a change to a security property.

The mutated code is in Tier 1 if it does any of these:

- decides who may call or do something (access control, authorization);
- verifies identity or credentials (login, tokens, signatures);
- stops a race or other concurrency attack from bypassing a check;
- validates external input at a system boundary;
- performs a cryptographic operation (hash, sign, verify);
- guards a privilege path (admin functions, upgrades, role changes).

Examples: `if caller != admin: deny`; token verification; a constant-time compare of secrets; a login-required decorator or role-check middleware; any guard that protects a sensitive operation.

### Tier 2: High (money and state integrity)

A survivor here means the tests do not check that value or state is handled correctly.

The mutated code is in Tier 2 if it does any of these:

- moves money or other value;
- computes fees, shares, rates, interest or prices;
- keeps balances or an accounting ledger;
- enforces the order of a state machine where a wrong order has a financial effect;
- depends on an external price or rate;
- enforces a limit, a deadline or a tolerance on an amount;
- decides on collateral, quota or credit thresholds.

Examples: `balance -= withdrawal`; `fee = amount * rate / 100`; `total_shares += new_shares`; `if price < min_price: reject`; any arithmetic on money.

### Tier 3: Medium (business logic)

A survivor here means functional correctness is not fully tested. The code carries product behavior but does not itself move value or enforce a security boundary.

The mutated code is in Tier 3 if it does any of these:

- validates settings or parameters (non-security bounds);
- manages data structures (lists, maps, queues);
- implements a product workflow (voting, rewards, scheduling);
- handles a callback or a return value from another component;
- handles errors on a path that is neither security nor money.

Examples: `list.append(item)`; `config.max_retries = value`; `min(value, MAX)`; `if queue.len() > MAX_SIZE`; a cache expiry time.

### Tier 4: Low (observability)

A survivor here does not change what the program does. It still shows a missing assertion, but it has the lowest priority.

The mutated code is in Tier 4 if it does any of these:

- writes a log line or emits an event;
- returns a value from a getter that is only for display;
- builds an error message text (not the condition that raises the error);
- sets a documentation-only constant;
- gives monitoring or debugging output.

Examples: `logger.debug(...)`; `metrics.increment("api.calls")`; `get_name()`; `__repr__`; a display name.

## Ambiguous cases

| Case | Tier | Reason |
|---|---|---|
| A setting that sets a security limit (number of approvers, lock timeout) | 1, not 3 | A wrong value weakens a security rule |
| Error handling on a call that moves value (a failed payment call) | 2 | A swallowed failure leaves accounting wrong |
| Error handling on a call that moves no value | 3 | Wrong behavior, no direct financial effect |
| A getter whose result feeds a state change (a price lookup, a permission check) | 2, not 4 | The result decides what changes |
| A log or event that other systems depend on (an indexer, a monitor, an integration) | 3, not 4 | A change breaks a consumer |

To separate Tier 2 from Tier 3, ask: if this were wrong in production, would money or accounting be wrong? If yes, Tier 2. If the behavior would be wrong without a direct financial effect, Tier 3.

## The report

Write a report file only when the person asks for one; otherwise answer in the chat with the same parts. Keep it as long as the findings need and no longer: leave out a tier that has no findings, and do not restate a finding in a summary.

Voice: formal and objective, active voice, present tense. Paths, function names and code in inline code format. Describe a recommended test change in words; do not write the test.

Every number is computed from the data. State the denominator of each rate. Count skipped, timed-out and unresolved mutants separately. Give a raw rate and an equivalence-adjusted rate only when the data supports both. A rate describes this campaign and does not show that the tests are adequate or weak overall.

### Layout

````markdown
# Mutation testing analysis report

Project: <name>
Repository: <URL or path>
Date: <date>
Tool: <name and version>
Analyzer: <agent and model, if known>

## Executive summary

| Metric | Value |
|---|---|
| Mutants generated | N |
| Killed | N |
| Survived | N |
| Equivalent (false positives) | N |
| Real surviving mutants | N |
| Unresolved survivors | N |
| Skipped or inconclusive | N |
| Kill rate (raw) | N% |
| Kill rate (excluding equivalent) | N% |

### Key findings

The concrete testing gaps, the behavior they affect and the tests to add. The scope of the campaign and the denominator of each rate. These are weaknesses in tests, not confirmed vulnerabilities in the code.

### Severity distribution

| Tier | Count | Share of real survivors |
|---|---|---|
| 1 Critical (security) | N | N% |
| 2 High (money and state) | N | N% |
| 3 Medium (business logic) | N | N% |
| 4 Low (observability) | N | N% |

## Equivalent mutants

One or two sentences on what an equivalent mutant is and how many were found.

| # | File | Line | Change | Why it is equivalent |
|---|---|---|---|---|

## Tier 1: Critical findings
## Tier 2: High findings
## Tier 3: Medium findings
## Tier 4: Low findings

Each tier opens with one sentence and the number of findings, then one block per finding (see below), numbered C-1, H-1, M-1, L-1.

## Recommendations

Grouped by test file: for each file, the findings it should address and the changes needed, across tiers.

## Unresolved cases

For each one: the location, the uncertain behavior and the evidence needed to decide. Leave this section out if there are none.

## Appendix

- Input files analyzed.
- Source files with survivors: a table of file, total surviving, and the count per tier.
````

### One finding

````markdown
### Finding C-1: <descriptive title>

File: `<path>`
Line: <N>
Change: `<original>` becomes `<mutated>`
Operator: <operator, if known>

Context: one or two sentences on what the code does and which property it protects.

Responsible test file: `<path>`
Relevant test cases: `<names>`

Why it was not caught: one or two paragraphs. Name the existing test and say which assertion, branch or edge case is missing. If no test touches the code at all, say so: that is the stronger finding.

Recommended test change: what to add or change, in words.
````

### Before you hand the report over

- [ ] Every survivor in the data appears: as a finding, an equivalent mutant or an unresolved case.
- [ ] Each tier follows what the code does, and uncertain impact is marked as uncertain.
- [ ] Each rate has its denominator, and skipped, timed-out and unresolved counts are separate.
- [ ] No sentence says the code is vulnerable; the report is about tests.
