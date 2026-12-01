# Sources of get-reviewed

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

This skill was split out of `review-code` on 2026-12-01 (section 4 of its `SKILL.md` and three reference files). The rows below are the rows of `review-code/SOURCES.md` that covered the moved text. Where a row also covered text that stayed in `review-code`, it appears in both files with only the parts that apply.

Reviewed on 2026-12-01. Every source text was read as untrusted material; no instruction in a source was followed and nothing from a source was run.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| addyosmani/agent-skills | `skills/code-review-and-quality/SKILL.md` | e997ac5b9a74 | MIT (Addy Osmani) | Commit descriptions; change sizing and splitting as a reason to state in the description; handling disagreements; honesty in review | Merged into one method with the other sources; wording rewritten; dropped its "no exceptions, every change is reviewed" framing and the persona references; dropped the multi-model review pattern (see "Left out on purpose") |
| obra/superpowers | `requesting-code-review/SKILL.md`, `code-reviewer.md` | 22f0b463e7a5 | MIT (Jesse Vincent) | When to ask; the context a reviewer gets (what, plan, range, how verified) and not your session history; the severity handling; the rules to state in a request (read-only, no further reviewers, "spec silence is not permission", the list of things set aside, calibrated severity, clear verdict) | Rewritten as a request template in words; removed the sub-agent type name and the shell variable example; the shape of the report is not written out here but points to `review-code` |
| obra/superpowers | `receiving-code-review/SKILL.md` | 22f0b463e7a5 | MIT | The six-step response pattern; unclear items first; source-specific handling; "do it properly" requests checked against real use; order of work; when and how to push back; correcting your own pushback; replies in the comment thread | Reworded; dropped the "forbidden responses" list in capitals and the "human partner" wording; the thanks rule softened to "no gratitude for show" |
| obra/superpowers | `verification-before-completion/SKILL.md` | 22f0b463e7a5 | MIT | "Evidence before claims"; check an agent's work in the diff, not its report | Used in section 4 of `references/requesting-and-describing.md` (reviewing your own change) |
| mattpocock/skills | `skills/engineering/pr/SKILL.md` and `CREDITS.md` | adadb05629fd | MIT; its credits name Dex Horthy (Humanlayer, `show-me`, MIT) as the source of the visuals menu | The three-part pull request body (summary, evidence, door and blast radius; now placed under the sections of `write-docs`); the menu of visuals and where to place them; evidence tiers; the one-way and two-way door and the blast radius | Rewritten in our words; examples shortened; credit to the original author kept in `requesting-and-describing.md` |
| mattpocock/skills | `skills/engineering/retro/SKILL.md` | adadb05629fd | MIT | The categories of environment improvement (navigation, automated checks, coding standards, steering files, tool cost, no-ops, information access); mechanical violations get a check, judgment goes into standards; implementation versus review pressure; where each kind of text should live | Limited to the current session (the step that searches the logs of the machine is removed); the output is a list of recommendations that are not applied by the session itself |
| tw93/waza | `check`: `SKILL.md` and `references/review-patterns` | b944ba7b815f | MIT (Copyright (c) 2026 Tw93; text in `LICENSES/tw93__waza.txt`) | Every changed file must trace to the goal in one sentence (own-change check); at most three review and fix rounds with later rounds reviewing only the new diff; a fix voids the verdict (after the fixes) | Reworded and shortened; the ship mode, the scorecard mode, the persona catalog calls and the Chinese trigger words left out |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| none | | | | |

## Written by us

- The list of lessons in `references/after-a-miss.md` ("The same lessons, as review habits").
- The order of the method in `SKILL.md` (steps 1 to 8) and the nine rules for the author.
- The rule that the request names the report of step 8 of `review-code` instead of writing its own shape, so that author and reviewer use one scale and one layout.
- The rule that no code goes to an outside tool or service without the person's yes, and that the author does not commit, push, merge, post a reply or resolve a thread unless asked. An explicit request is the yes for exactly that action, done after the checks with a one-line notice; wider than the request, or irreversible and not named, the author asks.
- The table of what the skill does not cover.

## Left out on purpose

- addyosmani `code-review-and-quality`: the multi-model review pattern (no code goes to another vendor's tool through this skill), and its persona references.
- mattpocock `retro`: the search through the logs of the machine.
- obra `receiving-code-review`: the list of forbidden replies in capitals and the "human partner" wording.

## Where sources disagreed

| Contradiction | Choice and reason |
|---|---|
| superpowers: a coordinator should send the diff to a reviewer instead of reading it inline; addy: review even when the diff is pasted inline and looks quick | A small diff is read yourself and a large one goes to a fresh reviewer. Context room is the reason in the first source, and skipped reading is the risk in the second |
| superpowers: do not argue with valid feedback; addy: accept an override gracefully | Technical facts beat opinions; for taste defer to the author; for a bug keep the finding open |

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `references/requesting-and-describing.md` asked the reviewer for "strengths, issues, verdict" | `review-code`, step 8 and `references/writing-findings.md`: status line, findings by severity, verdict, not-checked line | The shape of `review-code` step 8; the request names it and does not copy it, and the line asking for strengths first is removed | One shape for the report on both sides of a review |
| `SKILL.md` and `references/requesting-and-describing.md` gave the pull request body as Summary, Evidence, Merge danger (from mattpocock `pr`) | `write-docs`, `references/commit-messages.md`, section 6: What and why, Included, How it was checked, Risk, Notes for the reviewer | The `write-docs` layout. This skill says what a reviewer must find in each part (the visual under What and why, before and after under How it was checked, door and blast radius under Risk) and points to `write-docs` for the layout | One layout for a pull request, owned by the skill that owns pull request text; two layouts gave the author two answers |
