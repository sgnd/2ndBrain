# Adopt the starter kit

Reader: a person who has cloned, forked or downloaded 2ndbrain and wants the kit in `starter/` to run their
own plan-to-release chain. About 30 minutes for the first product. What the kit is: [starter/README.md](../starter/README.md).

## Before you start

| You need | Why |
|---|---|
| `git`, `awk`, `sed`, a POSIX shell | the tools use nothing else |
| `gh`, logged in, for the repository you manage | issues, pull requests, reviews, merges and releases go through it |
| One repository on GitHub per product | the tools find the product from the repository's `origin` address |
| A folder for your notes, outside the repository or inside a private one | the list of planned work, plans, handovers, minutes |

## Step by step

1. **Get the kit.** Clone it, or fork it and clone your fork. The kit never needs to be copied into your
   product repository; you call its tools by path.
   ```sh
   git clone https://github.com/sgnd/2ndbrain.git
   ```
2. **Fill in your organization file.** Copy `starter/ORGANIZATION.example.md` to
   `~/.config/2ndbrain/ORGANIZATION.md` (or to the top of a repository you work in). Replace every sample value.
   This is the only file with data about you. It is git-ignored in this repository; add the name
   `ORGANIZATION.md` to the `.gitignore` of every other repository too.
3. **Make your notes folder.** Copy `starter/notes/` to the folder `org.notes_dir` names. Keep
   `gaps.md`; delete the example row when you add your first real one. Point `products.<name>.list` at it.
4. **Check the kit on your machine.**
   ```sh
   sh 2ndbrain/starter/tools/tests/walk.test.sh
   sh 2ndbrain/starter/tools/tests/tools.test.sh
   sh 2ndbrain/starter/tools/check-kit.sh
   ```
   The first two end with "as expected, 0 not". The third ends with "0 hits". None of them calls the real GitHub.
5. **Write your agent rules.** From `starter/`:
   ```sh
   sh tools/fill-template.sh AGENTS.example.md /path/to/your/repo/AGENTS.md
   sh tools/fill-template.sh CLAUDE.example.md ~/.claude/CLAUDE.md
   ```
   The tool stops and names the key if your organization file lacks a value. It never overwrites a file.
   Then fill in the model table in `AGENTS.md` for the tools you use.
6. **Put the privacy gate in your CI.** In each public repository, run `check-private.sh` on every pull
   request. Keep your private words in the repository secret `PRIVATE_WORDS_TEXT` (one pattern per line), so
   the words themselves are never in a file:
   ```yaml
   - name: Privacy gate
     run: sh path/to/2ndbrain/starter/tools/check-private.sh
     env:
       PRIVATE_WORDS_TEXT: ${{ secrets.PRIVATE_WORDS_TEXT }}
   ```
   CI has no `ORGANIZATION.md`, so the gate reads the example words plus your secret. Pin every action by its
   full commit SHA, as this repository's own workflow does.
7. **Walk your first change.** In your product repository:
   ```sh
   sh 2ndbrain/starter/tools/add-row.sh "What is missing"          # prints the new ID
   sh 2ndbrain/starter/tools/issue-for-row.sh AP01                 # optional
   sh 2ndbrain/starter/tools/start-branch.sh AP01 feat my-change
   # ... work and commit in the new worktree ...
   sh 2ndbrain/starter/tools/check-commits.sh
   sh 2ndbrain/starter/tools/ship.sh "area: what changed" body.md   # body.md has the line "Row: AP01"
   sh 2ndbrain/starter/tools/post-review.sh <PR> review.md          # review.md starts "Verdict: ready"
   sh 2ndbrain/starter/tools/land.sh <PR> <full head sha>
   sh 2ndbrain/starter/tools/sync-check.sh
   ```
   Add `--dry-run` to any step that changes something to see what it would do.
8. **Release.** Write notes with a line `Rollback: <how to undo this release>`, then
   `sh 2ndbrain/starter/tools/release.sh v0.1.0 notes.md`. The tool refuses a red or unfinished CI run on main,
   a version below the newest tag and, for v1.0.0 and up, a missing yes (`KIT_MAJOR_YES=yes`).
9. **Keep it in step.** Run `sync-check.sh` after every merge and before every release, and fix each line it
   prints. Rows you had before you adopted the kit: set `products.<name>.since_pr` to the last pull request
   number from before, so old pull requests are not asked for a row.

## What is yours and what is the kit's

| Yours, never in the kit's repository | The kit's, taken from a clone |
|---|---|
| `ORGANIZATION.md`, your lists, plans, handovers, minutes | `starter/tools/`, the `*.example.md` files, `starter/notes/` as a model |
| `AGENTS.md` and `CLAUDE.md` after you filled them in | the tests and `docs/` |

`check-kit.sh` keeps this line sharp: it fails when `ORGANIZATION.md` is tracked, and when a tool or a template
holds an email address, a GitHub address, a home path or any value your organization file has.

## Take updates

1. `git -C 2ndbrain pull`, then read [CHANGELOG.md](../CHANGELOG.md) for what changed in the starter kit.
2. Compare your organization file with the new example, so you see keys you have not set:
   `diff ~/.config/2ndbrain/ORGANIZATION.md 2ndbrain/starter/ORGANIZATION.example.md`. A new key has a default in
   its tool, or the tool stops and names it.
3. Run the three checks of step 4 again. A red run after an update is a report for the maintainers.
4. Templates are copies. To take a change in `AGENTS.example.md`, fill the new template into a scratch file and
   compare it with your `AGENTS.md`: `sh tools/fill-template.sh AGENTS.example.md /tmp/new-agents.md`, then
   `diff AGENTS.md /tmp/new-agents.md`. Keep your own edits.
5. If you forked and changed a tool, merge the update on a branch and run the tests before you use it.

## When something refuses

A refusal is the tool doing its job: it prints the rule and what to change. Do not edit a tool to get past
one. If a refusal is wrong, open an issue with the command and the output, with private text removed.
