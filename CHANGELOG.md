# Changelog

What changed in this repository, newest first. No release has been tagged yet, so every change sits under "Unreleased", with the pull request that made it.

## Unreleased

### Added

- `rows.awk` reads the issue of a row from the status cell too ("Issue: https://github.com/<owner>/<repo>/issues/<n>") when neither the issue cell nor the gap text names one.
- `products.<name>.also_lists`: other lists that may hold the row of an issue of this repository, for work that is planned in one product and done in another. `sync-check.sh` does not report such an issue as having no row. A name that is no file is refused.
- A row ID may hold a hyphen and one to three more letters before its number, such as `A-MV1`: `rows.awk`, `ship.sh`, `sync-check.sh` and the `Row:` line read it. `next-id.sh` still gives IDs without a hyphen.
- `products.<name>.since_release`: `sync-check.sh` does not ask a release up to this version for a `Rollback:` line, for releases made before the kit was adopted. Not set: every release is asked. A value that is not `vX.Y.Z` is refused.
- `products.<name>.done_row_needs_pr`: with `no`, `sync-check.sh` does not ask a done row to name a pull request, for a list that also holds work that needs none. The default stays `yes`; any other value is refused.
- `starter/tools/convert-links.sh` (with `convert-links.awk`): turns wiki-style links and embeds in a notes folder into relative Markdown links, skips fenced and inline code, encodes spaces as `%20`, turns a link whose note does not exist into plain text and lists it, and has a dry run. `check-kit.sh --notes` no longer reports a shell character class such as `[[:alpha:]]` as a wiki-style link. `tests/links.test.sh`, with mutation cases in `breakage.test.sh`, and a step in the checks workflow.
- `run-servers`, `references/fleet-incident.md`, round two: quarantine folders as well as files; read every member of a replicated service before you judge who uses a credential; swap a credential that is baked into Git or an image by adding a second identity first.
- `run-servers`: `references/fleet-incident.md`, rules from a real break-in that spanned many hosts, a code platform and stored credentials. It covers the skip list, checking indicators against your own hosts, read-only scripts that print no values, where persistence hides, quarantine and lock instead of delete, one rotation batch, and cleaning your own temporary files.
- The starter kit, second pass after an independent read (fixes, tests first): the privacy gate fails closed without an organization file or word list (`--example-words` is the explicit sample-only mode for a fork's CI), reads files with non-ASCII names, matches without regard to case, ignores zero-width characters, joins lines, reads UTF-16, counts binary files (`--fail-on-binary`), checks file names, branch names and titles (`--name`), and treats an invalid pattern as a hit; an unreadable repository visibility counts as public; `ship.sh` posts a ship record and `land.sh` takes rows and issues from it, closes only issues of its own repository, decides on a review by size and paths, and labels a review by the author; `merge-when-green.sh` takes `required_checks`; `KIT_MAJOR_YES` names the version; the pull request argument must be a number; `release.sh` says how to recover from a failed release entry. The notes are plain Markdown files in `starter/notes/` with an `index.md` per folder, and `check-kit.sh` fails on a `[[wikilink]]` or a link to no file. `docs/notes-are-plain-files.md`, and `docs/adopt.md` rewritten to work from a product repository.
- The starter kit in `starter/`: shell tools that connect a list of planned work, issues, branches, pull requests with a posted review, merges on green checks and releases (`add-row`, `next-id`, `mark-row`, `issue-for-row`, `start-branch`, `check-commits`, `ship`, `post-review`, `merge-when-green`, `land`, `release`, `sync-check`); a privacy gate (`check-private`) and a kit check (`check-kit`) that fails when `ORGANIZATION.md` is tracked or a tool hardcodes a value that belongs in it; `fill-template`; `ORGANIZATION.example.md`, the one file of organization data, git-ignored as `ORGANIZATION.md`; `AGENTS.example.md` and `CLAUDE.example.md`; a notes skeleton. Tests: `walk.test.sh` (the whole chain against a local fixture and a stand-in for `gh`), `tools.test.sh` (the refusals of each tool) and `breakage.test.sh` (breaks each tool in a copy and checks that a test fails). The workflow gets a `starter` job with the privacy gate, the kit check, shellcheck and both tests. Documents: `starter/README.md`, `docs/adopt.md`, `docs/planned-work.md`.
- A README that says what the repository is, how to install the skills and how they are made, with a catalog generated from the skill headers by `scripts/update-catalog.sh`; `CONTRIBUTING.md`, `SECURITY.md`, issue and pull request templates, and a workflow that runs the header check and the catalog check.
- `skills/check-headers.sh`: fails when a `SKILL.md` header is not valid YAML with only `name` and `description`.
- Reviewed upstream text, round two: remove what a change replaces in the same change (test-code, write-docs, design-system-of-code); finding IDs and severity in design-interface; the store console in grow-product; the drift check handles shallow clones (write-docs). (#9)
- Reviewed upstream text for five skills: four test checks in test-code; the merge-base review diff in review-code; a dated handover and a full "green" in work-with-agents; reading production's real shape before working on it, in run-servers and ship-releases. (#8)
- Six parts of mattpocock/skills as text: vertical slices in test-code, handover and dated claims in work-with-agents, a prototype guide in plan-product, a docs-site guide in write-docs. (#7)
- Reference material for eight skills: Swift 6 migration (write-swift), wrong-and-right SQL (use-postgres), secure Go (write-go, secure-code), mutation testing (test-code), copy samples and international search (grow-product), four prioritization frameworks (plan-product), proof before done (fix-bugs). (#6)
- Three skills split out by job: write-a-skill, set-agent-permissions, get-reviewed. The library goes from 19 to 22 skills. (#4)
- The skill library: 19 skills by stage, their sources and licences, `skills/SPEC.md`, and `skills/check-upstream.sh`, a read-only check of which source moved since its pin. (#2)

### Changed

- Descriptions that hold `: ` are quoted, so GitHub and strict YAML readers accept every header.
- One rule for installs (a request that names a tool is the yes to add it, after the exact pinned command is shown) and one for asked-for actions (an explicit request to commit, push or publish is the yes for exactly that action), said the same way in every skill. (#5)

### Fixed

- The findings of the first test of the library, where a fresh agent used each skill on a small task: run-time lookups removed or turned into an ask, places that disagreed made to agree, missing guidance added. (#3)
- Leftovers of that test: grow-product asks before it opens a page or searches the web; the licence table and the source count in `skills/README.md`. (#4)
