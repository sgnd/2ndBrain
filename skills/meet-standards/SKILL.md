---
name: meet-standards
description: "Use when work must follow a recognised standard or be ready for an audit or certification: ISO/IEC 27001, 27701, 42001, ISO 9001, 22301, 20000-1, SOC 2, PCI DSS, OWASP ASVS or SAMM, NIST SSDF, SLSA, WCAG, OpenChain, or the life cycle standards 12207, 29148, 29119 and 42010. Also use to plan which certification to aim at, to answer a customer's security questionnaire, or to find what evidence is missing."
---

# meet-standards

An auditor does not grade intentions. An auditor asks for records that show the work was done as the organisation says it is done, and samples them. This skill turns the work our other skills already guide into those records, and keeps them findable. It keeps four promises:

1. No one is told they are, or will be, certified or compliant. A skill can make the work leave evidence. Certification is a decision by an outside body after an audit, and some standards cannot be certified at all.
2. Every record points to real work: a commit, a pull request, a CI run, a ticket, a signed decision. A record written after the fact to fill a gap is labelled as such.
3. The standards are described in our own words with their clause numbers. Their text is paid and copyrighted, and is never copied.
4. Every claim about a standard that was not checked against a public official source is marked "not verified".

## 1. When to read this skill

- A customer, a partner or a payment provider asks for a certificate, a report, a questionnaire or a policy.
- Someone wants to know which certification to aim at first, what it would take, or how long it would last.
- Work must be done "to" a standard: a requirements document to ISO/IEC/IEEE 29148, tests to 29119, an architecture description to 42010, an accessibility statement to WCAG 2.2.
- You are setting up, reviewing or preparing for an audit of an information security, privacy, quality, continuity, service or AI management system.
- You want to know what evidence is missing before an audit, or what a piece of finished work should have left behind.

Not for writing secure code (`secure-code`), finding vulnerabilities (`audit-security`), or testing accessibility (`check-accessibility`). Those skills do the work; this one names what the work must leave and where it goes.

## 2. The rules, and why

| Rule | Why |
|---|---|
| Say what kind of thing the standard is before anything else: certifiable for an organisation, attested by an auditor's report, self-assessed, self-declared, or guidance only. Use `references/standards-map.md`. | People ask for "ISO certification" of a product when the standard certifies a management system, or for a certificate of a standard that has none. The first answer prevents months of wrong work. |
| Never write that a skill, a document or a tool makes anyone certified or compliant. Write what evidence now exists and what is still missing. | Only an accredited body (or, for SOC 2, a licensed CPA firm) can say it, and only after an audit. A false claim to a customer is a legal and trust risk. |
| Describe requirements in our own words and cite the clause number and the official page. Never paste clause text, tables or figures from a standard. | The texts are sold and copyrighted. A clause number lets the reader look it up in their own licensed copy. |
| One evidence register per organisation, and one record per fact. Other documents link to the record, not copy it. | Two copies of a fact drift apart, and an auditor who finds two versions finds a nonconformity. |
| A record links to its source of truth: the commit, pull request, CI run, ticket, minutes or signed decision. | An auditor samples records and follows them back. A record with no source is an assertion. |
| Records are written when the work happens. A record written later says "written after the fact on DATE" and why. | Back-filled evidence dated as if it were made at the time is falsification, which ends an audit and trust with it. |
| Scope is written first: which organisation, which products and services, which sites and which cloud services are in, and what is out and why. | Every requirement is judged inside the scope. A missing scope makes every later answer unanswerable. |
| A gap is a row in the project's list of planned work, with an owner and a date, never a silent omission. | An auditor accepts a known gap with a plan more readily than a gap nobody saw. |
| Keep the smallest set of records that the scope needs. A small company does not need the paperwork of a large one. | Records that nobody keeps up become stale evidence, which is worse than none. |

## 3. Method

### Step 1: Name the target and its kind

Write one line: the standard (number, edition, part), what the person needs from it (a certificate, an attestation report, a self-assessment, a conformance claim, or only good practice), and who asked. Look the standard up in `references/standards-map.md`. If the person asks for a certificate of a standard that has none, say so and name the nearest thing that does exist (for example: ISO/IEC 27002 is not certified on its own; its controls are audited as part of a 27001 certificate).

Done when: the line is written and the kind matches the map.

### Step 2: Write the scope

Fill the scope template in `references/evidence-templates.md`: organisation, products and services, people and roles, locations, cloud providers and other suppliers, interfaces with outside parties, what is excluded and why. For a payment service that hands card entry to a payment provider, write down exactly how the card data flows (redirect, hosted form, embedded frame, or direct API), because that decides the PCI DSS questionnaire (`references/supply-chain-and-payments.md`).

Done when: every product and supplier the person named is either in scope or listed as excluded with a reason.

### Step 3: Map the standard's themes to our skills and records

Open the family reference for the standard (table in section 5). For each theme it lists, find:

1. the skill that guides that work (table in section 4);
2. the record that work must leave (templates in `references/evidence-templates.md`);
3. whether that record already exists in the project.

Write the result as a gap table: theme, clause, skill, record, exists (yes, partly, no), link. Read existing records before marking "no": a project often has the evidence under another name (a pull request template is a change record; a CI log is test evidence).

Done when: every theme of the family reference has a row with a link or a "no".

### Step 4: Fill the gaps that the work can fill now

For each "no" or "partly", decide one of: the work already happened and only the record is missing (write the record, linking the source, and label it "written after the fact" if it is); the work has not happened (add a row to the project's list of planned work, with the skill that does it); or the theme is out of scope (write why in the statement of applicability or the scope). Use the templates as they are. Add a field only when the standard asks for it.

Done when: no row in the gap table is blank.

### Step 5: Keep the register current

The evidence register (template in `references/evidence-templates.md`) lists every record: its ID, kind, owner, date, the clauses it serves, its link and its next review date. Put it where the project keeps its other documents, following their naming (`write-docs`, method step 1). Policies and the risk register get a review date; records of events (a change, a release, an incident) do not.

Done when: every record from step 4 is in the register, and every policy and register has a review date.

### Step 6: Check against what an auditor asks for

Each family reference ends with "What an auditor asks for". Go through it as an auditor would, with the evidence rules in `references/audit-readiness.md`: for one-time records (scope, policy, risk register) read each one; for recurring records (changes, access reviews, incidents) take the sample size of `references/audit-readiness.md`, section 4, at random across the period. Follow each link to its source, and check the dates, the owner and that the work matches the policy. A theme with no records yet is already a gap from step 4; there is nothing to sample. Write what failed as gaps (step 4).

Done when: the sample was taken, and every failure is a gap row.

### Step 7: Report

Use this shape:

```
Standard: <number, edition>  Kind: <certifiable / attested / self-assessed / self-declared / guidance>
Scope: <one line, link to the scope record>
Evidence: <n> themes with records, <n> partly, <n> missing
Missing, in order of risk: <theme, clause, what is missing, which skill does it, planned-work row>
Not verified: <claims that could not be checked against an official source>
Next step toward an audit: <one line, for example "choose an accredited certification body", or "none: guidance only">
```

Never end the report with "compliant" or "certified". End it with what exists and what is missing.

### When a customer or partner asks this week

A sales deadline does not change what exists. Answer each item the same day, in this shape, and run steps 2 to 7 behind it:

1. Say per item what kind of thing it is (step 1) and what we hold today. "We do not hold this certificate" is a complete, honest answer; "no certificate exists for this standard" is the answer for a guidance standard.
2. Offer only records that exist today, by name. A policy or a register that is not written yet is offered with a date, not as "available now". With no evidence register yet, every item has a date. A supplier's certificate or report counts once we hold a copy. Give no date for a certificate or an attestation report: an outside body decides when, after its audit.
3. Offer the nearest real thing: a completed security questionnaire, the supplier's own certificate or report, a dated self-assessment, a conformance statement with known exceptions.
4. Ask which items are conditions of signing and which can follow by an agreed date.

Done when: the reply claims nothing that the evidence register does not hold, and each promised document has a date and an owner in the list of planned work.

## 4. Themes, skills and the records they leave

Most standards ask for the same few things in different words. This table is the map from those common themes to the skill that does the work and the record it leaves. Record names match the templates in `references/evidence-templates.md`.

| Theme | Skill that guides the work | Record it leaves |
|---|---|---|
| Scope, roles and policy | `meet-standards` | Scope, policy (one per topic), roles and responsibilities |
| Risk assessment and treatment | `meet-standards`, `audit-security` for technical risk | Risk register, statement of applicability (27001, 42001) |
| Assets and data | `run-servers`, `use-postgres` | Asset list, data inventory (with personal data marked) |
| Access control and review | `set-agent-permissions`, `run-servers`, `secure-code` | Access review (who has what, checked when, by whom) |
| Requirements | `plan-product` | Requirements document with IDs; traceability from requirement to test |
| Architecture and design | `design-system-of-code` | Architecture description or decision records |
| Secure development | `secure-code`, `audit-security`, `review-code` | Security review in the pull request, findings with severity and fix |
| Change management | `review-code`, `get-reviewed`, `ship-releases` | Change record (the pull request: why, what, review, CI result) |
| Testing, verification and validation | `test-code`, `fix-bugs` | Test evidence (CI run, coverage of requirements), regression test per fixed bug |
| Release and configuration | `ship-releases` | Release record (version, scope, CI run, notes, rollback plan, who approved) |
| Operations, backup and monitoring | `run-servers` | Backup and restore test record, monitoring and alert list |
| Incidents and continuity | `run-servers` | Incident record, postmortem, continuity plan and exercise record |
| Suppliers and cloud services | `meet-standards`, `audit-security` for dependencies | Supplier list (with what data each holds and its own certificate or report) |
| Software supply chain | `ship-releases`, `audit-security`, `secure-code` | SBOM per release, licence list, provenance of builds |
| Accessibility | `check-accessibility` | Accessibility test record, accessibility statement |
| Documentation for users | `write-docs` | User documentation with its version and review |
| AI systems | `work-with-agents`, `set-agent-permissions` | AI system inventory, AI impact assessment |
| Competence and awareness | `meet-standards` | Training and awareness record |
| Monitoring, internal audit, management review | `meet-standards` | Internal audit report, management review minutes, corrective action record |

## 5. The rule for "Standards this serves" in other skills

A skill whose work leaves evidence ends its checks section with a short subsection named "Standards this serves". It has at most five lines:

```
### Standards this serves

- Serves: <standard and clause or control numbers, the most relevant two to five>.
- Leaves: <record names from meet-standards, references/evidence-templates.md>, linked from the evidence register.
- How a standard maps to this work, and what an auditor asks for: `meet-standards`.
```

Rules for that subsection: name only standards whose family reference here lists that theme; use the record names of the templates, not new ones; no clause text; no claim that following the skill satisfies a clause. When a standard changes edition, the family reference changes first, and the subsections follow in the same change.

## 6. Where to look for each family

| Family | Standards | Read |
|---|---|---|
| All, at a glance | Every standard: what it is, whether and by whom it can be certified, the evidence it expects | `references/standards-map.md` |
| Security management | ISO/IEC 27001, 27002, 27017, 27018, 27034, SOC 2, CIS Controls, OWASP ASVS and SAMM | `references/security-management.md` |
| Life cycle and quality | ISO/IEC/IEEE 12207, 15288, 29148, 29119, 42010, 26514, 26515; ISO/IEC 25010, 5055; ISO 9001; IEEE 730, 1012 | `references/life-cycle-and-quality.md` |
| Privacy | ISO/IEC 27701, 27018; data protection law (Indonesia's UU PDP, the EU GDPR) as a reader's starting point | `references/privacy.md` |
| Continuity and service | ISO 22301, ISO/IEC 20000-1 | `references/continuity-and-service.md` |
| Accessibility | WCAG 2.2, ISO/IEC 40500 | `references/accessibility.md` |
| AI | ISO/IEC 42001 | `references/ai-management.md` |
| Supply chain and payments | NIST SSDF, SLSA, SBOM formats, OpenChain ISO/IEC 5230 and 18974, PCI DSS for a service that uses a payment provider | `references/supply-chain-and-payments.md` |
| Evidence records | Templates for every record named in section 4 | `references/evidence-templates.md` |
| Audit readiness | What makes a record hold under sampling; preparing for a booked audit | `references/audit-readiness.md` |

## 7. Checks before saying "done"

- [ ] The standard, its edition and its kind (certifiable, attested, self-assessed, self-declared, guidance) are named, and the kind matches `references/standards-map.md`.
- [ ] The scope is written, with exclusions and reasons.
- [ ] Every theme of the family reference has a row: a link, a gap with an owner, or out of scope with a reason.
- [ ] Every record links to its source of truth, and records written later say so.
- [ ] No clause text is copied, and every claim not checked against an official source says "not verified".
- [ ] The report says what exists and what is missing. It does not say "certified" or "compliant".
- [ ] Gaps are rows in the project's list of planned work, not only lines in the report.

## 8. What this skill does not cover

| Need | Use |
|---|---|
| Writing code that resists attack | `secure-code` |
| Finding and rating vulnerabilities, supply-chain review of a repository | `audit-security` |
| Testing accessibility of a screen | `check-accessibility` |
| Writing the policy or the record as clear prose | `write-docs` |
| Requirements, priorities and the plan | `plan-product` |
| Legal advice on a contract, a law or a regulator's demand | A lawyer. This skill names the topic and the record; it does not interpret law. |
| Choosing or paying a certification body | The person. This skill lists what to ask a body (`references/standards-map.md`, section 3). |

## 9. Reference files

| File | Read it when |
|---|---|
| `references/standards-map.md` | You need to know what a standard is, whether it can be certified and by whom, and what certification takes |
| `references/security-management.md` | The target is ISO/IEC 27001 or a neighbour, SOC 2, CIS Controls, ASVS or SAMM |
| `references/life-cycle-and-quality.md` | The target is a software or system life cycle, requirements, testing, architecture, documentation, quality model or ISO 9001 |
| `references/privacy.md` | The target is ISO/IEC 27701 or 27018, or personal data is in scope |
| `references/continuity-and-service.md` | The target is ISO 22301 or ISO/IEC 20000-1 |
| `references/accessibility.md` | The target is WCAG 2.2 or ISO/IEC 40500, or an accessibility statement |
| `references/ai-management.md` | The target is ISO/IEC 42001, or AI systems are in scope |
| `references/supply-chain-and-payments.md` | The target is SSDF, SLSA, an SBOM, OpenChain, or PCI DSS for a service that uses a payment provider |
| `references/evidence-templates.md` | You write a record: scope, policy, risk register, statement of applicability, asset list, access review, change, test evidence, traceability, release, incident, supplier list, SBOM and licence list, accessibility statement, AI impact assessment, internal audit, management review, corrective action |
| `references/audit-readiness.md` | You check whether evidence will hold when sampled, or an audit is booked |
| `SOURCES.md` | You want to know what this skill was built from |
