# Security management

ISO/IEC 27001 and its neighbours, SOC 2, CIS Controls, OWASP ASVS and SAMM. Requirements are described in our own words with clause or control numbers; read the licensed text for the wording. Editions and kinds are in `standards-map.md`.

## 1. ISO/IEC 27001: the management system

27001 has two parts an auditor checks: the management system clauses (4 to 10), which are mandatory in full, and Annex A, a reference list of 93 controls that you include or exclude through the statement of applicability. Clauses 4 to 10 share their structure with ISO 9001, 22301, 20000-1, 27701 and 42001, so one set of records can serve several standards.

| Clause | What it asks for, in our words | Record (`evidence-templates.md`) | Skill |
|---|---|---|---|
| 4 Context | Know the internal and external issues, the interested parties and what they require, and write the scope with its boundaries and interfaces | Scope | `meet-standards` |
| 5 Leadership | Top management commits, sets an information security policy, and assigns roles and authority | Policy, roles and responsibilities | `meet-standards` |
| 6.1 Risks | A repeatable risk assessment method; a risk register; a treatment plan; a statement of applicability that says for each Annex A control whether it is included, why, and whether it is in place | Risk register, statement of applicability | `meet-standards`, `audit-security` |
| 6.2, 6.3 Objectives and changes | Measurable security objectives with owners and dates; changes to the system are planned | Objectives in the policy or management review | `meet-standards` |
| 7 Support | Resources, competence, awareness, communication, and control of documented information (versions, approval, access) | Training and awareness record; the evidence register | `meet-standards`, `write-docs` |
| 8 Operation | Run the processes, carry out risk assessments at planned intervals and on change, and carry out the treatment plan | Change record, risk register updates | all skills |
| 9.1 Monitoring | Decide what is measured, how, when and by whom, and keep the results | Metrics in the management review | `run-servers` (monitoring), `meet-standards` |
| 9.2 Internal audit | Audit the system at planned intervals against the standard and your own rules, by someone who does not audit their own work | Internal audit report | `meet-standards` |
| 9.3 Management review | Top management reviews the system with fixed inputs and records its decisions | Management review minutes | `meet-standards` |
| 10 Improvement | Find nonconformities, correct them, remove their causes, and improve | Corrective action record | `fix-bugs` (root cause), `meet-standards` |

## 2. Annex A and ISO/IEC 27002: the controls

The 93 controls sit in four themes: organisational (5.1 to 5.37), people (6.1 to 6.8), physical (7.1 to 7.14) and technological (8.1 to 8.34). ISO/IEC 27002 gives guidance for each. The controls that a small software company most often shows with work our skills already guide:

| Controls | Topic | Skill | Record |
|---|---|---|---|
| 5.1, 5.2, 5.4 | Policies, roles, management responsibility | `meet-standards` | Policy, roles |
| 5.7 | Threat intelligence | `audit-security` | Notes of advisories read and acted on |
| 5.8 | Security in project management | `plan-product` | Security requirements in the requirements document |
| 5.9 to 5.14 | Assets, acceptable use, classification, transfer | `run-servers`, `use-postgres` | Asset list, data inventory |
| 5.15 to 5.18 | Access control, identity, authentication information, access rights | `set-agent-permissions`, `run-servers`, `secure-code` | Access review |
| 5.19 to 5.23 | Suppliers, supplier agreements, ICT supply chain, cloud services | `audit-security` (dependencies), `meet-standards` | Supplier list |
| 5.24 to 5.28 | Incident planning, assessment, response, learning, evidence | `run-servers` | Incident record, postmortem |
| 5.29, 5.30 | Security during disruption, ICT readiness for continuity | `run-servers` | Continuity plan, restore test |
| 5.31 to 5.36 | Legal and contractual requirements, intellectual property, records, privacy, independent review, compliance with policies | `meet-standards`, `privacy.md` | Licence list, internal audit |
| 5.37 | Documented operating procedures | `run-servers`, `write-docs` | Runbooks |
| 6.1 to 6.8 | Screening, terms of employment, awareness and training, disciplinary process, leaving, confidentiality, remote work, event reporting | `meet-standards` | Training and awareness record |
| 7.1 to 7.14 | Physical security of offices and equipment; for a remote team mostly devices, clear screen and media | `meet-standards` | Device list in the asset list |
| 8.1 to 8.3 | Endpoint devices, privileged access, restricted access to information | `run-servers`, `set-agent-permissions` | Access review |
| 8.5 | Secure authentication | `secure-code` | Security review in the pull request |
| 8.7, 8.8 | Malware, technical vulnerability management | `audit-security`, `run-servers` | Vulnerability findings with fix dates |
| 8.9 | Configuration management | `run-servers`, `ship-releases` | Configuration in version control, change record |
| 8.13 | Backup | `run-servers` | Backup and restore test record |
| 8.15, 8.16 | Logging, monitoring | `run-servers` | Monitoring and alert list |
| 8.20 to 8.23 | Network security, segregation, web filtering | `run-servers` | Firewall and proxy configuration in version control |
| 8.24 | Use of cryptography | `secure-code` | Cryptography choices in a decision record |
| 8.25 to 8.29 | Secure development life cycle, application security requirements, secure architecture, secure coding, security testing | `secure-code`, `design-system-of-code`, `audit-security`, `test-code` | Security review, test evidence |
| 8.30 | Outsourced development | `review-code` | Change record for outside contributions |
| 8.31 | Separation of development, test and production | `run-servers`, `ship-releases` | Environment list in the asset list |
| 8.32 | Change management | `review-code`, `ship-releases` | Change record |
| 8.33 | Test information | `test-code` | Test data rule: no production personal data in tests |

Code written by AI agents is development like any other: the same review, testing and change records apply, and the agent's permissions are part of access control (`set-agent-permissions`).

## 3. ISO/IEC 27017 and 27034

- **27017** adds cloud guidance on top of 27002 for both cloud providers and cloud customers: shared roles and responsibilities, removal of customer assets at contract end, separation in virtual environments, administrator operations, monitoring of cloud services. For a company that runs on rented servers and managed services, the evidence is mostly the supplier list (who runs what, under which certificate or report) and a written split of responsibilities per cloud service.
- **27034** describes how an organisation keeps a normative framework of application security controls and applies it per application. Our skills `secure-code` (writing), `audit-security` (review) and `test-code` (security tests) are that framework in practice; the record is the security review in each pull request and the findings of audits. Details of the parts were not verified.

## 4. SOC 2

A SOC 2 report is written by a licensed CPA firm. It tests controls against the AICPA Trust Services Criteria: Security (the common criteria, always in scope) and, by choice, Availability, Processing Integrity, Confidentiality and Privacy. A Type I report says whether controls are designed well at one date. A Type II report also tests whether they operated over a period, usually 3 to 12 months. Customers in the United States ask for it more often than for ISO/IEC 27001; elsewhere ISO/IEC 27001 is more common.

The common criteria are grouped CC1 to CC9: control environment, communication and information, risk assessment, monitoring of controls, control activities, logical and physical access, system operations, change management, and risk mitigation (including vendors). Each maps to the same records as 27001: a 27001 system with good records covers most of the SOC 2 security criteria. What SOC 2 adds in practice is proof that controls ran across the whole period: every change has a record, every quarter has an access review, every new person has a training record. Records must therefore be dated and complete for the period, not only current.

## 5. CIS Controls and Benchmarks

CIS Controls v8.1 lists 18 controls, each with safeguards assigned to implementation group 1, 2 or 3. Group 1 is the minimum for a small organisation. The controls run from inventory of assets and software, data protection and secure configuration, through accounts, access, vulnerability management, logs, email and browser, malware, recovery, network, awareness, service providers, application security and incident response, to penetration testing. Use group 1 as a practical checklist for `run-servers` work; it does not lead to a certificate. CIS Benchmarks are per-product configuration baselines; a server hardened to one leaves the benchmark name and version and the scan result as its record.

## 6. OWASP ASVS and SAMM

- **ASVS 5.0** is a list of verifiable security requirements for web applications and services in three levels. Level 1 is a baseline any application should meet; level 2 is the usual target for applications that handle personal or business data; level 3 is for the highest assurance. Use it two ways: as security requirements in `plan-product` (cite the requirement IDs in the requirements document) and as the checklist for `audit-security`. The record is the list of requirements checked, with result and evidence per requirement. Cite requirements by their ID with the ASVS version, because IDs changed between 4.0 and 5.0.
- **SAMM v2** scores a software organisation in five business functions (governance, design, implementation, verification, operations), three practices each, at maturity levels 1 to 3. It suits a yearly self-assessment: score each practice, pick the two or three to raise, and add them as planned work. Its practices map to our skills: threat assessment and security requirements (`plan-product`, `audit-security`), secure build and deployment (`ship-releases`), defect management (`fix-bugs`), security testing (`test-code`, `audit-security`), incident and environment management (`run-servers`).

## 7. What an auditor asks for

For ISO/IEC 27001 and SOC 2 security, expect these. Before the audit, test recurring ones with the sample sizes in `audit-readiness.md`, section 4:

- [ ] The scope, and how its boundaries were chosen.
- [ ] The policy, approved and dated, and proof people read it.
- [ ] The risk method, the risk register, the treatment plan with owners, and the statement of applicability with a reason for each exclusion.
- [ ] The asset list and the data inventory, with owners.
- [ ] Access reviews for the period: who had access to production, source code, the cloud consoles and secrets, who checked, and what was removed.
- [ ] Joiners and leavers: access granted and removed on time.
- [ ] Change records: a sample of changes from the period, each with review and test evidence, and how emergency changes were handled.
- [ ] Vulnerability management: findings, severities and fix dates against your own deadlines.
- [ ] Backups: the policy and a restore test with its date and result.
- [ ] Logging and monitoring: what is logged, how long it is kept, who looks.
- [ ] Incidents: the record of each, and lessons applied.
- [ ] Suppliers: the list, what each holds, their certificates or reports, and when they were last checked.
- [ ] Training and awareness records.
- [ ] One internal audit and one management review, with corrective actions followed to closure.
