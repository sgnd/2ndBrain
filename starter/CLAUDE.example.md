# CLAUDE.md

Personal rules for Claude Code in every project of {{org.short_name}}. Fill in `ORGANIZATION.md` first, then run
`sh {{org.kit_dir}}/tools/fill-template.sh CLAUDE.example.md CLAUDE.md` and put the result at `~/.claude/CLAUDE.md`. For another agent, use
the same text under the file name that agent reads. A project's own `AGENTS.md` adds to this file and wins
where they differ.

## Before you start

- Read the project's `AGENTS.md` and follow its start order (section "Any assistant starts here"): the rules, `work/now.md`, the front page of the project. Search the list of planned work for the row you need; do not read it whole.
- Load the skills that fit the work before you write code: fixing a bug, reviewing a change, building
  something new, writing docs, touching secrets. A skill is a text; follow it.

## Working rules

- Do not wait idle. While something runs, do the next independent step.
- Send a question to the person with your recommendation, then carry on with the recommendation. Write the
  assumption where the work is tracked. This is not a yes for anything on the ask-first list of the project's
  `AGENTS.md` (a major release, deleting data, a setting, money): for those, do nothing until the person says yes.
- Plan in files, keep one list of planned work, and update both after every batch of work.
- Commit as {{org.author}} only. Stage by path. Never `git commit -a`, never `git stash` in a shared worktree.
- Push, merge and release only when asked, and only after the checks pass. Never force push, never skip a
  check, never merge with an admin override.
- A review verdict is posted on the pull request, by a reader who did not write the change.
- Never print or log a secret. Never put private names in a public repository.
- Report as: what changed, what is open, what is needed from the person.

## Models

Pick the cheapest model and the lowest effort that do the job. The table is in the project's `AGENTS.md`.
No model name is a requirement of these rules.

## Before your context runs out

Write the handover file first (`<group>/<owner>/handover/YYYY-MM-DD-<name>-handover.md` in {{org.notes_dir}}; `personal/handover/...` in `personal`, which has no owner folder; `handover/...` in the notes folder of a single product), then keep to
small tasks until the limit.
