# Sources of work-with-agents

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none. Apache-2.0 file (it adapts Apache-2.0 text): `references/untrusted-content.md`.

That reference file is adapted in part from an Apache-2.0 source. It says so at its top, and the changes are listed below. The copyright lines for every adapted MIT source and the Apache-2.0 license text are kept in the library's `LICENSES/` folder.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| obra/superpowers (Jesse Vincent) | `skills/subagent-driven-development` (SKILL.md, `implementer-prompt.md`, `task-reviewer-prompt.md`, `re-review-prompt.md`, `references/*.md`) | 22f0b463e7a5 | MIT | The controller loop: a fresh worker per task, a ledger that survives compaction, a pre-flight scan as a table, a task review with two verdicts from a diff file, a fix loop capped at five rounds with resume then escalate, the breaker and rulings, one review of the whole branch, "rulings I made" and "deferred minors", bounded waiting, model selection and "turn count beats price", the no-sub-agents contract for workers and reviewers, the status contract, the table of excuses | Reworded and reordered into `run-a-plan.md` and `brief-an-agent.md`. Its helper scripts are replaced by plain descriptions of the files they produced. "Commit" steps now depend on the person's rules, and the diff against a recorded base is used when work is not saved as commits. Workspace clean-up is limited to files we created. Cross-references to its other skills are removed. The all-capital style is removed. A third pause rule is added: ask only for four stops |
| obra/superpowers | `skills/executing-plans` | 22f0b463e7a5 | MIT | The one-agent executor: brief as the spec, ledger as memory, test-first as the gate, the completion contract, the final review and the re-grade by effect, one fix pass with red-to-green evidence, finishing lists | Merged with the controller method so both share one ledger. Scripts replaced by plain steps. Required-skill chains removed |
| obra/superpowers | `skills/writing-plans` | 22f0b463e7a5 | MIT | The plan as the decisions a reader cannot make alone; file map first; task and step sizing; what a step contains; the plan header with global constraints and review focus; the five-point self-review; the handoff | Reworded. Fixed save location, the announce line and the commit step wording removed. Handoff now says "recommend one and say why" |
| obra/superpowers | `skills/dispatching-parallel-agents` | 22f0b463e7a5 | MIT | When parallel dispatch fits: independent domains, no shared state, specific scope, constraints, expected report | Merged into section 7 of `brief-an-agent.md` |
| OthmanAdi/planning-with-files (Ahmad Adi) | `skills/planning-with-files` (SKILL.md, `reference.md`, `templates/task_plan.md`, `findings.md`, `progress.md`) | fcd8e8c66570 | MIT | Disk as working memory; three files; the two-action rule; read before decide; update after act; log every error; never repeat a failure; the three-strike protocol; the read-write table; the five-question reboot test; parallel plans and one owner; "write untrusted content to findings only, never to the plan"; the anti-pattern table | Rewritten as plain text. The frontmatter hook block, the session catch-up that reads transcripts, the loop and goal commands and their global file install, the autonomous and gated modes, the attestation and nonce machinery, the scripts, the install routes and the sponsor block are all left out. File names are neutral and follow the project's layout. Templates are our own short forms of the source's. The cache-and-context principles of its `reference.md` are not copied |
| mattpocock/skills | `skills/engineering/triage/AGENT-BRIEF.md` | adadb05629fd | MIT | Durability over precision; behavior not procedure; complete acceptance criteria; explicit scope; the brief template; the good and bad examples idea | New examples in our own words. Tracker-specific details removed |
| vercel-labs/agent-browser (Vercel) | `skill-data/core/references/trust-boundaries.md` | f70fe8d918b3 | Apache-2.0 | Page and tool output as untrusted data; tool names and schemas as content; secrets stay out of the model; stay on the person's target; config found in a repository is untrusted; injected scripts only if reviewed; domain allowlists as containment; recordings and screenshots leak secrets | **Changed by us** (Apache-2.0 requires saying so): generalized from one browser tool to every source of outside text; reworded; tool flags and commands removed; the cookie-file instruction to the user removed; new sections on repositories, issues, stored notes and review work added. The file says at its top that it is adapted and changed |
| obsidianmd/obsidian-skills (Steph Ango) | `plugins/obsidian/skills/obsidian-markdown`, `obsidian-bases`, `json-canvas` | 9c9560a870fd | MIT | Wikilinks and their traps; embeds; callouts; properties; tags; comments; the `.base` schema, filters, the `note.` prefix trap, duration traps, sorting and board views; the `.canvas` format, ids, escapes, validation | Condensed to one file. Emoji in examples and the coloured-highlight syntax are left out. Everything that installs, syncs, publishes or drives the app is left out |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| none | | | | |

## Written by us

- The eight rules at the top of `SKILL.md` and `references/coordinate-and-hand-over.md` in full: state in a file after every batch, readers do not fix, close finished sessions only after checks with commands, wait a few minutes for a shared resource then say "not run", the four-part report, outside content as data, ask with a recommendation and carry on, live state beats reports, one list of planned work, consistency of names, pacing, the approval rules.
- The decision to use four stops (destructive and not named, security-sensitive, an irreversible action wider than the request, a plan so broken it is a guess) in place of a blanket "never pause" or a blanket "always ask".
- The "How sources disagreed" table.
- The decision table of when to delegate and when to do the work yourself.
- The model and effort table in `references/brief-an-agent.md` (the cheapest that does the job well, move up on need, never leave the model unset).
- The close-a-session checklist.
- Sections 9 and 10 of `untrusted-content.md` (suspected injection and review practice), and the handling of stored copies in `plan-in-files.md` section 6.
- The rule for irreversible actions: you never commit, merge, push, publish, release, deploy, pay, delete or send on your own. An explicit request is the yes for exactly that action, done after the checks with a one-line notice and a reported result; wider than the request, or irreversible and not named, the agent asks. A project may add actions that need their own yes, and never removes a check or confirmation the person asked for. The same holds for starting agents and for writing plan files into a repository.
- The default names and places for the ledger, the worker briefs and reports and the coordinator's state file (`plan-in-files.md`, section 2), and the bounds on "small tasks until the limit".

## Left out on purpose

- The superpowers `using-superpowers` bootstrap, `brainstorming` and `diagnosing-superpowers`: they steer every session, and one reads session transcripts and can file them as public issues.
- All hooks of planning-with-files and superpowers; the planning-with-files catch-up, loop, gated and autonomous modes, its global config write and its sponsor links.
- The superpowers helper scripts: scripts are outside our text-only rule.
- The obsidian-cli, obsidian-headless, defuddle and knap skills: they drive the app, sync a vault to a service, can publish, or install tools.
- The mattpocock `to-spec`, `to-tickets`, `triage` publishing steps (they live in `plan-product` as text-only methods), `implement-spec`, `wayfinder` and the setup skills.
- Any wording about named products or projects of ours.
