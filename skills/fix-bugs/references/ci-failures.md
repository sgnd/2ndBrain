# A red CI check

Read this when a required check fails on a branch or a pull request, when something passes locally and fails in CI, or before anyone presses "re-run".

A red check is a claim, not a diagnosis. Before you change code or rerun, establish three things from evidence: what actually failed, which class of failure it is, and whether this change caused it.

If the logs are truncated or only a summary, stop and ask for the full log. Do not diagnose from the last lines of a summary.

## Step 1: Get the failing job, not the summary

With the host's command-line tool (for GitHub, `gh`) or the pasted log:

- list the checks of the pull request and their states;
- list recent runs of the branch;
- fetch the log of the failing steps only, then the full log of one job if needed.

Record the commit under test, the runner image and the time. A failure on an older commit is a different problem from a failure on the current head.

Read check state as structured data (status and conclusion fields), not as streamed text. Piping a watch command or a test run through `head` or `tail` swallows the real exit code (the pipeline reports the last command's code unless the shell has `pipefail` on) and can show a failed or still-running job as green.

## Step 2: Read from the first error

Read the top of the failing step. Quote the exact lines and name the command that printed them. If the log only says "process exited with code 1", find the step that printed it and read that step.

## Step 3: Classify

| Class | Signal | Confirm by |
|---|---|---|
| Bug | Same failure every run on deterministic input | A deterministic local loop that fails on every run. One red rerun alone does not rule out a flake |
| Flaky | Meets the definition in `ship-releases/references/ci-pipelines.md`, section 7: passes and fails on the same commit with no change to code or environment; depends on timing, order, network or shared state | A red run and a green run of the same job on the same commit, or a local loop that fails sometimes. A same-cause failure on the default branch means it was there before your change; it does not decide whether it is flaky |
| Environment | Tool version, missing secret, runner image, cache, disk or memory; fails before any project code runs | The version in CI differs from yours, or the step dies early |
| Pipeline | The workflow itself is wrong: bad path filter, wrong working folder, missing install step, a check that asks for something the branch cannot produce (a production address for a page that is not merged) | The command works against the branch's own build, and the workflow line or its target is demonstrably wrong |

Write the class and the evidence for it in one sentence each. A failure you cannot classify is not ready for a fix.

Also decide whether the failure is in setup or in the product. If a verifier fails before any assertion (a missing optional tool, a build-service crash, no simulator), the product has not been tested yet. Do not call the code broken until the real test body ran. The reverse is also a trap: a "green" that did not run the real path (a skipped job that prints OK, an early return that leaves empty output so a "true on empty" assertion passes) proves nothing. A pass counts only when at least one case that was not skipped and not empty ran the path and the assertions can fail on emptiness.

## Step 4: Did this change cause it?

Compare with the base branch before saying anything about ownership:

- Does the same job fail on recent runs of the base branch? Then it is older than your change. Link the run.
- Some jobs run only on pull requests, so no base run exists. Say that, instead of implying you compared, and use the diff to see what the change added.
- To run the failing command at the base without touching your work, create a private worktree at the merge base in a new temporary folder, run it there, and remove that worktree with `git worktree remove` when done. Never point this at a folder that holds work.
- If it passes at the base and fails at the head, name the commit, file and line that introduced it. For a dependency bump, read the lockfile diff and the tool version, not only the source.

In a checkout with other people's unstaged changes, a local green run does not prove your change is sound: their work can supply a missing symbol or hide a break. Test in isolation: a worktree at a known commit with only your files applied.

## Step 5: Reproduce with CI's versions

Run the failing command with the versions, working folder, environment variables and install step CI used. Read the versions from the log, not from your machine. If you cannot reproduce, say so and list every difference you found: operating system, runtime version, dependency resolution, environment variables, time zone, parallelism, cached state. "Cannot reproduce" is a finding, not a failure.

If the failure only happens in CI, the loop is a CI run, and starting one (a push, a pull request, a rerun, a manual job) needs the person's instruction. If they already gave it, that is the yes: say in one line what you start, start it and report. If they did not, ask in one message: the branch and commit to push, the job to run, the change that repeats the failing test (on its own branch, so it can be dropped), and which log lines to paste back. Do not push or start an unasked run yourself. While you wait, read the full log of the failed run and prepare the hypotheses.

## Step 6: Choose exactly one action

- **Rerun once**: only to test a specific idea that the failure was transient (a network error, a runner problem). Say what you expect. If it is red again, stop: it is a bug until shown otherwise. A green rerun is not proof the cause is gone.
- **Fix the code**: name the file, line and change. The default for a deterministic failure.
- **Fix the pipeline**: name the workflow file and line. For pipeline faults only, never to hide a real failure.

Do not:

- skip, delete or weaken a failing test to make a check pass (the one exception is quarantining a proven flaky test, under "Flaky failures" below, and that needs the person's yes);
- add blanket retries, longer timeouts, an "always run" condition or a path filter to hide a failure;
- call a failure unrelated without comparing against the base;
- diagnose from a summary line when the full log exists.

A failing wait or deadline in a test on a slow machine is a test problem: remove the guessed number and wait on the condition (see `test-code`), rather than raising the limit.

## Flaky failures: fix, do not loop

1. Run the test repeatedly and record the failure rate (for example 4 failures in 20 runs). Aim to raise it to at least 1 in 5 before you look for the cause (see `feedback-loops.md` and step 3 of `SKILL.md`); a 1-in-20 flake in CI needs the repeat count raised, which is a CI run that needs the person's instruction.
2. Find the shared state, the timing guess or the ordering dependency behind it.
3. Fix it. A flaky test counts as fixed only when the cause is found and removed, and the repeated run passes 3 divided by the old failure rate times in a row (60 for 1 in 20).
4. Or quarantine it, with the person's yes, and only when the evidence says flaky (a green and a red run on the same commit, or a recorded rate). Name an owner, a reason and a date to bring it back, and add a replacement guard (a test at another level, or a monitor). A quarantined test is not a pass and not a fix: the report says "quarantined, not fixed", the status is "resolved with caveats" at best, and the cause stays open.

## Efficiency and slowness (only when asked)

When the question is why CI is slow, do not claim a speedup from one run:

- Compare equivalent completed work: same commit, same tests and counts, same skips, same coverage settings, same tool versions.
- Separate cold start, warm build cache and warm runtime cache. Repeat or alternate runs when the spread matters.
- Separate setup and build, test execution, coverage instrumentation, waits for dependencies and waits for a runner. Timestamps of job creation and job start include dependency waits and are not runner queue time unless you know when the job became eligible.
- Look at wall time, CPU time and peak memory of the whole process family, not just the parent.
- A run with fewer tests, an early failure, lost coverage or a different runner does not prove the suite is faster.
- Trace every cache from producer to consumer: its key must cover the real inputs, and a change to an input must invalidate it. Stale or half-written artifacts and a failed producer must make consumers fail, not pass.
- Check the whole matrix and all job pages before saying CI passed. A "run even if earlier jobs failed" condition alone does not preserve a failure in the final status; read how the results are combined.
- When you shorten console output, keep exit codes, actionable errors, summary counts and the full machine-readable report. Add one deliberate error as a control and confirm it still fails.

## Report shape

```
Check:       <name> on <commit>
First error: <quoted line> (<step>, <command>)
Class:       bug | flaky | environment | pipeline
Ownership:   introduced by <commit, file:line> | already on the base (<run link>)
Reproduced:  yes (<command>) | no (<differences>)
Action:      rerun once | fix code | fix pipeline
Result:      <run link, or the tally of repeated runs>
```
