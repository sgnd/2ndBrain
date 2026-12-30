# The starter kit

A set of small shell tools, two templates and a notes skeleton that connect the whole path of a change:

```text
list of planned work (row) -> issue -> branch -> commits -> pull request -> posted review
    -> merge on green checks -> release -> a check that all of it still agrees
```

The kit is for a person or a team that works with coding agents and wants the plan, the review and the release
kept in step without remembering the steps. It holds no name, address or product of its own: everything about
you comes from one file, `ORGANIZATION.md`, which you fill in and Git never tracks.

## What is in it

| Part | Where | What it is |
|---|---|---|
| Tools | `tools/` | POSIX `sh` and `awk` scripts, one job each. They read and write your list of planned work and call `gh` for GitHub. |
| Organization file | `ORGANIZATION.example.md` | The one file of your own data. Copy it to `ORGANIZATION.md` and fill it in. |
| Templates | `AGENTS.example.md`, `CLAUDE.example.md` | Working rules for agents, with {{placeholders}} that `tools/fill-template.sh` fills from your organization file. |
| Notes | `notes/` | Plain Markdown files, ready after a clone: the list of planned work, plans, handovers and minutes, each folder with an `index.md` and one example. No app is needed: [notes are plain files](../docs/notes-are-plain-files.md). |
| Workspace | `workspace/` | The skeleton of a repository for several owners and products: notes and work trees, the folders for the rules of your assistants, rule files, a memory folder, a `.gitignore` for checkouts. Copy it; `check-kit.sh --layout` tells whether a workspace still has its shape. See [the layout](../docs/layout-owners-products.md). |
| Tests | `tools/tests/` | `walk.test.sh` walks the whole chain, `tools.test.sh` tests every tool's refusals, `update.test.sh`, `now-page.test.sh`, `layout.test.sh`, `links.test.sh`, `check-live.test.sh` and `check-lang.test.sh` test one tool each, `bug.test.sh` tests `bug-label.sh` and `bug-count.sh` on fixtures, `neutral.test.sh` tests `check-neutral.sh` and its use in `ship.sh`, `sweep.test.sh` tests `privacy-sweep.sh` against a stand-in for `gh api`, `workflow-guard.test.sh` tests `workflow-guard.sh` against a local bare repository, `push-guard.test.sh` tests `pre-push.sh`, `install-hooks.sh`, `check-public-push.sh` and `archive-push.sh` against local repositories and the `gh` stand-in, `batch.test.sh` tests a pull request that closes several issues, `land-stack.sh` and `plan-batch.sh`, `runner-install.test.sh` tests `runner-install.sh` against stand-ins, `serve.test.sh` tests `serve.sh` against a small stand-in server, `release-kinds.test.sh` tests the test kinds `release.sh` needs before a tag, `guards.test.sh` keeps the test files themselves safe, and `breakage.test.sh` proves the tests can fail. |

## The tools

Run each with `sh`. Every tool prints what it refused and why, and exits with 0 on success, 1 on a refusal or
failure and 2 on a usage error (`land.sh` also uses 3; `sync-check.sh`, `update.sh` and `now-page.sh` also use 2 for "could not
read"; each tool's header says so). A tool that changes a list, a repository, GitHub or your skills folder has `--dry-run`;
`now-page.sh --check` writes nothing; `fill-template.sh` never overwrites a file.

| Tool | Job |
|---|---|
| `add-row.sh` | Adds a row to the list with the next free ID (`--prefix` when the list has several prefixes). |
| `next-id.sh` | Prints the next free ID. It reserves that ID, so a second take before the row is written gets the next one; `--peek` reserves nothing. A list with other cells than the eight of `docs/planned-work.md` is read through `products.<name>.columns` (`<issue cell>,<status cell>`, default `7,8`); `rows.awk`, `mark-row.sh`, `add-row.sh` and `sync-check.sh` use the same setting. |
| `mark-row.sh` | Writes a new state at the start of a row's status: `open` (a dated note on a row that stays open), `done`, `part`, `released`, `deferred` or `dropped`. |
| `issue-for-row.sh` | Opens the issue for a row and writes it into the row. An address "Issue: https://github.com/..." in the gap text counts as the link when the issue cell is empty. |
| `bug-label.sh` | Gives every repository of every product (or one product, with `--product <key>`: every key sharing that key's list of planned work, grouped as `bug-count.sh` groups them; or one repository, with `--repo`) the label `bug` (colour `d73a4a`), so that bugs can be counted, and the labels `severity: high\|medium\|low`, `platform: macos\|windows\|linux\|android\|ios`, `area: pay\|sign-in\|plan` and `deliverable: cli\|app\|site\|cloud` (names, colours and descriptions in one list at the top of the script). A label with another colour or description is reported and left as it is; `--fix` sets them. `--dry-run` changes nothing. Severity is judged by hand and the label only records it; the labels are for plain bugs only (a security bug has no public issue). For a product with a bar a second reader checks the labels; never label bugs low in bulk to get under the bar. |
| `bug-count.sh` | Reads only. Prints a table of the issues labelled `bug` for each repository and product: open now, opened and closed in the last 7 and 30 days (UTC dates). A product is every key that shares one list of planned work (by `shares_list_with` or the same `list` path), its repositories printed together with their total. `--product <key>` chooses the product of that key (`KIT_PRODUCT` does not); `--repo` one repository. Then, once per list, the open rows with `issue: private`, which the list cannot tell bugs from, and one line with what it cannot see. A product is called stable on few open bugs. Then, for each product with `products.<key>.bug_bar`, a table per deliverable (an app per platform): high, medium, low, the bar and a verdict `not released yet` (a deliverable not in `products.<key>.deliverables` or an app platform not in `products.<key>.platforms`, whatever its bugs, high and medium too; its counts are still shown), `over`, `unknown` (`products.<key>.deliverables` not set; a bug without a severity or an app bug without a platform, listed) or `under`; a deliverable that exists only as `rc` gets ` (rc only)` after its verdict. `app 5 per platform` shows all five platforms. The deliverable of a bug is its `deliverable:` label, else the repository: a key or name ending in `site` is site, `-apps` app, `-cloud` cloud, else cli. A repository of the product that could not be read whole makes every verdict that is not over `unknown`; a bug with two severities counts as the worst, one with two deliverables for each; an app platform with bugs and no bar of its own still gets a row. Any high or medium bug counts, whatever its `area:` label; for the cloud a bug with no severity label also counts (it could be medium, so it makes the row unknown), and a low bug counts only with `area: pay`, `area: sign-in` or `area: plan`, and other low cloud bugs are listed outside the bar. Unknown is never under; over beats unknown; not released yet beats both. |
| `start-branch.sh` | Makes the branch and worktree for a row from the newest main. Warns, and goes on, when the disk of the checkout has less than `org.min_free_gb` free (default 15 GB). |
| `check-commits.sh` | Checks author, subject and private text of the commits of a branch. |
| `check-private.sh` | The privacy gate: refuses tokens, home paths, emails and your private words in files, file names, commit messages, titles, branch names and the targets of symbolic links. Fails closed without a word list. |
| `check-neutral.sh` | The neutral-words gate: refuses a word that describes a fault (`security`, `exploit`, `XSS`, `leak` and the rest of the list in its header) in titles, branch names, files and commit messages. `KIT_NEUTRAL_OK=<reason>` passes a false positive for one run and prints the reason. |
| `ship.sh` | Pushes the branch, opens the pull request and posts the ship record (rows done, rows part done, or no row). A text may close several issues (a batch). `--base <branch>` opens it on the lower branch of a stack. Never forces, never merges. With `public_ids` no, refuses a row ID of any product anywhere in the title, the text or a commit message. In a public repository, runs `check-neutral.sh` on the title, the text, the branch name and every commit message of the branch. |
| `post-review.sh` | Posts a review verdict on the pull request: ready, ready after fixes or not ready. With `public_ids` no, refuses a review that holds a row ID of any product. |
| `privacy-sweep.sh` | Lists the private text already on one public repository: row IDs of any product and private words in pull request, issue and release titles and texts, branch and archive ref names, and tracked file lines at the default branch. One line per hit with the matched text, so it runs on your own machine only. With `--unshipped` it lists the branches the kit did not push (no ship record of their head). Reads only. |
| `install-hooks.sh` | Installs the pre-push hook in a clone of a public repository and keeps a hook that was there. `start-branch.sh` runs it. |
| `pre-push.sh` | The hook: on a public remote it refuses archive names and every ref that the kit's one-push marker does not name (a bare `KIT_PUSH=1` is no marker). SSH aliases and `insteadOf` are resolved first; an unknown host counts as public. `--no-verify` skips it; the sweep is the backstop. |
| `check-public-push.sh` | Before `ship.sh` pushes to a public repository: refuses workspace paths, row IDs, private text and files of the private repositories in what each commit of the branch adds (lines already on the default branch do not count; commits already on the remote branch are not read again; vendored and .svg files skip the row-ID scan only). Fails closed when a private tree cannot be read. |
| `archive-push.sh` | Sends a branch to a private place as a ref under `refs/archive/`, never as a branch, and reads it back. |
| `workflow-guard.sh` | A pre-push hook for a private CI repository whose workflows live on its default branch only: refuses a push of any other branch that changes the root `.github/`, since GitHub runs a push workflow from the pushed commit. Copied to `.git/hooks/pre-push` by hand. `--no-verify` skips it. |
| `merge-when-green.sh` | Squash-merges only when every check passed on the reviewed head and every required check (named by GitHub for the base, else `required_checks`) is there; a check that is not required and never got a runner passes only when named with `--without-check`; a check whose job was cancelled with no runner and no step is run again (`--reruns`, `--rerun-wait`), and `land.sh` runs it again the same way. Optionally with a neutral squash text (title only, empty body). It reads no review: `land.sh` does. |
| `land.sh` | Review gate (every head needs a `Verdict: ready` review by default; not ready or ready after fixes holds the change; a head that releases or deploys needs a `Walk:` line in it), merge, then closes the issues the text still closes and marks the rows done or part done as the ship record says (a row with an issue still open is part done), removes the worktree and the local branch of the pull request when nothing in them can be lost (clean, no stash entry, at the head that landed; never `--force` or `-D`) and says what it left, prints the open Dependabot alerts of the repository by severity (a report only), then reads main's CI. |
| `land-stack.sh` | Lands a stack of pull requests lowest first, each with `land.sh`. Before each upper one it moves the base to the default branch, merges the new default branch into the branch (never a rebase or force push) and runs `ship.sh` again; it stops when the reader's `Verdict: ready` on that new head is missing. |
| `plan-batch.sh` | Reads a product's list of planned work and prints proposed batches: open rows that name the same file or start with the same part word. A row that names security or a refactor stays alone. Changes nothing. |
| `release.sh` | Tags the head of the default branch on origin, never older than the newest tag, when its pull request has a ready review with the walk and CI there is green (scheduled runs and runs started by hand left out); writes the release entry with a rollback line and checksums, or waits for the one your release workflow writes (`release_entry`) once its run has ended green, and marks each done row with the first tag that holds its pull requests, once. A release is read back as the Latest release when no published release is above it, and not Latest when one is. Prereleases (`vX.Y.Z-rc.N`, `vX.Y.Z-beta.N`) take the same checks, come out as a prerelease that is not Latest, and mark no row. A job that never got a runner passes only when named with `--without-check`, as for `land.sh`, and the notes it writes say `Not run:` with its name and reason; every `--finish` command it prints carries the names. An open Dependabot alert of severity critical or high in a package that ships (every scope but development), or of a severity the kit does not know, stops the tag; a critical or high one in a development package is said; alerts that are off or cannot be read stop it unless `--without-alerts "<reason>"` is given, which the notes say as `Not run:`. With `workflow`, a run of the tag whose jobs were cancelled with no runner and no step is run again, up to `--reruns` times (default 6), `--rerun-wait` seconds apart (default 600). |
| `check-deploy.sh` | The check a deploy workflow runs before it deploys a tag: refuses a tag older than the commit live now, unless the run is a rollback started by hand. It stands alone: copy it into your repository. [A deploy never goes backwards](../docs/adopt.md#a-deploy-never-goes-backwards). |
| `check-live.sh` | The check after a site deploy: reads the pages a set number of times over a few minutes and fails when the last reads do not name the deployed commit (`<meta name="release">`, or a Next.js build id), then the cache rules of the files that change with a release and of one hashed file, and one conditional read. It only reads, with `curl`, and stands alone: copy it into your repository. [A deploy is live](../docs/adopt.md#a-deploy-is-live). |
| `check-lang.sh` | Reads the language addresses of a site in English and Indonesian: `/en` and `/id` answer 200 to every language and country, with canonical and hreflang links and no `Set-Cookie`; the root is a private 307 picker that follows the cookie `lang`; old addresses answer 308 to `/en`. One table per check, four header sets each; exit 1 on a fault. It only reads, with `curl`; a host on the organization file's skip list is skipped. [The language addresses of a site](../docs/adopt.md#the-language-addresses-of-a-site). |
| `runner-install.sh` | Puts one self-hosted GitHub Actions runner on a Linux machine (x64 or arm64): its own system user with no sudo and no login shell, a runner release at least 14 days old whose SHA-256 matches its release notes, and a systemd service. Asks every value at run time (the runner group for an organization; `Default` only after a typed sentence) and the token with hidden input; `remove` takes it off again; `--dry-run` changes nothing. It stands alone: copy it to the machine. [Install a runner](../docs/runner-install.md). |
| `serve.sh` | Starts a dev, preview or test server in a process group of its own and records the group in a scratch folder of yours, so it can always be stopped by number; refuses a port that is taken, waits until the port answers (an HTTP 200 on a check path, optionally holding a build id given with `--expect`), and stops a server that never answers. `stop` stops the whole group (TERM, then KILL) only while its first process still has the start time recorded at start, or, when that process has exited, every member left started after the start, never a process found by name; `run` starts the server, runs a client command and stops the server whatever happens. After `stop` and `run` it warns about listeners still working in the worktree (with `lsof`). [Servers that always stop](../docs/adopt.md#servers-that-always-stop). |
| `sync-check.sh` | Prints every place where list, issues, pull requests, tags and releases disagree (the issues and merged pull requests of every repository of the product: each key that shares the list; a repository a row links that it cannot read, or that no key names, goes on a `not read:` line and the run is never "in sync", exit 2), names open pull requests that stand still (`stale-pr`), and the newest release that a notice note or a pinned version does not know (`release-not-known`). Both are set per product in the organization file. It also prints the minimum release age of new package versions the repository sets (14 days: pnpm's `minimumReleaseAge` or `minimum-release-age` in a pnpm repository; otherwise npm's `min-release-age` in `.npmrc`, a workflow's env key as CI only, or a `README.md` line `Minimum release age: 14 days` where the top of the repository has no `package.json`, or one without dependencies and workspaces), the open Dependabot alerts by severity, or `unknown` when they are off or cannot be read, and the merged worktrees of the checkout it runs in with their size. These are reports and change no exit code. |
| `now-page.sh` | Builds `work/now.md` from the section "Now" of each project's front page, the first thing a new session reads. `--check` names a project with no section or a section older than its notes, and a page that is behind; `--recent` names the projects worked on last. [The front door](../docs/layout-owners-products.md#the-front-door). |
| `fill-template.sh` | Fills a template from your organization file. |
| `update.sh` | Keeps your copies of the skills level with the kit: `--check` says which are behind, edited, missing or gone (and when a template changed), a plain run installs what is missing and updates what you did not touch. It never overwrites a file you edited, and takes its settings only from your own organization file, never from the repository you run it in. [Take updates](../docs/adopt.md#take-updates). |
| `convert-links.sh` | Turns wiki-style links and embeds in a notes folder into relative Markdown links; `--dry-run` writes nothing; a link whose note does not exist becomes plain text and is listed. |
| `check-kit.sh` | Fails when `ORGANIZATION.md` is tracked, a tool holds a value that belongs in it, or a note holds a `[[wikilink]]` or a link to no file. |

## Five-minute start

You need `git`, `awk`, `sed`, a POSIX shell and, for the GitHub steps, [`gh`](https://cli.github.com/) logged in.

```sh
git clone https://github.com/sgnd/2ndbrain.git
mkdir -p ~/.config/2ndbrain
cp 2ndbrain/starter/ORGANIZATION.example.md ~/.config/2ndbrain/ORGANIZATION.md
$EDITOR ~/.config/2ndbrain/ORGANIZATION.md       # your product, list, author, private words, kit and notes folders
sh 2ndbrain/starter/tools/tests/walk.test.sh      # watch the whole chain run on a local fixture
```

So far the kit has run against real GitHub only on this repository's own pull requests: expect to meet a case it did not.

The last command also needs `jq`. It touches nothing of yours and never calls the real GitHub. It ends with `walk: N steps as
expected, 0 not`. Then, inside your own repository:

```sh
sh ~/2ndbrain/starter/tools/add-row.sh "What is missing"
sh ~/2ndbrain/starter/tools/sync-check.sh
```

The tools find your product from the `origin` address of the repository you are in, through the row
`products.<name>.repo` of your organization file (`KIT_PRODUCT=<name>` names the product instead, written as its rows write it: a hyphen and an underscore make two
different names, and a hyphen name that no row knows, beside an underscore form with a repo row, stops with the key to use). `sync-check.sh` reads that
repository whatever folder you run it in; the tools that push, tag or branch (`ship.sh`, `land.sh`, `release.sh`,
`start-branch.sh`) refuse when `origin` is another GitHub repository. [docs/adopt.md](../docs/adopt.md) has the full steps and how to take updates.

## What the tools never do

- They talk to GitHub only through `gh` (and `git fetch` or `git push` in the tools that push or tag), and only for the
  step you asked for; `check-upstream.sh` in `skills/` asks the source repositories. `KIT_GH` can point `gh` at something else.
- They send no telemetry, install nothing and change nothing outside the list file, the repository you run
  them in and GitHub through `gh`; `update.sh` also writes your skills folder, and only there.
- They never use `--admin`, never force push, never turn a check off and never commit your notes.
- They never print private text they find: the privacy gate prints where, not what.
- They do not prove who read a change: a review by the pull request's own author is recorded and labelled as such. What the kit trusts, and what it does not, is in [docs/adopt.md](../docs/adopt.md#what-the-kit-trusts-and-what-it-does-not).
