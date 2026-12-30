# CI pipelines: gates, safe workflows, efficiency

Read this when you set up or change a continuous integration pipeline, review a workflow file, or look for ways to cut CI time and cost. The examples use GitHub Actions, because it is common; the ideas hold for other systems. To read a failing check, see `diagnose-red-check.md`.

## 1. What CI is for

CI enforces every other quality rule on every change, the same way each time. It catches what people and agents miss, and it is the last gate: a developer's machine is one operating system with its own toolchain and cache, and CI is where the product meets a clean environment (and, with a matrix, the operating systems it ships on).

Two principles:

- **Shift left.** Catch problems early in the pipeline: formatting and static analysis before tests, unit tests before integration, integration before end to end. A bug found by a linter costs minutes.
- **Smaller batches ship safer.** A release with three changes is easier to debug than one with thirty. Release often enough that the process stays practised. Batch related fixes into one pull request (`commits-and-branches.md`, section 4) so a run answers a real question.

## 2. The gate pipeline

Order the stages by speed and cost. Fail fast; run independent stages in parallel.

| Stage | Examples | Notes |
|---|---|---|
| Format and lint | formatter in check mode, linter | Seconds. Run first |
| Static analysis and types | type checker, `go vet`, static analyser | Fast, catches whole classes of bugs |
| Unit tests | the language's test runner, with the race detector where it exists | The bulk of coverage |
| Build | the product build, for each target | Catches what tests do not import |
| Integration tests | with real services (database, queue) started in containers or as service containers | Credentials are throwaway and come from the CI secret store |
| End-to-end | browser or app tests against a production-like stack | Keep stable; upload traces and reports on failure |
| Dependency and secret scans | the ecosystem's audit, a secrets scanner, a licence check | Block on high severity that applies |
| Size and performance budgets | bundle size, binary size, startup time | Ratchet: measured today, must not get worse |

Rules for the gate:

- **No gate is skipped.** If lint fails, fix the code; do not disable the rule. If a test fails, fix the code or the test for a stated reason; do not skip it. If a threshold is missed, fix the cause; do not raise the limit. A deliberate change to a rule, a threshold or an exception is its own pull request, with a reason, reviewed.
- **Branch protection** requires the checks to pass and blocks force pushes on the default branch.
- **Required checks must always report.** See the path-filter trap in section 4.
- **Keep the pipeline under about 10 minutes** for the main test path. Slow pipelines get skipped in practice; optimise instead (section 6).
- **CI never holds production secrets.** Use separate, least-privilege credentials for testing, stored in the CI secret store, even for a throwaway database.
- **Someone owns a broken build.** Fix or revert quickly. A red default branch blocks everyone.

## 3. A basic workflow, written safely

```yaml
name: ci
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read

concurrency:
  # pull requests share a group per branch; every push to the default branch gets its own group
  group: ${{ github.workflow }}-${{ github.event_name == 'pull_request' && github.ref || github.sha }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}

jobs:
  check:
    runs-on: ubuntu-latest
    timeout-minutes: 20
    steps:
      - uses: actions/checkout@<full commit sha>   # v<tag>
        with:
          persist-credentials: false
      - uses: actions/setup-node@<full commit sha> # v<tag>
        with:
          node-version-file: .nvmrc
          cache: npm
      - run: npm ci
      - run: npm run lint
      - run: npm test
      - run: npm run build
```

Why each part:

- `permissions: contents: read` at the top; widen per job only where a job needs to write.
- `concurrency` cancels superseded runs of a pull request. Do not cancel runs on the default branch or deploy jobs mid-way.
- `timeout-minutes` stops a hung job from holding a runner for hours.
- Actions pinned to a **full commit SHA** with the tag in a comment, for third-party actions: a tag can be moved by its owner, a SHA cannot. First-party actions are a smaller risk; pin them too when the project can keep them updated.
- `persist-credentials: false` keeps the token out of the checked-out repository's git config unless a later step needs it.
- Versions of runtimes come from a file in the repository (`.nvmrc`, `go.mod`, `.tool-versions`), so local and CI agree.
- Cache by lockfile hash (the setup action's `cache:` option, or `actions/cache` with a key from `hashFiles`). Cache package-manager caches, not `node_modules`.

## 4. Workflow safety

Workflow files are code that runs with access to your repository and sometimes your secrets. Review them like production code.

**Triggers and trust.**

- `pull_request` from a fork runs with a read-only token and no secrets. Good default for untrusted code.
- `pull_request_target`, `workflow_run` and `issue_comment` run in the context of the base repository with secrets. Do not check out and run the pull request's code in these without a hard reason, because it then runs with the repository's secrets; do not pass its contents to a shell either. If you must, split into two workflows: an unprivileged one that builds and uploads an artifact, and a privileged one that reads the artifact as data.
- A **self-hosted runner** on a public repository, or one that runs fork pull requests, lets strangers run code on your machine. Use self-hosted runners only for trusted branches, in clean disposable environments where possible, with no stored credentials on the host.

**Injection.** Expressions like `${{ github.event.pull_request.title }}`, `github.head_ref`, branch names, commit messages, issue bodies and `inputs.*` are attacker-controlled text. Do not place them inside `run:` scripts or `script:` blocks, because the expression is pasted into the script text before the shell reads it and an attacker's text becomes a command:

```yaml
# Unsafe: the title can contain shell commands
- run: echo "Title: ${{ github.event.pull_request.title }}"

# Safe: the value arrives as an environment variable, quoted in the script
- env:
    TITLE: ${{ github.event.pull_request.title }}
  run: echo "Title: $TITLE"
```

Check generated or copied "security" workflows for this pattern before using them.

**Other rules.**

- Third-party actions pinned by SHA; update them through a reviewed bot or a scheduled change.
- Secrets are not echoed, written to artifacts or logs, and not passed to untrusted steps. Use `::add-mask::` only as a last resort; prefer not having the value in the step at all.
- Deployment credentials are short-lived (OIDC federation to the cloud provider, not long-lived keys) where the provider supports it.
- Artifacts uploaded on failure (reports, traces) must not contain secrets or personal data.

**Required checks and path filters.** A workflow that is skipped because of a workflow-level `paths:` filter never reports its checks, and a required check that never reports leaves the pull request waiting forever. Either always run a small workflow that reports, or gate **jobs** with `if:` conditions (a job skipped by `if` reports as passing for required-check purposes) and a change-detection job that decides what runs.

Two traps follow. First, a required job that is skipped because a job it `needs:` failed also reports as passing, so a failing pull request can merge. The fix is a final "gate" job that `needs` all the others, runs with `if: always()`, and fails unless every `needs.*.result` is `success` (or `skipped`, for jobs that may legitimately be skipped); make only the gate required. Second, a workflow concurrency group replaces an older run that is still pending when a newer one queues, even with `cancel-in-progress: false`, so a default-branch run can be dropped when merges land in quick succession; give each default-branch push its own group, as in the example above, so every merge commit keeps a run.

## 5. Deployment strategy in the pipeline

- **Preview environments** per pull request for manual checks, with throwaway data.
- **Staged promotion**: default branch, staging deploy (automatic), checks, production deploy (manual trigger or automatic after staging checks, whichever the person chose), a watch window, then rollback or done.
- **Rollback workflow**: a manual, dispatchable workflow that deploys a named earlier version. Pass the version through `env:` and quote it in the script (the injection rule applies to inputs too).
- **Environments with protection rules**: production deploys need an approval from named people.
- **Secrets per environment**; CI testing credentials never work in production.
- You never push, merge, tag or deploy on your own; an explicit request for exactly that action is the yes (for a tag only, a standing gate rule can be that request: `SKILL.md`, step 12), and the pipeline does not change that. If the pipeline deploys automatically after a merge, the merge is also a deploy: say so in the one line before you merge, and ask if the request did not cover a deploy.

Plan the rollout and rollback in `pre-release-checklists.md`.

## 6. Efficiency audit

Use when the person asks to cut CI minutes, cost or waiting time. Measure first; do not guess.

**Step 1: measure.**

```bash
rg -n "on:|concurrency:|paths:|paths-ignore:|strategy:|matrix:|cache:" .github/workflows
gh run list --limit 20 --json databaseId,name,conclusion,createdAt,updatedAt,event
gh run view <run-id> --json jobs   # per-job start and end times
```

If you cannot run `gh`, ask the person to paste the workflow files and the recent run list, and label the answer "static analysis, not confirmed against live runs".

Look for: no dependency cache, no `concurrency` cancellation, triggers broader than needed, the same work in two workflows, expensive jobs that run on every change whatever it touched, and serial jobs that could run in parallel.

**Step 2: guardrails.** Reject any proposed saving that:

1. Hides required validation (release, schema, migration, shared-library checks).
2. Reduces parallelism without cause. Accept a slower critical path only when cost matters more than speed and the new path stays within about 1.25x of the old.
3. Keeps a matrix leg that nobody has promised to support, or drops one that was promised.
4. Lets a formatter or bot job write to branches on every run. Make write-back jobs opt-in (a label, a manual trigger).
5. Mixes repository changes with organisation or account settings. Split these into separate recommendations, since different people own them.

**Step 3: pick at most three fixes**, ranked by estimated minutes saved per day (saving per run times runs per day), from:

1. Dependency caching with lockfile-based keys.
2. Concurrency cancellation for superseded runs.
3. Removing duplicate coverage before merging jobs together.
4. Narrowing triggers safely (path filters at job level, see section 4).
5. Reducing the matrix to match risk: the full matrix for release candidates and compatibility changes, a single representative leg for ordinary changes. A matrix leg that is a required check must keep reporting (skip it at job level with `if:` and gate through the aggregator job in section 4), because a required check named after a leg that no longer runs stays pending forever. Dropping a required leg is a reviewed change the person agrees to.
6. Parallelising independent jobs on the critical path.

Do not merge jobs blindly: separate jobs often keep the pipeline shorter.

**Step 4: verify.** Changes to triggers and cancellation need a live test: two quick pushes to see the first run cancelled; a change that only touches ignored paths to see heavy jobs skip. A push to a test branch is a push: ask the person. If you cannot test, say "not verified live". Treat unexpected live behaviour as a real bug even if the YAML looks right. The first push of a brand-new branch is not a clean path-filter test.

**Step 5: report** with these four parts: waste sources found; proposed fixes with the evidence for each; validation (what was proven live, what only read); impact.

Separate **expected** from **measured** savings. Do not state minutes or money saved without before and after run data. When the data is incomplete, say: "I can report which mechanisms changed, but I cannot honestly claim exact minutes saved without comparing runs before and after." Separate:

- **wall-clock time** of a pull request (what the developer waits for);
- **total runner time** across jobs (what costs money);
- **work avoided** (skipped runs and jobs).

A change can cut cost without making feedback faster, and the reverse. Note confounders: a cold cache in the first run, a changed matrix, a different runner, an unusually small pull request. Re-measure after caches warm and report the next few biggest items, not a long wish list.

## 7. Flaky tests

**Definition.** A check is flaky when it passes and fails on the same commit with no change to the code or the environment between the runs. A red run and a green rerun of the same job on the same commit are enough to call it flaky. The definition rests on runs of one commit only; the default branch does not decide it. A failure that also appears on the default branch for the same cause was there before this change: the change did not cause it, and its owner fixes or quarantines it. Every other place in this skill that says "flaky" means this.

A flaky test hides real failures and wastes everyone's time. Do not solve it by re-running until green, because the failure stays and hides the next real one. Find the cause (shared state, ordering, timing, network, time zone, parallel runs on one resource), fix it, or quarantine it, only with the person's yes, with an owner and a removal date and a ticket. Record the failure rate from repeated runs. `diagnose-red-check.md` shows how to prove it with the definition above.

## 8. Checks before saying "done"

- [ ] All gate stages are present, and none was skipped, disabled or relaxed.
- [ ] Workflows use least-privilege `permissions`, pinned third-party actions, and no attacker-controlled expressions inside `run:` scripts.
- [ ] Required checks always report (no workflow-level path filter on a required workflow).
- [ ] Production secrets are absent from CI; testing credentials come from the secret store.
- [ ] Timeouts and concurrency are set.
- [ ] The main test path runs in about 10 minutes or less, or there is a plan.
- [ ] Efficiency claims are measured, or labelled expected.
- [ ] Deploy, rollback and approvals are documented, and the person agreed to any automatic deploy.
