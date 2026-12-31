# Organization file (example)

This is the one file that holds data about you or your organization: names, repositories, the author, the
security contact, words that must never go public, and where your notes live. Every tool and template of the
kit reads its values from here. No tool holds a value of its own.

How to use it:

1. Copy this file to `ORGANIZATION.md`. Put the copy at `~/.config/2ndbrain/ORGANIZATION.md`, or at the top of
   the repository you work in. Git ignores the name `ORGANIZATION.md` in this repository; add it to the
   `.gitignore` of every other repository too. A file there that Git tracks is refused: it came with the repository,
   so somebody else may have written it. `update.sh` takes no file from a repository at all, unless `KIT_ORG` names it.
2. Replace every sample value. Keep the key in the first column: a tool finds a row by its key.
3. Run `sh tools/check-kit.sh` to see that nothing is tracked or hardcoded that should not be.

The format: a table row whose first cell is a key (lowercase words joined by dots) gives that key the text of
its second cell. A value may sit in backticks. A pipe inside a value is written `\|`. Text outside the tables
is ignored. The sample values below are made up; none of them is a real name, address or word.

## The organization

| Key | Value | What reads it |
|---|---|---|
| `org.name` | Acme Example Ltd | templates: the full name, for legal and formal text |
| `org.short_name` | Acme | templates: the name used in everyday text |
| `org.author` | Jane Example <jane@example.com> | check-commits.sh: the only author and committer of a commit |
| `org.merge_author` | jane-example | land.sh, land-stack.sh and merge-when-green.sh: the GitHub login of the one account whose pull requests may be merged, checked before every other check. A pull request by any other login, or by a bot (Dependabot included), is refused: read it and redo a wanted change as a pull request of this account. Not set, or no login: every merge is refused. There is no flag past it |
| `org.security_contact` | security@example.com | templates: where a security report goes |
| `org.notes_dir` | ~/2ndbrain/starter/notes | notes_path in lib.sh: a relative `products.<name>.list` or `soak_evidence` starts here; right after a clone, the notes folder of the clone |
| `org.kit_dir` | ~/2ndbrain/starter | templates: where the kit lives, so that `{{org.kit_dir}}/tools/ship.sh` is a path that works in any repository |
| `org.skills_dir` | ~/.claude/skills | update.sh: the folder that holds your copies of the skills (in a workspace made from `starter/workspace/`, its `work/machine/skills/`); it also holds the record `.kit-version`. Required by update.sh, which never creates the folder |
| `org.skills_skip` | `write-swift, write-go` | update.sh: kit skills to leave out of your folder, separated by commas (default: none); a skill that left the kit and is named here is no longer reported. Sample values: delete the row to take every skill |
| `org.min_free_gb` | 15 | start-branch.sh: below this many GB free on the disk of the checkout it warns and goes on (default 15; `0` never warns) |
| `org.subject_pattern` | `^[a-z][a-z0-9/-]*([(][a-z0-9._/-]+[)])?: [^ ]` | check-commits.sh and ship.sh: the form of a commit subject and a pull request title. `Release v1.2.0` passes beside any pattern |
| `ids.word.1` |  | the row-ID checks: a word in the form of a row ID that is none, such as a vendor's product name: `XY5` for every repository, or `XY5 acme/app` for one. A word the list of planned work holds as an ID still counts (default none) |
| `lang_check.skip.1` | docs.example.com | check-lang.sh: a host whose language addresses are not checked, such as a docs site in one language; the run says so and exits 0. One row per host, numbered `.1`, `.2`, and so on, case ignored. Not set: every host is checked |

## One block per product

Replace `app` with a short key for each product. A product is one repository and one list of planned work.

| Key | Value | What reads it |
|---|---|---|
| `products.app.repo` | acme/app | every tool: the GitHub repository, owner/name |
| `products.app.list` | planned-work/index.md | the list of planned work, a path (relative to `org.notes_dir`) |
| `products.app.prefix` | AP | next-id.sh, add-row.sh: the letters before a row number. A list with several prefixes: write them with commas (`A,C,PQ`); a new row then needs `--prefix` |
| `products.app.columns` | 7,8 | every tool that reads the list: the number of the issue cell and of the status cell, counting the ID cell as 1 (default 7,8). A list with no issue cell and the status in the 7th cell: `0,7` |
| `products.app-cloud.shares_list_with` | app | one product in several repositories: give each repository its own `products.<name>.repo` row, and a sibling names here the key that holds the list. It then takes `list`, `prefix` and `columns` from that key unless it sets its own |
| `products.app.branch` | main | the default branch (default main) |
| `products.app.visibility` | public | public or private (default: asked from GitHub) |
| `products.app.public_ids` | no | public repositories only: may row IDs appear in public text (default yes). With no, ship.sh refuses a pull request title, text or commit message with a row ID of any product on any line, a `Row:` line included, and post-review.sh a review with one: write `Row: none, the public issue names the work` and name the work in words |
| `products.app.subject_pattern` |  | check-commits.sh and ship.sh: the subject form of this product, in place of `org.subject_pattern` (default: not set) |
| `products.app.review_lines` | 40 | land.sh, with require_review no: more changed lines than this need a posted review (default 40) |
| `products.app.review_paths` | `^(\.github/\|scripts/)` | land.sh, with require_review no: a change to a path that matches needs a posted review (default `^\.github/`). A value `grep -E` cannot read stops the tool |
| `products.app.row_required_from` | 2027-01-01 | ship.sh: from this day (YYYY-MM-DD) a pull request text without a `Row:` line is refused (`Row: AB12`, `Row: AB12 part` or `Row: none, <reason>`; `Part-of: AB12` counts as one); before it, a warning. An issue alone does not do. Default: not set, a row or an issue is enough |
| `products.app.neutral_squash` | no | merge-when-green.sh and land.sh: yes means the squash commit holds the pull request title and number only, with an empty body, for a public repository whose pull request text should not enter the history (default no: GitHub's own text) |
| `products.app.min_checks` | 1 | merge-when-green.sh: the least passing checks that count as a real CI run, when no check is known to be required (default 1) |
| `products.app.required_checks` | lint,test | merge-when-green.sh: names of checks that must be there and pass, separated by commas, used only when GitHub names no required check for the base (also when it answers the 403 of a private repository on a plan without rules). Every other check must pass too (default none: min_checks applies) |
| `products.app.require_check` | secret-scan | land.sh: names of checks, separated by commas, that must each have a check run completed with success on the exact head to land, for a repository whose plan cannot make a check required (docs/adopt.md, "Secret scan in CI"). Missing, pending, skipped or failed: no merge, also with ci none or `--without-check`. merge-when-green.sh and merges on GitHub do not read it (default none) |
| `products.app-cloud.ci` | none | land.sh, merge-when-green.sh and post-review.sh: none means the repository has no CI. land.sh then reads no check and no run on main; every change needs a "Verdict: ready" review with a line of its own `Local gate: passed on <full head sha>: <commands>`, the local gate run on that exact head. Another value stops the tools (default: not set, CI checks are required) |
| `products.app-cloud.code_paths` |  | land.sh, with ci none: a `grep -E` pattern (letter case ignored) of the paths that count as code; a pull request that changes one is refused until it brings CI and the ci setting goes (default: source and build files). `^$` matches no file: for code that lands on its local gate on purpose |
| `products.app.require_review` | yes | land.sh: yes means every change needs a posted review that says `Verdict: ready` on its head; no means only a change larger than review_lines, one on review_paths or one of 100 or more files does. Another value stops the tool (default yes) |
| `products.app.require_skills_line` | no | ship.sh and land.sh: yes means the pull request text and every "Verdict: ready" review need a line `Skills read: <names>`, the skills the work and the read loaded (default no) |
| `products.app.require_walk` | yes | land.sh, post-review.sh and release.sh: yes means a head that releases or deploys (a branch `release/...`, a change of a version heading of a `CHANGELOG.md`, a path of deploy_paths) needs a "Verdict: ready" review, also with require_review no, and every ready review of it a line of its own `Walk: <the flows walked and the edge cases> on <full head sha>`; release.sh tags only a squash merge of a pull request whose head has such a review; no turns the check off. Another value stops the tools (default yes) |
| `products.app.deploy_paths` | `^deploy/, ^wrangler\.toml$` | land.sh and post-review.sh, with require_walk yes: patterns for `grep -E`, separated by commas; a head that touches a matching path deploys and needs the walk line. A pattern `grep -E` cannot read stops the tools (default: none, only a release branch and the changelog count) |
| `products.app.interface_paths` |  | post-review.sh: patterns for `grep -E`, separated by commas, of the files that hold the interface, such as `^src/components/, \.css$`. A "Verdict: ready" review of a change to one needs a line of its own `Interface: <what was looked at and measured, or why nothing visible changes> on <full head sha>` (default: none, nothing is asked). A pattern `grep -E` cannot read stops the tool |
| `products.app.soak_days` |  | release.sh: the soak before a tag, a whole number of days from 1 to 999. With soak_days, soak_kinds and soak_evidence set, release.sh tags a commit only when the evidence log holds, for every kind, runs with verdict `pass` on that commit on this many distinct dates of the window that ends today (docs/adopt.md, "A soak before a tag"). Not set, with the other two: no soak. One of the three alone stops the tool |
| `products.app.soak_kinds` |  | release.sh: the kinds of soak run that each need soak_days days, separated by spaces or commas, such as `blue red` |
| `products.app.soak_evidence` |  | release.sh: the soak evidence log, a Markdown table; a path relative to `org.notes_dir`, as `list` |
| `products.app.kind_evidence` |  | release.sh: the test kinds before a tag, the path of a Markdown table (kind, commit, evidence, exception), inside the repository or else inside `org.notes_dir`, with no /, ~/ or .. (refused). When set, release.sh tags a commit only when each kind 1 to 8 has a row on its full sha with an http(s) address, a run id of digits or a file that exists, or an allowed exception (docs/adopt.md, "Test kinds before a tag"). Not set: one line says the kind gate is off |
| `products.app.kind9` | no | release.sh, with kind_evidence: yes when the product has migrations or host steps, so kind 9 needs a row too. Another value stops the tool (default no) |
| `products.app.part` |  | release.sh, with kind_evidence: cli, cloud, web, app or library, the product part of the test rules; the exception "not needed for this part" is then allowed only for the kinds that part leaves out. Not set: kinds 5, 6 and 8; kind 7 only with library. Another value stops the tool |
| `products.app.release_gate` |  | release.sh: the repository's own release gate, a command such as `node scripts/release.mjs --check vX.Y.Z` (`vX.Y.Z` becomes the version). It runs in the top folder of the checkout before the tag, also with --dry-run; an exit other than 0 refuses the tag, unless `--without-gate "<reason>"` is given (docs/adopt.md, "The repository's own release gate"). Not set: no command runs |
| `products.app.release_workflows` |  | release.sh: the workflows that must have run on the commit to tag, by the name GitHub shows, separated by commas, such as `CI, Apple tests`. One without a completed, successful run there refuses the tag, by its name. Not set: only the runs that are there are read |
| `products.app.release_steps` |  | release.sh: the names of the gate's steps done by hand, separated by commas, such as `Release candidate, Screen reader walk`. The notes file needs a line `<step>: <result>` for each. Not set: none is asked for |
| `products.app.bug_bar` | `cli 5, app 5 per platform, site 3, cloud 5` | bug-count.sh: the most open low bugs each deliverable may have; any high or medium bug is over. Items separated by commas: `cli <n>`, `app <n> per platform`, `app <platform> <n>` (only sets the bar of that platform; the platform exists only when `platforms` names it), `site <n>`, `cloud <n>` (every high or medium cloud bug counts, whatever its area, and so does one with no severity label, which makes a released cloud `unknown`; a low one counts only when labelled `area: pay`, `area: sign-in` or `area: plan`). Leave out what the product does not ship. Not set: counts only, no verdict |
| `products.app.deliverables` | `cli, site rc, cloud` | bug-count.sh, with bug_bar: the deliverables that exist today (`cli`, `site`, `cloud`). A deliverable exists when a person outside can get it: a published release or a live address. `rc` after a name: it exists only as a release candidate, and its verdict ends in ` (rc only)`. A deliverable the bar names and this leaves out prints `not released yet`, whatever its bugs, with its counts shown, and never ` (rc only)`. Not set: every row prints `unknown (deliverables not set)`, never under |
| `products.app.platforms` | `macos, ios` | bug-count.sh, with bug_bar: the app platforms that exist, by the same test (a published release) (macos, windows, linux, android, ios). The app exists only when this names a platform. A platform the bar names and this leaves out prints `not released yet`, whatever its bugs, with its counts shown; `app 5 per platform` names all five. Default: none |
| `products.app.release_entry` | tool | release.sh: who writes the release entry. tool (the default): release.sh writes it, with checksums.txt for the assets you name. workflow: the repository's own release workflow makes it when the tag arrives (it signs, attests and attaches the assets); release.sh names no asset files and never creates a release, pushes the tag, waits until every workflow run of the tag has completed, read again right before a draft is published (a run that did not end green stops it while the release is a draft, untouched; a job that never got a runner passes with --without-check; a run whose jobs were all cancelled with no runner and no step is run again, --reruns times, --rerun-wait seconds apart) and then for the release. A published release is read back; a draft with assets gets the notes and the tag as title and is published (a draft of a prerelease only when the workflow marked it prerelease). Then it reads back: published, titled with the tag, assets, a `Rollback:` line in its notes, and says "tag pushed, release not published yet" with the command to finish (`--finish`) when it is not out in time. Another value stops the tool |
| `products.app.require_other_reviewer` | no | land.sh: yes means a review by the pull request's author does not count (default no) |
| `products.app.since_pr` | 0 | sync-check.sh: pull requests up to this number are not checked for a row |
| `products.app.also_lists` | other/planned-work.md | sync-check.sh: other lists, separated by commas only (a path may hold spaces; blanks around a name are trimmed), that may hold the row of an issue of this repository (default: none). A list that cannot be read is NOT CHECKED, never in sync |
| `products.app.since_release` | v0.0.0 | sync-check.sh: releases up to this version are not asked for a `Rollback:` line, a tag up to it is not asked for a release entry (`tag-without-release`), and the newest tag is not asked for a notice note up to it; the pins (`release_pin`) are still checked against the newest tag (default: every release is asked). Write exactly `vX.Y.Z`, digits only: `v1.2.3-rc1` and `v1.2.3.4` are refused. A release whose own tag is not `vX.Y.Z` is always asked for a `Rollback:` line |
| `products.app.done_row_needs_pr` | yes | sync-check.sh: no means a done row is not asked to name a pull request, for a list that also holds work that needs none (default yes) |
| `products.app.stale_pr_days` | 7 | sync-check.sh: an open pull request opened more than this many days ago, with no commit in those days, is reported as `stale-pr`. A whole number above 0 (leading zeros are fine: `07` is 7), or `off` (default 7). Days are counted in UTC. A draft pull request counts like any other. The last commit is the newest commit of the pull request, however many it has. At most `KIT_OPEN_PR_LIMIT` (default 1000) open pull requests are read; the check says so when it reaches the limit |
| `products.app.release_notice_dir` | plans | sync-check.sh: a folder of notes (relative to `org.notes_dir`) that holds one notice note per release (in a workspace, a folder of the product such as `personal/<product>/plans`). The newest `vX.Y.Z` tag needs a note there whose file name holds the version with hyphens (`v1-2-3` or `1-2-3`) and the word `notice`, such as `2026-01-15-v1-2-3-consumer-notice.md`. Up to `since_release` no note is asked for. Not set: not checked |
| `products.app.site` | https://app.example.com | sync-check.sh: the product's site, on the key whose repository releases the tool. It prints whether the site has docs, and the version the home and download page offer against the newest release (read with check-pages.sh; no exit code changes). release.sh: the line before RELEASED reminds of the site. Not set: not read, no reminder |
| `products.app.site_hold` |  | sync-check.sh: a site kept on an older version on purpose, `YYYY-MM-DD <reason>`; the line then says it is held. Without a date and a reason it is ignored |
| `products.app.release_pin.1` | `acme/site\|package.json\|"app"` | sync-check.sh: `owner/repo\|path\|pattern`. The first line of that file (read on GitHub) that matches the pattern (`grep -E`, no pipe in it) must name the newest tag's version. One row per file, numbered `.1`, `.2`, and so on. A pin is checked against the newest `vX.Y.Z` tag whatever `since_release` says: a consumer that pins an older version is a fact of today. Not set: no pin is checked |

## Private words

Text that must never reach a public page: a client name, an internal product name, a server name, a person's
name. check-private.sh refuses a file or a commit message that holds one. A value is an extended regular
expression (grep -E), case ignored. Add one row per word, numbered.

| Key | Value | What reads it |
|---|---|---|
| `private.word.1` | `Acme Internal` | check-private.sh |
| `private.word.2` | `project-nightingale` | check-private.sh |

Client names and competitor names are private words too, kept in lists of their own so each stays easy to read.
check-private.sh and privacy-sweep.sh read them as they read `private.word` rows (an extended regular expression, case
ignored), so every check of public text refuses them: in a pull request title, branch name and text, a review, a squash commit and
release notes. Leave a value empty when you have none; an empty value is skipped.

| Key | Value | What reads it |
|---|---|---|
| `private.client.1` |  | check-private.sh: the name of a client |
| `private.competitor.1` |  | check-private.sh: the name of a competitor |

Text that is fine although it looks private, such as the address of your own public repository, goes in
`private.allow` rows. It is removed before the words are checked.

| Key | Value | What reads it |
|---|---|---|
| `private.allow.1` | `github\.com/acme/app` | check-private.sh |
| `private.allow.2` | `name@company\.com` | check-private.sh: a sample address in the skill texts of this repository; delete in your copy |
| `private.allow.3` | `/home/rev/` | check-private.sh: a sample path in the skill texts of this repository; delete in your copy |

A `private.allow` row applies to every text the gate reads and removes each match, also inside a longer line. To
allow one exact line only, such as the copyright line of a licence, start the pattern with `^` and end it with `$`
(`^Copyright \(c\) 2026 Jane Example$`): the same words in a longer line are then refused.

A name that one public file must hold, such as a competitor on a compare page, goes in a `private.allow_path` row,
one row per file or translation pair: `<owner/repo>:<path glob> <name> [<name> ...]`. In a tracked file of that
repository whose path matches the glob (a shell pattern; `*` matches `/` too), and in that file's own name,
check-private.sh and privacy-sweep.sh drop a private word's hit when each text it matches there is a whole match of a
name pattern, case ignored. A longer private word that holds the name is still a hit. A name pattern names one thing
and holds no space: write one as `[[:space:]]`. A pattern that matches empty text or a long plain string (`.*`,
`[a-z]+`) is refused. Everywhere else the name is still refused: a pull request title, branch name or text, a commit
message, a code comment, another file or file name, release notes. A new name on that page is a reviewed change to
its row. Leave the value empty when you have none.

| Key | Value | What reads it |
|---|---|---|
| `private.allow_path.1` |  | check-private.sh and privacy-sweep.sh: names one file may hold |

## Pushes to a public repository

`check-public-push.sh` (run by `ship.sh` in a public repository) compares the files of a branch with the files of these
private repositories, one row each, `owner/name`, at their default branch. Without a row that one check is skipped,
and it says so. `private.path` rows are extended regular expressions for paths of your workspace that must never
appear in a public repository, beside the ones it finds itself (a file under `raw-archive/`, `org.notes_dir`, the folder of each
list). `archive.repo` is the private repository `archive-push.sh` sends work from a public repository to.

| Key | Value | What reads it |
|---|---|---|
| `private.repo.1` | `acme/internal-app` | check-public-push.sh |
| `private.path.1` | `clients/[a-z-]+/` | check-public-push.sh |
| `archive.repo` | `acme/archive` | archive-push.sh, pre-push.sh |

A private word can also come from a CI secret: put one pattern per line in the secret `PRIVATE_WORDS_TEXT` and
pass it to the job as an environment variable. It is added to the rows above.
