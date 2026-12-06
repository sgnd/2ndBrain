# Evidence templates

Plain Markdown templates for the records the family references name. Use them as they are; add a field only when the standard in scope asks for it. Every record carries a link to its source of truth (commit, pull request, CI run, ticket, minutes). Fields in angle brackets are filled in; a field that does not apply says "n/a" and why.

Where a tool already holds the record (a pull request is a change record, a CI run is test evidence), do not copy it into Markdown: list it in the evidence register with its link.

In place: yes needs at least one evidence ID; without one it is partly or no. A record names a secret by name and location, never its value. Personal data appears only as far as the record needs (an account ID or a role).

## Contents

1. Evidence register
2. Scope
3. Policy
4. Roles and responsibilities
5. Risk register
6. Statement of applicability
7. Asset list and data inventory
8. Access review
9. Change record
10. Test evidence and traceability
11. Release record
12. Backup and restore test record
13. Incident record
14. Continuity plan and exercise record
15. Supplier list
16. SBOM and licence list
17. Accessibility test record and statement
18. AI system inventory and impact assessment
19. Training and awareness record
20. Internal audit report
21. Management review minutes
22. Corrective action record

## 1. Evidence register

One per organisation. Every other record is a row here.

```
# Evidence register

| ID | Kind | Title | Owner | Date | Serves (standard and clause) | Link | Next review |
|---|---|---|---|---|---|---|---|
| EV-001 | Scope | Scope of the management system | <role> | YYYY-MM-DD | 27001 4.3 | <link> | YYYY-MM-DD |
```

Rules: IDs are never reused. A replaced record keeps its row with "replaced by EV-nnn". Records of events (changes, releases, incidents) may be listed by a query or a folder link instead of one row each.

## 2. Scope

```
# Scope

- Organisation: <legal name or unit>
- Standards: <number and edition>
- Products and services in scope: <list>
- People and roles in scope: <list or count>
- Locations: <offices, remote work>
- Cloud and hosting providers: <list, link to supplier list>
- Interfaces with outside parties: <customers, payment provider, identity provider>
- Excluded, and why: <item: reason>
- Payment data flow (if a payment service is in scope): <redirect / hosted frame / script in our page / our servers>
- Laws and contracts that apply: <list, who checked, date>
- Approved by: <role>, YYYY-MM-DD
```

## 3. Policy

One per topic, short. An auditor reads whether it is approved, current, known to people, and followed.

```
# <Topic> policy

- Version: <n>  Approved by: <role>  Date: YYYY-MM-DD  Next review: YYYY-MM-DD
- Purpose: <one sentence>
- Applies to: <scope>
- Rules: <numbered, each one checkable>
- Objectives: <measurable, with owner and date>
- Exceptions: <how to ask, who approves, where recorded>
- Related records: <IDs>
```

## 4. Roles and responsibilities

```
| Role | Person | Responsible for | Deputy |
|---|---|---|---|
```

In a small team one person holds several roles. Write down who checks the work of the person who holds the security role (an internal audit by someone else, or an outside reviewer).

## 5. Risk register

```
| ID | Asset or process | Threat and weakness | Impact (1-5) | Likelihood (1-5) | Score | Owner | Treatment (reduce, accept, avoid, transfer) | Controls (Annex A numbers) | Residual score | Status | Reviewed |
|---|---|---|---|---|---|---|---|---|---|---|---|
```

Write the scoring method once above the table (what each number means). Accepted risks name who accepted them and when.

## 6. Statement of applicability

For ISO/IEC 27001 Annex A (93 rows) or ISO/IEC 42001 Annex A.

```
| Control | Short title in your own words | Included (yes/no) | Reason for inclusion or exclusion | In place (yes/partly/no) | Evidence IDs |
|---|---|---|---|---|---|
```

A row with "In place: yes" lists at least one evidence ID from the register; without one, the row says partly or no.

## 7. Asset list and data inventory

```
# Assets

| ID | Asset (system, repository, server, account, device, AI system) | Owner | Environment | Data it holds (link to data inventory) | Integrity level (high/medium/low) | Notes |
|---|---|---|---|---|---|---|

# Data inventory

| ID | Data | Personal data (yes/no, kind) | Role (controller/processor) | Purpose | Legal basis | Where stored | Who receives it | Country | Retention | Deletion method |
|---|---|---|---|---|---|---|---|---|---|---|
```

## 8. Access review

Quarterly for production, source code, cloud consoles, secrets and payment provider dashboards; also on every leaver.

```
# Access review YYYY-MM-DD

- System: <name>  Reviewer: <role>  Source of the list: <command or console page>
| Account | Person | Access level | Still needed (yes/no) | Action | Done on |
|---|---|---|---|---|---|
- Removed: <n>  Changed: <n>  Unchanged: <n>
```

## 9. Change record

Usually the pull request itself. Its template should ask for:

```
- Why: <requirement ID, bug ID or reason>
- What changed: <summary>
- Risk and rollback: <one line>
- Security review: <done by, findings, or "no security impact" with reason>
- Tests: <CI run link; new or changed tests>
- User documentation changed: <yes/no>
- Accessibility checked (interface changes): <yes/no/n/a>
- Reviewed by: <person or agent and the human who approved>
```

## 10. Test evidence and traceability

Test completion summary per release:

```
# Test summary <version>

- CI run: <link>  Result: <pass/fail>  Date: YYYY-MM-DD
- What ran: <unit, integration, end-to-end, accessibility, security scans>
- Not tested, and why: <list>
- Open defects accepted for release: <IDs, who accepted>
```

Traceability:

```
| Requirement ID | Source | Design or decision record | Change records | Tests | Released in | Status |
|---|---|---|---|---|---|---|
```

## 11. Release record

```
# Release <version> YYYY-MM-DD

- Scope: <requirement and bug IDs>
- Tag and commit: <tag> <commit>
- Build run and provenance: <link>
- Test summary: <link>
- SBOM and licence list: <link>
- Release notes: <link>
- Rollout and rollback plan: <one line each>
- Approved by: <role>
- Post-release check: <what was checked, result, time>
```

## 12. Backup and restore test record

```
# Restore test YYYY-MM-DD

- System and backup: <name, backup date restored>
- Restored to: <throwaway environment>
- Recovery point achieved: <age of data>  Objective: <target>
- Recovery time measured: <minutes>  Objective: <target>
- Data checked: <what, how>
- Result: <pass/fail>  Follow-up: <gap IDs>
```

## 13. Incident record

```
# Incident <ID>

- Detected: YYYY-MM-DD HH:MM UTC, by <how>
- Severity: <level>  Personal data involved: <yes/no; if yes, notification deadline and when notified>
- Timeline: <times from logs, each with source>
- Impact: <who, what, how long>
- Cause: <root cause>
- Actions taken: <list>
- Lessons and follow-up: <corrective action IDs>
- Postmortem: <link>
```

## 14. Continuity plan and exercise record

```
# Continuity plan

| Service | Impact of loss after 1h / 1d / 1w | Maximum tolerable downtime | Recovery time objective | Recovery point objective | Recovery steps (runbook link) | Depends on |
|---|---|---|---|---|---|---|
- Who decides to invoke: <role>  How people are reached when our systems are down: <channel>

# Exercise YYYY-MM-DD

- Scenario: <what failed>  Participants: <roles>
- Result against objectives: <measured times>
- What did not work: <list, corrective action IDs>
```

## 15. Supplier list

```
| Supplier | Service | Data it holds (personal? cards?) | Country | Certificate or report (kind, date, valid until) | Contract and data terms | Last checked | Owner |
|---|---|---|---|---|---|---|---|
```

## 16. SBOM and licence list

The SBOM is a generated file (SPDX or CycloneDX) attached to the release. The licence list:

```
| Component | Version | Licence | Obligation | How met (notice file, source offer, n/a) |
|---|---|---|---|---|
```

## 17. Accessibility test record and statement

```
# Accessibility test <product> <version> YYYY-MM-DD

- Standard and level: WCAG 2.2 AA
- Method: <automated tool and version; manual checks; assistive technology and version>
| Screen or process | Criterion | Result (pass/fail/n/a) | Note | Fix ID |
|---|---|---|---|---|
```

```
# Accessibility statement

- <Product> aims to conform to WCAG 2.2 level AA. Status: <conforms / partly conforms>, tested YYYY-MM-DD.
- Scope: <screens and processes>
- Known exceptions: <item, reason, planned fix date>
- Report a barrier: <contact>; we answer within <n> working days.
```

## 18. AI system inventory and impact assessment

```
| AI system | Use (internal / in product) | Model and provider | Data it sees | Who is affected | Human oversight | Impact assessment ID |
|---|---|---|---|---|---|---|
```

```
# AI impact assessment <system> YYYY-MM-DD

- Purpose and users: <text>
- People affected and how: <text>
- Risks (fairness, safety, privacy, security, transparency, misuse): <list with score>
- Controls: <list>
- Residual risk accepted by: <role>
- Review date: YYYY-MM-DD
```

## 19. Training and awareness record

```
| Person | Topic | Date | Evidence (completion, quiz, signed policy) |
|---|---|---|---|
```

## 20. Internal audit report

```
# Internal audit YYYY-MM-DD

- Auditor: <name, independent of the area audited>
- Scope and criteria: <clauses and controls>
- Sample taken: <records checked, by ID>
- Findings: | ID | Clause | Finding | Type (nonconformity / observation) | Corrective action ID |
- Conclusion: <does the system conform to its own rules and the standard, in the auditor's opinion>
```

## 21. Management review minutes

```
# Management review YYYY-MM-DD

- Present: <roles>
- Inputs: status of earlier actions; changes in issues and parties; objectives and metrics; nonconformities and corrective actions; audit results; incidents; supplier performance; risk register; feedback; chances to improve
- Decisions: <list, with owner and date>
- Resources agreed: <list>
```

## 22. Corrective action record

```
# Corrective action <ID>

- Found: YYYY-MM-DD in <audit, incident, review>
- Nonconformity: <what was wrong, against which clause or rule>
- Correction: <immediate fix>
- Root cause: <why>
- Action to remove the cause: <change, owner, date>
- Effectiveness checked: YYYY-MM-DD by <role>, <result>
```
