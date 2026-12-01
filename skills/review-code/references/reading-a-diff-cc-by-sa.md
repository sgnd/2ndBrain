License of this file: CC BY-SA 4.0

Author of the source text: Trail of Bits. Source: https://github.com/trailofbits/skills, commit 149d7b21f406: the `differential-review` skill under `plugins/differential-review/skills/differential-review/` (general method only, not its security half) and the five-step branch review in the `review-pr` test fixture, which sits in the repository at `plugins/code-improver/tests/fixtures/pr-review-toolkit/` and reads as Trail of Bits' own text. License: https://creativecommons.org/licenses/by-sa/4.0/

This file is adapted from that text and stays under CC BY-SA 4.0. Changes we made: the security-specific phases, the attack scenarios, the report template and the references to other skills of that repository were removed; the method was made language-neutral, shortened and reordered. The thresholds (20 and 200 files, about a month, about 20 lines, the caller counts 1 to 5, 6 to 20, 21 to 50 and over 50) are the source's, not ours. The risk levels in this file rate how much attention a changed function needs; they are not finding severities, which are in `writing-findings.md`. Nothing here implies that Trail of Bits endorses this text. The rest of the `review-code` skill is MIT; this file is not mixed into it, and anyone who reuses this file must keep this notice and the CC BY-SA 4.0 license.

# Reading a diff against its history, its callers and its tests

Read this when the change is risky, large, or touches code with a history, and you want a repeatable way to decide where to spend your attention.

Review the change surface, not the whole repository. For a security-focused reading of the same material use `audit-security`.

## 1. Intake and triage

1. **Get the change.** The list of files with their sizes, the list of commits, and the list of changed file names (the base to head range, with the merge base).
2. **Scale the effort to the size of the project:**

| Project size | Approach |
|---|---|
| Small (under about 20 files) | Deep: read the dependencies, look at the history of each file |
| Medium (about 20 to 200 files) | Focused: dependencies one step away, priority files first |
| Large (over about 200 files) | Surgical: only the critical paths and the changed code |

3. **Risk each changed file, by what it does and not by how big the change is:**

| Risk | Triggers |
|---|---|
| High | Authentication, authorization, cryptography, calls to outside systems, moving value, deleting data, removing a validation |
| Medium | Business rules, state changes, new public interfaces |
| Low | Comments, tests, display, logging |

A small change can be the dangerous one. A two-line change to a length check has caused famous failures. Classify by risk, not by size, and treat a refactor of a risky area as high until shown low, because refactors break rules that nobody wrote down.

## 2. Read each changed region both ways

For every changed file, read the old version and the new version. For each region write down, at least in your head:

- before: the exact code;
- after: the exact code;
- change: the behavior difference;
- consequence: who or what is affected.

Ask:

- What did the removed code protect against? Is that protection kept elsewhere?
- What new surface does the added code open?
- Can the changed logic be bypassed or called in an order the author did not expect?
- Are the checks weaker than before? Are the edge cases still covered?
- Does the behavior still match the function's name and its callers' expectations?

## 3. Use the history of removed code

Code that is removed was added for a reason. Find the reason:

- Search the history for when the removed text was introduced (search the log for the changed text, and blame the base version).
- Read the message of the commit that added it.
- Red flags:
  - the removed code came from a commit about a fix, a vulnerability or an incident: treat the removal as critical until the cause is shown to be gone;
  - code added recently (about a month) and now removed: high attention;
  - code added, then removed, then added again: possible regression; read both earlier changes.

Check for re-added code too: search the history for the text being added. A pattern of "added, removed because it was wrong, added again now" is a regression.

## 4. Test coverage of what changed

Compare the production files changed with the test files changed. For each changed or new function, look for a test that exercises it.

Rules for raising your concern (these numbers are the source's, a rule of thumb and not exact limits):

| Situation | Effect |
|---|---|
| New function with no test | Raise the risk one step |
| Changed validation with unchanged tests | High risk: the old tests cannot be checking the new rules |
| Complex logic (over about 20 lines) with no test | High risk |
| Bug fix with no regression test | Incomplete |

Also check that the tests that exist would fail if the code were wrong (see the mutation probe in `SKILL.md`, step 4).

## 5. Blast radius

For each changed function with a high or medium risk, count its callers (search for calls, and include tests, scripts and dynamic references such as names built from strings or looked up in registries). Classify:

| Callers | Blast radius |
|---|---|
| 1 to 5 | Low |
| 6 to 20 | Medium |
| 21 to 50 | High |
| Over 50 | Critical |

Counts are a guide: a function called in one place on the login path outranks one called thirty times in a report.

Use risk and blast radius to set priority:

| Change risk | Blast radius | Priority | Depth |
|---|---|---|---|
| High | Critical | First | Deep, with all dependencies |
| High | High or medium | Next | Deep |
| High | Low | Standard | Standard |
| Medium | Critical or high | Next | Standard, plus read the callers |

## 6. Deep context for the highest-risk changes

For each high-risk changed function, map:

- entry conditions: what must be true before it runs (preconditions, guards, who may call it);
- what it reads and what it writes (state, files, caches, the database);
- the calls it makes inside the project and across boundaries to outside systems, and the assumptions it makes about them;
- return values and side effects;
- the rules that must always hold, and whether the change keeps them.

Then ask five "why" questions: why was this code changed, why did the old code exist, why might the new code break, why was this approach chosen, why could it fail in production.

Look across the codebase for repeated protective patterns (the same validation in many places, the same guard on many entry points). Check whether the diff removes one of them and so breaks the layering.

## 7. The five steps of a branch review (summary)

1. Establish the diff against the base (and the uncommitted changes that belong to the branch).
2. Read every changed region for correctness: wrong results at the edges, unhandled error paths, behavior that contradicts the name or the callers.
3. Check test coverage for the changed behavior: new logic with no test for its edge cases is a finding.
4. Check the documents the diff made out of date: statements in the readme or docs that were true on the base and are false now.
5. Report every defect found in the changed files, each with a severity, including minor and informational ones. Do not report defects in files the branch did not touch: they are outside the change (list them separately if they matter).

## 8. Honest coverage

State the limits of your review: what you read fully, what you only scanned, what you skipped and why, the depth you chose and how sure you are. Do not claim full coverage after a time-limited pass. A report that hides its gaps is worse than a shorter one that shows them.

## 9. When not to use this method

- A brand-new project with no baseline to compare with.
- A change to documentation only (read it for accuracy, but no history work is needed).
- Pure formatting changes.
- The requester explicitly asked for a quick summary and accepts the risk.

## 10. Red flags to stop and investigate

- Removed code that came from a fix, security or incident commit.
- Access rules loosened (a restriction removed, "internal" made public).
- A validation removed with no replacement.
- A call to an outside system added with no checks around it.
- A high-risk change with a large blast radius.
- A deleted or disabled test next to a changed behavior.

Any of these deserves the deep pass even in a quick triage.
