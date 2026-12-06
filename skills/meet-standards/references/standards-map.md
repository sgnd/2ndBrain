# Standards map

Read this first for any standard. It says what each one is, whether it can be certified and by whom, and which family reference covers it. Editions were checked against the official pages listed on 2026-12-07; anything that could not be checked there says "not verified". Check the official page again before you quote an edition to a customer: editions change.

## 1. The five kinds

| Kind | What it means | Who decides | What you can say afterwards |
|---|---|---|---|
| Certifiable, organisation | A management system standard written as requirements. An accredited certification body audits the organisation's system inside a written scope and issues a certificate, usually for three years with yearly surveillance audits. | A certification body accredited under ISO/IEC 17021-1 by a national accreditation body that is a member of the IAF | "Our <scope> is certified to <standard> by <body>, certificate <number>, valid until <date>." Never that a product is certified. |
| Attested | An independent auditor tests controls against criteria and writes a report for named readers. There is no certificate. | For SOC 2, a licensed CPA firm under the AICPA attestation standards | "We have a SOC 2 Type I or Type II report for <period>, available under NDA." |
| Assessed or self-assessed | A fixed questionnaire or an assessor's report against a standard that a scheme owner runs. | For PCI DSS: the merchant (self-assessment questionnaire) or a Qualified Security Assessor, as the acquirer requires | "We completed SAQ <type> for <date>." |
| Self-declared | The organisation states that it conforms, and stands behind the statement. Some schemes keep a public list. | The organisation itself, sometimes with optional third-party checks | "Our <product> conforms to WCAG 2.2 level AA, see our accessibility statement" or "We are listed as conformant to ISO/IEC 5230." |
| Guidance only | A process, quality or control standard with no certification scheme of its own. Some companies sell "conformity assessments" against them; those are not accredited certificates. | Nobody certifies it | "Our process follows <standard>, see <record>." |

## 2. The standards

| Standard | Edition (official page) | Kind | What it covers | Family reference |
|---|---|---|---|---|
| ISO/IEC 27001 | 2022, with Amendment 1:2024 on climate change (amendment not verified on the official page) (iso.org/standard/27001) | Certifiable, organisation | An information security management system: scope, risk assessment and treatment, a statement of applicability over 93 reference controls in Annex A, internal audit, management review, improvement | `security-management.md` |
| ISO/IEC 27002 | 2022 (not verified on the official page) | Guidance only; audited inside a 27001 certificate | Guidance for each of the 93 controls of 27001 Annex A, grouped in four themes, with attributes | `security-management.md` |
| ISO/IEC 27017 | Edition 2 of 2026 (iso.org/standard/27017) | Guidance only (certification bodies audit it as an extension of a 27001 scope; not verified on an official page) | Security controls for cloud service providers and customers | `security-management.md` |
| ISO/IEC 27018 | Edition 3 of 2025 (iso.org/standard/27018) | Guidance only (as an extension of a 27001 scope; not verified on an official page) | Protection of personal data by public cloud processors | `privacy.md` |
| ISO/IEC 27701 | 2025, standalone since that edition (reported by certification bodies; official page not fetched, not verified) | Certifiable, organisation | A privacy information management system for controllers and processors | `privacy.md` |
| ISO/IEC 27034 series | Parts published from 2011 (not verified) | Guidance only (not verified) | Application security: organisation normative framework, application security controls, the application security management process | `security-management.md` |
| ISO/IEC/IEEE 12207 | The 2017 edition is withdrawn; ISO lists a 2026 edition as its replacement (iso.org/standard/63712.html) | Guidance only | Software life cycle processes: agreement, organisational, technical management and technical processes, and how to tailor them | `life-cycle-and-quality.md` |
| ISO/IEC/IEEE 15288 | 2023 | Guidance only | System life cycle processes; the system-level twin of 12207 | `life-cycle-and-quality.md` |
| ISO/IEC/IEEE 29148 | 2018, a revision is at draft stage (iso.org/standard/72089.html) | Guidance only | Requirements engineering: good requirements, the requirements processes, and the stakeholder, system and software requirements documents | `life-cycle-and-quality.md` |
| ISO/IEC/IEEE 29119 series | Part 1 2022, Part 2 2021 (iso.org/standard/81291.html); parts 3 and 4 of 2021 not verified | Guidance only | Software testing: concepts, test processes, test documentation, test design techniques | `life-cycle-and-quality.md` |
| ISO/IEC/IEEE 42010 | 2022 | Guidance only | Architecture description: stakeholders, concerns, viewpoints, views, correspondences, rationale | `life-cycle-and-quality.md` |
| ISO/IEC/IEEE 26514, 26515 | 26514:2022 (iso.org/standard/77451.html), 26515:2018 | Guidance only | Information for users: design and development (26514), and in agile work (26515) | `life-cycle-and-quality.md` |
| ISO/IEC 25010 | 2023; the 2011 edition is withdrawn (iso.org/standard/35733.html shows the withdrawal) | Guidance only | Product quality model: the characteristics a product is judged on | `life-cycle-and-quality.md` |
| ISO/IEC 5055 | 2021 (not verified) | Guidance only (not verified) | Automated source code quality measures for reliability, security, performance efficiency and maintainability, built on weakness lists | `life-cycle-and-quality.md` |
| ISO 9001 | 2015 (a new edition is in progress; not verified) | Certifiable, organisation | A quality management system | `life-cycle-and-quality.md` |
| IEEE 730 | 2014 (newer edition not verified) | Guidance only | Software quality assurance processes | `life-cycle-and-quality.md` |
| IEEE 1012 | 2024, supersedes 2016 (standards.ieee.org/ieee/1012/7324) | Guidance only | System, software and hardware verification and validation | `life-cycle-and-quality.md` |
| ISO 22301 | 2019, a revision is at committee draft (iso.org/standard/22301) | Certifiable, organisation | A business continuity management system | `continuity-and-service.md` |
| ISO/IEC 20000-1 | 2018 (not verified) | Certifiable, organisation | A service management system | `continuity-and-service.md` |
| ISO/IEC 42001 | 2023 (iso.org/management-system-standards-list.html lists it) | Certifiable, organisation | An AI management system | `ai-management.md` |
| WCAG 2.2 and ISO/IEC 40500 | W3C Recommendation 2023; ISO/IEC 40500:2025 adopts the WCAG 2.2 text (w3.org/WAI/news/2025-10-21/wcag22-iso, iso.org/standard/91029.html) | Self-declared conformance claim | Web content accessibility success criteria at levels A, AA, AAA | `accessibility.md` |
| ISO/IEC 5230 (OpenChain) | 2020 (openchainproject.org/conformance) | Self-declared, with optional third-party certification | Open source licence compliance programme | `supply-chain-and-payments.md` |
| ISO/IEC 18974 | 2023 | Self-declared (OpenChain) | Open source security assurance programme | `supply-chain-and-payments.md` |
| SOC 2 | 2017 Trust Services Criteria with revised points of focus 2022 (aicpa-cima.com); a restructured version is in public comment | Attested (Type I at a date, Type II over a period) | Controls relevant to security, and optionally availability, processing integrity, confidentiality, privacy | `security-management.md` |
| PCI DSS | v4.0.1 (pcisecuritystandards.org; not fetched, not verified) | Assessed or self-assessed | Protection of payment card data; for a merchant that hands card entry to a provider, a short questionnaire | `supply-chain-and-payments.md` |
| OWASP ASVS | 5.0.0, May 2025 (owasp.org/ASVS) | Guidance only (a verification standard; no official certification) | Security requirements for web applications and services, in three levels | `security-management.md` |
| OWASP SAMM | v2, latest 2.2.0 (owasp.org/projects/samm) | Guidance only (maturity model) | Security practices of a software organisation, scored by maturity | `security-management.md` |
| NIST SP 800-218 SSDF | 1.1 of 2022 final; 1.2 draft of December 2025 (csrc.nist.gov/pubs/sp/800/218/r1/ipd) | Guidance only (US federal suppliers sign a self-attestation; not verified here) | Secure software development practices in four groups | `supply-chain-and-payments.md` |
| SLSA | v1.1 of April 2025 (slsa.dev/spec/v1.1); slsa.dev labels v1.2 as current | Guidance only (levels, no certification) | Build provenance and integrity levels | `supply-chain-and-payments.md` |
| CIS Controls | v8.1 (cisecurity.org/controls/v8-1) | Guidance only | 18 prioritised security controls in three implementation groups | `security-management.md` |
| CIS Benchmarks | per product (not verified) | Guidance only | Secure configuration baselines for operating systems, servers and cloud services | `security-management.md` |
| SBOM formats: SPDX (ISO/IEC 5962:2021), CycloneDX (ECMA-424) | not verified | Formats, not certifiable | A machine-readable list of the components in a release | `supply-chain-and-payments.md` |

## 3. What certification takes

For a certifiable management system standard, the path is the same in outline. Durations and prices vary by country, scope and body; the figures below are only those with a public source, and most are estimates by sellers.

1. **Decide the scope** (which products, services, sites, people). A small first scope is allowed and is easier.
2. **Build the system:** policy, risk assessment, the records in `evidence-templates.md`, then run it for a while so records exist. Certification bodies expect to see the system operating, including one internal audit and one management review, before stage 2.
3. **Choose an accredited body.** Check its accreditation for that standard on the accreditation body's own register (for Indonesia, KAN; not verified). Ask: audit days for your head count, the three-year cost including surveillance, the auditor's sector experience, and whether stage 1 is remote.
4. **Stage 1 audit:** documents and readiness. **Stage 2 audit:** whether the system works, by sampling records and interviewing people. Nonconformities found must be corrected before the certificate is issued.
5. **Surveillance audits** each year, and a **recertification audit** in year three.

Public figures, as read 2026-12-07 (all to be checked again before use):

| Item | Figure | Source and type |
|---|---|---|
| ISO/IEC 27001 initial audit time | About 5 audit days for 1 to 10 people, 7 days for 16 to 25 people, said to follow ISO/IEC 27006 | itgovernance.co.uk/iso27001-certification-costs, a seller of certification services |
| ISO/IEC 27001 first-year cost, 10 to 25 people | About USD 10,500 to 21,000, then about USD 3,000 per surveillance audit | factorialhr.com, vendor estimate |
| ISO/IEC 27001 three-year cycle | USD 10,000 to 75,000 and more | drata.com, vendor estimate |
| SOC 2 Type II observation period | Usually 3 to 12 months; sources disagree on the minimum | drata.com, vendor estimate; not verified on an AICPA page |
| ISO 9001 first-year cost in the UK | About GBP 3,000 to 7,000 | expertsure.com, vendor estimate |

Audit-day tables for ISO/IEC 27001 are in ISO/IEC 27006, and for other management systems in IAF MD 5. Both are the real source for audit time; neither was read for this skill (not verified).

## 4. Laws that sit beside the standards (Indonesia, starting points only)

These are not standards and this skill gives no legal advice. They are listed because an auditor or a customer in Indonesia may ask about them.

| Topic | What it is | Source found |
|---|---|---|
| Personal data protection | Law 27 of 2022 (UU PDP); its implementing Government Regulation 33 of 2026, effective 16 January 2027 | Law-firm summaries only; official text not fetched (not verified) |
| Electronic system providers | Registration of private electronic system providers (PSE) under Ministerial Regulation 5 of 2020 | News pages only (not verified) |
| Payment service providers | Bank Indonesia regulation 23/6/PBI/2021; regulation 2 of 2024 on information system security and cyber resilience for payment system operators | bi.go.id (official PDFs) |
| National adoption of ISO/IEC 27001 | SNI ISO/IEC 27001 | Not verified |
