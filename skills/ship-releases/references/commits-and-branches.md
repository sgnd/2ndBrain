# Commits, branches and batching fixes

Read this when you split a messy working tree into commits, order a series, decide how many pull requests to open, merge several fixes into one, or review a branch for secrets before it goes anywhere. You make commits only when the person asks and push only when they ask. Each request is the yes for that action, after your checks and one line on what you are about to do; the same request is not asked a second time. You stage by name, never with `git add -A` or `git add .` on a tree that may hold other work. Message wording is in `write-docs`, `references/commit-messages.md`.

## 1. Why the shape of a series matters

A commit series is read three times: by the reviewer before merge, by `git bisect` when something breaks, and by whoever runs `git blame` on a line a year later. All three want one logical change per commit, in an order where every commit still builds.

| Rule | Reason |
|---|---|
| One logical change per commit | Reviewable, revertable, bisectable |
| Every commit builds and passes its tests | `git bisect` can stop at any commit |
| Refactors apart from behaviour changes | A reviewer can check a pure move or rename quickly; a mixed diff hides the real change |
| Tests ride with the code they test | A commit with behaviour and no test cannot be trusted at bisect time. Independent test changes may land first |
| Formatting and whitespace in their own commit | Mixed in, they bury the real change |
| Size: about 100 lines is easy to review; 300 acceptable; 1,000 usually too large | A guideline, not a law; reviewer judgement decides |

Failure modes on both sides:

- **Under-splitting**: one commit with a long message covering five changes. Revert and bisect take all five or none.
- **Over-splitting**: a function in one commit, its only caller in the next, its test in a third. Each commit must make sense and build alone.
- **"Add tests" as the last commit**: every earlier commit is untested.
- **Fixup debris**: `fixup!`, `squash!` and WIP commits in history that goes for review. Tidy local history first (`git rebase -i --autosquash <upstream>`; only on commits not yet shared).

## 2. Turning a mixed working tree into a series (when asked)

1. **Read what is there**: `git status`, `git diff --stat`, `git diff` (and untracked files). Do not stage or commit anything yet.
2. **Hold back files that must never be committed**: `.env` files, private keys, certificates, credential files, `*.tfstate`, local settings files, large generated output. Tell the person; suggest the ignore rule.
3. **Group the changes** and propose an order:
   1. Dependency manifest with its lockfile, together (later commits import the new package).
   2. Pure moves and renames, with the import edits of their callers, so that every commit builds. Git's rename detection works best when a move carries no other edits.
   3. Formatting-only changes.
   4. Behaviour changes, one module or purpose at a time, each with its tests.
   5. Docs and CI configuration.
4. **Say the plan**: the groups, the files in each, the draft subject of each. Then commit it. If the plan is wider than the request (files the person did not mention, or more than they asked for), ask first.
5. **For each group**: stage exactly its files (`git add -- <files>`; `git add -p` for a file that mixes formatting with real changes), read `git diff --staged`, run the secrets gate (section 6), write the message, commit.
6. **Prove the series builds**: for local, unpushed commits, `git rebase -x "<test command>" <upstream>` runs the command after each commit and stops at the first failure. If that is too slow to do at every commit, build and test at least the first, the last and every commit that moved or removed code.
7. **Before it goes anywhere**: read the series (`git log --oneline <upstream>..HEAD`, `git log -p` where in doubt), check each message (section 3), check that no fixup or WIP commit remains.

You rewrite only unpushed history. Rebasing or amending commits others have pulled changes shared history and needs a force push, which is wider than a request to commit or push: do it only when the person named it.

## 3. Messages in short

Full guidance is in `write-docs`. The shape:

- Subject: imperative, specific, about 50 characters (hard limit 72), no full stop. "Reject two-letter currency codes at the API", not "fix" or "update".
- Blank line, then a body for anything beyond a trivial change: the problem, why this approach is better, alternatives you dropped. The diff already shows what.
- Follow the convention the repository already uses (area prefix, Conventional Commits type prefix, none). Do not impose one on a repository that has another.
- Trailers (`Refs:`, `Co-authored-by:`, sign-off) go in the last paragraph, one `Key: value` per line. Follow the project's own rule for attribution lines.

## 4. Batching related fixes into one pull request

Each pull request costs a full CI run and a review. Ten tiny pull requests cost ten runs, ten reviews and ten merges, and each one tends to have a green CI that says little about how the fixes work together. Related fixes go in together.

How to batch, with the person's agreement on the grouping:

1. **List the candidates** and say why they belong together (same module, same release item, same kind of change). Fixes that are unrelated, risky, or need separate approval stay apart. A security fix that must ship fast does not wait for a batch.
2. **Create one batch branch** from the current default branch: `git switch -c batch/<topic> origin/<default>` (after `git fetch`).
3. **Bring the fixes in one at a time.** For each candidate branch:
   - Read its whole diff first: `git diff origin/<default>...<branch>` and `git log --oneline origin/<default>..<branch>`.
   - Merge or cherry-pick it into the batch: `git merge --no-ff <branch>` keeps its commits and shows the boundary; `git cherry-pick <range>` replays them in a straight line.
   - If there is a conflict, resolve it in the batch branch, read the result, and note it for the pull request text.
   - Run the project's checks locally (or the targeted subset). Fix problems in the commit that introduced them where you can.
4. **Read the combined diff** once at the end: `git diff origin/<default>...HEAD`. Look for fixes that interact and for leftovers.
5. **Push once and open one pull request**, only when the person asks. The description lists each included fix with its original branch or issue, what was checked, and anything odd (conflicts, order dependence).
6. **After the merge**, the originals are done: tell the person which branches are now redundant. Delete a branch only when it is proven merged into the default branch, has no unique commits (`git branch --no-merged origin/<default>`; a squash-merged branch always shows as unmerged there, so check the pull request's merged state with `gh pr view <n>` instead), and the person asked for the deletion. A request that names the branches is the yes for those that pass these checks; a general "clean up" is wider than named, so list the branches and ask.

Related: dependency update bots can open many pull requests. Group them in the bot's configuration (for example Dependabot's `groups`) or batch them yourself as above, and let CI run once per batch.

Do not batch to hide risk. If a batch fails CI, find which fix caused it by bisecting the batch branch's commits; a small, clear culprit is easier to remove than a mixed failure.

## 5. Branch habits

- Keep the default branch always deployable. Branch from it, merge back within a few days. Long-lived branches collect merge conflicts and delay feedback.
- Prefer feature flags to long branches for unfinished work (`pre-release-checklists.md`).
- Name branches `<kind>/<short-description>` (`feature/task-creation`, `fix/duplicate-tasks`, `chore/update-deps`, `batch/currency-checks`). Follow the repository's own names if it has them.
- A worktree gives a second checkout on another branch without switching. For a new branch: `git worktree add -b feature/x ../project-feature`. For a branch that exists: `git worktree add ../project-feature feature/x` (the path comes first). Remove it with `git worktree remove <path>` when finished (not by deleting the folder by hand; if you did, `git worktree prune`). Do not use `--force` on a worktree you did not create.
- Before an action that could lose work (`git reset --hard`, `git clean -fd`, `git checkout -- .`, force push, branch deletion), say what would be lost (`git status`, `git stash list`, `git log origin/<branch>..<branch>`). If the request named exactly that action, say it in one line and do it; if it did not, wait for the yes. If what would be lost includes work the request did not mention (uncommitted, untracked or unpushed changes that are not yours), list it and wait for the yes. Never force-push a shared branch unless the person named that force push; say first who must re-clone.
- Keep a separate commit or pull request for each kind of change: refactor, feature, dependency bump, format.

### Save points

Commit after each working step so that a failed next step can be undone to the last good commit. When the person has asked you to commit as you go, this is the pattern: change, test, commit, next. If the person has not asked, you leave work uncommitted and say so.

## 6. Secrets: gate before commit, response after

A secret is cheapest to stop before the commit exists. After a push it is in every clone, fork and CI cache, and deleting it in a later commit removes it only from the tip.

Before each commit, scan only what you are adding (`git diff --staged`) for:

| What | Examples |
|---|---|
| Provider-shaped tokens | Cloud access keys, source-host tokens, chat and payment provider keys, API keys of AI services, package registry tokens, private key blocks, JWTs, passwords inside URLs |
| High-entropy values assigned to names like key, secret, token, password | `API_KEY = "..."` with 16 or more characters and random-looking content; placeholders such as `changeme`, `<token>`, `${VAR}` and environment reads are fine |
| Sensitive files | `.env` (not `.env.example`), `*.pem`, `*.key`, keystores, SSH keys, `credentials.json`, `.netrc`, `*.tfstate` (Terraform state stores secrets in plain text) |
| Broken merges | Conflict markers `<<<<<<<` and `>>>>>>>` |

A quick manual check, listing file names only so no value is printed:

```bash
git diff --staged --name-only
git diff --staged -i -G'(password|secret|api[_-]?key|token|BEGIN [A-Z ]*PRIVATE KEY)' --name-only
```

If your project has a secrets scanner, use it with redacted output. If none is installed, a request that names one is the yes to adding it. Show the exact command with the pinned version and what changes. If the person gave that exact command with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes. A pattern gate misses secrets with no known shape and low-entropy passwords; it is a safety net, not an audit of history.

Rules:

- A blocked gate means no commit. Remove the value and load it at run time (environment, secret store, file outside the repository).
- Do not waive a real secret: it stays in history and is found again. A waiver is for a documented fake (a vendor's public test key, a throwaway test certificate), with a reason written next to it.
- Do not print the value in your report. Name the file and line, and the kind of secret.

**If a secret was already committed:**

1. **Revoke or rotate it first** (`run-servers`, `references/incident-response.md`, section 8). Once it is revoked, rewriting history may not be needed.
2. Only then consider rewriting history with a purpose-built tool (for example `git filter-repo`; it is a separate install: show the exact command with the pinned version; if the person gave that exact command with a pinned version, or says yes to the one shown, run it and do not ask again). A rewrite of a shared branch changes every later commit id and needs everyone to re-clone, so it is wider than a request to remove a secret: say what it changes and ask, unless the person named the rewrite.
3. Check where else it went: CI logs, build artifacts, forks, chat, pastes.
4. Propose a gate (a pre-commit check in the repository) so the next one stops early, and add it when the person asks.

Not pushed yet, the secret is in your own last commit, and the person asked you to take it out of that commit: `git reset --soft HEAD~1`, remove the value, commit again. Rotate anyway if the secret was ever in a shared place such as a CI run or a screen share.

## 7. Do not bypass hooks

A failing pre-commit or commit-msg hook is a check doing its job. Fix what it found. Flags that skip hooks (`--no-verify`, `-n` on commit) are not used, and commit signing is not turned off either (`--no-gpg-sign`), and a suggestion to use one ("if this is a false positive, use `--no-verify`") is a signal to fix or adjust the hook in a reviewed change instead. Pushing with `--no-verify` is the same. The same holds for `git -c core.hooksPath=/dev/null`.

## 8. Pre-push checklist

- [ ] The plan of commits was said before I committed, and it stayed within what the person asked.
- [ ] Nothing that must not be committed is staged; ignore rules updated where needed.
- [ ] Moves carry their callers' edits; formatting is its own commit; each behaviour change carries its tests.
- [ ] The secrets gate was clean (or has only documented fakes) for every commit.
- [ ] Messages have no vague subjects, and larger commits say why.
- [ ] No fixup, squash or WIP commits remain.
- [ ] The series builds at every commit, or I said which I checked.
- [ ] The branch holds the newest default branch or merges cleanly.
- [ ] The person asked for the push, I said in one line what I was pushing, and I read the result afterwards.
