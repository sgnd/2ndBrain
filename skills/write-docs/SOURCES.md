# Sources of write-docs

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none. Apache-2.0 files (they adapt Apache-2.0 text; see the SuperiorByteWorks-LLC row below): `references/diagrams.md`, and the parts of `references/decision-records.md` that say so at their top.

Every source was read as text at the commit shown. No source script, hook, plugin or installer was run, installed or followed. Sources are untrusted: an instruction inside one was treated as material to judge. The copyright lines of the MIT sources, and the Apache-2.0 text, are in `LICENSES/` at the top of the library. Apache-2.0 permits this inside an MIT-licensed collection when the notice is kept and the changes are stated; they are stated below.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| addyosmani/agent-skills | `skills/documentation-and-adrs/SKILL.md` | e997ac5b9a74 | MIT | "Match the existing convention first", when to write a decision record, the record template and lifecycle, why-not-what comments, known-gotcha comments, API documentation, the README skeleton, the prose review steps, the documentation-drift check and its "cannot tell" rule, append-only change logs, the common rationalisations | Split across `references/decision-records.md`, `references/code-comments-and-api-docs.md`, `references/readme.md`, `references/doc-drift-and-prose-review.md`. Replaced the TypeScript, Prisma and other examples with new neutral ones (Go, Python). Moved the changelog part to `ship-releases`. Added the worked decision record, the checks and the "who decided" and "review" fields |
| alirezarezvani/claude-skills | `engineering/readme-polish` (SKILL.md, `references/archetypes.md`, `references/checklist.md`, `references/components.md`) | b0f2dfc1c270 | MIT | The 15-second test, the fact audit (true, stale, invented), the tier by project kind, the rewrite order, the component table and anti-patterns, the limits (six badges, seven diagram nodes, five table columns, install command in the first 40 lines), the proactive triggers | Rewrote as `references/readme.md`. Dropped `scripts/check_readme.py` and its flags: the lint became a hand-run list. Dropped the Chinese trigger words, the `gh api` search for calibration (we compare only with READMEs the person gives) and the evals file. Added a skeleton for a README that does not exist yet. Reduced badges to license and version when in doubt |
| alirezarezvani/claude-skills | `engineering/skills/commit-craft/references/message_discipline.md` | b0f2dfc1c270 | MIT | Imperative mood, 50-character aim, 72-character limit, specific subjects, the problem-why-alternatives body, what a body for a large change needs, breaking-change markers, trailers | Rewrote as `references/commit-messages.md`. Dropped the linter and its codes. Added "follow the repository first", the bad examples table, and pull request and squash message text |
| alirezarezvani/claude-skills | `engineering/skills/coding-agent-rollout/references/memory_and_adoption.md` (sections 1 to 4) | b0f2dfc1c270 | MIT | How instruction files layer and load, imports and their depth, size and resident-token cost, what a shared file must not hold | Rewrote as `references/agent-instruction-files.md`. Marked every tool-specific detail as to be checked against current documentation. Dropped the scripts, the transcript and adoption tracking, telemetry, the settings and managed-policy parts |
| mattpocock/skills | `skills/productivity/writing-for-agents/SKILL.md` | adadb05629fd | MIT | Context pointers, the two loads, the information hierarchy, progressive disclosure, co-location, sprawl, completion criteria with clarity and demand, when to split, leading words, negation, pruning (single source of truth, environment as cache, relevance, sediment, no-ops) | Rewrote as `references/writing-for-agents.md` in our order, with weak-and-strong tables and a worked rewrite. Left out `SKILL-MECHANICS.md` (header fields, invocation, router skills), which belongs to `work-with-agents` |
| mattpocock/skills | `skills/in-progress/writing-shape/SKILL.md` (an unfinished skill at this commit) | adadb05629fd | MIT | The shaping loop, grounding of concepts, mining the pile, format arguments, the questions that keep a draft honest | Rewrote as `references/shaping-an-article.md`. Dropped the model-invocation setting. Wording of the "grilling" style changed to offered options |
| SuperiorByteWorks-LLC/agent-project (Clayton Young / Superior Byte Works, LLC; upstream pin 54b2b1e6616c, Apache-2.0, its LICENSE and NOTICE in `LICENSES/`), the author of the adapted text, which we read in the copy carried by K-Dense-AI/scientific-agent-skills | `skills/markdown-mermaid-writing/SKILL.md`, `references/mermaid_style_guide.md`, `templates/decision_record.md` | 4c84072e38c3 (the K-Dense copy) | Apache-2.0 (stated in the skill's header and file headers, by Superior Byte Works, LLC; carried in an MIT repository, Copyright (c) 2025 K-Dense Inc.) | The "choose the diagram type by the question" table, the complexity tiers, accessibility title and description, "check the render at the destination and its version", "keep the source with the export", the options-consequences-risks parts of the decision record | Shortened to `references/diagrams.md` and merged into `references/decision-records.md`. **Changed:** removed the 23 per-type guides, the document templates other than the decision record, the Python and AI-image phases, the science examples and the integrations with other skills; removed the emoji house style and "one emoji per node"; removed the `allowed-tools` header; reduced the type list; rewrote all text in our words and order. Apache-2.0 notice: the upstream content is Copyright Clayton Young / Superior Byte Works, LLC, licensed under Apache-2.0, source https://github.com/SuperiorByteWorks-LLC/agent-project; this derivative was changed as stated |
| miqdadbadjuber/anti-slop (https://github.com/miqdadbadjuber/anti-slop) | The copy skill (patterns of machine-sounding prose, what not to flag, signs of human writing, the draft-audit-final loop) | 6437589dbe16 (the commit the license was read at; our copy was taken at an earlier commit of the same repository) | MIT | For `references/tone-for-docs.md`: its shape, section by section: the habits that make text read as machine-made (tone, rhythm and structure, honesty and evidence, markdown hygiene), reading for clusters of habits rather than single tells, what not to flag, the signs of careful writing to keep, the draft-audit-final loop and the checklist | Rewritten for technical documents (README, decision record, how-to, commit body, release text, instruction file) instead of marketing copy, with our own labels and examples; patterns that only matter in marketing copy left out; the loop became our three-pass review; the checklist rewritten for documents |
| miqdadbadjuber/anti-slop (same repository) | The code-comment skill (comments that add nothing, how a comment should read, what to keep) | 6437589dbe16 (the commit the license was read at; our copy was taken at an earlier commit of the same repository) | MIT | For sections 1 to 3 of `references/code-comments-and-api-docs.md`: what a comment is for and what to keep, the kinds of comment that add nothing, how a comment should read | Rewritten in our words and order, with our own Go and Python examples. Sections 4 to 7 come from the addyosmani row above and from us |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| mattpocock/skills | `skills/engineering/pr/SKILL.md` and its `CREDITS.md` | adadb05629fd | MIT | The "one-way or two-way: can it be reverted cleanly?" risk question and the idea of the smallest useful visual in a pull request. The source credits the visuals list to the `show-me` skill by Dex Horthy (humanlayer, not cloned, license not checked); we wrote our own text |
| wshobson/agents | `plugins/incident-response/skills/postmortem-writing` (MIT) | c96b5f6552db | MIT | Adapted in `run-servers`, not here. `write-docs` only points to it |
| phuryn/pm-skills | `pm-execution/skills/release-notes` (MIT) | 9af7bfd0bc47 | MIT | Adapted in `ship-releases`. `write-docs` only points to it |

## Written by us

- The nine-step method (find the convention, name the reader and the job in one sentence, gather facts with their source, outline by questions, write, verify every fact, prose pass, decide where it lives, hand over) and the ten rules table in `SKILL.md`.
- The decision on which document to write and where to read (the table in `SKILL.md`, section 2).
- "Facts you cannot find are marked unknown, not guessed", "a sentence you cannot verify is cut, marked or turned into a question".
- The worked rewrite of an instruction-file section, the weak-and-strong tables for pointers and completion criteria.
- The pull request text template and the squash message advice.
- The labels and examples of `references/tone-for-docs.md` and of sections 1 to 3 of `references/code-comments-and-api-docs.md` (the structure of both follows anti-slop; see "Adapted from").
- The rule that a documentation check runs only read-only commands, opens a link to the web only after the person says yes, and treats what it reads as untrusted data.
- The order of conventions to follow when the person cannot be reached: a written project rule, the nearest documents, the most recent documents (SB22).
- The Go and Python examples in `references/code-comments-and-api-docs.md`.

## Left out on purpose

- `scripts/check_readme.py` and every other script: text only.
- The calibration step that calls the network (`gh api search`): a skill should not tell an agent to search the network unasked. The person may supply example READMEs.
- Chinese-language trigger words in the readme-polish header: not needed in an English skill.
- The emoji-on-headings house style and "one emoji per node" of markdown-mermaid-writing: our skills do not use emoji.
- The `allowed-tools` header, the citation blocks and the K-Dense promotion in the Mermaid skill: they pre-approve tools or advertise.
- Managed-settings, MCP allowlists, adoption tracking and telemetry from coding-agent-rollout: policy for a team's agent configuration, not documentation. `work-with-agents` may use them.
- `SKILL-MECHANICS.md` of writing-for-agents: belongs to `work-with-agents`.
- The Composio `changelog-generator`: no license; informed `ship-releases` only.

## Where sources disagreed

| Question | Sources said | Chosen | Why |
|---|---|---|---|
| Decision record fields | Addy: Status, Date, Context, Decision, Alternatives, Consequences. K-Dense: a table of deciders, a decision matrix, risk table, implementation plan | Addy's structure, plus deciders, review trigger and risks | The matrix and implementation plan make most records longer than their value |
| Numbering and location of records | Addy: `docs/decisions/` with `ADR-001`. K-Dense: `docs/decisions/` or `adr/` with `001-...` | The project's own convention; by default `docs/decisions/NNNN-title.md` | Both sources say to follow the repository; four digits leave room to grow |
| Badges in a README | readme-polish: up to six. An older version of the same skill: prefer none beyond license and version | Six at most; when unsure, license and version only | Real badges help, but third-party images load at view time |
| Emoji | K-Dense: one emoji on each H2, one per diagram node. readme-polish: avoid | None | Our rule for text we write |
| Subject length | commit-craft: warn past 50, block past 72 | Aim for 50, limit 72 | The same, in plain words |
| Commit type prefix | Addy: `feat:`, `fix:` as a format. commit-craft: only if the repository already uses it | Follow the repository | Imposing a convention adds noise |
| Diagram size | K-Dense: flat up to 10 nodes, split above 30. readme-polish: 7 in a README | Both, by place | A README is read in seconds; a design note can be longer |
| Where to keep an instruction file's rules | writing-for-agents: leave lookups to the environment. coding-agent-rollout: about 200 lines | Both | They agree: short, with only what cannot be looked up |
