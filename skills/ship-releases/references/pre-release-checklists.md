# Before, during and after a release

Read this when you plan a release, run its pre-mortem, check readiness, plan a staged rollout or write a rollback plan. Everything here assumes the rules in `SKILL.md`: a fixed scope, checks against code, CI as the last gate, and no tag, push or deploy unless the person asked for exactly that action (for a tag only, a standing gate rule can be that request: `SKILL.md`, step 12).

## 1. The scope list

Make it before work starts, keep it where the team keeps plans, and update it as the single source of truth for "what is in this release". One file, one line per item.

```markdown
# Release <version> scope (opened <UTC date>)

| ID | Item | State | Proof | Notes |
|---|---|---|---|---|
| 1 | Reject two-letter currency codes at the API | in | PR <n>, test `TestCurrencyCode` | |
| 2 | Export to CSV | deferred | | Waits on the column-order decision; moves to the next release |
| 3 | Fix timezone drift in recurring tasks | in | PR <n>, regression test | |
```

Rules:

- **States are `in`, `done`, or `deferred`.** A deferred item names what it waits on. Do not delete a deferred item, because the reason and the waiting-on line are the only record: it stays on the list until it ships or the person drops it in so many words.
- **Adding an item is the release owner's decision,** recorded with a line saying why now. "While we are here" additions are the usual way a release slips.
- **Not ready on release day means deferred**, not "ready enough". The release date holds; the item moves.
- **Close the list before tagging.** Every line is `done` with proof, or `deferred`. Anything else blocks the tag (`SKILL.md`, section 4).
- **Report what is still open** at the end of every release, by reading the list, not from memory.

## 2. Release pre-mortem

Run it when the scope is closed and the candidate exists, early enough to act. The idea: assume the release has failed, and work backwards.

1. **Picture it.** The release went out two weeks ago and it failed: users left, data was damaged, the team spent a weekend fixing it. What happened? What did we overlook? What were we overconfident about?
2. **List the risks and sort each into one of three kinds.**
   - **Tiger**: a real problem you can point to evidence for. It needs action.
   - **Paper tiger**: a worry others have that you judge unlikely or overblown. Write down why, so the worry is answered rather than ignored.
   - **Elephant**: something that feels risky, that nobody is discussing, that you cannot yet judge. It needs a look before the tag.
3. **Rank each tiger by urgency.**
   - **Blocking**: must be solved before the tag (core flow broken, data migration unsafe, security hole, a regulatory or contract requirement).
   - **Fast follow**: must be solved within 30 days after release (performance, secondary feature incomplete).
   - **Track**: watch it, act if it appears (edge cases, nice-to-have).
4. **Write an action line for every blocking tiger and every elephant.**

```markdown
| Risk | Kind | Urgency | Action | Owner | Decide by |
|---|---|---|---|---|---|
| Migration 0042 locks the orders table for minutes on production-size data | tiger | blocking | Rehearse on a copy; add a batched backfill | <role> | <date> |
| Old mobile clients send the removed field | tiger | fast follow | Accept and ignore the field for one version | <role> | <date> |
| Nobody has tested restore after the new schema | elephant | blocking | Run the restore test (`run-servers`) | <role> | <date> |
```

5. **Default to "tiger" when unsure.** It is cheaper to study a risk and drop it than to meet it in production.
6. **Say who judged it.** Include the views of the people who build, operate and support the thing. Risks that people are reluctant to raise come out more easily when they are collected without names first.
7. **Revisit** two to three weeks out for long releases, and again on release day.

Keep the output short: three lists and an action table. A pre-mortem that nobody reads has no value.

## 3. Readiness checklist

Use as a prompt for what to verify, not a form to tick. Remove lines that do not apply to the product, and add the product's own.

**Code**

- [ ] All tests pass in CI on the candidate commit (unit, integration, end to end).
- [ ] Build succeeds with no new warnings.
- [ ] Lint and type checks pass without new suppressions.
- [ ] Code reviewed and approved.
- [ ] No leftover debug output, no TODO that was meant to be resolved before release.
- [ ] Error handling covers the expected failure modes.

**Security** (deeper review: `audit-security`)

- [ ] No secrets in code or history for this range (scan the diff).
- [ ] The ecosystem's dependency audit shows nothing critical or high that applies.
- [ ] Input validation, authentication and authorisation checks exist on every new endpoint.
- [ ] Security headers, CORS to named origins only, rate limits on authentication.

**Performance**

- [ ] Core flows within agreed budgets (latency, page weight, startup time).
- [ ] No new N+1 queries on hot paths; new queries have indexes.
- [ ] Caching and compression configured for static assets.

**Accessibility** (deeper: `check-accessibility`)

- [ ] Keyboard and screen reader paths work for new UI; contrast and focus checked.

**Infrastructure** (deeper: `run-servers`)

- [ ] Configuration and environment variables set in production.
- [ ] Migrations applied or ready, rehearsed (section 8).
- [ ] DNS, certificates and CDN in place.
- [ ] Logging and error reporting configured; health endpoint answers.
- [ ] Rollback plan written (section 5).

**Documentation** (`write-docs`)

- [ ] README, API docs, upgrade notes and changelog match the code.
- [ ] Every page that shows the product's commands (product site, docs site, store text) matches the release: section 9, step 8.
- [ ] Decision records exist for significant choices made in this release.

## 4. Rollout

Deployment (code on the servers) and release (users get the feature) are different steps. Keeping them apart lowers risk.

**Feature flags.** Ship the code switched off, then enable in steps. Rules: each flag has an owner and an expiry date; remove the flag and the dead path within two weeks of full rollout; do not nest flags; test both states in CI.

**Staged rollout, one possible sequence:**

1. Deploy to a staging environment that resembles production; run the full suite and a smoke test of the critical flows.
2. Deploy to production with the flag off. Verify health and that no new errors appeared.
3. Enable for the team. Watch for a day.
4. Canary: a small share of users (for example 5%). Watch longer. Compare against the baseline.
5. Increase in steps (25%, 50%, 100%), with the same watching at each step and the ability to go back to the earlier share at any point.
6. After full rollout, watch for a week, then remove the flag.

For a small product without a staging environment or flags, the equivalent is: deploy at a quiet time, check right away, keep the previous version ready, and avoid releasing before the person is unavailable (end of day, before a weekend).

**Decision thresholds** (a starting point; tune to your product's noise):

| Metric | Advance | Hold and investigate | Roll back |
|---|---|---|---|
| Error rate | Within 10% of baseline | 10% to 100% above | More than 2x baseline |
| p95 latency | Within 20% of baseline | 20% to 50% above | More than 50% above |
| Client-side errors | No new error types | New types on under 0.1% of sessions | New types on over 0.1% |
| Business metric | Neutral or better | Down under 5% (may be noise) | Down over 5% |

Also roll back at once on data integrity problems, a security vulnerability, or a spike in user reports. A high **burn rate** of the error budget during a canary counts as "hold" (`run-servers`, `references/slo-and-alerts.md`).

**Error budget gate.** If the service has an error budget: above about 20% left, release normally; between 0 and 20%, slow rollouts and no high-risk changes; spent, freeze feature work and fix reliability. Treat it as a rule agreed in advance, not a negotiation on the day.

## 5. Rollback plan

Write it before the release, not during the incident.

```markdown
## Rollback plan for <release>

Trigger conditions
- Error rate above 2x baseline for 10 minutes
- p95 latency above <X> ms
- Reports of <specific failure>
- Data integrity problem

Steps (fastest first)
1. Switch the feature flag off. (under 1 minute)
2. Or redeploy the previous version: <exact command>; verify with <health check>. (under 5 minutes)
3. Notify <who>, with the time from the clock.

Data
- Migration <id> has a down path / is additive only: <evidence>
- Rows written by the new feature: kept / cleaned by <script>

Who may run it: <one named owner and one backup, both reachable during the watch window>
Who decides to roll back: <the person, or the thresholds that were agreed in advance>
```

If a rollback needs `git revert` and a push, the push follows the same rule as any push: a request to roll back that names the revert and the push is the yes for both; if it did not name the push, say so in one line and ask. Name the owner before the tag. A role with nobody in it is not an owner; in a one-person team the person is both owner and backup, and the report says so. A rollback that has never been tried is a hope: rehearse it, or at least dry-run it, on a non-production copy.

## 6. After the release

Within the first hour:

1. The health endpoint answers, and the version shown is the tag.
2. The error dashboard shows no new error types.
3. Latency has not regressed.
4. The critical user flow works when you run it yourself.
5. Logs are flowing and readable.
6. The rollback path is ready (verified or dry-run).

After a week: remove expired flags; check that the fast-follow items from the pre-mortem are scheduled; write a postmortem (`run-servers`, `references/postmortem.md`) if a rollback or incident happened.

## 7. Red flags

- A release with no written scope, or a scope that changed on the last day without the release owner's recorded decision.
- No rollback plan, or one nobody has read.
- Release notes written before the code was final.
- A "quick" release on a Friday evening with nobody watching.
- Features with flags that have no owner or expiry.
- Error budget spent and feature releases continuing.
- A required check disabled "just for this release".

## 8. Migrations: expand, then contract

Changing stored data safely takes several releases, not one:

1. **Expand**: add the new column, table or index in a way old code ignores (nullable, with default, `CREATE INDEX CONCURRENTLY` on PostgreSQL).
2. **Write both** old and new while old readers still exist.
3. **Backfill** existing rows in batches, outside the peak, with the ability to stop and resume.
4. **Switch reads** to the new structure.
5. **Contract**: drop the old structure in a later release, after nothing reads it.

Each step is rehearsed on a copy of realistic data (size and shape), measured for lock time and duration, and has a written down path. Do not combine an irreversible migration with a risky feature release: if the feature has to go back, the data cannot. Design details: `use-postgres`.

For a product with no consumers other than itself, old-format readers and compatibility shims for retired code may not be needed: a clean rename that updates every caller in one change is simpler. For stored data, keep the migration until every installation has run it.

## 9. Command-line tool or binary release

A tool that people download has no health endpoint to watch. The proof is the file itself, in the state the user gets it.

1. **Build from the tagged commit in CI**, not on a laptop. The version in the binary comes from the tag (`versioning-and-tags.md`, section 2).
2. **Name each file with the version and the platform** (for example `tool_1.4.0_linux_amd64.tar.gz`), and publish a checksum file with a SHA-256 line per file, made by the same CI run. A checksum that sits next to the file only proves the download was not damaged. It does not prove who made it.
3. **Signing and notarization** (macOS, Windows, a package signature) use keys that belong to the person or the company. You never read or handle a signing key. Say in the report whether the build was signed, and if it was not, say what the user will see (for example a macOS warning).
4. **Verify the shipped file, not the build directory.** After the person has published, download the file as a user would, into a new empty directory: compare its checksum with the checksum file, unpack it, run `<tool> --version` and check that it prints the tag, then run one harmless real command (`--help` or a read-only command on sample data). Do this for each platform you can reach. List the platforms you could not try; do not call them verified.
5. **Install instructions** give the download, the checksum step and the move into place. Do not make `curl ... | sh` the default answer: it runs code that nobody read.
6. **Package managers and update channels** (a formula, a package registry, a self-update feed) are published only where the project already uses them, and a publish is done only when the person asked for that publish.
7. **Rollback for a binary** cannot reach machines that already installed it. Keep the previous release downloadable, state the faulty version and the safe version in the notes, and ship a fixed patch version. Do not delete or replace a published asset that people may have pinned. Withdrawing a version from a registry (yank, retract) is done only when the request names it; say in one line which version and what consumers will then see. It is never done unasked.
8. **The pages that show the commands move with the release.** When a release adds, renames or removes a command or a flag, or changes what a command prints, every page that shows it (the product site, the docs site, store text) is checked against the released binary in the same release cycle, not after. Best is a test in the site's repository that reads the commands on its pages and compares them with the command table of the binary (`<tool> help` or a list the CLI exports), and fails on a command the binary does not have. Where the site pins the version it shows or downloads, the pin moves to the new release in the same cycle. A page that shows a command the released tool no longer has is a release defect: visitors copy it and it fails.

For the report: version, the files with their checksums, the platforms verified and not verified, signed or not, and the pages checked for commands.

