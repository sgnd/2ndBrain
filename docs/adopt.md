# Adopt the starter kit

Reader: a person who has cloned, forked or downloaded 2ndbrain and wants the kit in `starter/` to run their
own plan-to-release chain for a product repository. About 30 minutes for the first product. What the kit is:
[starter/README.md](../starter/README.md).

## Before you start

| You need | Why |
|---|---|
| `git`, `awk`, `sed`, `od`, a POSIX shell | the tools use nothing else (`iconv` too, to read UTF-16 files); the tests also need `jq` |
| `gh`, logged in, for the repository you manage | issues, pull requests, reviews, merges and releases go through it |
| One repository on GitHub per product | the tools find the product from the repository's `origin` address |
| `org.merge_author` in the organization file: the GitHub login of the one account whose pull requests may be merged | `land.sh`, `land-stack.sh` and `merge-when-green.sh` refuse every other pull request before any other check, and every pull request while the row is not set ([Only your own pull requests merge](#only-your-own-pull-requests-merge)) |
| CI on the product repository, with at least one check on pull requests | `land.sh` and `merge-when-green.sh` refuse a pull request with no check. A repository without CI sets `products.<name>.ci` to `none` and records its local gate in the review ([No CI: the local gate](#no-ci-the-local-gate)) |
| The notes folder of the kit, or a copy | the list of planned work, plans, handovers, minutes: [notes are plain files](notes-are-plain-files.md) |

In the steps below, `$KIT` is the `starter` folder of your clone of 2ndbrain, for example `~/2ndbrain/starter`.
You run the tools by path, from inside your product repository. The kit is never copied into the product repository.

## Step by step

1. **Get the kit.**
   ```sh
   git clone https://github.com/sgnd/2ndbrain.git ~/2ndbrain
   KIT=~/2ndbrain/starter
   ```
2. **Fill in your organization file.** Copy `$KIT/ORGANIZATION.example.md` to
   `~/.config/2ndbrain/ORGANIZATION.md` (or to the top of a repository you work in). Replace every sample value:
   the author, the repository of each product, `org.notes_dir`, `org.kit_dir`, `org.skills_dir`, and at least one `private.word` row.
   Put the names of clients and competitors in `private.client` and `private.competitor` rows: they are private words
   too, in lists of their own. A name that one public file must hold (a competitor on a compare page) gets a
   `private.allow_path` row for that file only; the example file shows the form.
   This is the only file with data about you. It is git-ignored in this repository; add the name `ORGANIZATION.md`
   to the `.gitignore` of every other repository too. Without it, and without `PRIVATE_WORDS_TEXT`, the privacy
   gate refuses to run: a missing file must not turn the word check off.
   Every tool reads the file that `KIT_ORG` names, else the one at the top of the repository you are in, else the one in
   `~/.config/2ndbrain/`. A file at the top that Git tracks is refused: it came with the repository, so whoever wrote
   the repository would choose your settings. An ignored file of your own there keeps working.
3. **Use the notes folder.** `$KIT/notes` is ready as it is: a list of planned work, plans, handovers and minutes,
   each with an `index.md`. Keep using it in a private clone, or copy it anywhere and point `org.notes_dir` at the
   copy. Point `products.<name>.list` at `planned-work/index.md`, and delete the example row when you add your first
   real one.
   For several owners and products, copy `$KIT/workspace` instead (`cp -R $KIT/workspace/. <your workspace>`; the dot
   makes the copy keep `.gitignore`). It is the skeleton of
   [the layout for several owners and products](layout-owners-products.md): an example owner and product, the rule
   files, the memory folder. Set `org.notes_dir` to its `notes/` folder and `products.<name>.list` to
   `<group>/<owner>/<product>/planned-work/index.md` (for `personal`, `personal/<product>/planned-work/index.md`),
   so the handovers and minutes land where the layout puts them.
   Make the workspace a Git repository and commit it (`git init`, `git add -A`, `git commit`): `now-page.sh` reads the
   history, and refuses a folder that is not in a repository.
4. **Check the kit on your machine.**
   ```sh
   sh $KIT/tools/tests/walk.test.sh
   sh $KIT/tools/tests/tools.test.sh
   sh $KIT/tools/check-kit.sh
   ```
   The first two end with "as expected, 0 not". The third ends with "0 hits". None of them calls the real GitHub.
   Outside CI one test run at a time starts for each user of the machine, whatever the checkout, the full
   `check-kit.sh` included (not `--notes`, `--layout` or `--bundles`): a second one names the run that holds the
   lock and exits 75, and with `KIT_TEST_WAIT=<seconds>` it waits up to that long first.
   To check your own notes for wikilinks and broken links: `sh $KIT/tools/check-kit.sh --notes <your notes folder>`.
   To check that a workspace has the shape of the skeleton: `sh $KIT/tools/check-kit.sh --layout <your workspace>`.
   To find git bundle files that hold the only copy of a branch: `sh $KIT/tools/check-kit.sh --bundles <folder of your checkouts>`.
   It reports one hit, `AGENTS.md: required file missing`, until you have written your agent rules in step 5; run it
   again after that step and it ends with "0 hits". The same check on the untouched `$KIT/workspace` always reports that
   one hit, because the skeleton has no `AGENTS.md` (the tool in step 5 writes it).
5. **Write your agent rules.**
   ```sh
   sh $KIT/tools/fill-template.sh $KIT/AGENTS.example.md /path/to/your/repo-or-workspace/AGENTS.md
   sh $KIT/tools/fill-template.sh $KIT/CLAUDE.example.md ~/.claude/CLAUDE.md
   ```
   The tool stops and names the key if your organization file lacks a value. It never overwrites a file. Then fill
   in the model table in `AGENTS.md` for the tools you use. The commands in the filled file use your `org.kit_dir`,
   so they work from inside any repository.
6. **Fill in "Now" for each project.** Every project has a section `## Now` at the top of its front page (`index.md` in
   its notes folder; the example product in the skeleton shows the seven lines). Write what is true today, and replace
   the sample date in the line `Updated` with today's date (`YYYY-MM-DD`): until you do, the tool says the section is
   stale and exits 1. Commit the change, then build the page every new session reads second:
   ```sh
   sh $KIT/tools/now-page.sh <your workspace>           # writes work/now.md
   sh $KIT/tools/now-page.sh --check <your workspace>   # exit 0 only when every section is current
   ```
   Run both from the top of the workspace, or give the folder. `AGENTS.md` (from the template) tells each assistant to start from `work/now.md` and the front page of the project,
   and to rewrite the section before it ends a turn that changed the state. Commit the front pages and `work/now.md`
   together. The check reads commits, so run it after the commit; `--recent` names the projects worked on last, for a
   bare "go on".
7. **Put the privacy gate in your CI.** The product repository does not hold the kit, so the job checks it out,
   pinned by the full commit SHA of the release you reviewed. Keep your private words in the repository secret
   `PRIVATE_WORDS_TEXT` (one pattern per line), so the words are never in a file:
   ```yaml
   - uses: actions/checkout@<full commit SHA> # <version>
     with:
       persist-credentials: false
   - uses: actions/checkout@<full commit SHA> # <version>
     with:
       repository: sgnd/2ndbrain
       ref: <full commit SHA of the 2ndbrain commit you reviewed>
       path: .kit
       persist-credentials: false
   - name: Privacy gate
     env:
       PRIVATE_WORDS_TEXT: ${{ secrets.PRIVATE_WORDS_TEXT }}
     run: |
       if [ -n "$PRIVATE_WORDS_TEXT" ]; then
         sh .kit/starter/tools/check-private.sh --fail-on-binary
       else
         echo "no PRIVATE_WORDS_TEXT (a pull request from a fork has no secret): checking the sample words only"
         sh .kit/starter/tools/check-private.sh --fail-on-binary --example-words
       fi
   ```
   A pull request from a fork gets no secret, so for it the gate checks only the sample words and says so in the
   log. Your own words are checked on the branches of people who can read the secret, and again on the default
   branch. Fork pull requests are therefore not covered by your word list until a maintainer looks at them.
8. **Walk your first change.** In your product repository:
   ```sh
   sh $KIT/tools/add-row.sh "What is missing"          # prints the new ID
   sh $KIT/tools/issue-for-row.sh AP01                 # optional
   sh $KIT/tools/start-branch.sh AP01 feat my-change
   # ... work and commit in the new worktree ...
   sh $KIT/tools/check-commits.sh
   sh $KIT/tools/ship.sh "area: what changed" body.md   # body.md has the line "Row: AP01"
   sh $KIT/tools/post-review.sh <PR number> review.md   # review.md starts "Verdict: ready"
   sh $KIT/tools/land.sh <PR number> <full head sha>
   sh $KIT/tools/sync-check.sh
   ```
   Add `--dry-run` to any step that changes something to see what it would do. With the example's `public_ids no`, the branch and the worktree are named without the row ID (`feat/my-change`, `wt-my-change`), because branch names are public. The title and text of the pull request and its reviews are public too, so `ship.sh` then refuses a row ID anywhere in the title, the text or a commit message of the branch, a `Row:` line included, and `post-review.sh` one anywhere in the review; each refusal names the line, not the ID. An ID of any product in the organization file counts, not only this one's. An ID there is a whole word: a prefix of one to three letters (of any `products.<key>.prefix` or of an ID in the list), digits, and at most one lowercase letter (`ABC1` and `CAB1` are other words). The words of `id_words` in `lib.sh`, such as `MD5`, `P1`, `K8s` or a paper size such as `A4`, pass unless the list holds that ID. The check stops when the list cannot be read, or when neither the prefix nor the list names a prefix. Write `Row: none, the public issue names the work` and `Closes #<n>`, name the work in words, and `land.sh` marks the row that links that issue. Things to know:
   - `land.sh` needs at least one CI check on the pull request, and by default it then reads the CI runs of your
     default branch. If CI does not run on the default branch, use `land.sh <PR> <sha> --no-main-run`; without it,
     `land.sh` finds no run after `KIT_MAIN_TRIES` reads (default 4) of `KIT_WAIT` seconds and exits 1. Runs that are
     still running after those reads are named ("main: still running"), and a list of runs that cannot be read is said:
     both exit 5, so read the default branch before the next merge (`land-stack.sh` stops there), or use `--wait-main`, which waits up to `KIT_TRIES` reads and exits 1 when they do not finish. Where
     required checks are known, a job that is not required and got no runner is named and does not make the default
     branch red; a required job skipped because it needs that job does. Rows are marked by the issues the pull request
     closes, which `ship.sh` allows in its own repository only: in a list that several repositories share, each
     repository's pull request marks the rows that link its issues, and a row that also links an issue of another
     repository stays part done until that one is closed.
   - Every check on the head decides a merge, required or not: a check that failed, was cancelled, timed out, needs
     action, failed to start or ended in an error holds it, and one that still runs is waited for. The required
     checks must also be there and pass: those GitHub names for the default branch, in its rules (rulesets) and in
     classic branch protection. When GitHub names none, `products.<name>.required_checks` names them (separated by
     commas); with neither, at least `min_checks` (default 1) must pass. Its first line names the source it used. A
     read of the rules or of branch protection that fails stops the merge, with its reason, except the answer 403
     that GitHub gives a private repository on a plan without rules ("Upgrade to GitHub Pro or make this repository
     public"): then no rules are known, and the tool says so. A 403 for a rate limit or for a token without the right
     stops it. A required check that never reports (its job was renamed or removed) stops the merge as soon as no
     other check runs on two reads in a row: "required check <name> never ran on <head>: was the job renamed or
     removed?".
   - A check that is not required and never got a runner (cancelled, queued, or failed, each with no runner and no
     step, as a job no runner took is) holds the
     merge too, until you name it: `land.sh <PR> <sha> --without-check "<exact name>=<reason>"` (once per check; the
     name exactly as the check shows it, letter case and spaces included). The tool proves it from the check's GitHub
     Actions job (this repository, this head, this name, no runner, no step) and refuses a required check, a check
     that is not on the head and a check in any other state. It posts the names and reasons as a comment on the pull
     request before the merge, so write a reason that may be public, and the LANDED line names them.
   - A check whose job was cancelled with no runner and no step, whatever the check shows (GitHub can call it failure),
     is run again by `land.sh`, required or not, while it waits for green: `gh run rerun <run> -R <repo> --failed`,
     said with the count, up to `--reruns <n>` rounds (default 6; `0` never) and `--rerun-wait <seconds>` apart
     (default 600); then it waits for the checks again and merges when they are green. `land.sh` prints each rerun
     ("Run again, <k> of <n>: ...") when the wait ends. It is the proof `--without-check` uses, and every job of the
     run must pass it, as `release.sh` judges its runs of the tag. A job that failed, or that got a runner or ran a step
     before it was cancelled, is never run again, also when you named it with `--without-check`: "not green". At the
     limit it stops with the count. A check you name with `--without-check` is passed, not run again.
     `merge-when-green.sh` by itself does the same, and its `--dry-run` says the rerun and runs nothing. Once the
     reviews are read, the merge step runs nothing again: a check that lost its runner then is a refusal; run
     `land.sh` again.
   - Once the merge is on the default branch, `land.sh` removes the worktree that holds the branch of the pull
     request (`git worktree remove`, never `--force`) and then deletes the local branch (`git branch -d`, never `-D`),
     so merged worktrees do not fill the disk. It does so only when nothing can be lost: the branch is at the head that
     landed, the worktree is neither the main checkout nor the one you run `land.sh` in, `git status --porcelain` there
     is empty (with `--untracked-files=all --ignore-submodules=none`, so no config hides a file), no file there is
     marked assume-unchanged or skip-worktree, and no stash entry names the branch. Files Git ignores (build output, installed packages) go with the
     worktree. Each line starts `cleanup:` and says what it removed, or what it left and why; it never touches a
     worktree of another branch and never changes the exit. `sync-check.sh` lists the merged worktrees that are left,
     and `start-branch.sh` warns when the disk of the checkout has less than `org.min_free_gb` free (default 15 GB;
     `0` never warns). The warning never stops it.
   - `start-branch.sh` also warns when an open pull request of the product touches the files the new branch is about:
     name files or folders after the slug (`start-branch.sh AP01 feat overview src/overview/`), or it takes those the
     text of the row names. Land that pull request first, or start from its branch, so the new work does not miss it.
   - The `Row:` line has three forms: `Row: AP01` finishes the row, `Row: AP01 part` (the word `part` follows the ID it is for: `Row: AP01 part, AP02`) marks it "Part done" and leaves it
     open (`Part-of: AP01` says the same on a line of its own; the text then says `Refs #<n>`, never `Closes #<n>`, for that row's issue; with `public_ids no` write `Part-of: #<n>`, the row's issue), `Row: none, <reason>` says the work has no row. To make the line a habit, set
     `products.<name>.row_required_from` to a date (`YYYY-MM-DD`): from that day `ship.sh` refuses a text without a
     `Row:` line; before it, it only warns.
   - `Part of #<n>` in the text (also `Part of: #<n>`, in bold, in a list item, inside a sentence, `owner/repo#<n>` or
     the address) links the issue and leaves it open, for a pull request that takes only part in it (for
     example when another person closes the issue after their own check). It needs no row for that issue; a row that
     links it is marked "Part done", never done, and a finished row is left as it is. `ship.sh` refuses a text that says `Part of #<n>` while a closing
     word (in the text, the title or a commit message) closes the same issue, and `merge-when-green.sh`, and so
     `land.sh`, reads the live title, text and commit messages again right before the merge and refuses the same. A
     closing word counts in any form GitHub may act on (`**closes** #<n>`, `closes:#<n>`, `closes GH-<n>`, over a line
     end, the address): in doubt, refused.
   - For a public repository whose pull request text should not enter the history, set
     `products.<name>.neutral_squash` to `yes`: the squash commit then holds the title and the number only, with an
     empty body (`merge-when-green.sh`, and so `land.sh`). Not set: GitHub's own text.
   - `ship.sh` posts a record on the pull request. `land.sh` takes the rows and issues from that record, not from the
     text of the pull request. An issue of the record is closed only while the text still closes it: a text changed
     to `Refs #n` after ship leaves the issue open. A row is marked done only when every issue it links is closed,
     also one in another repository; while one is open, or cannot be read, the row is marked "Part done" and names it.
   - A commit pushed after `ship.sh` (a review fix) needs `ship.sh` again on the same branch: it checks the new head
     sets the pull request's title and text to the ones given, and posts a record for it without a second pull request. `land.sh` refuses a head whose only record is for an
     earlier head, and says so. When `ship.sh` refuses the new head: [When ship.sh refuses a new head](#when-shipsh-refuses-a-new-head).
   - Right after a write GitHub may not show it yet, so a read of it is made up to three times, `KIT_READ_WAIT` seconds
     apart (default 5): the state and the merge commit after the merge call of `merge-when-green.sh`, the new pull
     request in `ship.sh`, the pull request and the posted review in `post-review.sh`, the release entry in `release.sh`.
   - GitHub's secondary rate limit: every tool waits as the `retry-after` header says (a minute without one) and makes
     a read again, twice at most, and never for more than 15 minutes in all for one read; a longer wait is said and not
     waited. A write is read back after the wait, and made again only when it did not take place. The tools that loop over
     repositories or pull requests (`privacy-sweep.sh`, `bug-count.sh`, `bug-label.sh`) pause `KIT_GH_PAUSE` seconds
     (default 1) before each call. A script of your own that loops over them runs one tool at a time.
   - A write that fails or times out may have taken place all the same. So every write of the tools (the push and the
     pull request and ship record of `ship.sh`, the review of `post-review.sh`, the comment and the merge call of
     `merge-when-green.sh`, the issue closes of `land.sh`, the issue of `issue-for-row.sh`, the tag push and the release
     entry of `release.sh`) is first read back: one that took place is not made again. One that did not is made again,
     three times in all, `KIT_WRITE_WAIT` seconds apart (default 5), and then the tool prints the command that finishes
     it by hand. Each single read
     of the pull request in `land.sh` and `merge-when-green.sh` (its base, draft state, head, state, title, text,
     files, author, reviews) that fails or answers empty is made again the same way before the tool says it cannot
     read it. When `merge-when-green.sh` still cannot read
     the state or the merge commit it exits 3, and `land.sh` ends `NOT KNOWN` with exit 4: check the pull request, then run `land.sh` again to update the plan.
   - Every change needs a review that says `Verdict: ready` on its head, whatever the reason none is there. With
     `products.<name>.require_review` set to `no`, only a change larger than `review_lines`, one that touches
     `review_paths` or one of 100 or more files needs one.
   - `land.sh` and `post-review.sh` read every changed file of the pull request: every page of
     `gh api repos/<repo>/pulls/<n>/files`, counted against the pull request's `changed_files`. A count that differs, a
     page that cannot be read, or 3000 or more files (GitHub's list stops there) stops the tool, so `review_paths`,
     `deploy_paths` and the changelog check never judge part of the list.
   - A read of the checks that fails or answers empty is read again, three reads in all, and then says "could not
     read the checks ... try again"; "no checks" means GitHub answered that the head has none.
   - With `products.<name>.require_skills_line` set to `yes`, `ship.sh` refuses to open a pull request whose text has
     no line `Skills read: <names>`, with the words `land.sh` would hold it with. `post-review.sh` refuses, before it
     posts it, a `Verdict: ready` review whose `Skills read:` line is not a line of its own (a list item
     `- Skills read: ...`, or a quoted one): `land.sh` would not count it.
   - A head that releases or deploys needs a walk recorded in its ready review: [No release without a
     walk](#no-release-without-a-walk).
   - What a review says decides. `land.sh` takes the newest verdict of each reader (you, or a login with write access)
     on exactly this head:

     | The newest word of a reader | What `land.sh` does |
     |---|---|
     | `Verdict: ready`, or a GitHub approval that says no more | The gate is open |
     | `Verdict: not ready` or `Verdict: ready after fixes`, changes requested, a dismissed or a pending review | The change is held, also a small one, also when another reader said ready |
     | A text that speaks of a verdict or "not ready" and has no verdict line the tool can read, such as a quoted one | The change is held |
     | Any other comment ("I have not read this yet") | No word: it opens nothing and does not replace that reader's earlier verdict |

     To clear a held change, push the fix and have the new head read, or have the same reader post a new review on the
     same head that starts with `Verdict: ready`. `land.sh` waits for the checks first and reads the reviews after that,
     right before the merge. Two words of one reader in the same second are ordered by their review id; when that is missing, a hold among them wins. `merge-when-green.sh` called by itself reads no review.
9. **Release.** Write notes with a line `Rollback: <how to undo this release>`, then
   `sh $KIT/tools/release.sh v0.1.0 notes.md`. Notes that are a `CHANGELOG.md` are the part of that version, from its
   heading to the next one, and that part needs the `Rollback:` line. The tool refuses a red or unfinished CI run on
   the default branch, a version below the newest tag and, for v1.0.0 and up, a missing yes: `KIT_MAJOR_YES=v1.0.0`
   names the version for one run. A scheduled run and one started by hand (`workflow_dispatch`) on the same commit are
   said with their event and left out, so a weekly job that fails, or still runs, neither holds the tag nor passes it.
   A run of every other event counts, a CI workflow chained after another (`workflow_run`) too. It tags only the
   right commit:
   - the head of the default branch on origin right now, as a full 40-character sha (a fetch that left an older copy
     of the branch here is refused);
   - no tag on origin holds it already, whatever the version of that tag says: no tag goes backwards;
   - no tag of that name made by hand in your checkout;
   - the repository's own pre-tag check passes, when it has one: `scripts/pre-tag-check.sh` in the commit to tag,
     run as `sh scripts/pre-tag-check.sh v0.1.0` in a checkout of that commit, also with `--dry-run`. Put there what
     only your repository knows and what its release workflow would refuse later, such as a version file that must
     name the new version: a pushed tag cannot be taken back once a module proxy has it. A check that exits non-zero
     stops the tag, with its output. Without the file one line says so, and the tool goes on;
   - an install script (`install.sh`, `install*.ps1`) that names the new version already is a warning, not a refusal:
     until the release is out, a default install asks for a version that is not there. Move that pin in a pull request
     after the release is read back;
   - and right before the push the new tag is read back: a tag that names another commit is deleted, nothing is pushed.

   After the push, and as the last line of the run, it says what origin shows, read back: `tag v0.1.0 exists on origin
   at <commit>` or `tag v0.1.0 was NOT created on origin`. What the push prints is not what decides: a tag ruleset whose
   bypass lets you through still prints the rule it bypassed (`remote: ... Cannot create ref due to creations being
   restricted`).

   With `products.<name>.site` set, the line before `RELEASED` reminds you that the site has to offer the new version.

   Who writes the release entry is `products.<name>.release_entry`. With `tool` (the default) `release.sh` writes it.
   Assets come from your disk: build them from the tagged commit first. With `workflow` your repository's release
   workflow writes it when the tag arrives (it signs, attests and attaches the assets), and `release.sh` names no asset
   files and never creates a release. It pushes the tag and first waits until every workflow run of the tag has
   completed: a workflow may upload a draft, check it against its build and publish it itself, and the tool does not
   touch the draft while the run goes. Every workflow the tag starts counts, not only the release workflow, and the runs
   are read again right before a draft is published, so a run GitHub lists late is waited for too. A run that did not
   end green stops the tool with its link while the release is a draft or not there, and the release is left as it is.
   So a workflow that runs on every push and fails holds such a release: run it again, or name a job of it that never
   got a runner with `--without-check "<job>=<reason>"` (the rules of `land.sh`; `--finish` takes it too). Never name
   a job that the release job needs, such as a smoke test the draft waits for: its run then passes, but the jobs
   after it are skipped and no draft comes. The tool cannot know those jobs before the push, as the runs of the tag
   exist only after it, so it says so when it keeps a name for the runs of the tag. When every run of the tag has
   ended without a release while such a run had skipped jobs, it reads the runs again on each read of the release, as
   a run or a draft GitHub lists late may still come. When that holds on 10 reads in a row (`KIT_WAIT` apart), or
   still at the end of the wait, it stops (exit 1) with the run, its skipped jobs, the command that runs it again and
   the `--finish` command. One kind of run the tool runs again by itself: a run whose jobs that are not green were all
   cancelled on the tagged commit with no runner and no step, whatever the run's own conclusion says (GitHub can end
   such a run `failure`). That is a hosted runner that is scarce (macOS on arm64, say) and never came, so the jobs
   that need it were skipped and no draft was made. The tool runs `gh run rerun <run> -R <repo> --failed`, says it
   with the count, and reads the runs again after a wait, up to `--reruns <n>` times in all (default 6; `0` never runs
   a run again) and `--rerun-wait <seconds>` apart (default 600; the wait is no read of `KIT_TRIES`). It says both
   numbers when it starts to wait. A job that failed, or that got a runner or ran a step before it was cancelled, is
   never run again: the tool stops as before. At the limit it stops with the count, and the release is left as it is.
   GitHub's job data cannot tell such a run from one cancelled while its jobs waited for a runner for another reason:
   by you, or by a concurrency group when a newer run joined it (a group shared across refs, one deploy group, say).
   The tool runs those again too, after the newer run. So when you cancel a run of the tag, stop `release.sh` first;
   when a workflow the tag starts shares a concurrency group with other refs, give `--reruns 0`. When the release is
   published already, a run that is not green does not hold it and is not run again: the tool says what the run was,
   reads the release back and names the run in the RELEASED line. Then it looks at the release. A workflow that
   published it: the tool reads it back. A workflow that left a draft with the packages: the tool reads the asset list
   (and names a checksum file when there is one), writes your notes and the title (the tag) into the draft and
   publishes it. A workflow that published the release with notes of its own that have no `Rollback:` line: with a
   notes file the tool puts your notes on it (`gh release edit <tag> --notes-file`) and says so; without one it stops
   with the `--finish` command that does. Either way it then reads back: published (no draft), titled with the tag,
   with assets and a `Rollback:` line in its notes.
   Keep one source for the notes: the notes file you reviewed, which passed the privacy gate. The tag message is only
   the version, and the `Not run:` lines are known only after the runs of the tag, so a workflow cannot read the
   notes from the tag. So a release workflow should leave a draft with the assets and write no notes of its own (no
   `generate_release_notes`, no `body` from a changelog); the tool then writes your notes into the draft and
   publishes it. A draft without assets is not published. The waits for the run and for the release
   share one limit (`KIT_TRIES` reads, `KIT_WAIT` seconds apart).
   When the run or the release does not come in time the tool says "tag pushed, release not published yet" and exits 3.
   A draft that comes later is published with `sh $KIT/tools/release.sh v0.1.0 notes.md --finish`, which waits for the
   run the same way. Give it every `--without-check` of the first run: `--finish` then reads CI on the tagged commit
   for them the way the first run read the head, and the notes it publishes get their `Not run:` line. Every
   `--finish` command the tool prints after the push (exit 3, a stop at the rerun limit, a red run) carries them,
   with `--reruns` and `--rerun-wait` when you gave them, quoted for the shell. When the release is out, run
   `sh $KIT/tools/release.sh v0.1.0 --finish`: it reads the release back and marks the rows. The same `--finish` follows
   an entry written by hand after a failed write.

   Then the rows: each done row that is not marked released yet gets the first tag that holds the squash merges of all
   its pull requests, the new tag or an earlier one for work that shipped before and was never marked. A row whose pull
   request is not merged stays as it is. Each row is marked once, and a second run changes nothing.

   A prerelease is `sh $KIT/tools/release.sh v0.2.0-rc.1 notes.md` (or `-beta.1`; the number has no leading zero).
   It goes through every check of a release: CI on the head, the walk, the commit checks, the privacy gate on the notes, and `KIT_MAJOR_YES` naming that
   prerelease when it starts a new major. Its version must be above every tag of the same `X.Y.Z` (`rc.2` after `rc.1`,
   a beta before any rc) and below `vX.Y.Z` itself: once `v0.2.0` is tagged, no prerelease of it follows. A prerelease
   may not tag a commit that a tag holds already, but the release may tag the commit of its last rc. With `tool` the
   entry is created as a prerelease. With `workflow` your workflow marks it a prerelease (for example from the `-` in
   the tag), and a draft that is not marked is not published, because it would become the Latest release. Either way
   the tool reads a prerelease back marked so and not Latest, and a release not marked prerelease. A release that no
   published release (no prerelease) is above is also read back as the Latest release, because install scripts download
   `releases/latest`; one GitHub did not make Latest (a workflow that publishes with `make_latest` false, say) stops
   the tool with `gh release edit <tag> --latest` and the `--finish` that reads it back. A release that a higher
   published release is above must not be Latest (an older draft published by `--finish` after a newer release, say):
   the tool stops with `gh release edit <higher tag> --latest`. A higher tag whose release is not out yet does not
   count. A prerelease marks no row:
   the rows wait for the release.

   A job of a run on the default branch that never got a runner makes its run fail, and so stops the tag. Name it the
   way you name it for `land.sh`: `release.sh v0.1.0 notes.md --without-check "<exact name>=<reason>"`. The same rules
   hold (the same code in `lib.sh`): a required check is refused, and so is a job that got a runner or ran a step, also
   one cancelled after that. Every other job that is not green still stops the tag. A name that is no job of CI on the
   head is refused with the list of its jobs, so a typo never passes, and so is a job that passed there. With
   `release_entry` `workflow` the same name may be a job of a run of the tag, which only exists after the push, so
   there the tool says such a name with the jobs of the head and keeps it for the runs of the tag; one that is no job
   of a run of the tag either is named in the RELEASED line as `named, never seen: "<name>"`, so a typo shows. In a public
   repository a reason that holds private text is refused. The tool says each check it passes without, the RELEASED
   line names them with their reasons, and the notes it writes get a line of their own right before the `Rollback:`
   line, with a blank line before and after it: `Not run: "<name>" (<reason>)`, several separated by commas, each check
   once (a job that never got a runner on the head and on the tag is one check). Your notes file is not changed. With
   `release_entry` `workflow` the line goes into a draft the tool publishes with your notes; a release the workflow
   published itself keeps its own notes, and only the RELEASED line names the check.

   Before the tag it reads whether Dependabot alerts are on for the repository (`gh api
   repos/<repo>/vulnerability-alerts -i`: 204 on; 404 off, or the `gh` login has no admin access to the repository,
   which GitHub answers the same way; an empty list of alerts is no proof that they are on), and
   only then the open alerts (`gh api repos/<repo>/dependabot/alerts?state=open`, every page):

   | Open alert | What `release.sh` does |
   |---|---|
   | Critical or high, in a package that ships (every dependency scope but `development`: `runtime`, none, an empty or a new one) | Stops the tag and lists each: package, severity, manifest, age in days |
   | A severity other than low, medium, high and critical (none, or a new one), in any scope | Stops the tag and lists it |
   | Any other: critical or high in a development package (scope `development`), medium or low | Stops the tag and lists it by its number, unless it is named with the row that holds it: `--known-alert "<number>=<row>"`, once for each |
   | GitHub says they are switched off: HTTP 403, "Dependabot alerts are disabled for this repository" | Tags; the notes and the RELEASED line say `"Dependabot alerts" (switched off for this repository)` |
   | None can be read: a 404, the list says they are not available, or another answer or a failed read three times | Unknown, never none: stops the tag |

   With named alerts the report has a line before RELEASED, `known Dependabot alerts: 58, 59`; the rows stand beside the
   numbers only when the repository is private. A row that is not in the list of planned work, or is done, dropped
   or folded, is refused, a number that is not open is said, and a name never passes an alert of the first two kinds. `--finish`
   takes the names too, and every `--finish` command the tool prints carries them.

   Patch a stopping alert and release a head with the fix, or dismiss it in GitHub with its reason when it does not
   apply. Turn the alerts on for every product repository, and run `release.sh` with a `gh` login that has admin access
   to it: GitHub answers 404 to any other login, and the tool cannot tell that from alerts that are off. Such a login
   is stopped, never passed; do not take its 404 as a reason for `--without-alerts`.
   Where they cannot be on, `--without-alerts "<reason>"` tags without them: the notes it writes get `Not run: "Dependabot alerts"
   (<reason>)` before their `Rollback:` line, and the RELEASED line names it. It is refused while the alerts can be
   read, and in a public repository a reason that holds private text is refused. With `release_entry` `workflow` every
   `--finish` command the tool prints carries it.

   A deploy that runs on the tag checks it too: [A deploy never goes backwards](#a-deploy-never-goes-backwards).
10. **Keep it in step.** Run `sync-check.sh` after every merge and before every release, and fix each line it
   prints. Rows you had before you adopted the kit: set `products.<name>.since_pr` to the last pull request
   number from before, so old pull requests are not asked for a row. Releases you made before: set
   `products.<name>.since_release` to the last of them (exactly `vX.Y.Z`, digits only), and they are not asked for a `Rollback:` line or a release entry for their tag. A list that also holds work without a
   pull request: set `products.<name>.done_row_needs_pr` to `no`, and a done row is not asked for one. A list you already keep with other
   cells than the kit's eight is read as it is: set `products.<name>.columns` to `<issue cell>,<status cell>`
   (the ID cell is 1; `0,7` for seven cells with no issue cell and the status last). Do not convert the list.
   A list that uses several ID prefixes: write them in `products.<name>.prefix` with commas (`A,C,PQ`) and give
   `--prefix` to `next-id.sh` and `add-row.sh`.
   A product in several repositories gets one `products.<name>.repo` row per repository; the siblings set
   `products.<name>.shares_list_with` to the key that holds the list, prefix and columns.
   `KIT_PRODUCT` takes a key as your rows write it: `shop_cloud` and `shop-cloud` are two keys. When it holds a hyphen,
   no row has that key and `products.shop_cloud.repo` is there, the tools stop and say `use KIT_PRODUCT=shop_cloud`;
   they do not read the other key for you.
   `sync-check.sh` reads the repository of the product (`KIT_PRODUCT`, or the origin of the folder when it is not set), so it
   gives the same answer from any folder. It also reads the issues and merged pull requests of every other key that shares the
   list; a repository a row links that no key names, or that cannot be read, is named on a `not read:` line, and the run
   then says NOT CHECKED (exit 2), never "in sync". A pull request text with `Row: none, <reason>` counts as naming a row, as in `ship.sh`.
   `ship.sh`, `land.sh`, `release.sh` and `start-branch.sh` act on the checkout, so they refuse when origin is another
   GitHub repository than the product's.
   `sync-check.sh` also lists the worktrees of the checkout you run it in whose branch is merged, each with its path,
   branch and size, then their number and total size (with `--summary` the total only). Merged means the head of the
   branch is the head of a merged pull request of the repository (of the newest 1000): `land.sh` squash-merges, so
   Git alone cannot tell. Remove one with `git worktree remove <path>`, then `git branch -d <branch>`. Run elsewhere,
   it says "not read". Like the alerts line, the list is a report and changes no exit code.
   Two more checks are tuned in the same file. `stale-pr` reports an open pull request opened more than
   `products.<name>.stale_pr_days` days ago (default 7) with no commit in those days; only commits count, a comment
   or a review does not; a draft pull request counts like any other; days are counted in UTC; `off` switches it off.
   It reads at most 1000 open pull requests (`KIT_OPEN_PR_LIMIT`) and says so when it reaches that. `release-not-known` is off until you set what it reads: a folder of
   notice notes in `products.<name>.release_notice_dir` (the newest `vX.Y.Z` tag needs a note there whose file name
   holds the version with hyphens and the word `notice`; a tag up to `since_release` needs none), and one `products.<name>.release_pin.<n>` row for each file of
   another repository that pins this product's version (`owner/repo\|path\|pattern`). The pins are checked against the newest tag
   whatever `since_release` says. It looks only at the newest tag. When
   everything agrees, the "in sync" line still says what the check cannot see.
   Right before its SUMMARY, also with `--summary`, it prints the open Dependabot alerts of the repository by severity
   (`Dependabot alerts of <repo>: 3 open (critical=0 high=1 medium=2 low=0)`), or `unknown` with the reason when they
   are off or cannot be read (a 404 to a login without admin access reads as off). Open alerts are no mismatch and
   change no exit code; unknown ones are named in what the "in sync" line cannot see. Run it for every product
   repository in your weekly review. `land.sh` prints the same line after each merge, before it reads the CI of the
   default branch, as a report: it never holds a merge.
   Right before the alerts line it prints the minimum release age of new package versions, as the default branch of
   the repository holds it: a new version of a dependency is taken only once it is 14 days old. Which setting counts
   depends on the package manager:

   | Repository | Where | Setting | Passes at | The line says |
   |---|---|---|---|---|
   | pnpm (`pnpm-workspace.yaml` or `pnpm-lock.yaml` at the top) | `pnpm-workspace.yaml` | `minimumReleaseAge: 20160` at the top level | 20160 minutes or more | `20160 minutes in pnpm-workspace.yaml` |
   | pnpm | `.npmrc` | `minimum-release-age=20160` | 20160 minutes or more | `20160 minutes in .npmrc (minimum-release-age)` |
   | npm | `.npmrc` (npm 11) | `min-release-age=14` | 14 days or more | `14 days in .npmrc` |
   | npm | a workflow under `.github/workflows/` | `npm_config_min_release_age: 14` as an env key | 14 days or more | `14 days in .github/workflows/<file>, CI only` |
   | yarn 4 | `.yarnrc.yml` | `npmMinimalAgeGate: 14d` (a number alone is minutes) | 14 days or more | `14d in .yarnrc.yml` |
   | bun | `bunfig.toml` | `minimumReleaseAge = 1209600` under `[install]` | 1209600 seconds or more | `1209600 seconds in bunfig.toml` |
   | no `package.json` at the top, or one without dependencies | `README.md` | a line `Minimum release age: 14 days` (the label may be bold) | 14 days or more | `14 days by hand` |

   In a pnpm repository npm's settings do not hold pnpm back: `min-release-age` in `.npmrc` or the workflow env there
   reads `set for npm, not for pnpm`. A setting of yarn or bun decides before npm's. Our own packages go under `minimumReleaseAgeExclude` (pnpm) or
   `min-release-age-exclude[]` (npm). The workflow form is for a repository that keeps `.npmrc` out of the tree; the
   line says `CI only` because a local install does not read it, and only `<key>:` at the start of a YAML line counts
   (not the name inside a `run:` line). In `.npmrc` the last line that sets the key wins, as npm reads it, and a key
   under an ini `[section]` is not read; in `pnpm-workspace.yaml` the first top-level line counts. A key must start its
   line, so a comment line never sets it. A repository with no `package.json` at the top of the repository (Go, SwiftPM, none), or one that
   installs nothing from the registry, has no setting to hold: the README line says the rule is kept by hand, and it
   must say days (another unit reads `unknown unit`). Such a `package.json` has none of `dependencies`,
   `devDependencies`, `optionalDependencies`, `peerDependencies` and `workspaces`, or has them empty; an entry in any
   of them asks for the real setting. A `package.json` that is not a JSON object reads `unknown`.
   Only the top of the repository is read, so a `package.json` in a subfolder is not seen. A lower value or a value
   that is no whole number says `too low`, nothing found says `missing`, and a file that cannot be read says
   `unknown`, which the "in sync" line names. Like the alerts it is a report: no mismatch, no change to the exit code.
   The trap when you set it on a repository that has a lock already: the package manager can refuse the old lock
   (entries younger than 14 days), and a fresh resolution can pull a new major version of a tool that breaks the
   build or the tests. In the same change, pin such a tool to the version you had with an override
   (`pnpm.overrides` or npm `overrides`), then prove a frozen install (`pnpm install --frozen-lockfile` or `npm ci`)
   and a full test run, and read the real exit code of each (`echo $?` right after it, not a pipe that hides it).

## What is yours and what is the kit's

| Yours, never in the kit's repository | The kit's, taken from a clone |
|---|---|
| `ORGANIZATION.md`, your lists, plans, handovers, minutes | `starter/tools/`, the `*.example.md` files, `starter/notes/` as a model |
| `AGENTS.md` and `CLAUDE.md` after you filled them in | the tests and `docs/` |

`check-kit.sh` keeps this line sharp: it fails when `ORGANIZATION.md` is tracked, when a tool or a template holds an
email address, a GitHub address, a home path or any value your organization file has, and when a note holds a
`[[wikilink]]` or a link to no file.

## What the kit trusts, and what it does not

| Trusted | Not trusted |
|---|---|
| The maintainer who runs the tools: their `gh` login, their token, their organization file (in `~/.config/2ndbrain/`, named by `KIT_ORG`, or at the top of the repository and not tracked by Git) | An organization file that Git tracks: it is refused. The text of a pull request: anyone who can edit it may change it, so rows and issues come from the ship record |
| A ship record written by the logged-in user | A record written by another login |
| A review with a verdict line as a record that someone read the change, and of what they said | A review as proof that the reader was independent: with one account the author may review their own pull request. The tool says so, and `require_other_reviewer` refuses it |

What the rule about tracked files leaves open: a folder that brings its own `.git`, such as an unpacked archive, can hold
an untracked `ORGANIZATION.md`, and the tools other than `update.sh` read it. Run no tool inside such a folder before you
looked, or set `KIT_ORG`. Ordinary tracked files can also give a subfolder the shape of a git folder; Git 2.38 and later
refuses that here, an older Git does not. A `KIT_ORG` set by somebody else's script is also obeyed.

What stays trust in the maintainer: whoever has write access to the repository and uses the same login as the tools
can post a ship record and a review. The kit does not protect a repository from its own maintainer; branch
protection and required reviews on GitHub do.

What the privacy gate cannot see: look-alike letters (a Cyrillic "a" for a Latin one), words in images, PDFs,
compressed files and other binary files, and private facts that hold no word you listed. Binary files are counted, not
read. The CI snippets above pass `--fail-on-binary`, so a binary file fails the gate; if your repository really holds
images, name them with `--allow-binary '<regex of the paths>'`. Its header says the same. Of a symbolic link it reads the text of the target too, because git publishes that text.

A fix is worded neutrally from its first push. GitHub keeps every old title of a pull request in its public timeline,
readable without sign-in, so renaming it later does not hide it. In a public repository `ship.sh` runs
`check-neutral.sh` on the title, the text, the branch name and every commit message of the branch, and refuses a word
that describes a fault (`security`, `vulnerab*`, `exploit*`, `CVE-`, `inject*`, `XSS`, `CSRF`, `SSRF`, `RCE`,
`bypass*`, `privilege escalation`, `path traversal`, `overflow`, `leak*`, `unauthori*`, `auth bypass`,
`sandbox escape`, `secret exposed`; the header of `check-neutral.sh` holds the list). Name what the change does
(`reader: check the length of a header`) and put the detail in the private issue. A false positive, such as the CSS
property `overflow`, passes for one run with `KIT_NEUTRAL_OK="<reason>" sh $KIT/tools/ship.sh ...`; the run prints
the hits and the reason. The gate reads words only: it cannot see a fault described in other words.

## Only your own pull requests merge

`land.sh`, `land-stack.sh` and `merge-when-green.sh` merge a pull request only when the account named by
`org.merge_author` opened it. They read the author (`gh pr view <n> --json author`) before every other check and
refuse:

| Author | Result |
|---|---|
| The login of `org.merge_author` (letter case ignored, as GitHub does) | The other checks run |
| Any other login | Refused, with the author's login |
| A bot, such as `dependabot[bot]` or `app/dependabot` | Refused: a bot can never be the row's value either |
| Cannot be read | Refused: try again |
| Any author, while the row is not set or is no GitHub login | Refused, and the row is named |

There is no flag past it. The row is a login, such as `jane-example`, not a name or an address.

What to do with a change you did not open:

- A change from another person that you want: read it, then redo it on a branch of your own and ship it as your own
  pull request (`start-branch.sh`, `ship.sh`, a review, `land.sh`). Close theirs with a link to yours.
- A bot's pull request, Dependabot included, is a signal only: it says that a version moved or an alert is open. Read
  what it changes and its release notes, then make the same change yourself in a pull request of your own.

What it does not stop: a merge made outside the kit, with `gh pr merge` or the button on GitHub, and auto-merge turned
on by hand. GitHub has no rule that blocks a merge by who opened the pull request. Turn auto-merge off in the
repository settings, and in an organization repository limit who can push to the default branch.

The check reads who opened the pull request, not who wrote its commits. A pull request you open from another person's
fork passes, and that person can push to it later; `land.sh` merges only the exact head that a ready review sits on, so
such a push needs a new review first.

## Take updates

Your workspace holds copies: the skills in your skills folder (for example `~/.claude/skills`) and the templates you
filled in. The kit changes all the time, so a copy that nobody refreshes drifts. One tool keeps the copies level:
`update.sh`. Set two keys in your organization file first: `org.skills_dir` (the folder your agent reads skills from, such as
`work/machine/skills/` in a workspace made from the skeleton; the tool never creates it) and `org.kit_dir`. `org.skills_skip` (kit skills separated by commas) leaves some out, and silences a skill that left the kit.
`update.sh` installs text that your agent obeys, so it reads only your own organization file: the one in
`~/.config/2ndbrain/`, or the one `KIT_ORG` names. It refuses to run in a repository with an `ORGANIZATION.md` at its
top, tracked or not; if that file is yours, name it: `KIT_ORG=<path> sh $KIT/tools/update.sh`. Each run prints the file it used.

1. **Take a release.** Each release is a tag `vX.Y.Z` with a part in [CHANGELOG.md](../CHANGELOG.md) and release notes
   on GitHub that end with a `Rollback:` line. The tool never pulls and makes no network call of its own, so you move the checkout:
   ```sh
   git -C ~/2ndbrain rev-parse HEAD          # write this down: it is your way back
   git -C ~/2ndbrain fetch --tags
   git -C ~/2ndbrain checkout v0.1.0         # the tag you chose
   ```
   Then read the changelog from the version you ran up to this one, and what each part means for you
   ([Versions](#versions)). A tag is not a branch, so give `--any-branch` to every `update.sh` call below. To follow
   `main` instead, `git -C ~/2ndbrain pull` and leave the flag out; when your checkout is behind its upstream as last
   fetched, the tool says so.
2. **See what is not level.** `sh $KIT/tools/update.sh --check` changes nothing and ends with 0 (level), 1 (not level)
   or 2 (could not read, or a refusal). It prints one line per skill that is not level:

   | State | Meaning | What `update.sh` does |
   |---|---|---|
   | `behind` | the kit changed, your copy did not | updates it |
   | `missing` | not installed | installs it |
   | `edited` | you changed your copy | keeps it and names it |
   | `both` | the kit changed and so did you | updates the files you did not touch, keeps the others |
   | `gone from the kit` | the kit dropped the skill | keeps it and says so; you delete or rename the folder |
   | `extra` | a file of yours inside a kit skill | leaves it |
   | `clash` | a file whose name differs from the kit's only in case | keeps it, exit 1: rename it to the kit's spelling (a file system that ignores case would mix the two) |
   | `name clash` | a skill of your own has the name of a kit skill | writes nothing there, exit 1: rename yours, or put the name in `org.skills_skip` |

   For every skill that is behind it prints one `diff -u` command per file the update would write (your copy first, the
   kit's second), and for a new skill the folder to read. `update.sh --diff` prints those differences in full. Both come
   from the same plan the update executes, so what you read is what is written. **Read them before you update.** A skill is text that your agent will obey: a
   changed line is a changed instruction, so a change you did not read is an instruction you did not give.
   It also says when `AGENTS.example.md` or `CLAUDE.example.md` changed since you last read them, with the command
   that shows the difference, and when the record is missing or out of date.
3. **Bring the copies level.** `sh $KIT/tools/update.sh` (`--dry-run` shows what it would do). A file you edited is
   never overwritten or deleted. A skill of your own, one that is not in the kit, is never touched or reported. The tool
   keeps a record, `.kit-version`, in your skills folder: the kit commit and one hash per file as installed. It is
   plain text and sorted, so you can keep it in Git. It also installs the library files (readme, specification,
   sources, licences) into `_library/`, so the licences travel with the text; a hand-written `_library/COMMIT` is
   left alone, because the record replaces it.
   The first run has no record: a file equal to the kit, or to any earlier version of that file in the kit's Git
   history, counts as untouched; anything else counts as edited. A download of the kit has no history, so a difference
   counts as edited, and the tool says so. The name-clash rule needs that history too: in a download, kit files can be added to a
   skill of your own that has a kit skill's name, so use `org.skills_skip` for such a name. A change of the executable
   bit alone is not compared. Note what "untouched" means on a first run: a file that equals an old
   version of the kit is replaced, also when you went back to that version on purpose.
4. **Improve a shared skill in the kit, never in the copy.** If you have an improvement that helps everyone, change the
   skill in your clone of the kit, merge it there, then run `update.sh`: your copy takes it and stays level. An edit
   made in the copy is only ever named; the next kit change to that file is not taken either. If the change is only
   yours, keep a skill of your own under another name.
5. **Templates are copies too.** `update.sh` never writes a template. When `--check` says one changed, run the
   `git diff` command it prints, take what you want into your `AGENTS.md` or `CLAUDE.md` (to see the new template filled in:
   `sh $KIT/tools/fill-template.sh $KIT/AGENTS.example.md <a scratch file>`, then `diff AGENTS.md <that file>`), and then
   run `sh $KIT/tools/update.sh --templates-read` to record that you read this version. Do that once right after you
   fill in a template, so later changes are reported.
6. **The rest.** Compare your organization file with the new example, so you see keys you have not set:
   `diff ~/.config/2ndbrain/ORGANIZATION.md $KIT/ORGANIZATION.example.md`. A new key has a default in its tool, or
   the tool stops and names it. Run the three checks of step 4 again; a red run after an update is a report for the
   maintainers. In your CI, move the `ref` of the kit checkout to the new commit you reviewed. If you forked and
   changed a tool, merge the update on a branch and run the tests before you use it.
7. **Go back.** If the new version breaks something, check out the version you wrote down in step 1 (a tag, or the commit
   from `rev-parse`) and run `update.sh --any-branch` again. Files you did not touch return to that version; a file you
   edited stays as it is. A skill that only the newer version has stays too, named as gone from the kit: delete its
   folder, or your agent keeps obeying it. A version from before `update.sh` existed (before pull request 36) has no
   such tool: delete the skill folders you did not edit and copy them again. Your organization file and your notes are yours and the update did not change them; a key you
   added for the new version is then simply unused. The `ref` of the kit checkout in your CI goes back too.

The rule behind all of this: when the tool cannot prove that a file is untouched, it keeps the file, says so and exits 1.
A file is replaced or deleted only when it equals what the tool installed (or an earlier kit version), is hashed again
right before the change, and no other name differs from it only in case. A file it cannot read stops the run before
anything is written. So no backup folder is needed: what the tool overwrites is text that Git keeps in the kit. If a
run fails midway, run it again.

The tool refuses, and writes nothing, when the kit checkout has uncommitted changes in `skills/` (the record must
name a real commit) or is not on its default branch (`--any-branch` allows it), and when a skill folder holds a
symlink. Every file is written beside its target and renamed, so an interrupted run leaves whole files and a rerun
finishes the job.

## Versions

Releases are tagged `vX.Y.Z`. A tag `vX.Y.Z-rc.N` or `vX.Y.Z-beta.N` is a prerelease of `vX.Y.Z`, to try before
it comes out; it is never the Latest release. What the number tells you when you take a release:

| Change | What it means for you | What to do |
|---|---|---|
| Patch (`0.1.1`) | A fix or a text correction. No setting or tool is renamed, no file form changes, and nothing new can turn your checks red. | Take it after a glance at the changelog. |
| Minor (`0.2.0`) | A new tool, setting, skill or check. A new check may turn red on a workspace that was green: it says what it found and the changelog names it. | Read the changelog, run `update.sh --check`, then the checks of your setup. |
| Major (`1.0.0`) | A renamed or removed setting or tool, or a changed file form (the list of planned work, `.kit-version`, the ship record). There are no aliases for old names: you change your files. | Read the changelog before you update, and change your organization file, lists and CI to match. |

While the first number is 0, the kit is young: a change of the kind in the major row goes into the middle number, so
read the changelog of every minor version before you take it. A major release, and `1.0.0` itself, is made only when
the maintainer has said yes to that version, and the kit's own `release.sh` refuses it without that (`KIT_MAJOR_YES`).

## Pushes to a public repository

A plain `git push` checks nothing. In a public repository every push goes through the kit, and work that is not
ready, or may not be public yet, goes to a private archive.

| What | How |
|---|---|
| Install the guard | `sh $KIT/tools/install-hooks.sh` in each clone of a public repository. `start-branch.sh` runs it too. One install covers every worktree of the clone. It installs when any remote is public, not only origin. A `pre-push` hook that was there is kept as `pre-push.kit-chained` and still runs. |
| Push a branch | `ship.sh`. It runs `check-public-push.sh` on what the branch adds first, then pushes through `push_marked`: a marker file, named in `KIT_PUSH` for that one push, that holds the head and the branch. |
| Push a tag | `release.sh`, also with a marker for that one tag. |
| Keep work that is not ready | `sh $KIT/tools/archive-push.sh [<branch>]`. From a public repository it goes to `archive.repo` (which must be private, as GitHub says) as `refs/archive/<owner>-<repo>/<branch>`; from a private one to that repository as `refs/archive/<date>/<branch>`. It never pushes a branch, and it reads the ref back after the push. |
| Find what got past | `sh $KIT/tools/privacy-sweep.sh <owner/repo> --unshipped`, daily. |

The hook first resolves where the remote points (`url.*.insteadOf`, and an SSH host alias through `ssh -G`). It refuses, on a remote that GitHub calls public, whose visibility it cannot read, or whose host it cannot resolve to a known one:

- any `archive/` branch or tag and any ref under `refs/archive/`, with or without the marker;
- any ref that the marker of this push does not name, with that exact commit. Extra refs that `push.followTags`, a push refspec or mirror add are refused too. A bare `KIT_PUSH=1`, exported or not, is no marker. A deletion passes: it publishes nothing.

`check-public-push.sh` refuses, in the commit messages, the added lines and the file paths of the branch: a folder of
your workspace (a file under `raw-archive/`, `org.notes_dir`, the folder of each `products.<name>.list` with `notes/` or `work/` in
front, and the `private.path.*` rows); a row ID where `public_ids` is no; private text (`check-private.sh`); and a file
whose content or path is a file of one of the `private.repo.*` repositories, read with `gh` once per run. A private
tree that cannot be read whole refuses: the check fails closed. A match by path alone counts only for a path the
public repository does not have yet (on the merge base or the default branch), and passes with
`KIT_FOREIGN_OK="<reason>"`; a match by content never does. The added lines of each file are checked with that
file's path (`check-private.sh --file-as`), so a `private.allow_path` row allows its names there as in the tracked
file; in a commit message, a title or a branch name the name is still refused. In a `.ts`, `.tsx`, `.js`, `.mjs`,
`.py`, `.json`, style or markup file (`.css`, `.html`, `.svg`, `.jsx`, `.vue` and the like) a string that is wholly SVG path data (`"m19 6l45 2"`, also the escaped `d=\"...\"` of JSON)
is left out of the row-ID scan; a string with any other word in it, or with a row ID whose prefix has two or three
letters (`SA12`), is scanned whole (a one-letter prefix is not checked inside pure path data). Paper sizes `A0` to `A10`, `B0`
to `B10` and `C0` to `C10`, and the words of the `ids.word.<n>` rows of the organization file (one repository or all),
are no row IDs unless the list holds that ID. The name of a file the branch adds is read for row IDs too. A row-ID hit names every token of its line,
the file, the short commit hash and the line number in that file in that commit. Every pushed commit is public: a
token a later commit removes still counts, so fold unpushed commits into one. A row ID that is a known false positive
in the added lines passes for one run with `KIT_ID_OK="<token>:<reason>"` (several pairs separated by spaces; a
reason is one word, joined with hyphens such as `path-data`), printed with its reason; a pair with no reason stops the
check, and commit messages never get it.

It reads only what the branch adds, commit by commit: every commit that neither the default branch, the left side of
the range nor the remote copy of the branch (`--branch <name>`, which `ship.sh` passes) holds is published, also one
whose change a later commit takes back. A commit already on the remote branch is public already and is not read
again: a later commit could not take it back without a force push. Each commit is read against its first parent (a merge too), as
text, so a `-diff` or `binary` attribute hides nothing; a file git still calls binary is read whole. A line, or a
file, that is also in the same file on the merge base with the default branch or on the default branch is not new: a
line already public, or a merge of the default branch into the branch, adds nothing. The left side of the range
never moves this line base. A failed read of a private tree is made again, three reads in all; an
empty private repository counts as one with no files.

Vendored third-party files are left out of the row-ID scan, because minified code is full of letter and digit tokens.
In a markup file, `.svg` included, the value of a `d="..."` attribute of a path (a command letter followed by digits)
is left out of that scan; the rest of the file is read.
A file counts as vendored when its path is under a folder `vendor/` or `third_party/`, when its name ends `.min.js` or
`.min.css`, or when the `.gitattributes` of the default branch (at the merge base) marks it, so the mark lands before the files it covers; for example `site/lib/** linguist-vendored` (or `linguist-generated`
for generated files). The private-text and foreign-file checks still read those files.

How a push is known as the kit's: the marker only tells the hook. Afterwards, the ship record that `ship.sh` posts on
the pull request (`kit-ship: head=<commit> ...`) is the mark. `privacy-sweep.sh --unshipped` lists every branch but the
default one whose head has no such record on a pull request of that branch from the repository itself (not a fork).

What the guard cannot do: `git push --no-verify` skips every hook, and anyone can write a marker file by hand. A record is
a comment anyone who can comment may write. The hook stops a slip, not someone who means harm, so the daily sweep is
the backstop. A branch name is checked for a row ID by `ship.sh` only: one pushed with `--no-verify`, or from a clone
without the hook, is public before any check, and `privacy-sweep.sh` lists it. The content check compares only with the default branch of each private repository.

## Batches and stacks

The rule, as one place can hold it:

- Related open rows are planned as one batch: rows that touch the same files, the same part, for the same release line. One batch is one worker brief and one pull request, whose text closes every issue of the batch and names every row (`Row: XY12, XY14` and `Closes #12, closes #14`; GitHub needs the word before each issue; where row IDs stay out of public text, `Row: none, the public issue names the work` and the issues alone).
- A batch of more than about 400 changed lines, too much to read at once, becomes a stack: one branch per step, each made from the one below, each pull request on the branch below it. One reader reads the deltas in order and posts a verdict on each head.
- Never in a batch: a refactor (its own pull request), a security fix together with public feature work, and two products in one pull request.

`plan-batch.sh <product>` proposes batches from the list: open rows that name the same file (`tools/land.sh` and `land.sh` meet) or start with the same part word (`vpn: ...`). A row that names security or a refactor is printed alone. It only reads; you choose.

Ship and land a stack of two, from the worktree of each branch:

```sh
sh $KIT/tools/ship.sh "feat: lower step" body-1.md                       # into main
sh $KIT/tools/ship.sh "feat: upper step" body-2.md --base feat/lower-step  # into the lower branch
sh $KIT/tools/post-review.sh <PR 1> review-1.md                          # the reader, lowest first
sh $KIT/tools/post-review.sh <PR 2> review-2.md
sh $KIT/tools/land-stack.sh <PR 1> <PR 2>
```

`land-stack.sh` lands `<PR 1>` with `land.sh`. Then it moves the base of `<PR 2>` to main and merges the new main into its branch: a merge, never a rebase or force push. It runs `ship.sh` again there, so the new head gets its own ship record and its own CI run. The merge makes a new head, and a verdict counts only for its exact head. So the run stops with `no verdict of the reader on the head <sha>`. The reader reads that delta and posts a verdict on the new head, and you run `land-stack.sh <PR 2>` again. Each pull request closes its issues and marks its rows as it lands. `land.sh` alone refuses a pull request whose base is not the default branch, and says how to go on: `land-stack.sh <lower> <upper>`, or, when the lower one is already on main: move the base (`gh pr edit <n> -R <repo> --base main`), merge `origin/main` into the branch, run `ship.sh` again, get a verdict on the new head, then `land.sh`.

## When something refuses

A refusal is the tool doing its job: it prints the rule and what to change. Do not edit a tool to get past
one. If a refusal is wrong, open an issue with the command and the output, with private text removed.

## When ship.sh refuses a new head

A commit pushed after `ship.sh` (a review fix) leaves the pull request with a record for an earlier head only, and
`land.sh` refuses it until `ship.sh` has posted a record for the new head. `ship.sh` posts that record only after its own
checks pass on the new head. Its last line names the check that refused. Run the commands in the worktree of the
branch:

| `ship.sh` says | The way past |
|---|---|
| `uncommitted changes` | `git status`, then commit what belongs to the change and move the rest away; `sh $KIT/tools/ship.sh "<title>" body.md` |
| `<branch> does not hold origin/main` | `git fetch origin && git merge origin/main` (never a rebase or force push: a pushed branch moves its base by a merge; `check-commits.sh` passes git's own subject for a merge of the default branch, known by its parents, not its text; a merge of any other branch needs a subject in the form of `org.subject_pattern`; `land.sh` squash-merges, so the merge commit never reaches main), run your checks again, then `ship.sh` |
| `a commit fails the checks above` (author, subject, private text) | The commit is pushed and the kit never force pushes, so it stays in the branch. Make a new branch with one clean commit and ship that as a new pull request (below) |
| `the title does not match <pattern>` | Write a title in the form of `org.subject_pattern` or `products.<name>.subject_pattern` (by default `<area>: <text>` or `<area>(<scope>): <text>`; `Release v1.2.0` always passes), then `sh $KIT/tools/ship.sh "<title>" body.md`, which puts it on the open pull request |
| A refusal of the text (`Row:` line, an issue of another repository, `Skills read:`, private text, a word that describes a fault) | Fix the text file you pass to `ship.sh`, then `ship.sh` again, which puts it on the open pull request |
| `the branch name holds a row ID` | The branch name is public. Make a new branch without the ID (`start-branch.sh` leaves it out where `public_ids` is `no`) and ship that as a new pull request (below) |

The same checks of public text (row IDs where `public_ids` is `no`, private text with the `private.word`,
`private.client` and `private.competitor` rows, and words that describe a fault) also run in `post-review.sh` on the
review and on the live title, branch name and text of the pull request, in `merge-when-green.sh` (and so `land.sh`) on
the live title and text right before the squash commit is made of them, in `merge-when-green.sh` also on the comment that names the checks passed without, and in `release.sh` on the notes. A title or
text edited after `ship.sh` (`gh pr edit`, the web) is refused there: reword it with `gh pr edit`, then run the tool
again. On a line `Skills read:` the names of skills that exist (a folder with a `SKILL.md` in the kit's `skills/` or in
`org.skills_dir`) are not read for the fault words; every other word there is.

A new branch for a commit that fails the checks, with `<old>` the branch of the refused pull request:

```sh
git fetch origin
git checkout -b <kind>/<slug>-2 origin/main
git merge --squash <old>
git commit                                    # as the author the checks ask for, with a subject that matches
sh $KIT/tools/check-commits.sh
sh $KIT/tools/ship.sh "<title>" body.md       # a new pull request, with its own record
gh pr close <old PR> --comment "Replaced by #<new PR>."
```

The new head needs its own read: post the review on it with `post-review.sh`, then `land.sh <new PR> <new head sha>`.
Do not merge the old pull request by hand to get past `land.sh`: the plan would not follow it.

## No CI: the local gate

A repository without CI has no check that can be green, so `land.sh` refuses it with "no checks". Set
`products.<name>.ci` to `none` in your organization file, and the gate moves into the review. The setting is for a
repository without code: a pull request that changes a source or build file is refused, so the pull request that brings
the first code brings its CI workflow and removes the setting. `products.<name>.code_paths` (a `grep -E` pattern,
letter case ignored) says what counts as code.

A repository with code and no CI on purpose, landing on its local gate, sets `products.<name>.code_paths` to `^$`,
which matches no file, so nothing is refused. Add the row before you update the kit, or every code change is refused.

- Every change needs a `Verdict: ready` review on its head, whatever `require_review` says.
- That review holds a line of its own, in this form, naming the commands run on exactly that head:

  ```
  Local gate: passed on <full head sha>: <the commands run>
  ```

  For example `Local gate: passed on <the 40 characters of the head sha>: sh tests/run.sh, shellcheck tools/*.sh`.
  A line for another head, a list item, a line that says anything but `passed`, or one that names nothing after the
  second colon does not count.
- `post-review.sh` refuses a `Verdict: ready` review without that line before it posts it, with the line to add.
- `land.sh` then reads no check (it calls `merge-when-green.sh --no-ci`) and no CI run on the default branch: its last
  line ends `main: no CI (products.<name>.ci is none)`. `merge-when-green.sh` by itself refuses such a product.

Without the setting nothing changes. Any other value than `none` stops the tools, so a typing mistake never removes a
check.

## A review of an interface change says what was looked at

Set `products.<name>.interface_paths` to the paths that hold your interface, patterns for `grep -E` separated by
commas (`^src/components/, \.css$, \.tsx$`). `post-review.sh` then refuses a `Verdict: ready` review of a pull request
that changes such a file without a line of its own that ends in the full head sha:

```
Interface: home and pricing at 390 and 1440 px, light and dark, keyboard only; within 1 px of the approved picture on <head sha>
```

A change that shows nothing new says so in the same line, with the reason: `Interface: nothing visible changes, only
names of props, on <head sha>`. The line stays in the posted review. A line on another head does not count. Without
the row nothing is asked. `land.sh` does not ask for the line, so a review posted by hand on GitHub passes it.

## No release without a walk

Unit tests and a green CI do not show that a person can install the product and use it. So a head that releases or
deploys needs a walk, recorded in its review:

- Walk every real user flow on that head, the way a person uses the product: install, first run, the main tasks,
  update and uninstall where they apply. For a page that is every page, link, form and switch, at phone and desktop
  width, with the keyboard only.
- Write the edge-case list before the walk and try each case: empty, very large and hostile input, no and slow
  network, missing permissions, a second run, an interrupted run, each system and architecture you ship, non-English
  text, dark mode, zoom 200%. A case that does not apply is named with the reason.
- Fix each failure, with a test that pins it, before the release.
- Keep the record (what was walked, each edge case and its result) beside the review text, and put a line of its own
  in the review:

  ```
  Walk: <the flows walked and the edge cases, with their results> on <full head sha>
  ```

  After `Walk:` any character that is no blank counts as the start, so the line may start with a path
  (`Walk: /en/privacy and /id/privacy at 1440 and 390 px, ... on <sha>`). It may be written as a heading: `#`, `##` or
  `###` and a blank before `Walk:`. A line for another head or a short sha, a list item (`-`, `*`, `+` or a number), a
  quoted line, a heading mark of more than three `#` or with no blank after it, or a line that names nothing before
  `on` does not count; the refusal says which of these it is and the form that counts. A reader who finds no walk on
  such a head gives a medium finding.

`land.sh` holds such a head until a `Verdict: ready` review with that line is on it, whatever `require_review` says, and
`post-review.sh` refuses to post a ready review without the line, when the head:

| Trigger | How the tools see it |
|---|---|
| is a release branch | the branch of the pull request starts with `release/` |
| releases a version | its patch of a `CHANGELOG.md` (in any letter case, such as `changelog.md`), at the top or in a folder, adds or takes away a version heading: `##` or `###`, then a version, as in `## v1.2.0`, `### 1.2.0 - 2026-12-22`, `## [1.2.0]` or `## Version 1.2.0`. A new entry under `## Unreleased` is no release; a heading only edited (its date fixed) counts as one. When GitHub gives no patch for the file, it counts as one. Another form of release (a date heading, a file of another name) is covered by a `release/` branch or by `deploy_paths` |
| deploys | it touches a path that matches a pattern of `products.<name>.deploy_paths` (patterns for `grep -E`, separated by commas, such as `^deploy/, ^wrangler\.toml$`) |

`release.sh` asks the same of the tagged commit: it must be the squash merge of a pull request (`(#n)` at the end of its
subject) whose head has a `Verdict: ready` review with the `Walk:` line on that head, by you or a login with write
access, and it must hold that head and nothing else (the same tree). A head pushed straight to the default branch is
not tagged, nor a merge that took in other changes of the default branch the walked head did not have.

A release is one pull request. If it was split over several, rebase the last pull request onto the others, walk it
again on its new head, and post the review with that `Walk:` line; its squash merge is the commit to tag. The walks of
several pull requests never add up to one: none of them saw the tree that ships. Each refusal of the walk check in
`release.sh` says this way out.

Small fixes and docs pass without it. `products.<name>.require_walk` is `yes` by default; `no` turns the check off for
a product. Another value, a pattern `grep -E` cannot read, or a branch or files list that cannot be read stop the
tools, so a typing mistake never removes the check.

## A soak before a tag

A soak is a set of runs of the product over several days before a release, such as a daily run of each test kind
against the release candidate. A calendar says how many days went by, not how many runs took place. So `release.sh`
counts the runs in a log before it tags, when the product asks for a soak with three keys of the organization file:

| Key | Value |
|---|---|
| `products.<name>.soak_days` | the number of days, 1 to 999 |
| `products.<name>.soak_kinds` | the kinds of run, separated by spaces or commas, such as `blue red` |
| `products.<name>.soak_evidence` | the evidence log, a path relative to `org.notes_dir` (as `list`) |

The file holds this table only: every table row in it is read as a run. The log lives in the notes, not in the repository: a run on the commit to tag cannot be written into that commit, and
the notes of a public product stay private. It is a Markdown table with these columns, in this order:

```markdown
| Date | Kind | Commit | Run | Verdict |
|---|---|---|---|---|
| 2026-12-05 | blue | 0123abc | https://ci.example/run/41 | pass |
| 2026-12-06 | red | 0123abcdef0123abcdef0123abcdef0123abcdef | 42 | fail |
```

- Date: the day the run took place, `YYYY-MM-DD`. Write the row that day: no backfill.
- Kind: one of `soak_kinds`, in any letter case.
- Commit: the commit the run tested, full or short (7 characters or more), in backticks or not.
- Run: the run's id or address. It is not read; it is there so a person can check the row.
- Verdict: `pass` or anything else; only `pass` counts, in any letter case.

A row counts when its verdict is `pass`, its commit is the one to tag, and its date lies in the window: the
`soak_days` days that end today, the local date of the machine that tags (`KIT_DATE` sets today in tests). A date in the future, before the window or not a real
date does not count, and two runs of one kind on one date are one day. Rows that are not of this form (the header, the
line under it) are skipped. When any kind has fewer days, `release.sh` names each such kind and the dates it counted,
and makes no tag:

```text
soak: too few passed runs on <sha> in <log> from 2026-12-05 to 2026-12-07: blue: 1 of 3 days (2026-12-07); red: 0 of 3 days. ...
```

The soak counts runs on one commit, so a fix during the soak starts it again. With none of the three keys set nothing
is checked; one or two of them alone, a `soak_days` that is no whole number from 1 to 999, or a log that is not there
stop the tool, so a typing mistake never removes the check.

## Test kinds before a tag

A release names, for the commit it tags, each kind of test that ran on it and where the proof is: static checks,
unit, integration, contract, end to end, visual and accessibility, security, budgets, and release and operations
(kinds 1 to 9). `release.sh` reads that list before it tags when the product sets these keys of the organization file:

| Key | Value |
|---|---|
| `products.<name>.kind_evidence` | the evidence file, a path inside the repository, or else inside `org.notes_dir`; no `/`, `~/` or `..` in front or inside |
| `products.<name>.kind9` | `yes` when the product has migrations or host steps, so kind 9 is needed too; `no` by default |
| `products.<name>.part` | optional: `cli`, `cloud`, `web`, `app` or `library`, the rows "CLI", "API and cloud", "Web front", "Native apps" and "Design libraries" of the table of which kinds a product part needs |

The evidence file holds a Markdown table whose header is exactly these columns, in this order; only that table is read:

```markdown
| Kind | Commit | Evidence | Exception |
|---|---|---|---|
| 1 | 0123456789abcdef0123456789abcdef01234567 | https://ci.example/run/41 | |
| 6 | 0123456789abcdef0123456789abcdef01234567 | | not needed for this part |
| 7 | 0123456789abcdef0123456789abcdef01234567 | https://ci.example/run/43 | security release: mutation after |
```

- Kind: 1 to 9, or `kind 1` to `kind 9`.
- Commit: the full 40-character sha of the commit to tag, in backticks or not. A short sha does not count.
- Evidence: an `http://` or `https://` address, a run id made only of digits, or the path of a file that exists, from the repository root or `org.notes_dir`. Anything else (`not run`, `skipped`, `pending`, `n/a`, `failed`, `no`, an empty cell) is no evidence.
- Exception: empty, or one of the exceptions the test rules allow:
  - `not needed for this part`: only for a kind the part leaves out. With `part` set, the kinds its row leaves out (`cli` and `cloud`: 6; `web`: none; `app`: 8; `library`: 5, 7 and 9). Without `part`, kinds 5, 6 and 8 (kind 7 only with `part` `library`); never kinds 1 to 4, and never kind 9 when `kind9` is `yes`;
  - `security release: mutation after`: kind 7 only, and still with evidence of the mutation run made before the tag; the rest runs after it.

Each kind 1 to 8, and 9 with `kind9 yes`, needs a row on the commit to tag with evidence or an allowed exception. Two
rows of one kind on that commit that disagree (one covers it, the other does not) stop the tag. When any kind fails,
`release.sh` names each one and why, and makes no tag:

```text
kinds: <file> does not cover <sha>: kind 5: evidence "not run" is no http(s) address, run id of digits or file that exists; kind 8: no row. ...
```

With `kind_evidence` not set, `release.sh` prints one line that the kind gate is off and goes on. A `kind9` other than
`yes` or `no`, an unknown `part`, a path that leaves the repository or the notes, or a file that is in neither place
(the refusal names both) stops the tool.

## The repository's own release gate

A repository may keep a gate of its own: a script that must pass, or steps a person does. `release.sh` holds the tag to
it when the product sets these keys of the organization file; without them nothing changes:

| Key | Value |
|---|---|
| `products.<name>.release_gate` | a command, such as `node scripts/release.mjs --check vX.Y.Z`; `vX.Y.Z` in it becomes the version |
| `products.<name>.release_workflows` | the workflows that must have run on the commit, by the name GitHub shows, separated by commas, such as `CI, Apple tests` |
| `products.<name>.release_steps` | the names of the steps done by hand, separated by commas, such as `Release candidate, Screen reader walk` |

- The command runs with `sh` in the top folder of the checkout, also with `--dry-run`, and its output is shown. The
  checkout must be at the commit to tag with no change in a tracked file, as the gate reads the files there. An exit
  other than 0 refuses the tag. In a pipe (`node gate.mjs | tee gate.log`) a part that fails counts only where `sh` has
  `pipefail` (macOS has it, older Linux systems do not): there let the command return the exit of the gate itself. After
  the command the tags and the default branch on origin are read again, and a change there refuses the tag.
- Each step needs a line `<step>: <result>` in the notes file (a list item or a check box is fine). A step you leave out
  says so there: `Screen reader walk: not run, no device`. The notes are published with the release.
- Each workflow needs a completed, successful run on the commit to tag, whatever started it. Write its name, not its file
  (`CI`, not `ci.yml`). The refusal gives the command that starts it when it has `workflow_dispatch`. Without this key a red or
  unfinished run refuses the tag, but a workflow that never ran is not noticed.
- To tag although the command failed or a workflow has no such run, give the reason: `--without-gate "<reason>"`. The published notes then say
  `Not run: "release gate" (<reason>)`, and the RELEASED line names it.

## Dates in content and the day of the merge

A test that compares the date on a page with the date of the last commit passes on the pull request and can fail on the
default branch. The squash commit GitHub makes has the moment of the merge as its author date and its committer date,
not the date of the work. So a merge after midnight, or days after the page was written, moves the commit past the date
on the page.

Compare with something the merge cannot move. On the pull request: when the text of the page differs from
`origin/<default branch>`, its date must differ from the date there too. That reads no clock and no commit date. On the
default branch there is nothing left to compare, so the test passes there.

## A deploy never goes backwards

A deploy that runs when a tag arrives can put an older release live: a tag made by hand on a stale commit, or a
workflow run again for an old tag. `starter/tools/check-deploy.sh` refuses that. It needs only `git`, so copy it into
your repository and run it in the deploy workflow before the deploy step:

```sh
sh tools/check-deploy.sh <tag> <live commit | none> [--rollback]
sh tools/check-deploy.sh <tag> --live-file <file> [--rollback]
```

- The live commit is the full sha your last deploy put live. Let the deploy write it to a file it serves (such as
  `/version.txt`), read it back before the next deploy, and pass it, or pass the file with `--live-file`. `none` means
  nothing was deployed yet. A file that is missing or empty is refused, never taken for `none`.
- It refuses a tag whose commit is older than the live commit (an ancestor of it). The same commit passes (a deploy
  run again), a newer one passes, and one on another line of history passes with a note.
- `--rollback` puts an older release live on purpose. In GitHub Actions it counts only in a run started by hand
  (`workflow_dispatch`), never in one a push or a tag started.
- It needs the whole history: check out with `fetch-depth: 0`. Check out the tag itself (`ref:`), so a run started by
  hand deploys the tag it checked, not the head of the branch it was started on.

The steps of a workflow, as a sketch (the address and the deploy command are yours):

```yaml
on:
  push:
    tags: ['v*']
  workflow_dispatch:
    inputs:
      tag: { required: true }
      rollback: { type: boolean, default: false }
jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@<full commit sha> # pinned
        with: { ref: "${{ inputs.tag || github.ref }}", fetch-depth: 0, persist-credentials: false }
      - name: No deploy backwards
        env:
          TAG: ${{ inputs.tag || github.ref_name }}
          ROLLBACK: ${{ inputs.rollback && '--rollback' || '' }}
        run: |
          curl -fsS https://example.com/version.txt >live.txt
          sh tools/check-deploy.sh "$TAG" --live-file live.txt $ROLLBACK
      - name: Deploy
        run: <your deploy, which writes the deployed commit to version.txt>
```

## A deploy is live

A deploy that ended green has not yet reached every reader. A CDN takes a while to carry a new version to all its
locations, and until then a read may still get the build before; a cache rule can also keep a file that changes with
each release for a year. `starter/tools/check-live.sh` reads the site after the deploy and says so. It needs only
`curl`, so copy it into your repository and run it after the deploy step:

```sh
sh tools/check-live.sh https://example.com <deployed commit> [--page <path>]... [--build-id <id>] [--tries <n>] [--wait <seconds>]
```

- Each page (default `/`) names its build in its head as `<meta name="release" content="<full commit>">`. This works
  for any framework and for static pages. A Next.js site without it may pass `--build-id` with the `.next/BUILD_ID`
  of the deployed build: Next writes its first 24 characters after the doctype. The meta comes first.
- It reads every page `--tries` times (default 20), `--wait` seconds apart (default 9: about three minutes), without a
  query string. Every other answer is logged as an `old:` line with its time. Any other answer in the last quarter of
  the reads fails: the old build is still served at the end. A page that names no build is unknown and fails.
  The reads are samples from one place: an old answer after a new one warns that two builds were served side by
  side, and a pass is no proof that every location of the CDN serves the new build.
- It reads `Cache-Control` of `/llms.txt`, `/sitemap.xml`, `/robots.txt` and the web manifest. A shared cache lifetime
  of a day or more fails (`s-maxage`, or `max-age` when there is no `s-maxage`). A `max-age` under a day on one hashed
  file under `/_next/static/` that the first page names warns; a base path is kept, and a file on another host is
  skipped.
- It makes one conditional read (`If-None-Match` with the ETag it just got) of the first page and of `/llms.txt`. A
  304 with a shared lifetime of a day or more fails: a cache rule that skips the 304 can leave one there.
- It prints one line per check (`pass:`, `warn:`, `fail:`, or `skip:` for a file the site does not serve) and exits 0
  only when nothing failed. It only makes GET reads and sends no cookie and no token.

The step of a workflow, as a sketch:

```yaml
      - name: Deploy
        run: <your deploy>
      - name: The new build is live
        run: sh tools/check-live.sh https://example.com "$GITHUB_SHA" --page / --page /pricing
```

## The language addresses of a site

A site in English and Indonesian can keep its addresses apart by language, so that a search engine and a cache see
one page per address. `starter/tools/check-lang.sh` reads a site and says where it differs from this scheme:

- `/en/*` and `/id/*` answer 200 whatever the visitor's language or country. Each page names itself as canonical and
  links `hreflang` `en`, `id` and `x-default`, with `x-default` on `/`.
- The root `/` is only a picker: 307 to `/en` or `/id`, with `Cache-Control: private, no-store`, and it follows the
  cookie `lang`.
- An old English address without a prefix answers 308 to `/en/<same path>`. A 308 to another page or anchor under
  `/en`, or to an outside https address such as a docs site, is a note; a 200 or a 307 is a fault.
- `/en` and `/id` send no `Set-Cookie`. The page script sets the cookie `lang` through `languageCookie(lang)`.

```sh
sh tools/check-lang.sh https://example.com [--old <path>]...
```

- Each case is read four times: with no extra header, with `Accept-Language: en-US`, with `Accept-Language: id-ID`
  and with `cf-ipcountry: ID`. The root is also read with the cookie `lang` set to `en` and to `id`.
- `--old` names an old address to try, more than once (default `/pricing` and `/docs`). One that answers 404 under
  `/en` too is skipped.
- It prints one table per check: the header set, what was expected, what was seen, and `ok`, `fault` or `note`. It
  exits 1 on any fault.
- Any Set-Cookie on an `/en` or `/id` answer is a fault: the page script sets the cookie `lang`. A note is no fault:
  a page whose HTML does not hold `languageCookie` ("not seen": the script may set the cookie another way).
- It reads `/en`, `/id`, the root and the old addresses; deeper pages under `/en/` and `/id/` are not read.
- It always ends with `not seen: requests from outside this machine's country`: a CDN may replace the
  `cf-ipcountry` it sends, so a visitor from another country can still get another answer.
- A host that a row `lang_check.skip.<n>` of your organization file names is skipped whole, such as a docs site in
  one language.
- It makes only GET reads, one a second, with a generic User-Agent, follows no redirect and sends no token.

## The pages of a site

`starter/tools/check-pages.sh` reads a site's pages as served (the home page, the pages you name, then the sitemap
while the requests are under `--max`, one a second) and reports what a newcomer would trip on:

```sh
sh tools/check-pages.sh https://example.com --page /product \
  --words docs/words-id.txt --features docs/features --allow docs/site-allow.txt \
  --newest v1.2.3 --readme README.md
```

| Check | Fails or warns on | Needs |
|---|---|---|
| `words` | a banned word form on the pages of one language (`--lang`, default `id`), affixed forms too | `--words`: one word or phrase a line, `!phrase` for an exception |
| `features` | a feature that neither `/` nor a `--page` page names | `--features`: one a line (`name \| other name`), or a folder of feature pages |
| `links` | a link that leaves the site without `target="_blank"`, `rel="noopener"`, a visible mark and a name that says it opens a new tab; a same-site link, mail, tel or download that opens one | |
| `newcomer` | warnings only: two install commands for one installer, no contact link, no issues link, links to the branch `main` | `--readme` adds your README's commands |
| `version` | the site offers an older version than `--newest`; only a version beside the product's name or in its install or release address counts, else it is not known | `--newest`, `--name` (default: the first label of the host) |
| `docs` | a note: present, missing (404 and no `/docs` in the sitemap) or not known | |

The `--allow` file holds reasoned exceptions, one a line, such as `feature Dry run: ships next month` or
`link https://my.example.com/sign-in: signing in stays in the same tab`.

With `products.<name>.site` in the organization file, `sync-check.sh` prints the docs and version lines of the site
against the newest release, and `products.<name>.site_hold` (`YYYY-MM-DD <reason>`) says why a site is held back.
Run the check after a release, once the site is deployed.

What no tool here can judge, so a reviewer reads it at each release:

- what the pages call "Coming soon" is not described as usable in the docs, and the other way round;
- every button that promises an action (download, sign up, buy) does that action;
- one way to get started, the same on the site and in the README;
- one list of platforms and one list of prices, the same everywhere.

## The speed of a page

`starter/tools/check-speed.sh <address>...` measures with one Lighthouse version and one profile and prints both on
each line, so numbers of two sites can be compared. It installs nothing: the version it names must be on the `PATH`
or named by `KIT_LIGHTHOUSE`.

## Secret scan in CI

`starter/tools/secret-scan.sh` scans the commits of a pull request or of a push for secrets with gitleaks 8.30.1. Copy it to
`tools/secret-scan.sh` and paste this job into your workflow:

```yaml
on:
  pull_request:
  push:
    branches: [main]
    tags: ['v*']

permissions:
  contents: read

jobs:
  secret-scan:
    runs-on: ubuntu-latest
    timeout-minutes: 5
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
          fetch-depth: 0
          fetch-tags: true
      - name: Secret scan of the new commits
        run: sh tools/secret-scan.sh
```

- It downloads the gitleaks release from GitHub with curl and refuses it unless its sha256 equals the one pinned in
  the script. It uses no third-party Action and no licence key, and sends nothing out.
- On a pull request it scans `<base sha>..<head sha>`. On a push to the default branch it scans from the newest `v*` tag
  at or behind the push's `before` to the pushed commit, and from `before` itself when there is no such tag; when
  `before` is all zeros, missing or no longer in the checkout, from the newest `v*` tag before the commit. On a tag push
  it starts at that earlier `v*` tag, else at `before`. Other tags do not count, as their push starts no run. With
  neither, it scans the whole history of the commit. So the checkout needs `fetch-depth: 0` and the tags. Locally:
  `sh tools/secret-scan.sh origin/main HEAD` (Linux x64 or macOS arm64).
- Give the job no `concurrency` group on a push, or one of its own per commit (`secret-scan-${{ github.sha }}`). In a
  group per branch GitHub keeps only the newest waiting run and drops the others. The start at the last `v*` tag makes
  the next push read those commits too, but a repository with no `v*` tag yet has only `before` to start from.
- The whole-history scan is bounded only by the job's `timeout-minutes`. On a big repository it can run out and turn
  the job red, which is safe: nothing passes unread. Raise the timeout for that run.
- A merge commit is diffed against its first parent, so text added while resolving a merge is scanned too. An error
  from git, such as a range that does not resolve, fails the job.
- Files that git treats as binary are read too, so a range with many images or archives takes longer (about three times
  as long on a diff of 236 MB). Raise `timeout-minutes` for such a repository.
- The run on the release head is the kind 7 secret-scan evidence: a squash merge makes a new commit, which the pull
  request's run never saw.
- A finding fails the job. The log shows the rule, the file, the line and the commit of each finding, never the
  secret: gitleaks runs with `--redact` and the script prints only those fields.
- The scan reads each commit, so removing a secret in a later commit does not clear the finding: rotate the secret. A
  finding on the default branch comes back on every push until a `v*` tag is past it or it is allowed by name.
- A false find gets a `gitleaks:allow` comment on its line in the same commit. When that commit can no longer change, it
  gets its fingerprint (`<commit>:<file>:<rule>:<line>`) in `.gitleaksignore`, or a narrow entry in `.gitleaks.toml`.
- A `.gitleaks.toml` replaces the default rules unless it extends them, so start it like this. It is the only config file the
  script reads: a `.gitleaks.json` is ignored, and so are `GITLEAKS_CONFIG` and `GITLEAKS_CONFIG_TOML`.

  ```toml
  [extend]
  useDefault = true

  [[allowlists]]
  description = "made-up tokens of the parser tests"
  paths = ['''^tests/fixtures/tokens\.txt$''']
  ```

- When the repository has a `.gitleaks.toml`, the script first runs gitleaks with it on three made-up samples (a GitHub
  token, an AWS access key ID and a private key block) and exits 3 when no rule finds one, with the names of the
  default rules. A wider rule of your own may take the place of a default one in `disabledRules`. This check cannot see
  an allowlist for a path, for a file type (`\.txt$` passes it and skips every text file) or for a value, nor a rule that
  has no sample. When the range changes `.gitleaks.toml`, `.gitleaksignore` or the file that `path` under `[extend]`
  names, the log has a line that says so: read that change in the pull request.
- What it does not catch: a password or token with no known shape, such as a plain word, and secrets in history that
  is older than the scanned range. The scan runs only after the push, so the secret is already
  on GitHub when the job fails: rotate it.
- To move to a newer gitleaks, change the version and both checksums in the script, taken from the release's own
  `gitleaks_<version>_checksums.txt`.

### Required where GitHub cannot require it

On a private repository on GitHub's Free plan no check can be made required. Set the organization row
`products.<name>.require_check` to `secret-scan` (a comma list of check names) and `land.sh` refuses to merge unless
each named check has a check run that completed with `success` on the exact head being landed.

- A check that is missing, pending, skipped or failed, or that passed only on another commit, is a refusal. When
  several runs on the head have the name, all must have passed. `--without-check` does not pass it.
- The name is the check run's name: the job's `name`, or its key when it has none. A commit status does not count.
- Only `land.sh` reads the row. A merge on GitHub, or `merge-when-green.sh` called by itself, is not held by it.

## Servers that always stop

A dev, preview or test server started with `&` or `nohup` outlives the session or agent that started it. Its parent
exits, nothing knows its number, and it keeps its port until someone finds it by hand. `starter/tools/serve.sh` keeps
the number: it runs the server in a process group of its own and writes that group to a scratch folder you made.

```sh
dir=$(mktemp -d)
sh $KIT/tools/serve.sh start "$dir" 4173 --check / --expect "<build id>" -- npm run preview -- --port 4173
sh $KIT/tools/serve.sh status "$dir"
sh $KIT/tools/serve.sh stop "$dir"
# or all in one: the server stops whatever the client does
sh $KIT/tools/serve.sh run "$dir" 4173 / -- npm run preview -- --port 4173 --client npm run test:browser
```

- `start` needs `setsid` or `perl` to give the server a session of its own, and refuses without them. It refuses a port that answers already: give each server a port of its own. It waits up to `--timeout`
  seconds (1 to 600, default 60) for an HTTP 200 on the `--check` path, or for a TCP connect without one. `--expect` proves
  the server serves the build just made, not an older one on the same port. A server that never answers is stopped,
  and the last lines of `server.log` are shown.
- `stop` first checks the group against `server.id`. While the group's first process runs, its start time must be
  the one recorded at start; when it is not, or when no start time was saved because the first process had ended first, its number went to another process, so `stop` stops nothing, removes
  the stale files and says so. When the first process has ended (a wrapper that starts the server and exits) but the
  group has members left, the group is still this one: its number cannot be reused while a member lives. Each member
  must then have started at or after the moment `start` ran (to the second); otherwise `stop` keeps the files, lists
  the members and stops nothing. Only start times are compared, so a server that renames its title is still known.
  Then it sends TERM to the whole group, children included, waits up to
  `SERVE_STOP_WAIT` seconds (0 to 600, default 5), and sends KILL. It stops only the group it recorded, never a
  process found by name. A child that calls `setsid` itself leaves the group and escapes `stop`; the warning below
  shows it when it listens.
- `run` takes the server command after `--` and the client command after `--client`, so either may hold `--` of its
  own. A word of the client command may not hold a line break. It stops the server on exit, on Ctrl-C and on TERM,
  and exits with the client's code.
- After `stop` and `run` it lists processes that still listen and work inside the current worktree: a server started
  another way. That needs `lsof`; without it, it says so.
- In an agent's brief: start every server with `serve.sh`, or keep its PID some other way, and stop it before the
  report.
