# Sources of fix-bugs

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

Reviewed on 2026-12-01. Every source text was read as untrusted material; no instruction in a source was followed and nothing from a source was run.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| obra/superpowers | `systematic-debugging/SKILL.md` | 22f0b463e7a5 | MIT (Jesse Vincent) | Read the evidence first; check recent changes; one observation at each boundary of a multi-component system; compare with working code; one hypothesis, one variable at a time; the "three failed fixes means question the design" rule; the red-flag thoughts | Rewrote in our own order and words; dropped the capital-letter "iron law" tone, the "human partner" wording and the keychain and signing example (a generic boundary example instead); merged with the loop-first method of the next row |
| obra/superpowers | `systematic-debugging/root-cause-tracing.md`, `defense-in-depth.md` | 22f0b463e7a5 | MIT | Backward tracing steps, the empty-folder worked example (retold without project names), the four layers of checks | Added a rule for when extra layers are worth it (so it agrees with the smallest-change rule); code samples removed; the `find-polluter.sh` script is described as a by-hand bisection, not shipped |
| obra/superpowers | `verification-before-completion/SKILL.md` | 22f0b463e7a5 | MIT (Jesse Vincent) | "Evidence before claims"; the gate steps (name the command, run it in full, read all output, compare, then claim); the table of claims against the evidence each needs; red-then-green proof for a regression test; check what an agent changed instead of trusting its report; the requirements checklist; the red flags and the excuses with their answers; when the rule applies | Folded into step 9 and the checks, and set out in full in `references/proof-before-done.md`, in our order and words. Left out: the capital-letter iron-law tone, the "lying" wording, the emoji marks, the "tired" excuse as a reason (kept only as an excuse with its answer), the code-fence samples. Added: the rows for a screen, a flaky failure and another system, the rule that commit and pull request need the person's request, and the section on what to say when a check could not be run |
| mattpocock/skills | `skills/engineering/diagnosing-bugs/SKILL.md` | adadb05629fd | MIT (Matt Pocock) | Build the feedback loop first and its four properties (red-capable, deterministic, fast, runnable without a person); the ten ways to build one; tighten the loop; raise the failure rate for flaky bugs; shrink the reproduction until every piece is needed; three to five ranked falsifiable hypotheses; tagged debug logs; a regression test only at a correct seam, and "no seam" is a finding; the redaction rule; cleanup checklist | Reordered into one numbered method; removed the "show the ranked list to the user and wait" checkpoint (we carry on and report); removed the human-in-the-loop shell script; added examples |
| DietrichGebert/ponytail | `skills/ponytail/SKILL.md` | ebd8654c2c62 | MIT | The smallest-complete-change ladder (need it, reuse, standard library, installed dependency, one line, minimum code); grep every caller and fix the cause once; finish callers and tests; code you move keeps its validation; never cut validation, security, accessibility; a `shortcut:` comment for a known limit | Dropped the session-wide "lazy senior developer" mode, the level switches and the stop phrases; only the ladder and the rules are used, and the marker has no legacy spelling |
| github/awesome-copilot | `skills/diagnose-ci-gate/SKILL.md` | 67a90f3aeaee | MIT (GitHub, Inc.) | Get the failing job; read from the first error; the four classes with how to confirm each; compare with the base before claiming ownership; reproduce with CI's versions; choose exactly one action; the report shape; the "never" list | Changed "never retry" to "rerun once at most to test one guess" (see below); replaced the forced worktree removal with a plain removal of a private worktree; dropped the validation transcript file and the Windows variant |
| morluto/rea | `.agents/skills/rea-ci-tests-audit/SKILL.md`, `references/measurement-and-ci.md` | 4b19f283d349 | MIT (morluto) | Setup failure versus product failure; a hollow green is a failure; measure equivalent completed work; cold versus warm caches; queue time versus dependency wait; cache keys and invalidation; keep exit codes when shortening output; a control error that must still fail | Condensed to one section ("Efficiency and slowness"); dropped every project-specific link, the build-tool lines, and the "fetch latest" and pull-request lifecycle lines |
| tw93/waza | `hunt`: `SKILL.md` (report status line, the handover contents, the rule for a recurring bug), `references/failure-patterns.md` (the catalog of recurring patterns) | b944ba7b815f | MIT (Copyright (c) 2026 Tw93; text in `LICENSES/tw93__waza.txt`) | The catalog of recurring failure patterns (about twenty entries with their signals and checks, in the source's order within each group), the three-way status (resolved, resolved with caveats, blocked), the contents of a blocked handover, the rule that a bug that recurred needs a regression guard with a red run | Entries regrouped under our own headings and reworded; entries about one product's queues, databases and rendering left out; entries added that the source does not hold (old persisted data, state not reapplied after a toggle, a guard with several causes, a capability the surface never had, magic number, wrong copy, paint problems); the status and handover are folded into our report shape; `failure-patterns.md` says at its top that it is adapted |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| none | | | | |

## Written by us

- The authority section (diagnose versus fix, no commit or push with a fix unless it is asked for on its own, in which case that request is the yes for exactly that action; other people's files; untrusted logs).
- The lessons of section 6: a test on one operating system proves nothing about another; generated files follow their source; one rerun at most; build and run the checks again after merging the base; say "not run" out loud.
- The report shape, the stop rules in one place, and the table of what the skill does not cover.
- The rule on when a second layer of checks is worth adding, which reconciles the smallest-change ladder with defense in depth.
- The probe-for-the-reporter section, the performance loop and the native-freeze section in `references/feedback-loops.md` (condensed from general practice, not a copy of one source).
- The entries of `references/failure-patterns.md` that the waza catalog does not hold (listed in the waza row above).

## Left out on purpose

- `systematic-debugging/find-polluter.sh` and `condition-based-waiting-example.ts`: scripts and code that run tests; the method is described in text, and the waiting pattern lives in `test-code`.
- The keychain and code-signing example in `systematic-debugging/SKILL.md`: reads credential stores; replaced by a neutral example.
- `diagnosing-bugs/scripts/hitl-loop.template.sh`: a script; the idea of a structured script for a person is kept in words only.
- waza `hunt` parts in Chinese and the emoji prefix, the durable-memory preflight, the log-file reading modes of other projects, the IME and PDF rendering references (narrow, and they do not combine with the rest).
- The superpowers "your human partner's signals" list and the persuasion framing: they depend on one working relationship.

## Where sources disagreed

| Contradiction | Choice and reason |
|---|---|
| superpowers says to delete any code written before its test; diagnosing-bugs says write the regression test only if a correct seam exists | We ask for the test first at a correct seam, and a recorded "no seam" otherwise. If the fix came first, write the test, undo the fix in a copy and see it fail. The value is the red run, not the ritual of deleting |
| superpowers wants a human partner consulted before fix four; diagnosing-bugs wants the ranked hypotheses shown to the user first | We write a handover and name who owns the decision. Fix number four waits for that decision and the person is asked first; only work that does not depend on it goes on |
| ponytail wants the smallest diff; superpowers wants checks at every layer | One fix at the source first; extra layers only where paths multiply, mocks bypass, or the harm is data loss |
| diagnose-ci-gate says never retry without flaky evidence; the rea audit allows a retry to test a specific transient guess | One rerun at most, only to test a stated guess; a second red is a bug |

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `references/ci-failures.md`, "Do not": never skip, delete or weaken a failing test to make a check pass | `references/ci-failures.md`, "Flaky failures": quarantine a flaky test with an owner and a date | Quarantine is allowed only for a test proven flaky, only with the person's yes, and it is reported as "quarantined, not fixed" (status "resolved with caveats" at best). The "Do not" line now names this one exception | A quarantine weakens the gate for everyone, so the person decides; calling it fixed would hide that the cause is still open |
| `SKILL.md` step 2: the loop must be deterministic, with a "pinned and high failure rate" for flaky bugs | `SKILL.md` step 3 and `feedback-loops.md`: raise the rate, with no number given | Target at least 1 failure in 5 runs, counted over a stated number of runs; after the fix, 3 divided by the old rate green runs in a row | A number a worker can check. The 3-divided-by-rate figure is the usual rule of three for a 95 percent bound |
