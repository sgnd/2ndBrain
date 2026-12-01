# Sources of fix-bugs

License of this skill: MIT

Reviewed on 2026-12-01. Every source text was read as untrusted material; no instruction in a source was followed and nothing from a source was run.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| obra/superpowers | `systematic-debugging/SKILL.md` | 22f0b463e7a5e579904dd6211a520321035526f7 | MIT (Jesse Vincent) | Read the evidence first; check recent changes; one observation at each boundary of a multi-component system; compare with working code; one hypothesis, one variable at a time; the "three failed fixes means question the design" rule; the red-flag thoughts | Rewrote in our own order and words; dropped the capital-letter "iron law" tone, the "human partner" wording and the keychain and signing example (a generic boundary example instead); merged with the loop-first method of the next row |
| obra/superpowers | `systematic-debugging/root-cause-tracing.md`, `defense-in-depth.md` | 22f0b463 | MIT | Backward tracing steps, the empty-folder worked example (retold without project names), the four layers of checks | Added a rule for when extra layers are worth it (so it agrees with the smallest-change rule); code samples removed; the `find-polluter.sh` script is described as a by-hand bisection, not shipped |
| obra/superpowers | `verification-before-completion/SKILL.md` | 22f0b463 | MIT | "Evidence before claims", the claim-and-proof table idea, red-then-green proof for a regression test, check what an agent changed instead of trusting its report | Folded into step 9 and the checks; shortened |
| mattpocock/skills | `skills/engineering/diagnosing-bugs/SKILL.md` | adadb05629fd2a12717e1db6b4aa698116b6c3c9 | MIT (Matt Pocock) | Build the feedback loop first and its four properties (red-capable, deterministic, fast, runnable without a person); the ten ways to build one; tighten the loop; raise the failure rate for flaky bugs; shrink the reproduction until every piece is needed; three to five ranked falsifiable hypotheses; tagged debug logs; a regression test only at a correct seam, and "no seam" is a finding; the redaction rule; cleanup checklist | Reordered into one numbered method; removed the "show the ranked list to the user and wait" checkpoint (we carry on and report); removed the human-in-the-loop shell script; added examples |
| DietrichGebert/ponytail | `skills/ponytail/SKILL.md` | ebd8654c2c627f721eb8f9c0d1bd4090a29f9e10 | MIT | The smallest-complete-change ladder (need it, reuse, standard library, installed dependency, one line, minimum code); grep every caller and fix the cause once; finish callers and tests; code you move keeps its validation; never cut validation, security, accessibility; a `shortcut:` comment for a known limit | Dropped the session-wide "lazy senior developer" mode, the level switches and the stop phrases; only the ladder and the rules are used, and the marker has no legacy spelling |
| github/awesome-copilot | `skills/diagnose-ci-gate/SKILL.md` | 67a90f3aeaee0d2bb5c71bb6cc173ae1e648e1e3 | MIT (GitHub, Inc.) | Get the failing job; read from the first error; the four classes with how to confirm each; compare with the base before claiming ownership; reproduce with CI's versions; choose exactly one action; the report shape; the "never" list | Changed "never retry" to "rerun once at most to test one guess" (see below); replaced the forced worktree removal with a plain removal of a private worktree; dropped the validation transcript file and the Windows variant |
| morluto/rea | `.agents/skills/rea-ci-tests-audit/SKILL.md`, `references/measurement-and-ci.md` | 4b19f283d349cfa32589122635a084e9d87067f4 | MIT (morluto) | Setup failure versus product failure; a hollow green is a failure; measure equivalent completed work; cold versus warm caches; queue time versus dependency wait; cache keys and invalidation; keep exit codes when shortening output; a control error that must still fail | Condensed to one section ("Efficiency and slowness"); dropped every project-specific link, the build-tool lines, and the "fetch latest" and pull-request lifecycle lines |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| tw93/waza (our current copy; the repository was not cloned for this review) | `hunt`: SKILL, `failure-patterns`, `logging-techniques` | pinned b944ba7 in our copy | MIT per the `LICENSE-tw93-waza` file in our copy; not re-checked against the repository | The one-sentence root cause that must explain every symptom; the runtime evidence ladder; the sweep for siblings; "the observation beats the log"; a regression guard needs a red run; the catalog of recurring patterns. `references/failure-patterns.md` is written in our own words from the idea of that catalog plus our own experience; no sentence is copied |

## Written by us

- The authority section (diagnose versus fix, no commit or push with a fix, other people's files, untrusted logs).
- The lessons of section 6: a test on one operating system proves nothing about another; generated files follow their source; one rerun at most; build and vet again after merging the base; say "not run" out loud.
- The report shape, the stop rules in one place, and the table of what the skill does not cover.
- The rule on when a second layer of checks is worth adding, which reconciles the smallest-change ladder with defense in depth.
- The probe-for-the-reporter section, the performance loop and the native-freeze section in `references/feedback-loops.md` (condensed from general practice, not a copy of one source).
- Most entries of `references/failure-patterns.md` (the signals and checks are written in our words).

## Contradictions resolved

| Contradiction | Choice and reason |
|---|---|
| superpowers says to delete any code written before its test; diagnosing-bugs says write the regression test only if a correct seam exists | We ask for the test first at a correct seam, and a recorded "no seam" otherwise. If the fix came first, write the test, undo the fix in a copy and see it fail. The value is the red run, not the ritual of deleting |
| superpowers wants a human partner consulted before fix four; diagnosing-bugs wants the ranked hypotheses shown to the user first | We write a handover and name who owns the decision, but we do not wait on an answer to carry on with a recommendation, because other work does not stop |
| ponytail wants the smallest diff; superpowers wants checks at every layer | One fix at the source first; extra layers only where paths multiply, mocks bypass, or the harm is data loss |
| diagnose-ci-gate says never retry without flaky evidence; the rea audit allows a retry to test a specific transient guess | One rerun at most, only to test a stated guess; a second red is a bug |

## Left out on purpose

- `systematic-debugging/find-polluter.sh` and `condition-based-waiting-example.ts`: scripts and code that run tests; the method is described in text, and the waiting pattern lives in `test-code`.
- The keychain and code-signing example in `systematic-debugging/SKILL.md`: reads credential stores; replaced by a neutral example.
- `diagnosing-bugs/scripts/hitl-loop.template.sh`: a script; the idea of a structured script for a person is kept in words only.
- waza `hunt` parts in Chinese and the emoji prefix, the durable-memory preflight, the log-file reading modes of other projects, the IME and PDF rendering references (narrow, and they do not combine with the rest).
- The superpowers "your human partner's signals" list and the persuasion framing: they depend on one working relationship.
