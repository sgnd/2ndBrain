License of this file: CC BY-SA 4.0
Author: Trail of Bits. Source: https://github.com/trailofbits/skills (commit 149d7b21f406). License: https://creativecommons.org/licenses/by-sa/4.0/

# Diff review

This file is adapted from the Trail of Bits "skills" repository at the commit above: the `differential-review` skill and its `methodology.md`, `adversarial.md` and `patterns.md`. Changes: made language-neutral (the source's examples are mostly smart contracts), removed the step that checks out the baseline commit in the working tree, removed pointers to other plugins and agents, made the report file optional, tied severity to the anchors in the `audit-security` skill, shortened. You may share and adapt this file under the same license, with credit to Trail of Bits and to this project. The rest of the `audit-security` skill is under MIT except the files that say otherwise.

Security review of a pull request, a commit range or a diff. It adds history, reach and test coverage to the general method in `../SKILL.md`.

## Principles

1. **Risk first.** Spend effort on authentication, authorization, crypto, external calls, money or value movement and removed validation.
2. **Evidence.** Every finding cites lines and commits and has a concrete attack scenario.
3. **Adapt depth** to the size of the codebase and the risk of the change.
4. **Honesty.** State the coverage limits and your confidence.

## Rationalizations to reject

| Thought | Why it is wrong | Do instead |
|---|---|---|
| "Small change, quick review" | Some of the worst bugs were two lines | Rate by risk, not size |
| "I know this codebase" | Familiarity hides assumptions | Write the baseline context down |
| "History takes too long" | History shows regressions | Never skip the history step for removed code |
| "The blast radius is obvious" | Transitive callers get missed | Count callers |
| "No tests is not my problem" | Untested security code is riskier | Flag it and raise the risk |
| "Just a refactor" | Refactors break invariants | Treat as high until shown low |

## Depth by size

| Codebase | Strategy | Approach |
|---|---|---|
| Small (under 20 files) | Deep | Read all dependencies of changed code, full history of removed code |
| Medium (20 to 200) | Focused | One hop of dependencies, priority files |
| Large (over 200) | Surgical | Critical paths only, and say so in the coverage statement |

## Phase 0: Intake and triage

Read the change without switching the working tree:

```bash
git diff --stat <base>..<head>
git log --oneline <base>..<head>
git diff --name-only <base>..<head>
git show <base>:<path>        # the old version of one file
```

Rate each changed file:

| Risk | Triggers |
|---|---|
| High | Authentication, authorization, crypto, external calls, value transfer, validation removed |
| Medium | Business logic, state changes, new public interfaces |
| Low | Comments, tests, UI text, logging |

This rating plans effort. It is not a finding severity.

## Phase 1: Baseline context

Before judging the change, write down what the code was supposed to guarantee: system-wide invariants, trust boundaries and who may do what, which validation runs where, call graphs of critical functions, state flows, external dependencies and their assumptions. The question for every hunk is then: does this change break a baseline invariant, a boundary, or a layer of defence?

## Phase 2: Changed code

For each changed file:

1. Read both versions.
2. For each hunk, note: before, after, the behaviour change, the security implication.
3. For removed code, ask when and why it was added:

   ```bash
   git log -S "<removed snippet>" --all --oneline
   git log -S "<removed snippet>" --all -p
   git blame <base> -- <file>
   ```

   Red flags: removed code that came from a commit about a fix, a security issue or an advisory (treat as critical until explained); code added recently and now removed (high).
4. For added code, check whether it was removed before for a security reason. Added, then removed for security, then added again is a regression.
5. Ask of every change: what attack did the removed code prevent? What new surface does the new code expose? Can the changed logic be bypassed? Are the checks weaker? Are edge cases covered?
6. Write a concrete scenario for anything that looks wrong:

   ```
   SCENARIO: <attacker goal>
   PRECONDITIONS: <state needed>
   STEPS: 1. <specific action>  2. <what happens>  3. <how it is exploited>
   WHY IT WORKS: <the line of the change>
   IMPACT: <what is harmed, how much>
   ```

## Phase 3: Test coverage

```bash
git diff --name-only <base>..<head> | grep -v test     # production changes
git diff --name-only <base>..<head> | grep test        # test changes
rg -n "<changed function name>" <test dirs>
```

Raise the risk when (the numbers here and in Phase 4 are rules of thumb from the source; adjust them to the codebase):

- a new function has no test (medium becomes high);
- validation changed but its tests did not (high);
- complex logic (more than about 20 lines) has no test (high).

## Phase 4: Blast radius

Count the callers of each changed function (use the language's call-graph tool if one is available; otherwise search for the name):

| Callers | Blast radius |
|---|---|
| 1 to 5 | Low |
| 6 to 20 | Medium |
| 21 to 50 | High |
| Over 50 | Critical |

| Change risk | Blast radius | Priority | Depth |
|---|---|---|---|
| High | Critical | P0 | Deep, all dependencies |
| High | High or medium | P1 | Deep |
| High | Low | P2 | Standard |
| Medium | Critical or high | P1 | Standard plus callers |

## Phase 5: Deep context for high-risk changes

For each high-risk changed function, map: entry conditions, state read and written, internal and external calls (recursively), trust boundaries crossed, assumptions about external behaviour, and the invariants that must always or never hold. Then ask five whys: why was it changed, why did the original exist, why might this break, why this approach, why could it fail in production?

Look across the codebase for repeated validation patterns, and check whether the diff removes one instance of a pattern that all similar paths keep. Removing one layer of a defence-in-depth pattern deserves a note even when another layer holds.

## Phase 6: Attacker modelling (high-risk changes)

1. **Who** is the attacker: unauthenticated user, authenticated user, malicious administrator, compromised dependency or service, someone who can reorder or race requests.
2. **What** they already have: public API only, a user role, specific tokens or permissions.
3. **Where** they interact: the exact endpoint, function, message or interface.
4. **The attack vector:** the entry point, the sequence of calls with parameters, how it reaches the changed code, what happens there, the result. Prove the entry is reachable with the stated access.
5. **Exploitability:** easy (public interface, no special privileges, one step), medium (specific conditions, obtainable privileges, timing), hard (admin access, rare conditions, large resources).
6. **Impact:** specific and measurable, not "could cause issues".
7. **Baseline check:** does it break an invariant, a boundary, a validation pattern, or re-open a fixed bug?

Exploitability and impact feed the severity anchors in `../SKILL.md`; they do not replace them.

## Patterns that recur in diffs

- **Security regression:** code removed for a security reason comes back. Search history with the advisory or "fix" keywords.
- **Missing validation:** a check removed without replacement. Ask: was it moved, was it redundant, what does removal expose?

  ```bash
  git diff <base>..<head> | grep -E '^-.*(require|assert|check|validate|verify|authorize|if .*err)'
  ```

- **Relaxed access control:** a permission check, middleware, decorator or visibility modifier removed or weakened. Who can call it now? Was the check moved to every caller?
- **Double accounting:** the same balance, counter or quota updated twice for one logical event in two related functions.
- **Overflow and arithmetic:** new arithmetic on attacker-influenced numbers, removed overflow checks, new narrowing conversions.
- **Check-then-act races:** two steps that used to be atomic, or a state read before an external call and written after it.
- **Unchecked results:** a new external call whose error or return value is ignored.
- **Unbounded work:** a loop over a user-growable collection, or a critical path that now depends on an external call succeeding.
- **New external calls** without timeouts, response limits or validation of the response.

## Report

Write the report in the reply, or as a file when the person asks for one. Sections:

1. Summary: what changed, the highest severity found, the recommendation.
2. What changed, by risk.
3. Findings, each with the attacker model, vector, exploitability, impact, root cause (file and line in the change), blast radius, and the baseline invariant broken.
4. Test coverage gaps.
5. Blast radius of high-risk changes.
6. History: removed security code and regressions found or ruled out.
7. Recommendations: blocking before merge, before release, later.
8. Method and coverage: depth chosen, files reviewed fully, files only scanned, what was not covered.

Quality checklist:

- [ ] Every changed file was rated and the high-risk ones read in full.
- [ ] Removed security-relevant code was traced in history.
- [ ] Blast radius was counted for high-risk changes.
- [ ] Attack scenarios are concrete, with lines and commits.
- [ ] Coverage limits and confidence are stated.
