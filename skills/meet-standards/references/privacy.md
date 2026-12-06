# Privacy

ISO/IEC 27701 and 27018, and the data protection laws a privacy standard is usually asked for alongside. This file names topics and records. It is not legal advice: for what a law requires of you, ask a lawyer.

## 1. ISO/IEC 27701

27701 specifies a privacy information management system (PIMS) for organisations that act as a controller (they decide why and how personal data is processed), as a processor (they process it for a customer), or both. Before the 2025 edition it was an extension of ISO/IEC 27001 and could only be certified together with it; certification bodies report that the 2025 edition stands alone (not verified on the official page). Either way, a 27001 system makes 27701 much smaller work, because the management clauses and many controls are shared.

What it adds, in our words:

| Topic | What it asks for | Record (`evidence-templates.md`) | Skill |
|---|---|---|---|
| Role | Say for each processing activity whether you are controller or processor | Data inventory (role column) | `meet-standards` |
| Lawful basis and purpose | For each purpose, the legal basis and the purpose limits | Data inventory | `plan-product` |
| Records of processing | What personal data, whose, why, where stored, who receives it, how long kept | Data inventory | `use-postgres`, `run-servers` |
| Data subject rights | How people see, correct, export and delete their data, and how fast you answer | Procedure in the policy; request log | `plan-product`, `secure-code` |
| Privacy by design and default | Collect the least data, keep it the shortest time, default to the private choice | Privacy section in the requirements and the security review | `plan-product`, `secure-code` |
| Impact assessment | Assess processing that is high risk to people before it starts | Privacy impact assessment (use the risk register shape) | `meet-standards` |
| Processors and transfers | Contracts with processors; where data goes across borders | Supplier list (personal data and country columns) | `meet-standards` |
| Breaches | Detect, assess and notify within the deadlines the law sets | Incident record (personal data fields) | `run-servers` |

## 2. ISO/IEC 27018

27018 is guidance for public cloud providers that process personal data for customers: process only on the customer's instructions, no use for marketing without consent, tell customers about sub-processors, help them answer data subject requests, return or delete data at contract end, notify breaches. It applies to us as a customer of cloud providers (ask whether they follow it; note the answer in the supplier list) and, for any service we run for business customers, as a provider. It is audited as an extension of a 27001 scope, not on its own (not verified on an official page).

## 3. Laws, as a starting point

A privacy certificate does not prove that a law is met, and a law does not require a certificate. The records above are what both ask for in practice. Name the laws that apply in the scope record, with who checked and when.

- **Indonesia, Law 27 of 2022 on personal data protection (UU PDP).** Its implementing Government Regulation 33 of 2026 was reported as effective 16 January 2027 (law-firm summaries only; not verified on an official page).
- **EU General Data Protection Regulation**, if people in the EU are served. It names records of processing, data protection impact assessments, processor contracts and breach notification.

## 4. What an auditor asks for

- [ ] The data inventory, with role, purpose, legal basis, retention and recipients for each activity.
- [ ] The privacy notice people see, and that it matches the inventory.
- [ ] A sample of data subject requests and how long each took.
- [ ] Privacy impact assessments for high-risk processing.
- [ ] Processor contracts and the list of sub-processors.
- [ ] Retention: proof that data past its retention date is deleted (a job, its log).
- [ ] Breach records, and whether deadlines were met.
- [ ] Test data: proof that production personal data is not copied into development or tests.
