# CI workflows (GitHub Actions)

License: MIT. Adapted from github/awesome-copilot (`skills/github-actions-hardening` and its five references, MIT, Copyright GitHub, Inc.), with a worked example taken from BagelHole/DevOps-Security-Agent-Skills (`security/ai/ai-coding-agent-guardrails`, MIT, Copyright (c) 2026 Toby Miller); see `../SOURCES.md`.

Workflow files are authorization code. The dangerous code is often the YAML itself, and language linters do not see it. The same ideas apply to other CI systems; the names here are GitHub's.

## The core mechanism

`${{ <expression> }}` is expanded into the script text before the shell runs. So

```yaml
- run: echo "Title: ${{ github.event.issue.title }}"
```

does not pass a variable. It pastes the issue title into a shell command. A title such as `"; <command> #` becomes shell. This is the most common real-world Actions vulnerability, and generated workflows produce it often. Treat every `${{ }}` whose value an outside contributor can influence as a code-injection sink.

## Step 1: Map triggers to privilege

| Trigger | Who can fire it | `GITHUB_TOKEN` | Secrets | Risk |
|---|---|---|---|---|
| `push` | Collaborators | repository default (often read/write) | yes | Low: trusted authors |
| `pull_request` from a branch in the same repository | Collaborators | repository default (often read/write) | yes | Low |
| `pull_request` from a fork | Anyone | read-only | no | Low by design: nothing to steal |
| `pull_request_target` | Anyone with a fork | repository default (often read/write) | yes | High: base-repository context |
| `workflow_run` | Fires after another workflow | repository default (often read/write) | yes | High |
| `issue_comment`, `issues` | Anyone | repository default (often read/write) | yes | High |

"Repository default" is the default token permission set in the repository or organisation settings (newer repositories start read-only), widened or narrowed by the workflow's `permissions:` block.

The trap: maintainers find that secrets "do not work" on fork pull requests and switch to `pull_request_target`, which hands a write token and every secret to any contributor.

Repository and organisation settings (default token permissions, fork approval rules, environment protection) also shape this, and they are not in the repository. If one decides whether a lead happens at all, it is `needs validation`; if it only decides who can reach a bug you reproduced or fully traced, the bug stays confirmed with a conditional severity line per answer.

## Step 2: Find injection sinks

List every `${{ }}` in `run:` blocks, in `script:` of `actions/github-script`, and in inputs of custom actions that might interpolate them into a shell. Attacker-controllable contexts:

| Context | Set by |
|---|---|
| `github.event.issue.title`, `.body` | Issue author |
| `github.event.pull_request.title`, `.body` | Pull request author |
| `github.event.pull_request.head.ref`, `.head.label`, `github.head_ref` | Pull request author (branch name) |
| `github.event.comment.body`, `github.event.review.body`, `github.event.review_comment.body` | Commenter, reviewer |
| `github.event.commits.*.message`, `github.event.head_commit.message` | Commit author |
| `github.event.commits.*.author.name`, `.email` | Commit author |
| `github.event.pages.*.page_name` | Wiki editor |
| `inputs.*` of `workflow_dispatch` | Whoever may dispatch |
| Step outputs and artefacts derived from any of the above | Indirectly, the same people |

Fix: bind the value to an environment variable and use the quoted shell variable.

```yaml
# Vulnerable
- run: |
    echo "Reviewing: ${{ github.event.pull_request.title }}"
    git checkout ${{ github.head_ref }}

# Safe
- env:
    PR_TITLE: ${{ github.event.pull_request.title }}
    HEAD_REF: ${{ github.head_ref }}
  run: |
    echo "Reviewing: $PR_TITLE"
    git checkout -- "$HEAD_REF"
```

The same for `actions/github-script`: pass through `env:` and read `process.env.TITLE`, never interpolate into `script:`. For custom action inputs, pass through `env:` or validate first (a branch name should match `^[A-Za-z0-9._/-]+$`).

Writing untrusted text to `$GITHUB_ENV` or `$GITHUB_OUTPUT` can inject variables or outputs. Never write raw user input there; if you must write multi-line values, use a random delimiter.

Server-controlled values (`github.repository`, `github.sha`, `github.actor` in most contexts) are not attacker-set, but moving them to `env:` costs nothing.

### Worked example: a security workflow that is itself injectable

A published "agent pull request review" workflow, meant to flag pull requests written by AI agents, starts like this (trimmed):

```yaml
# VULNERABLE: do not copy. Quoted to show the bug; the fix follows below.
on:
  pull_request:
    types: [opened, synchronize]
jobs:
  detect-agent-pr:
    runs-on: ubuntu-latest
    steps:
      - id: check
        run: |
          BRANCH="${{ github.head_ref }}"
          AUTHOR="${{ github.event.pull_request.user.login }}"
          BODY="${{ github.event.pull_request.body }}"
          if [[ "$BRANCH" == ai/* ]]; then IS_AGENT=true; fi
          echo "is_agent=$IS_AGENT" >> "$GITHUB_OUTPUT"
```

What a reviewer should see:

1. Three attacker-controlled values are pasted into the script: the branch name, the author login and the pull request body. A body containing `"; <command>; echo "` closes the quoted string and runs a command. Double quotes around `${{ }}` do not help, because expansion happens before the shell parses the quotes.
2. Impact depends on the trigger. Under `pull_request` from a fork the job has a read-only token and no secrets, so the injected command can only harm that run (still a defect, and a lead for a same-repository branch). The same lines under `pull_request_target`, `issue_comment` or `workflow_run` would hand an outside contributor a write token and secrets: critical.
3. The `$GITHUB_OUTPUT` write derives from the same values; a later job that trusts `is_agent` trusts attacker input.
4. Fix: move all three into `env:` and use `"$BRANCH"`, `"$AUTHOR"`, `"$BODY"`; better, decide agent authorship from data the attacker cannot set.

Lesson: a workflow's purpose ("security review") says nothing about its safety. Read it like any other.

## Step 3: Privileged triggers must not run contributor code

If a `pull_request_target` or `workflow_run` workflow checks out the contributor's code (`ref: ${{ github.event.pull_request.head.sha }}`, or a downloaded artefact) and then builds, tests, installs or otherwise executes it, that is code execution with a write token and secrets. `npm install` alone runs the contributor's lifecycle scripts.

```yaml
# Dangerous
on: pull_request_target
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@<sha>
        with:
          ref: ${{ github.event.pull_request.head.sha }}
      - run: npm install && npm test
```

Safe pattern: two workflows. An unprivileged `pull_request` workflow runs the untrusted code with `contents: read` and uploads results as an artefact. A privileged `workflow_run` workflow downloads that artefact as data only (never executes it, validates paths when extracting) and posts the comment or label with a narrowly scoped token. Labelling, commenting or triaging from metadata alone is fine in a privileged workflow.

Do not call a fork `pull_request` workflow dangerous merely because it runs untrusted code: it has no secrets and a read-only token.

## Step 4: Scope `permissions:`

- No `permissions:` block anywhere: the workflow inherits the repository default, which may be read/write. Flag it.
- Recommend `permissions: {}` (or `contents: read`) at the top, then grant per job only what that job uses (`pull-requests: write` on the job that comments, `id-token: write` only on the deploy job).
- Flag `write-all`, and any `write` scope the job's steps never use.
- Prefer short-lived OIDC federation for cloud deployments over long-lived cloud keys stored as secrets, with the cloud-side trust policy bound to the repository and branch or environment.

## Step 5: Pin every action

- Third-party actions (not `actions/*` or `github/*`): full 40-character commit SHA, with the version in a trailing comment (`uses: org/action@<sha> # v3.2.1`). Tags and branches are mutable; a moved tag runs new code with your token.
- `@main`, `@master` or any branch: unversioned "latest", whoever publishes it. High when the job holds secrets or write permissions; otherwise a hardening note.
- First-party actions on a tag: lower risk, but SHA pinning is the hardened form.
- Keep pins fresh through a dependency-update bot configured for the `github-actions` ecosystem, so updates arrive as reviewable pull requests.
- Container images used by jobs or services: pin by digest.

## Step 6: Secrets, checkout tokens, caches and runners

- No secret echoed, printed or written to files that become artefacts; no `set -x` in steps that handle secrets.
- Secrets only in the jobs that need them, never passed to unpinned or unreviewed actions or to steps that run untrusted code.
- `actions/checkout` by default keeps the token for later git commands in the job (where it stores it depends on the version). Set `persist-credentials: false` when the job does not push, and always before running untrusted code.
- Artefacts and caches written by a less privileged run are untrusted data in a privileged run. Do not execute them; validate archive paths (`../` entries); do not trust cached build outputs.
- Self-hosted runners persist between jobs. Untrusted fork code on one can leave tools behind, read other checkouts and credentials on the machine, or reach the internal network. Never let fork-triggered workflows run on persistent self-hosted runners; use ephemeral, isolated runners if self-hosting is required.

## Severity in workflow findings

Apply the finding rule and anchors from `../SKILL.md`. Typical outcomes:

| Situation | Usual severity |
|---|---|
| An outside contributor gets code execution with a write token or secrets (injection or checkout-and-run on a privileged trigger) | Critical |
| A third-party action on a branch or tag in a job with secrets or write permissions; `write-all`; an injection sink on `issue_comment` with a narrower token | High |
| A missing `permissions:` block; a secret reachable by a same-repository branch author | Medium, or a hardening note if no lower-trust path is shown |
| A first-party action on a tag; default `persist-credentials` on a job that runs no untrusted code | Hardening note |

## Report shape

Start with counts by severity, then group findings by issue type, not by file. For each: file and line, the exact offending YAML, the risk in plain words, and a corrected snippet for every critical and high finding. If a workflow is already hardened, say so and list what was checked. Present fixes; do not apply them unless asked.
