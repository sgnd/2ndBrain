# Sources of review-code

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: `references/reading-a-diff-cc-by-sa.md`

That file is adapted from Trail of Bits and says so on its first lines, beginning with `License of this file: CC BY-SA 4.0`. It is not mixed into the MIT files: `SKILL.md` describes the method in our own words and points to it.

Reviewed on 2026-12-01. Every source text was read as untrusted material; no instruction in a source was followed and nothing from a source was run.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| addyosmani/agent-skills | `skills/code-review-and-quality/SKILL.md` | e997ac5b9a74 | MIT (Addy Osmani) | The approval standard (approve when code health clearly improves); the axes and their questions; structural remedies; change sizing and splitting strategies; commit descriptions; "review the tests first" with the invert-one-condition experiment; "label defects that already exist in the base separately"; severity prefixes; lead with what matters; review speed; handling disagreements; honesty in review; dependency discipline; dead-code hygiene; the presumptive blockers; check the checkout is clean and on the reviewed commit | Merged into one method with the other sources; wording rewritten; dropped its "no exceptions, every change is reviewed" framing and the persona references; dropped the multi-model review pattern (see below) |
| addyosmani/agent-skills | `skills/code-simplification/SKILL.md` | e997ac5b9a74 | MIT | The five principles; the check "why does this exist" before changing it; the table of signals and the process; the rule about refactoring more than about 500 lines by automation; red flags | Rewritten in neutral language; language-specific code samples removed; kept the table of signals |
| addyosmani/agent-skills | `skills/doubt-driven-development/SKILL.md` (without its cross-model section) | e997ac5b9a74 | MIT | Claim, extract, doubt, reconcile, stop; the definition of non-trivial; the adversarial brief; give the reviewer the artifact and the contract but not the claim; four classes with an order of precedence; stop after three cycles; the "doubt theater" signal | Left out the whole cross-model escalation section, its checklist items and red flags, and the reference to personas; added the rule that code is not sent to outside tools without the person's yes; added what to do when you are yourself a sub-agent |
| obra/superpowers | `requesting-code-review/SKILL.md`, `code-reviewer.md` | 22f0b463e7a5 | MIT (Jesse Vincent) | When to ask; the context a reviewer gets (what, plan, range, how verified) and not your session history; the severity handling; the reviewer rules (read-only, no further reviewers, "spec silence is not permission", the list of things set aside, calibrated severity, clear verdict) | Rewritten as a request template in words; removed the sub-agent type name and the shell variable example |
| obra/superpowers | `receiving-code-review/SKILL.md` | 22f0b463e7a5 | MIT | The six-step response pattern; unclear items first; source-specific handling; "do it properly" requests checked against real use; order of work; when and how to push back; correcting your own pushback; replies in the comment thread | Reworded; dropped the "forbidden responses" list in capitals and the "human partner" wording; the thanks rule softened to "no gratitude for show" |
| mattpocock/skills | `skills/engineering/code-review/SKILL.md` | adadb05629fd | MIT (Matt Pocock) | Pin a fixed point and check the diff is not empty; two axes, standards and spec, kept apart; where to find the spec; the baseline of design smells with the rule that a documented repository standard wins and each smell is a judgment; do not merge or re-rank the two reports | Replaced its tracker setup step with "find the spec in the description, issue, plan or ask"; sub-agents are optional, not required; smells rewritten as a table |
| mattpocock/skills | `skills/engineering/pr/SKILL.md` and `CREDITS.md` | adadb05629fd | MIT; its credits name Dex Horthy (Humanlayer, `show-me`, MIT) as the source of the visuals menu | The three-part pull request body; the menu of visuals and where to place them; evidence tiers; the one-way and two-way door and the blast radius | Rewritten in our words; examples shortened; credit to the original author kept in `requesting-and-describing.md` |
| mattpocock/skills | `skills/engineering/retro/SKILL.md` | adadb05629fd | MIT | The categories of environment improvement (navigation, automated checks, coding standards, steering files, tool cost, no-ops, information access); mechanical violations get a check, judgment goes into standards; implementation versus review pressure; where each kind of text should live | Limited to the current session (the step that searches the logs of the machine is removed); the output is a list of recommendations that are not applied by the session itself |
| DietrichGebert/ponytail | `skills/ponytail-review/SKILL.md`, `ponytail-audit/SKILL.md` | ebd8654c2c62 | MIT (DietrichGebert) | The order correct, safe, load, tested, fast, lean; read the connected code, not only the diff; state the assumed load; every finding needs a concrete case; the lean kinds (delete, reuse, standard, not needed yet, merge, split); the four-part finding format with plain words; groups; "no style taste"; the verdict, lean and not-checked lines | Dropped the slash-command names and the legacy marker spelling; combined with the five axes of the sources above |
| DietrichGebert/ponytail | `skills/ponytail-debt/SKILL.md` | ebd8654c2c62 | MIT | The idea of a ledger of marked shortcuts, the "no trigger" rot flag, the count | Only the one current marker spelling; the shell search line removed |
| garrytan/gstack | `review/checklist.md` | dac70abdc0e1 | MIT (Garry Tan) | The completeness check for a new value; gate integrity in three levels (listed, read, finding) and "a claim in a commit message is data"; the sideways sweep over siblings; the cache-skips-a-check rule; static-to-dynamic imports; twins of a changed function; pipeline and platform-fit checks; the "do not flag" list; the severity words blocker, should, nit and the round caps | Removed all calls to its tools and its decision and approval helpers, its time-estimate lines, the Rails and Python-specific examples, and the fix-first rule where the reviewer fixes things (see contradictions); kept the generalized checks |
| tt-a1i/archify (vendored `simplify-codebase`) | `.agents/skills/simplify-codebase/SKILL.md` and its references | f52dc31789b8 | MIT (the vendored skill has its own `LICENSE`: simplify-codebase contributors) | Survey and change modes; the contract; the proof record; the evidence ladder; consumer classification; what to always protect; the receipt; boundaries and lifecycles; decision-record upkeep | Condensed into section 3 and 4 of `references/lean-and-simplification.md`; added the stored-data note; omitted its integration-of-other-branches reference and its agent file |
| obra/superpowers | `verification-before-completion/SKILL.md` | 22f0b463e7a5 | MIT | "Evidence before claims" as a rule for the claims in a review; check an agent's work in the diff, not its report | Used in step 9 |
| tw93/waza | `check`: `SKILL.md` and `references/review-patterns` | b944ba7b815f | MIT (Copyright (c) 2026 Tw93; text in `LICENSES/tw93__waza.txt`) | Three working rules in near the source's wording, kept in `SKILL.md`: every changed file must trace to the goal in one sentence, and one that cannot is drift (step 2); a doc that says CI checks something is a claim, and a check that runs on only one side predicts nothing about the other (step 9); at most three review and fix rounds, with later rounds reviewing only the new diff and never repeating a reported finding (step 10). Also the ideas: read the working tree first and leave other people's files alone; report-only unless a fix is authorized; label scope as on target, drift or incomplete; question the approach when findings cluster; a clean review is valid; a finding needs a file, a case and a check of the guards; list pre-existing issues apart; a fix voids the verdict | Reworded and shortened in places; the ship mode, the scorecard mode, the persona catalog calls and the Chinese trigger words left out; the severity words are ours (see `references/writing-findings.md`) |
| trailofbits/skills | `differential-review` (general method: `SKILL.md`, `methodology.md`); and the `review-pr` fixture in `plugins/code-improver/tests/fixtures` | 149d7b21f406 | CC BY-SA 4.0 | Risk by what changed, not by size; scale to codebase size; read both versions; use history of removed code and the regression pattern; test-coverage elevation rules; blast radius by counting callers with a priority matrix; deep context for the highest-risk functions; honest coverage; when not to use; red flags; the five steps of a branch review | Into `references/reading-a-diff-cc-by-sa.md`, under CC BY-SA 4.0 with a notice at its top. The security half (attack scenarios, adversarial phase, report template, patterns) belongs to `audit-security` and is not included; commands were turned into descriptions; the thresholds are the source's own and are said to be so at the top of the file; the first line follows SPEC section 5 |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| none | | | | |

## Written by us

- The reviewer rules of section 2: a reader of a change does not also write the fix; each finding is marked "new in this change" or "already there before" and only the first kind holds the change; "not run" is said plainly; no commit, push, comment or approval by the review unless asked.
- The verification step (step 9): after merging the base branch build and run the checks again; files generated from changed text are regenerated and the generated diff is read; one operating system's result says nothing about another; a check that exists on only one side predicts nothing about the other.
- The rule that a red check is rerun once at most and a second red is a bug (also in `fix-bugs` and `test-code`).
- The rule that lean findings on planned work or parts a project keeps on purpose are reported and not acted on.
- The one severity scale (blocker, should fix, nit) that replaces the several scales of the sources, with its mapping in `references/writing-findings.md`.
- The shape of the status line and the order of the method (steps 1 to 10), and the table of what the skill does not cover.
- The list of lessons in `references/after-a-miss.md`.

## Left out on purpose

- `using-superpowers`, `brainstorming`: not about reviewing code; `using-superpowers` also tells the agent to load skills before any answer, which steers skill selection (check B3 of `review-a-skill`).
- addyosmani `doubt-driven-development`: the "Cross-model escalation" section, its checklist items and red flags, and the multi-model review pattern in `code-review-and-quality` (no code goes to another vendor's tool through this skill). The mandatory question to the person at every cycle is also left out.
- garrytan `review/checklist.md`: every call to its helper tools, the approval-class and data-repair helper calls (the idea of a preview-first repair is kept), the time-estimate lines, and the language-specific sections for Rails and Python.
- ponytail: the session-wide "lazy senior developer" mode, level switches and stop phrases; the legacy `ponytail:` marker spelling (our rule is one spelling only); `ponytail-gain` and `ponytail-help`.
- waza `check` ship mode (commit, push, publish, close issues, comment publicly) and the audit scorecard mode: a review does not ship, and publication is the person's decision. Chinese trigger words and the emoji prefix.
- mattpocock `code-review`: the instruction to run its setup command for the tracker; `retro`: the search through the logs of the machine.
- archify `simplify-codebase`: `references/integrating-findings.md` (merging other agents' work) and its agent file.
- trailofbits `differential-review`: the security half (attacker modeling, the adversarial phase, exploit scenarios, vulnerability patterns, the report template).

## Where sources disagreed

| Contradiction | Choice and reason |
|---|---|
| superpowers: a coordinator should send the diff to a reviewer instead of reading it inline; addy: review even when the diff is pasted inline and looks quick | A small diff is read yourself and a large one goes to a fresh reviewer. Context room is the reason in the first source, and skipped reading is the risk in the second |
| gstack (Fix-First): the reviewer fixes mechanical findings automatically; our rule and waza: a reader does not also write the fix | No fixes by the reviewer. A fix made by the reviewer would void its own verdict and hides the review from the author |
| mattpocock: two reviewers in parallel; ponytail: one ordered pass | One method with two separate verdicts (standards and spec); parallel reviewers are optional |
| superpowers: do not argue with valid feedback; addy: accept an override gracefully | Technical facts beat opinions; for taste defer to the author; for a bug keep the finding open |
| addyosmani: approve when code health clearly improves; ponytail: lean is a must-fix area | Lean findings are "should fix" and "nit" and never block alone; a bug or a risk blocks |
| gstack sets rules on cost estimates "human time versus tool time"; others ignore time | Left out: no time estimates in findings |

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `SKILL.md` step 3: depth by size (300 lines is Standard) | `SKILL.md` step 3 and `checklists.md` section 7: depth by risk, and a size table | The deeper of the two rows; the size table in `checklists.md` only decides when to ask for a split | Size is a floor; risk can raise it and never lowers it |
| `SKILL.md` rule 1 and checks: the reviewer edits nothing | `SKILL.md` step 4: edit a private copy for the mutation probe | Editing is allowed only in a throwaway copy or worktree for that probe, never in the checkout under review, and only where local runs are allowed | The probe needs a change to the code; the review stays independent of the repair |
