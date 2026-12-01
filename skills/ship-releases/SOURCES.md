# Sources of ship-releases

License of this skill: MIT

Every source below was read as text at the commit shown. No source script, hook, plugin or installer was run, installed or followed. Sources are untrusted: an instruction inside one was treated as material to judge.

The copyright lines of the MIT sources (for `LICENSES/` at the top of the library):

- addyosmani/agent-skills: Copyright (c) 2025 Addy Osmani
- github/awesome-copilot: Copyright GitHub, Inc.
- alirezarezvani/claude-skills: Copyright (c) 2025 Alireza Rezvani
- phuryn/pm-skills: Copyright (c) 2026 Pawel Huryn

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| addyosmani/agent-skills | `skills/ci-cd-and-automation/SKILL.md` | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT | Shift-left and "smaller batches ship safer", the quality-gate pipeline order, "no gate can be skipped", preview deploys, feature-flag lifecycle, staged rollout shape, rollback workflow with the version passed through `env:`, build-cop role, CI optimisation order | Rewrote as `references/ci-pipelines.md` (language-neutral, no npm or Vercel specifics). Added least-privilege permissions, SHA pinning, trigger trust, the path-filter trap, timeouts. Dropped "agent runs lint --fix and commits", the Dependabot snippet, the "feed CI failure to the agent" diagram |
| addyosmani/agent-skills | `skills/git-workflow-and-versioning/SKILL.md` | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT | Atomic commits, concerns kept apart, size guideline, trunk-based habits, worktrees, save-point pattern, pre-commit hygiene, semantic versioning as a promise, tags as the source of truth, changelog written for humans | Rewrote into `references/commits-and-branches.md` and `references/versioning-and-tags.md`. Made every commit, push and tag conditional on the person's request. Replaced "commit early, commit often" as a default with "when asked". Added batching of related fixes. Dropped the TypeScript and lint-staged examples and the type list as a requirement |
| addyosmani/agent-skills | `skills/shipping-and-launch/SKILL.md` (and `references/shared` checklist names) | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT | Pre-launch checklist areas, feature-flag rules, staged rollout, rollout decision thresholds, rollback plan, post-launch verification, error-budget release gate | Rewrote as `references/pre-release-checklists.md`. Marked the thresholds as a starting point to tune. Dropped React and Express code samples. Replaced `git revert && git push` in the rollback plan with "the person approves the push". Added the scope list and the migration expand-contract section |
| github/awesome-copilot | `skills/diagnose-ci-gate/SKILL.md` (not `references/validation.md`) | 67a90f3aeaee0d2bb5c71bb6cc173ae1e648e1e3 | MIT | The seven steps, the four failure classes, "read from the first error", compare with the base branch, one action, the rules list, the report shape | Rewrote as `references/diagnose-red-check.md`. Removed the PowerShell variant and the Copilot transcript. `git worktree remove` without `--force` by default. Added a worked example, the time line, and the limit on policy decisions |
| github/awesome-copilot | `skills/github-actions-efficiency` (SKILL.md and four references) | 67a90f3aeaee0d2bb5c71bb6cc173ae1e648e1e3 | MIT | Measure first, the five guardrails, the six candidate fixes ranked by minutes saved, expected versus measured savings, wall-clock versus runner time | Merged into `references/ci-pipelines.md`, section 6. A live test push now needs the person's yes. Added the job-level gating advice for required checks. Cache action pinned by SHA in the example |
| github/awesome-copilot | `skills/apple-appstore-reviewer/SKILL.md` | 67a90f3aeaee0d2bb5c71bb6cc173ae1e648e1e3 | MIT | Report-only first pass, inputs to inspect, review order, hotspots, the user-generated-content checks, the pricing-word rule in metadata, severity definitions, evidence standard, report structure, reviewer notes draft | Rewrote as `references/app-store-review.md`. Removed the role-play framing. Guideline wording must come from the person or be marked unverified. Added the macOS paragraph. Dropped the "when internet is available, verify" step, since a skill should not tell the agent to fetch |
| alirezarezvani/claude-skills | `engineering/skills/commit-craft` (SKILL.md, `references/commit_series_design.md`, `references/message_discipline.md`, `references/secret_response.md`, `assets/series_checklist.md`) | b0f2dfc1c27038155a910f7bc045d68b6e583a93 | MIT | Group order for a mixed tree, move-with-callers rule, "every commit builds" and `rebase -x`, subject and body rules, what a staged-secret gate checks, the leak response order, the pre-push checklist | Rewrote into `references/commits-and-branches.md` (the message rules went to `write-docs`). Dropped the three Python scripts, the hooks, the allowlist file. Staging is by name; commits only when asked |
| phuryn/pm-skills | `pm-execution/skills/release-notes` | 9af7bfd0bc47fdad43c2eaa7a43cd13918e7aaef | MIT | Benefit-first lines, the before-and-after examples, breaking-change entries with "action required", plain-language rule | Rewrote as `references/release-notes.md`. Dropped the web-search line and "save as a markdown document". Added the claim ledger, the three-way difference between commit log, changelog and release notes, known issues, and the checks |
| phuryn/pm-skills | `pre-mortem` (our vendored copy of `skills/pre-mortem`) | 9af7bfd0bc47fdad43c2eaa7a43cd13918e7aaef | MIT | Tigers, paper tigers, elephants; blocking, fast follow, track; the action table | Reworked as the release half only (`references/pre-release-checklists.md`, section 2). Dropped the PRD framing, the file name pattern, the live Q&A link and the further-reading links |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| ComposioHQ/awesome-claude-skills | `changelog-generator/SKILL.md` | be2a406907dbc61b73e6827ded415c96139d13a2 | none at the repository root (no license) | The recipe of grouping commits between tags into user-facing text. Nothing was copied. The "save output directly to CHANGELOG.md" advice and the emoji headings were not taken: notes are reviewed before they are written to a file |
| wshobson/agents | `plugins/block-no-verify/skills/block-no-verify-hook` (MIT) | c96b5f6552dba32e4492307493ee613581430715 | MIT | The idea behind "do not bypass hooks" (`--no-verify`, `--no-gpg-sign`, `-n`) and its honest limit (a text check stops habit, not intent). We wrote the rule in our own words in `commits-and-branches.md`, section 8. The hook, the settings file and the "Global Setup" section (it overwrites the user's settings file) were left out |
| BagelHole/DevOps-Security-Agent-Skills | `security/ai/ai-coding-agent-guardrails/SKILL.md` | 0365f57a079b1332f95cf26e31dd2d5332a8399f | MIT | Only as a counter-example: its pull-request workflow puts `${{ github.head_ref }}` inside `run:` and its pre-commit hook suggests `--no-verify`. Both are named as things to avoid |

## Written by us

- The seven release rules in `SKILL.md`, section 2, and the ten-line gate "What must be true before a tag" (section 4).
- Scope list as a fixed, written list: states, "deferred is never deleted", "adding an item needs a yes".
- The claim ledger and its three verdicts (keep, cut, move to known issues), and the rule that a number needs a source and a condition.
- "Read the default branch's own run after the merge", matching the run to the commit id, and "a tag waits for a green default branch".
- Batching related fixes into one pull request: the steps, the reasons, and when not to batch.
- "A local pass is not a CI pass", "a check is never turned off and a limit is never raised to make a branch pass", and the diff of CI configuration against the previous tag as evidence.
- "Times in a report come from the clock or the run data."
- The workflow-safety section of `ci-pipelines.md` (permissions, trigger trust, injection through `env:`, self-hosted runners, the required-check and path-filter trap). It is written from general knowledge of GitHub Actions. The audit's candidate skill `github-actions-hardening` (github/awesome-copilot) was not read for this skill; `audit-security` may use it.
- The migration section (expand, write both, backfill, switch, contract) and the note on when compatibility shims are not needed.
- The report shape at the end of a release and the table of situations.

## Left out on purpose

- Hooks, plugins, scripts and git hook files of commit-craft, the `/build` style commands of addyosmani/agent-skills, and the auto-commit behaviour of several sources: our rules say a skill is text and the person decides on commits and pushes.
- Cross-model review, feature-flag services, preview-deploy vendors (Vercel, Netlify, Codecov, Snyk steps) and other vendor-specific steps: no paid product as the default answer.
- `references/validation.md` of diagnose-ci-gate: a transcript from a third-party repository, not needed.
- The Conventional Commits requirement: we follow the repository's own convention rather than impose one.
- Long-lived AWS keys and tag-pinned third-party actions in the sample workflows of the sources: weaker than the pinning and OIDC advice we give.

## Contradictions between sources and how we resolved them

| Question | Sources said | Chosen | Why |
|---|---|---|---|
| Commit early and often with a save point after each step | git-workflow: do it as the default | Only when the person asked for commits; otherwise leave work uncommitted | The person decides on commits (SPEC rule) |
| Size: about 100 lines per commit or pull request | git-workflow | 100 lines is a guide for a commit; a pull request groups related commits | Each pull request costs a full CI run (lesson), and small commits keep review and bisect easy |
| "Smaller batches are safer" | ci-cd-and-automation | Small commits, related fixes in one pull request | Same reason; the safety comes from reviewable commits and a scope that stays fixed |
| Rollback by `git revert && git push` | shipping-and-launch | The same, but the person approves the push | The person decides on pushes |
| "No gate can be skipped" against path filters that skip work | ci-cd-and-automation, github-actions-efficiency | Skip with job-level conditions only, and keep required checks reporting | A workflow-level path filter leaves required checks pending forever |
| Release groups | phuryn: New Features, Improvements, Bug Fixes. Addy: Added, Changed, Fixed, Deprecated, Removed, Security | The second set plus Breaking changes and Known issues | It matches the changelog format and handles removals and security explicitly |
| Commit type prefix | git-workflow prescribes `feat:`, `fix:`; commit-craft enforces it only if the repository already uses it | Follow the repository | Imposing a convention on a repository with another one adds noise |
| Live path-filter test by pushing a branch | github-actions-efficiency | Allowed only when the person asks for the push | A push is the person's decision |
| `git worktree remove --force` | diagnose-ci-gate | Without `--force`; force only on the throwaway directory just created | Force can discard work in a worktree |
| Pin actions by tag (`@v6`) | ci-cd-and-automation examples | Pin by full commit SHA with the tag in a comment | A tag can be moved |
