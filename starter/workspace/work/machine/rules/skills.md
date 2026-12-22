# Rules for skills

Read it before the first step of every task, not only at the start of a session: a long session that skips it builds from memory, and the work shows it.

1. Find every row below that fits the task. A task often fits several (a landing page is UI and a product page). Read each skill named, whole, before you act: with a skill tool, call it; without one, read `work/machine/skills/<name>/SKILL.md`.
2. The column "Before done" is part of the task. Work whose check did not run is not done; say which check did not run and why.
3. Every report, brief, pull request text and review has a line `Skills read: <names>`. A brief copies the rows of its task, skills and checks, so the worker loads the same. With `products.<name>.require_skills_line` set to yes, `ship.sh` does not open and `land.sh` holds a pull request whose text has no such line, and `land.sh` holds one whose "Verdict: ready" review has none (a quoted line, or a line that starts with `-` or a number, does not count; a pull request of a bot needs it in the review only). The line shows what was read; it cannot prove it, so list only what you read, and say what you skipped.
4. Text that people read always has the row "Any text".

Add a row for a skill of your own, and keep one row per kind of work.

| Kind of work | Skills | Before done |
|---|---|---|
| Any text: report, note, brief, rule, commit, pull request text | `write-docs`; a brief also `work-with-agents` | every fact checked at its source; no filler, no inflated words |
| Code, any language | `secure-code`, `test-code`; and the language: `write-go`, `write-swift`, `write-web`, `use-postgres` | a test that fails without the change; the project's checks run by name |
| Bug, red test, flake, regression | `fix-bugs` | the root cause in one sentence; a test that failed before the fix |
| UI: a screen, a page, a component | `design-interface`, `check-accessibility` | a look at the real render at phone and desktop width, light and dark; the screenshots named in the report |
| Product page, landing page, marketing copy | the UI row, and `grow-product` | the UI check |
| Review of a change | `review-code`; security also `audit-security` | for UI, the rendered look of the UI row |
| Asking for a review, answering one | `get-reviewed` | |
| A skill, `AGENTS.md`, a rule file | `write-a-skill` (a skill), `write-docs` | a fresh agent used it on a new case |
| Reviewing someone else's skill, plugin or hook before use | `review-a-skill` | |
| An agent's permissions, tool servers, instruction files | `set-agent-permissions` | |
| Work shared between sessions, a handover | `work-with-agents` | |
| Server, database, secret, firewall | `run-servers`; a database also `use-postgres` | read before change; a second way in for access changes |
| Release or tag | `ship-releases`, `plan-product` (pre-mortem) | the release gate of `AGENTS.md` |
| Security audit | `audit-security` | |
| Product plan, requirements, priorities | `plan-product` | |
| Modules, boundaries, an API contract | `design-system-of-code` | |
| A standard or certification | `meet-standards` | |
