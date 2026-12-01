# Full audit

License: MIT. Adapted from cloudflare/security-audit-skill (`SKILL.md`, `RECONNAISSANCE.md`, `HUNTING.md`, `VALIDATION-AND-REPORTING.md`; MIT, Copyright (c) 2025-2026 Cloudflare, Inc.); see `../SOURCES.md`. The source ships two small JSON validators; this library ships text only, so the checks they make are written out as rules below.

Use this only when the person asked for a full, comprehensive or end-to-end audit, a pen test of the codebase, or report files. It starts many agents; agree the cost first.

## Roles

- **Parent:** the agent that coordinates the run. It alone writes the shared files and the ledger.
- **Recon agents:** read the target and return facts. They write nothing.
- **Hunters:** each owns a set of coverage units, reads source, may run bounded checks in its own scratch folder, and returns one structured result.
- **Critics:** read the ledger after each wave and propose missing coverage. They find gaps, not bugs.
- **Verifiers:** fresh agents that did not hunt the candidate. They re-read the cited source and try to refute it.

Agent identifiers are lowercase (`^[a-z0-9][a-z0-9_-]{0,63}$`), unique, and never a Windows device name (`con`, `nul`, `com1`...).

## Setup

Resolve before anything runs:

- **Target:** the absolute root of the repository under review.
- **Source ref:** the commit reviewed and whether the tree has uncommitted changes.
- **Output folder:** a new folder outside the target, agreed with the person. A folder inside the target only if the person chooses it and version control ignores all of it.
- **Profile, scope and budget** (below).

Write `run-metadata` first: run id, repository, target, source ref, profile, scope paths, budget (or none), execution policy ("sandboxed source and local only"), selected domain packs, earlier runs used, who owns each shared file, and run status `in_progress`.

Shared files, written only by the parent: run metadata, `architecture.md`, the coverage ledger, the findings file, `REPORT.md`, `FINDINGS-DETAIL.md`, `NEEDS-VALIDATION.md`. Each hunter and verifier gets its own `agents/<id>/scratch/` (it may write there) and `agents/<id>/artifacts/` (only the parent writes there).

## Execution safety

Target code (builds, tests, fixtures, fuzzers, browsers, emulators) runs only with the person's agreement and only inside an OS-enforced sandbox with all of: no external network (isolated loopback only for a local client and server), an empty environment from an allowlist with a scratch-local home and temp, the target and toolchain read-only, writes only to the agent's scratch folder, and low limits on CPU, memory, processes, file size, disk and wall-clock time. If any control cannot be enforced, do not run: record the missing capability as a `needs validation` blocker and give a safe plan.

Never install dependencies or let a build fetch them. Never probe deployed endpoints, external services, shared infrastructure, real identities or live control planes. Never test availability against a shared process, publish anything, alter a release or spend paid quota.

Record a reproduced check as: the command, the exact input, the sandbox limits, and only the allowlisted environment variable names with safe values. Never capture the ambient environment or credentials; launch from an empty environment rather than redacting afterwards.

Moving evidence out of scratch: after the sandbox and all its processes have ended, trusted parent code copies only predeclared files, one by one: reject absolute, empty, `.`, `..` or symlinked path parts; walk from a directory handle with no-follow operations; accept only regular files with one link and within the declared size limits; re-check size and identity after copying; create destinations exclusively without following links. Never copy recursively, extract archives into artifacts, or promote symlinks, FIFOs, sockets, devices or files that changed. If any check fails, discard the file; if it was decisive, keep the candidate as `needs validation` with that blocker.

## Profiles and scope

| Profile | Use for | Shape |
|---|---|---|
| `quick` | Small targets, re-runs, a first look | Coarse units (surface × boundary × attack class, one subsystem id for everything in scope); one hunter wave; one final critic; one fresh verifier per candidate does both validation and final record checks; anything the critic adds is deferred |
| `standard` | The default | As described in this file |
| `deep` | High stakes or large targets | Units split per subsystem and lifecycle mode; critic waves until a clean pass; separate fresh agents for candidate validation and final record checks; earlier "covered, unchanged" units get an independent second pass |

A **scoped run** covers named paths, one subsystem, one domain pack, or the diff between two refs. Seed units only for in-scope surfaces; record discovered out-of-scope surfaces as `out_of_scope`, never as covered. Quick and scoped runs present themselves as partial.

Profiles change breadth and redundancy, never the evidence bar: the candidate gate, the execution boundary, the `needs validation` rules and independent verification of confirmed findings always apply.

## Budget

The budget is a maximum number of agent runs across all phases. One unit is roughly one hunter; one surviving candidate is one or two verifiers.

1. Before any recon agent starts, reserve: the four recon runs, the critics (one for quick; one after each wave plus one final-clean critic for standard and deep), and at least one verifier. If the budget cannot fund that, start nothing; ask for more budget, a narrower scope or a lighter profile. If nothing changes, mark the run incomplete ("budget cannot fund recon and reserves") and say no audit pass ran.
2. Before each hunter wave, reserve its post-wave critic, the final-clean critic and a validation reserve (about one or two verifiers per expected candidate; when unsure, 30% of what is left after the critics). Never spend the reserves on hunters.
3. Assign hunters to units in priority order until the hunting allowance is used. Units the budget cannot reach become `deferred` with that reason.
4. If surviving candidates exceed the validation reserve: stop hunting, validate in a fixed order while budget lasts, mark the run incomplete ("validation budget exhausted"), and keep unvalidated candidates out of the findings. A partial report must say so in its first section and list them.

Never exceed a budget the person set without telling them.

Priority order for units: lowest-trust and unauthenticated surfaces first; then boundaries protecting the most valuable things (credentials, cross-tenant data, code execution, release authority); then earlier gaps, revalidation and changed source; then classes that historically yield findings for this kind of target. Break ties by unit id so runs are repeatable.

## Phase 1: Map

Start four recon agents in parallel; none uses the network or writes files.

1. **Product and stack:** product type, users, operators, sensitive actions; languages, frameworks, build system, runtimes, deployment models; entry points and subsystems; offline build and test commands with where they write (not run now); comparable software; missing toolchains.
2. **Principals and controls:** each lower-trust principal and what it may do; authentication per entry surface; per-resource authorization and tenant scope; process, CI, plugin, model and IPC authority; privilege changes, confirmation, revocation, recovery and fallbacks; which controls are visible and which depend on deployment.
3. **Entry surfaces, copies and sinks:** every place lower-trust input enters, its transformations, stored and derived copies, sinks, limits, and parallel paths to the same effect.
4. **Local execution and visibility:** existing small tests and fixtures usable in the sandbox; commands that would fetch, publish or touch shared state (forbidden for this run); deployed controls the source cannot show; whether the machine can enforce every sandbox control and the evidence-copy rules.

Add focused recon only for distinct deployment modes or subsystems these four miss, and only within budget; otherwise seed the area as a deferred unit and say so.

Write `architecture.md` (about 1,000 words at most): principals, authority and protected resources; the comparable baseline if one is grounded in the source; stack, deployment paths and offline limits; entry surfaces and key source-to-sink paths; boundaries and the strongest control on each; starting paths; earlier gaps and carried findings; which domain packs were selected and why.

### Earlier runs

Read every compatible earlier ledger and findings file first.

- An earlier confirmed finding is carried only if its code and conditions are unchanged; it still goes through current verification. Exclude only that root cause from hunters.
- If its code changed, create a revalidation unit; do not exclude it from hunting.
- Earlier `needs validation`, deferred, blocked, out-of-scope and changed-source units become current work. They never suppress a current unit.
- An earlier rejection suppresses only that unchanged claim, not coverage of its area.
- A quick or scoped earlier run contributes only its recorded evidence, never an implied "rest is fine". If no earlier ledger exists, say so.

## The coverage ledger

One unit per material combination of entry surface, trust boundary, subsystem and attack class (plus lifecycle mode in deep runs). Each dimension has a human label and a stable reference taken from the source (an entry path plus route, the control that defines the boundary, a package path, the attack-class name). Build the unit id from the four references, percent-encoded and joined with `::`. No wave number, agent, verdict, severity or line number in an id. Duplicate ids fail; never merge two units silently.

Each unit records: id, references, labels, starting paths, the ordinary attack class, selected and excluded domain-pack sections with a reason for each exclusion, earlier status, archived attempts, wave, status, owner, reviewed paths, checks, linked candidate fingerprints, unresolved facts.

| Status | Owner | Reviewed paths and checks | Fingerprints | Unresolved |
|---|---|---|---|---|
| `planned` | none | empty | empty | empty |
| `not_applicable`, `out_of_scope`, `deferred` | none | empty | empty | a reason |
| `in_progress` | the assigned agent | empty | empty | empty |
| `blocked` | the agent | partial evidence | empty | the blocker |
| `covered` | the agent | both present | empty | empty |
| `candidate` | the agent | both present | present | optional |

Every check names its own agent and the paths it reviewed; the unit's reviewed paths are the union. A source-only check has no artefact; a local check points to one promoted file under that agent's artifacts folder. When a critic reopens a unit, archive the previous attempt unchanged and give the next attempt a fresh owner with empty evidence.

The ledger is the coverage claim. Re-check its consistency after every update; an inconsistent ledger cannot drive another assignment.

## Phase 2: Hunt in waves

Assign planned units to hunters. One hunter may own closely related units of one subsystem; never combine unrelated boundaries. Mark assigned units `in_progress`.

A hunter brief contains, in order:

1. Two sentences: the goal is source-grounded security invariant failures in the assigned units, and the answer is exactly one structured result.
2. `architecture.md` in full.
3. The assigned unit ids, subsystem, boundary, starting paths.
4. The selected attack-class text and domain-pack sections, copied in full (not just their names), plus the excluded ones with reasons.
5. The hunting method: the six-step invariant loop, sad inputs, sibling paths, the depth bound, and "search your own units for variants of any high or critical root cause; return variants outside your units as uncovered".
6. The candidate gate (below).
7. Earlier confirmed root causes to skip, and units owned by other hunters.
8. The scratch path, the agent id, the files it may ask to have promoted and their size limits, and the result format.

Candidate gate, included in every hunter brief:

1. A candidate needs a complete trace from entry to sink, with the strongest visible control on the path.
2. A proposed confirmed record needs a bounded local result, meaningful impact across a named boundary, complete conditions and no visible preventing layer.
3. Never upgrade a crash to code execution, ordinary work to an outage, or a same-principal action to privilege gain.
4. If a decisive fact is outside source and local observation and the result is not reproduced or fully traced, propose `needs validation` with the exact blocker and the severity under each answer, not one rating. If the result is reproduced or fully traced and the fact only changes who can reach it, propose `confirmed` with the conditional severity lines.
5. A missing best practice with nobody harmed is a hardening note. A candidate the source disproves is not `needs validation`.
6. Use one stable fingerprint per root cause in every state (letters, digits and `._:/@+-`; no line number, wave, agent, severity or verdict in it).
7. Return an empty candidate list when nothing survives.

Hunter result: one object with, per assigned unit, the disposition (`covered`, `candidate` or `blocked`), reviewed paths, checks (agent, paths, the invariant checked, source or local, the result, the artefact), linked fingerprints and unresolved facts; the candidates; hardening notes; and `uncovered` surfaces that need a unit of their own. Every assigned unit appears exactly once. Reject prose-wrapped or malformed results and leave those units planned for reassignment.

The parent consolidates candidates by fingerprint and root cause: one root cause with several entry paths is one candidate with the strongest trace; independent missing controls get separate fingerprints.

### Critics

After each wave, spend the reserved critic run on a fresh agent that reads `architecture.md`, the full ledger, current fingerprints and earlier gaps. It returns missing units (with surface, boundary, subsystem, class, starting paths and the reason), unit ids to reassign, earlier leads now resolved, and whether it would stop. It looks for unmapped entry points, unchecked parallel paths, missing lifecycle modes, selected classes without a unit, unjustified exclusions, units closed without paths or checks, and earlier gaps nobody addresses.

In standard and deep runs, when a critic proposes nothing and no unit is planned, spend the final-clean critic. Coverage is complete only when that critic also finds nothing. Otherwise queue the work and repeat. If time or budget forces an early stop, mark untouched units deferred with the reason and disclose the gap. A silent wave cap is never evidence of coverage.

## Phase 3: Validate each candidate

Give every unique candidate, including carried earlier findings, to a fresh verifier that did not hunt it. The verifier receives only: the candidate, its unit's checks and artefacts, the architecture facts needed, the relevant domain-pack validation rules, the execution boundary, the result formats, and earlier records with the same fingerprint. It never sees another verifier's conclusion.

Verifier brief:

> You did not write this candidate. Try to refute it from source and bounded local evidence. Do not contact anything live. Run target code only inside the approved sandbox; if a control is missing, do not run, and keep the missing capability as a blocker.
> 1. Check every trace entry, path, line and description. Confirm the first entry is a real lower-trust entry point and the last is the claimed sink or effect.
> 2. Reconstruct the strongest visible controls on the path: validation, identity, authorization, normalisation, lifecycle, framework, containment. Note whether a comparable baseline shares the pattern, as calibration, never as grounds to dismiss.
> 3. For a proposed confirmed candidate, reproduce the minimum result yourself where possible. Do not infer a stronger result or go past it.
> 4. Check that likelihood, impact, confidence and the proposed fix match only what the evidence shows.
> 5. For a proposed needs-validation candidate, decide whether the blocker is truly outside source and local observation. If source refutes the trace, reject it. Otherwise make the local and owner-observed plans exact and harmless.
> 6. Keep the fingerprint unless you found a different root cause.
> Return one decision, `confirmed`, `needs_validation` or `rejected`, with the full record.

A verifier may raise a candidate to confirmed only after establishing the whole path and result itself. It lowers a confirmed proposal to `needs validation` when one deployment or runtime fact remains unknown and decides whether the result happens at all. When the result is reproduced or fully traced and the fact only changes who can reach it or how severe it is, the record stays `confirmed` and carries conditional severity lines. It rejects when source, behaviour, a visible control, missing impact or an impossible precondition refutes it. Discard malformed results and re-run with a fresh verifier if budget allows.

## Phase 4: Write the findings file

Write all decided records, sorted by fingerprint. Each has a fingerprint, title, description and repository-relative paths.

| Verdict | Must have | Must not have |
|---|---|---|
| `confirmed` | root cause, intended behaviour, ordered trace (entry point, propagation, sink), evidence, conditions, a target-native reproduction with the observed result, remediation, likelihood, impact, overall severity (the base rating: the least severe answer the evidence supports), confidence; when one outside fact could change it, conditional severity lines ("rated X at what was shown; Critical if ...") | blockers that stop the result, validation plan, rejection reason |
| `needs_validation` | claimed root cause, trace, evidence, at least one exact blocker, a local or owner-observed validation plan, the severity under each answer to the blocker | one single severity, reproduction, remediation |
| `rejected` | claimed root cause, trace, evidence, the reason | severity, reproduction, remediation, blockers |

Overall severity never exceeds demonstrated impact. A reproduction uses the target's own interface: a request, a CLI call, a function call, a message, a file fixture, a browser action, a rendered policy.

## Phase 5: Verify the final records again

Start one fresh verifier per final confirmed and needs-validation record, in parallel. In quick runs this merges with Phase 3. Never skip independent review of a confirmed record.

For confirmed records it checks paths and lines, the real entry interface and input shape, every condition and visible control, the observed result, the affected principal or resource, severity separation, and whether the fix enforces the invariant rather than moving trust. For needs-validation records it checks that the source path is real, each blocker is decisive and not answerable locally, the lead names a boundary and a concrete possible result, and the plan is exact.

It answers "verified" or "replace" with a full record. A replacement that strengthens a verdict or materially changes the root cause, trace, reproduction, impact or severity goes to yet another fresh verifier before it applies. If budget or independence runs out, drop the disputed record from the findings, keep its unit as an unresolved candidate, and mark the run incomplete. Wording or line-number corrections may apply directly.

Mark the run complete only when every candidate has an independent final decision and every retained record passed this phase.

## Phase 6: Reports

Write prose only from the final records, the ledger and the hardening notes. Prose never changes a verdict, a severity, a blocker or an impact.

`REPORT.md`:

1. Profile, scope, budget spent versus planned, source ref, the statement that execution was sandboxed and local only, earlier runs used, deferred and out-of-scope coverage, carried and revalidated findings. A quick, scoped, budget-limited or incomplete run says plainly that it is partial and lists unvalidated candidates without calling them findings.
2. A short posture summary.
3. The findings table: severity, title, boundary, one-line result, and any conditional severity lines. Each needs-validation lead has a row here too, marked "needs validation", with its open question and no single rating.
4. Each confirmed finding: location, principal, reproduction, conditions, result, impact, priority reason, smallest source fix.
5. A needs-validation section after the confirmed findings, with the full entry for each lead: title, trace, exact blocker, local next step, safe owner check, severity under each answer. No single severity. The marked row of each lead in the findings table (item 3) is placed after the confirmed rows of the severity it would have under its worst answer, with its open question first.
6. Hardening notes and good patterns.
7. Coverage from the ledger: covered, candidate, blocked and deferred counts, important exclusions, the final critic's result.

`FINDINGS-DETAIL.md`: for each confirmed medium, high or critical finding, the full trace and evidence, dummy attacker and resource, the exact bounded reproduction, the observed output and the invariant it proves, conditions and containment, the fix and the regression test.

`NEEDS-VALIDATION.md`: for each unresolved lead, the trace, evidence, blocker, boundary and each applicable plan, as prioritised leads, each with the severity under each answer to its blocker and no single rating. Never turn them into live-test instructions.

End in one of two states only: everything written and consistent, or the run marked incomplete with its exact reason disclosed in the report.
