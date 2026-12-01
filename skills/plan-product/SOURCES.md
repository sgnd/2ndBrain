# Sources of plan-product

License of this skill: MIT

Parts adapted from Apache-2.0 or other licenses: none. All adapted sources below are MIT. The copyright lines for the MIT sources are kept in the library's `LICENSES/` folder.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| phuryn/pm-skills (Pawel Huryn) | `pm-execution/skills/create-prd` | 9af7bfd0bc47fdad43c2eaa7a43cd13918e7aaef | MIT | The eight-section lean PRD, the "lean by default" rules, the six-part value proposition (who, why, what before, how, what after, alternatives), the review questions | Rewrote in our own order and words. Dropped the instruction to save a file under a fixed name (the project's own naming wins). Dropped the pointer to the author's other plugin and the further-reading links. Added the cross-check that key results measure the "what after" |
| phuryn/pm-skills | `pm-execution/skills/prioritization-frameworks` | 9af7bfd0 | MIT | Formulas for opportunity score, ICE, RICE; the table of nine frameworks; the principle "prioritize problems, not features"; independent voting before discussion | Reworked ICE to "higher is better" and said why. Added worked numbers, traps and thresholds. Dropped template links to the author's files and the further-reading list |
| phuryn/pm-skills | `pm-execution/skills/pre-mortem` | 9af7bfd0 | MIT | Tiger, paper tiger, elephant; launch-blocking, fast-follow, track; action-plan fields; output shape | Tightened wording. Added the anonymous-risk-collection note without naming a product. Dropped the fixed file name, the live Q&A product reference and the further-reading list |
| phuryn/pm-skills | `pm-execution/skills/strategy-red-team` | 9af7bfd0 | MIT | The red-team method: load-bearing claims, steelman first, "fails if", ranking by impact x likelihood x cheapness, kill criterion, cheapest test, the output shape | Reworded. Placed it before the pre-mortem and said how the two differ. Dropped the placeholder variable and the further-reading list |
| phuryn/pm-skills | `pm-execution/skills/outcome-roadmap` | 9af7bfd0 | MIT | The outcome statement format and the before/after example idea | New example numbers. Added the metric and window requirement |
| phuryn/pm-skills | `pm-marketing-growth/skills/north-star-metric` | 9af7bfd0 | MIT | Three business games, seven criteria, input metrics | Reworded; examples of well-known companies removed |
| phuryn/pm-skills | `pm-go-to-market/skills/ideal-customer-profile` | 9af7bfd0 | MIT | The profile blocks (who, behavior, jobs, pains), the value segmentation, the output list, the tips | Condensed to a process of five steps; added the "no customers yet" case |
| phuryn/pm-skills | `pm-market-research/skills/competitor-analysis` | 9af7bfd0 | MIT | The steps and the profile fields | Condensed; added "unknown is not no" and one review date |
| phuryn/pm-skills | `pm-product-discovery/skills/opportunity-solution-tree` | 9af7bfd0 | MIT | Four levels, one outcome at a time, at least three solutions per opportunity | Reworded; added the "other side risks something" experiment rule |
| phuryn/pm-skills | `pm-product-discovery/skills/identify-assumptions-new` | 9af7bfd0 | MIT | Eight risk areas and their questions, the three seats | Table form; added ordering by "dies if wrong" and "cheap to test" |
| phuryn/pm-skills | `pm-product-strategy/skills/product-strategy` | 9af7bfd0 | MIT | The nine boxes of the strategy canvas | Table form; dropped the slide template link and airline examples; added the fit check |
| phuryn/pm-skills | `pm-execution/skills/user-stories` | 9af7bfd0 | MIT | Three C's, INVEST, the story template and the example | Own example kept close in shape; acceptance-criteria rules reworded |
| affaan-m/ECC (Affaan Mustafa) | `skills/product-lens` | 4adeee6732a12d1540f49a4d50a38ce8c97f9a53 | MIT | The seven diagnostic questions; the founder review; the journey audit idea | Turned the questions into the table at the start. The journey audit no longer says to clone or install a product, and now needs the person's go-ahead. Dropped the integration list to other skills of that bundle and its fixed output file name |
| K-Dense-AI/scientific-agent-skills | `skills/market-research-reports` (SKILL.md and `references/evidence_model.md`) | 4c84072e38c381581b8217a314211d24cc20a4d3 | MIT (the skill states `license: MIT`) | The research contract, source hierarchy, source and claim ledgers, disjoint-coverage rule for sizing, top-down and bottom-up formulas, scenario rule, survey disclosure list, release gate | Rewritten as a text-only reference. All scripts, templates, LaTeX assets and the optional online steps are left out. The citation block to the author's paper is left out |
| mattpocock/skills (Matt Pocock) | `skills/productivity/grilling` (and `grill-me`) | adadb05629fd2a12717e1db6b4aa698116b6c3c9 | MIT | The design tree, the frontier, ask each round whole with a recommended answer, finding facts is the agent's job, done when the frontier is empty | Changed to carry on with the recommendation instead of waiting. Dropped the emoji markers. Reduced to a round limit |
| mattpocock/skills | `skills/engineering/to-spec` | adadb056 | MIT | The spec shape: problem, solution, stories, decisions, testing seams; no re-interview; prefer the fewest seams | Dropped the step that publishes to a tracker and applies a label. Dropped the "very long" story list. Added out of scope and open questions |
| mattpocock/skills | `skills/engineering/to-tickets` | adadb056 | MIT | Tracer-bullet slices, blocking edges, frontier, the wide-change exception as expand, migrate, contract, the quiz step, the ticket template | Dropped publishing and the setup-skill references. Made publishing an explicit person-decides step |
| mattpocock/skills | `skills/engineering/triage` (SKILL.md, AGENT-BRIEF.md, OUT-OF-SCOPE.md) | adadb056 | MIT | The two categories and five states, the checks for "already built" and "rejected before", verify-before-grill, the record of rejected ideas | Reduced to a method. The brief template itself is in `work-with-agents`. Dropped the tracker-specific commands and the mandatory disclaimer line (kept only as "say an agent wrote it") |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| Our current copies of `create-prd`, `prioritization-frameworks`, `pre-mortem` | Library-internal copies of the phuryn text | n/a (same text as phuryn at 9af7bfd0) | MIT | Confirmed there is nothing in them beyond the source |

## Written by us

- The "How sources disagreed" table and the choices in it.
- The worked examples: opportunity score numbers, the RICE table, the note-taking pre-mortem and red-team example.
- Traps and thresholds for ICE and RICE (treat scores within about 20 percent as a tie, confidence is a guess, effort is underestimated), and the MoSCoW cap of about 60 percent musts.
- The checks before "done" and the "what this skill does not cover" table.
- The rule to carry on with a recommendation instead of waiting for an answer, and the rule that the person decides what is published.
- The gate before launch.

## Left out on purpose

- Every link to the author's newsletter, video courses, slide and sheet templates, and other plugin marketplace (pm-skills): promotion.
- `pm-ai-shipping` stubs and `live-polls`, `live-qa` of pm-skills: they steer to a paid product and tell the agent to install other plugins.
- ECC product-lens "clone and install the product as a new user": makes an agent install code. Replaced by a person's go-ahead.
- K-Dense market-research scripts, templates and the "Citing Scientific Agent Skills" block: scripts are outside our text-only rule; the citation block is self-promotion.
- mattpocock `implement-spec`, `wayfinder`, `setup-*`: they publish, open pull requests or start sessions.
- Source anecdotes about named companies and unverifiable figures: not kept, because we cannot check them.
