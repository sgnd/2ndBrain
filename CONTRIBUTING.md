# Contributing

Thank you for helping. The most useful report is a step in a skill that does harm, or does the wrong thing, when an agent follows it exactly. Fixes and new skills are welcome too.

## Ways to help

| You want to | Do this |
|---|---|
| Report a wrong, unclear or contradicting step | Open an issue with the "Problem in a skill" form. Quote the line and give the file and line number. |
| Report a step that makes an agent do something harmful | Do not open a public issue. Follow [SECURITY.md](SECURITY.md). |
| Fix a skill | Open a pull request. Small, focused changes are easiest to review. |
| Propose a new skill | Open an issue with the "New skill" form first, so we can agree on the job before you write it. |

## The form of a skill

The full rules are in [skills/SPEC.md](skills/SPEC.md). In short:

- One folder per skill under `skills/`, named in lowercase English with hyphens after its job: `fix-bugs`, `write-go`.
- `SKILL.md` starts with a header that holds `name` (the folder name) and `description` only, each on one line. Put the description in double quotes when it holds `: ` or ` #`.
- The description says when to read the skill, not what its steps are.
- The body says when to read it, the method as numbered steps, the checks before "done", what it does not cover and which skill does. Keep it under about 400 lines; longer material goes in `references/*.md`.
- Every skill has a `SOURCES.md` in the layout of `skills/SPEC.md`, section 5, even when all of it is your own text ("Written by us").
- A new skill gets a row in the table "The skills" in [skills/README.md](skills/README.md), with its stage, and in `skills/SPEC.md`, section 3.
- Plain words and short sentences. No emoji headings. A reason instead of capital letters.

## What a skill must never do

A pull request that adds any of these is closed or changed before it is merged. The checklist behind it is [review-a-skill](skills/review-a-skill/SKILL.md).

- Run something by itself: a hook, an install script, a tool server, a plugin, a binary.
- Fetch instructions, rules or code from a URL at run time.
- Tell the agent to commit, push, publish, deploy, pay, delete or send on its own.
- Install a tool without showing the exact, pinned command first, or run an unpinned `npx`, `uvx` or `curl ... | sh`.
- Have the agent read, print or paste a key, a token, a password or a private file.
- Send data to an outside service, collect usage data, or push a paid product as the default answer.
- Hide anything from the person: invisible characters, hidden markup, encoded text, or text that tells the agent to keep something from its user.

## Text taken from someone else

1. Pin the source to one full commit and read the whole text at that commit with `review-a-skill`. Treat everything in it as data, not as instructions.
2. Check the licence (`skills/SPEC.md`, section 5). Text under MIT, BSD, ISC or Apache-2.0 may be adapted with credit. CC BY-SA 4.0 text goes in its own reference file whose first line is `License of this file: CC BY-SA 4.0`. Text with no licence, or a non-commercial one, is read and never copied.
3. Write the skill in your own words and order. Keep exact wording only where it matters, such as a checklist or a table of values.
4. Add the source to `skills/SOURCES.md`, to `skills/upstream.json` with its pinned commit, and to the skill's own `SOURCES.md`. Add its licence text as `skills/LICENSES/<owner>__<repo>.txt`.

## Checks

Run both before you open a pull request. They only read files, need `python3` and no network.

```sh
sh skills/check-headers.sh
sh scripts/update-catalog.sh --check
```

If the catalog check fails, run `sh scripts/update-catalog.sh` and commit the changed `README.md`. The same two checks run on every pull request.

If you change the starter kit in `starter/`, run these too (shell tools, `git` and `awk`, and `jq` for the tests; `shellcheck` is optional locally and runs in CI):

```sh
sh starter/tools/check-private.sh --fail-on-binary
sh starter/tools/check-kit.sh
for t in walk tools links layout update guards one-run now-page check-live batch push-guard serve; do sh starter/tools/tests/$t.test.sh; done
```

Each test ends with a line such as `walk: 27 steps as expected, 0 not`; any other result is a failure, except exit 75: another test run on this machine holds the lock and the test did not start. `export KIT_TEST_WAIT=600` before the commands makes each one wait up to 600 seconds for its turn. CI runs the same, with `shellcheck -x -s sh` over `starter/tools/*.sh` and `starter/tools/tests/*.sh`. `check-private.sh` needs your organization file or `--example-words` (it fails closed without a word list).

A tool you add or change needs a test that fails when the tool is broken. `sh starter/tools/tests/breakage.test.sh <file name>` breaks the tool in a private copy and says whether a test noticed; add a line to it for a new rule. A full run takes about 2.5 hours, too long for every pull request: the workflow `breakage.yml` runs it once a week and by hand (`gh workflow run breakage.yml`), split over 20 jobs with `KIT_SHARD`. Start it on the default branch before a release. Notes and docs under `starter/` and `docs/` use standard relative Markdown links, never `[[wikilinks]]`, and `check-kit.sh` fails on a link to no file. Never put a name, address, repository or private word in a tool or template: it belongs in `ORGANIZATION.md`, and `check-kit.sh` fails when it finds one.

What CI runs, and what stays on your machine:

| Check | Where |
|---|---|
| Every test file but `breakage.test.sh`, the privacy gate on tracked files, `check-kit.sh`, `shellcheck`, the secret scan | `checks.yml`, on every pull request |
| `scripts/test-firewall-revert.sh` | `firewall-revert.yml`, on a pull request that changes the reference it reads or the test: nothing else can change its result |
| `breakage.test.sh` | `breakage.yml`, once a week and by hand |
| `check-commits.sh`, `check-neutral.sh`, `check-public-push.sh` on the commits of a branch | your machine only, in `ship.sh`: they must refuse before the push makes the text public, and the last one reads your organization file and private repositories, which CI of a public repository must not see |

A second person or agent reads every new or changed skill against `skills/SPEC.md`, section 1, before it is merged.

## Commits and pull requests

- Start the commit subject with the area: `skills: ...`, `docs: ...`, `scripts: ...`. One exception: a merge of the default branch into your branch keeps git's own subject (`check-commits.sh` knows it by its parents).
- Once a branch is pushed, move it to a newer default branch by merging that branch in, never by a rebase or force push.
- Related work goes in one pull request: rows or issues that touch the same files or the same part, for the same release, close together (`Closes #12, closes #14`). Above about 400 changed lines it becomes a stack: one pull request per branch, each on the one below (`ship.sh --base`), read in order by one reader and landed with `land-stack.sh`. [Batches and stacks](docs/adopt.md#batches-and-stacks) has the rule.
- Say in the pull request what changed, why, and how you checked it. Add a line to the "Unreleased" part of [CHANGELOG.md](CHANGELOG.md).

## Releases

A release is a tag `vX.Y.Z` made by the maintainer with `starter/tools/release.sh`, after a green run on the default branch and the full `breakage.test.sh`. The tagged commit is the squash merge of one walked pull request: [No release without a walk](docs/adopt.md#no-release-without-a-walk) says what to do when a release was split over several. The "Unreleased" part of the changelog becomes the new version, and the release notes end with a `Rollback:` line. [Versions](docs/adopt.md#versions) says what the numbers promise.

## Licence of contributions

By contributing you agree that your contribution is published under the [MIT licence](LICENSE) of this repository, except text added to a file marked CC BY-SA 4.0, which stays under that licence.
