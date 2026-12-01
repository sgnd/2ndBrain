# Reading a red CI check

Read this when a required check fails on a pull request or branch, when a job passes locally and fails in CI, when someone says "that failure is unrelated, just re-run it", or before you retry a build. A red check is a claim, not a diagnosis. Before you change code or press re-run, establish three things from evidence: what actually failed, which class of failure it is, and whether this change caused it.

Once the cause is a code bug, hand over to `fix-bugs`. For cutting CI cost in general, see `ci-pipelines.md`, section 6.

## 1. What you need

- The CLI of the code host authenticated (`gh` for GitHub), or the full raw logs pasted by the person.
- Read access to the default branch and its recent runs.
- The commands of the failing step, so you can run them.

If logs are truncated, partial or only a summary, stop and ask for the full log. Do not diagnose from the last few lines of a summarised check.

## 2. Steps

### Step 1: fetch the failing job, not the check summary

```bash
gh pr checks <pr-number>                        # which check, which state
gh run list --branch <branch> --limit 10        # current and recent runs
gh run view <run-id> --log-failed               # only the failing steps
gh run view <run-id> --job <job-id> --log       # one job, full log
```

Record the commit id under test, the runner image, and the time of the run (from the run data, not from memory). A failure on an older commit is a different problem from a failure on the current head.

### Step 2: read from the first error

Read the top of the failing step, not the bottom. The first error is usually the cause; the rest is fallout, or the runner giving up. Quote the exact lines and name the command that produced them. If the log shows only `Process completed with exit code 1`, find the step that printed it and read that step's output.

### Step 3: classify

| Class | Signal | Confirm by |
|---|---|---|
| Bug | Same failure each run, deterministic input | A deterministic local loop that fails on every run. One red rerun alone does not rule out a flake |
| Flaky | Meets the definition in `ci-pipelines.md`, section 7: passes and fails on the same commit with no change to code or environment; usually timing, ordering, network or shared state | A red run and a green run of the same job on the same commit, or a local loop that fails intermittently. The default branch does not decide this: if it fails for the same cause, the failure was there before the change and its owner fixes or quarantines it |
| Environment | Tool version, missing secret, runner image, cache, disk or memory | CI's version differs from yours, or it fails before any project code runs |
| Pipeline | The workflow itself is wrong: bad path filter, wrong working directory, missing install step, YAML error, or a check that asserts something the pull request cannot produce (for example the production URL of a page that is not merged yet) | The command succeeds against the pull request's own build, and the workflow line or its target is demonstrably wrong |

Write the class and the evidence in one sentence each. A failure you cannot classify is not ready for a fix.

### Step 4: did this change cause it?

Compare with the default branch before you say anything about who owns it:

```bash
gh run list --branch <default> --limit 10
git merge-base HEAD origin/<default>
```

If the same job fails on the default branch or on its recent runs for the same cause, it is pre-existing (the change did not cause it; it still needs its owner to fix or quarantine it): say so and link the run. Some jobs run only on pull requests, so no default-branch run exists. Say that rather than imply you compared, and use the diff to find what the change added.

To test the base directly without disturbing your tree, make a fresh throwaway worktree and remove it afterwards:

```bash
base_dir="$(mktemp -d)"
git worktree add "$base_dir" "$(git merge-base HEAD origin/<default>)"
( cd "$base_dir" && <failing command> )
git worktree remove "$base_dir"
```

`mktemp -d` gives a unique path, so runs cannot collide. If the command left build output in the worktree, `git worktree remove` refuses; only then, and only because the directory is the one you just created, add `--force`. Never point this at a path that holds work. If a directory was deleted by hand, run `git worktree prune`.

If it passes on the base and fails on the head, name the commit and the file and line that introduced it. For a dependency bump, read the lockfile diff and the tool version, not only the source diff.

### Step 5: reproduce with CI's versions

Run the failing command with the versions CI used, in the same working directory, with the same environment variables and the same install step. Take versions from the log, not from your machine. If you cannot reproduce it, say so and list every difference you found: operating system, runtime version, dependency resolution, environment variable, time zone, parallelism, cached state, shallow checkout depth. "Cannot reproduce" is a finding, not a failure.

### Step 6: choose exactly one action

- **Retry**: only when you already have evidence the failure is flaky (definition: `ci-pipelines.md`, section 7). Name the green run of the same job on the same commit.
- **Fix the code**: name the file, the line and the change. The default for a deterministic bug.
- **Fix the pipeline**: name the workflow file and line. Use this only for faults of the pipeline itself. Do not use it to hide a real failure, because the failure then ships.

For a flaky test, do the follow-up instead of re-running forever:

1. Run it repeatedly and record the failure rate (`for i in $(seq 1 20); do <command> || echo "fail $i"; done`).
2. Find the shared state, timing assumption or ordering dependency.
3. Fix it, or quarantine it with an owner and a removal date, and say which.

### Step 7: verify and report

Re-run the check after the fix has been pushed (a push happens only when the person asked for it), and show the result. For a flaky test, show the repeated runs.

```text
Check:        <name> on <commit id>
First error:  <quoted line> (<step>, <command>)
Class:        bug | flaky | environment | pipeline
Ownership:    introduced by <commit, file:line> | pre-existing (<run link>)
Reproduced:   yes (<command>) | no (<differences>)
Action:       retry | fix code | fix pipeline
Result:       <run link, or the repeated-run tally>
Time:         <UTC time of the runs read>
```

## 3. Rules

- Do not recommend a re-run without evidence the failure is flaky, as `ci-pipelines.md`, section 7 defines it.
- Do not call a failure unrelated without comparing against the default branch.
- Do not skip, delete or weaken a failing test to make a check pass.
- Do not add `continue-on-error`, `if: always()` or a path filter to hide a real failure. (`if: always()` on a final gate job that fails when any needed job failed is the aggregator pattern in `ci-pipelines.md`, section 4, and is allowed.)
- Do not treat a passing retry as proof that the cause is gone. Say what changed.
- Do not diagnose from a summary line when the full log is available.
- Do not decide whether a check may be bypassed. That is a policy decision for the person who owns the repository.

## 4. Example

A pull request fails `e2e / checkout`. The summary says exit code 1. The step log shows, near the top, `Error: page.goto: net::ERR_NAME_NOT_RESOLVED at https://preview.example.com/pricing`. The check navigates to a preview URL built from the pull request number, but the preview job runs after it.

```text
Check:        e2e / checkout on 4f2a9c1
First error:  page.goto: net::ERR_NAME_NOT_RESOLVED at https://preview.example.com/pricing (step "Run e2e", npx playwright test)
Class:        pipeline
Ownership:    introduced by 90b1d7e, .github/workflows/ci.yml:64 (job order changed)
Reproduced:   yes, locally against the pull request's own build the test passes; against the missing preview URL it fails identically
Action:       fix pipeline: make e2e depend on the preview job (needs: preview)
Result:       re-run <run link> green; the e2e job now waits for preview
```

Note what was not done: no retry, no skipped test, no relaxed timeout.

## 5. Limits

- Without log access, ask for the log instead of guessing.
- Self-hosted runners can fail for reasons the log does not show (disk, memory, a stale process). Say that, and ask the person who runs it.
- A failure that appears only under load or on real hardware may need a production-like environment.
- This reference diagnoses and recommends; it does not decide policy.
