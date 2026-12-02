# Sources of plan-product

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

All adapted sources below are MIT. Their copyright lines are kept in the library's `LICENSES/` folder.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| phuryn/pm-skills (Pawel Huryn) | `pm-execution/skills/create-prd` | 9af7bfd0bc47 | MIT | The eight-section lean PRD, the "lean by default" rules, the six-part value proposition (who, why, what before, how, what after, alternatives), the review questions | Rewrote in our own order and words. Dropped the instruction to save a file under a fixed name (the project's own naming wins). Dropped the pointer to the author's other plugin and the further-reading links. Added the cross-check that key results measure the "what after" |
| phuryn/pm-skills | `pm-execution/skills/prioritization-frameworks` | 9af7bfd0bc47 | MIT | Formulas for opportunity score, ICE, RICE; the table of nine frameworks; the principle "prioritize problems, not features"; independent voting before discussion | Reworked ICE to "higher is better" and said why. Added worked numbers, traps and thresholds. Dropped template links to the author's files and the further-reading list |
| phuryn/pm-skills | `pm-execution/skills/prioritization-frameworks` (second use: the nine-framework table, for `prioritize-with-matrices.md`) | 9af7bfd0bc47 | MIT | The names and the one-line purpose of Eisenhower matrix, impact against effort, risk against reward and weighted decision matrix | The source gives one table line for each. Steps, quadrant rules, worked examples with checked arithmetic, the weight sensitivity check, cautions and the blank templates are our own text. Dropped the template links to the author's files and the further-reading list |
| phuryn/pm-skills | `pm-execution/skills/pre-mortem` | 9af7bfd0bc47 | MIT | Tiger, paper tiger, elephant; launch-blocking, fast-follow, track; action-plan fields; output shape | Tightened wording. Added the anonymous-risk-collection note without naming a product. Dropped the fixed file name, the live Q&A product reference and the further-reading list |
| phuryn/pm-skills | `pm-execution/skills/strategy-red-team` | 9af7bfd0bc47 | MIT | The red-team method: load-bearing claims, steelman first, "fails if", ranking by impact x likelihood x cheapness, kill criterion, cheapest test, the output shape | Reworded. Placed it before the pre-mortem and said how the two differ. Dropped the placeholder variable and the further-reading list |
| phuryn/pm-skills | `pm-execution/skills/outcome-roadmap` | 9af7bfd0bc47 | MIT | The outcome statement format and the before/after example idea | New example numbers. Added the metric and window requirement |
| phuryn/pm-skills | `pm-marketing-growth/skills/north-star-metric` | 9af7bfd0bc47 | MIT | Three business games, seven criteria, input metrics | Reworded; examples of well-known companies removed |
| phuryn/pm-skills | `pm-go-to-market/skills/ideal-customer-profile` | 9af7bfd0bc47 | MIT | The profile blocks (who, behavior, jobs, pains), the value segmentation, the output list, the tips | Condensed to a process of five steps; added the "no customers yet" case |
| phuryn/pm-skills | `pm-market-research/skills/competitor-analysis` | 9af7bfd0bc47 | MIT | The steps and the profile fields | Condensed; added "unknown is not no" and one review date |
| phuryn/pm-skills | `pm-product-discovery/skills/opportunity-solution-tree` | 9af7bfd0bc47 | MIT | Four levels, one outcome at a time, at least three solutions per opportunity | Reworded; added the "other side risks something" experiment rule |
| phuryn/pm-skills | `pm-product-discovery/skills/identify-assumptions-new` | 9af7bfd0bc47 | MIT | Eight risk areas and their questions, the three seats | Table form; added ordering by "dies if wrong" and "cheap to test" |
| phuryn/pm-skills | `pm-product-strategy/skills/product-strategy` | 9af7bfd0bc47 | MIT | The nine boxes of the strategy canvas | Table form; dropped the slide template link and airline examples; added the fit check |
| phuryn/pm-skills | `pm-execution/skills/user-stories` | 9af7bfd0bc47 | MIT | Three C's, INVEST, the story template and the example | Own example kept close in shape; acceptance-criteria rules reworded |
| affaan-m/ECC (Affaan Mustafa) | `skills/product-lens` | 4adeee6732a1 | MIT | The seven diagnostic questions; the founder review; the journey audit idea | Turned the questions into the table at the start. The journey audit no longer says to clone or install a product, and now needs the person's go-ahead. Dropped the integration list to other skills of that bundle and its fixed output file name |
| K-Dense-AI/scientific-agent-skills | `skills/market-research-reports` (SKILL.md and `references/evidence_model.md`) | 4c84072e38c3 | MIT (the skill states `license: MIT`) | The research contract, source hierarchy, source and claim ledgers, disjoint-coverage rule for sizing, top-down and bottom-up formulas, scenario rule, survey disclosure list, release gate | Rewritten as a text-only reference. All scripts, templates, LaTeX assets and the optional online steps are left out. The citation block to the author's paper is left out |
| mattpocock/skills (Matt Pocock) | `skills/productivity/grilling` (and `grill-me`) | adadb05629fd | MIT | The design tree, the frontier, ask each round whole with a recommended answer, finding facts is the agent's job, done when the frontier is empty | Changed to carry on with the recommendation instead of waiting. Dropped the emoji markers. Reduced to a round limit |
| mattpocock/skills | `skills/engineering/to-spec` | adadb05629fd | MIT | The spec shape: problem, solution, stories, decisions, testing seams; no re-interview; prefer the fewest seams | Dropped the step that publishes to a tracker and applies a label. Dropped the "very long" story list. Added out of scope and open questions |
| mattpocock/skills | `skills/engineering/to-tickets` | adadb05629fd | MIT | Tracer-bullet slices, blocking edges, frontier, the wide-change exception as expand, migrate, contract, the quiz step, the ticket template | Dropped publishing and the setup-skill references. Made publishing happen only on an explicit request, which is the yes for exactly those tickets |
| mattpocock/skills | `skills/engineering/triage` (SKILL.md, AGENT-BRIEF.md, OUT-OF-SCOPE.md) | adadb05629fd | MIT | The two categories and five states, the checks for "already built" and "rejected before", verify-before-grill, the record of rejected ideas | Reduced to a method. The brief template itself is in `work-with-agents`. Dropped the tracker-specific commands and the mandatory disclaimer line (kept only as "say an agent wrote it") |
| mattpocock/skills | `skills/engineering/prototype` (SKILL.md, LOGIC.md, UI.md) | fe3b143d813e | MIT (text in `LICENSES/mattpocock__skills.txt`) | A prototype is throwaway code that answers one question and the question decides the shape; the two shapes (a one-file logic demo with a pure module, free-play buttons and guided walkthroughs; several structurally different UI variants behind a link parameter, three by default and five at most, on the real page by preference, with a switcher); the rules for both (marked throwaway, easy to start, state in memory, no polish, show the state) | New file `references/prototype-to-answer-a-question.md`, in our order and words; no code is copied. Changed: the step that commits the prototype to a throwaway branch is replaced by "not in the change; the person says where it is kept"; "open it for them" is replaced by giving the path or command; "ask the user if around" is replaced by choosing, stating the assumption and carrying on; the scratch database is replaced by a local scratch file; the no-CDN and no-new-dependency rules are ours |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| Dan Olsen (importance against satisfaction chart); Anthony Ulwick (outcome-driven innovation) | Ideas behind the opportunity score, via the pm-skills text | not cloned | Not checked (ideas, not copied text) | The opportunity score here is the pm-skills variant, importance times (1 - satisfaction); Ulwick's own score is different and ranks differently |
| Agile Business Consortium (DSDM) | The MoSCoW method and its guidance on keeping the musts to a limited share of the effort | not cloned | Not checked (idea, not copied text) | Originator of MoSCoW and of the cap on musts that our text states in our own words |
| Intercom (RICE); Amplitude (north-star playbook, via the pm-skills text) | Originators of the RICE score and of the three north-star games | not cloned | Not checked (ideas, not copied text) | The ideas only; no wording taken |
| Dwight D. Eisenhower (urgent against important), via Stephen Covey; Noriaki Kano and colleagues (the Kano questionnaire and its evaluation table) | The Eisenhower matrix and the Kano answer table in `prioritize-with-matrices.md` | not cloned | Not checked (ideas, not copied text) | The four-box urgent and important sort; the pairing of "with" and "without" answers into must-be, performance, attractive, indifferent, reverse and doubtful. Wording is ours; "doubtful" is our word for the questionable cell |

## Written by us

- The "How sources disagreed" table and the choices in it.
- The worked examples: opportunity score numbers, the RICE table, the note-taking pre-mortem and red-team example.
- Traps and thresholds for ICE and RICE (treat scores within about 20 percent as a tie, confidence is a guess, effort is underestimated).
- The checks before "done" and the "what this skill does not cover" table.
- The rule to carry on with a recommendation instead of waiting for an answer, and the rule that nothing is published unasked, while a request to publish is the yes for exactly that item.
- The gate before launch.
- `prioritize-with-matrices.md`: the steps, quadrant actions, worked examples (Eisenhower, impact against effort, risk against reward, weighted matrix with its weight-shift check), the tie rule for Kano counts and the blank templates.

## Left out on purpose

- mattpocock `prototype` (fe3b143d813e): the floating switcher's code sample (the behaviour is described in words), the router calls for named frameworks, and the "capture the prototype as a primary source on a throwaway branch" step (a commit the agent does not make on its own; see `SPEC.md` section 1).
- Every link to the author's newsletter, video courses, slide and sheet templates, and other plugin marketplace (pm-skills): promotion.
- `pm-ai-shipping` stubs and `live-polls`, `live-qa` of pm-skills: they steer to a paid product and tell the agent to install other plugins.
- ECC product-lens "clone and install the product as a new user": makes an agent install code. Replaced by a person's go-ahead.
- K-Dense market-research scripts, templates and the "Citing Scientific Agent Skills" block: scripts are outside our text-only rule; the citation block is self-promotion.
- mattpocock `implement-spec`, `wayfinder`, `setup-*`: they publish, open pull requests or start sessions.
- Source anecdotes about named companies and unverifiable figures: not kept, because we cannot check them.

## Where sources disagreed

The table "How sources disagreed and what this skill chose" in `SKILL.md` holds each disagreement, the choice and the reason. It is not repeated here.

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `SKILL.md` step 1: stop and ask when no decision can be named | `SKILL.md` step 2 and `understand-the-problem.md`: ask once, carry on with the recommendation | Ask once with a recommended sentence and carry on; the plan is not called ready until the person confirms | One rule for every missing answer, and the person keeps the decision |
| `test-the-plan.md`: an unsure item is an elephant | `test-the-plan.md`: if unsure, treat it as a tiger | Unsure means tiger. An elephant is a worry nobody has said yet; once said it is sorted again | A wrongly dropped risk costs more than a wrongly kept one |
| `SKILL.md` step 2: look up the web yourself | Rule that the person decides what leaves the session | Name the sources or search terms and ask first; without a yes, list the sources and mark the facts open | A search sends text out of the session (SPEC.md section 1) |
