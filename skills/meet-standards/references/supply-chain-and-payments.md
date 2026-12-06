# Supply chain and payments

NIST SSDF, SLSA, SBOM formats, OpenChain (ISO/IEC 5230 and 18974), and PCI DSS for a service that hands card entry to a payment provider.

## 1. NIST SP 800-218, the Secure Software Development Framework (SSDF)

SSDF 1.1 (2022) groups secure development practices in four: prepare the organisation (PO), protect the software (PS), produce well-secured software (PW), and respond to vulnerabilities (RV). A 1.2 draft was published in December 2025; check whether it is final before citing it. SSDF is not certified. United States federal agencies ask their software suppliers to attest to secure development practices drawn from it (the attestation form was not read for this skill; not verified).

| Group | In our words | Skill | Record |
|---|---|---|---|
| PO | Roles, training, security requirements for software, tool chains, criteria for security checks, secure environments | `meet-standards`, `set-agent-permissions` | Policy, training record, CI configuration |
| PS | Protect code from tampering, give a way to verify releases, archive each release with its provenance | `ship-releases`, `run-servers` | Branch protection settings, signed tags or checksums, release record, SBOM |
| PW | Design to requirements and threats, review designs, reuse vetted components, write and review code securely, test it, configure secure defaults | `design-system-of-code`, `secure-code`, `review-code`, `audit-security`, `test-code` | Security review, change record, test evidence |
| RV | Find, assess, fix and disclose vulnerabilities; find root causes so the class does not recur | `audit-security`, `fix-bugs`, `run-servers` | Vulnerability findings, security advisories, corrective action record |

A security policy file (`SECURITY.md` with a contact and a disclosure process) in each public repository is cheap evidence for RV.

## 2. SLSA

SLSA describes levels of build integrity. Version 1.1 (April 2025) has a build track; slsa.dev labels 1.2 as current, which adds more (not verified). In the build track: level 1 means the build produces provenance (a record of how it was built); level 2 means it is built on a hosted build platform that signs the provenance; level 3 means the build platform is hardened so builds cannot affect each other or forge provenance. There is no certificate; a project states the level it meets and shows the provenance.

- Work: `ship-releases` (release pipeline), `audit-security` (CI workflows and release paths).
- Record: the release record names the build platform, links the build run, and attaches or links the provenance.

## 3. SBOM

A software bill of materials lists the components of a release with versions, suppliers, licences and identifiers. Two formats are common: SPDX (also published as ISO/IEC 5962:2021) and CycloneDX (also published as ECMA-424); neither was checked on its official page here (not verified). Generate one per release from the lock files by a pinned tool the person agreed to install, keep it with the release record, and use it to answer "are we affected" when an advisory appears.

## 4. OpenChain: ISO/IEC 5230 and 18974

- **ISO/IEC 5230:2020** describes the key requirements of an open source licence compliance programme: a written policy, people who know their role, a defined scope, a process to find and meet licence obligations for what you ship (notices, source offers), a way for others to contact you about compliance, and a policy for contributing to open source.
- **ISO/IEC 18974:2023** does the same for open source security assurance: a process to know the components you ship and to find and fix their known vulnerabilities.
- Both can be self-certified through the OpenChain project's conformance process, with optional third-party certification (openchainproject.org/conformance).
- Work: `audit-security` (dependencies and their vulnerabilities), `ship-releases` (notices in the release), `meet-standards` (policy).
- Records: the licence list per release (component, version, licence, obligation, how met), the SBOM, the contact address, and the policy.

## 5. PCI DSS for a service that uses a payment provider

PCI DSS (v4.0.1) applies to anyone who stores, processes or transmits payment card data, or can affect its security. A service that never sees card numbers because the card form belongs to a payment provider still has a small duty. Which questionnaire applies depends on how the card form reaches the buyer. The acquiring bank or the payment provider decides what the merchant must submit; ask them in writing and keep the answer.

| How card data flows | Questionnaire, usually | What it means for us |
|---|---|---|
| Full redirect to the provider's hosted page, or the provider's form in an embedded frame, and our servers never receive card data | SAQ A | Short. Keep the provider's own PCI DSS attestation in the supplier list. Protect the page that redirects or embeds against script tampering. |
| Our page loads the provider's script that collects card data in our page, or posts card data straight from our page to the provider | SAQ A-EP | Much larger: our web servers can affect card security and are in scope. |
| Our servers receive, process or store card data | SAQ D or an assessment by a Qualified Security Assessor | Full scope. Avoid by design. |

The January 2025 revision of SAQ A was reported to drop two script-related requirements and add an eligibility condition that the merchant's site is protected from script attacks or that the provider gives that assurance; sources disagree on whether that covers the whole site or only the page holding the frame (secondary sources only; the PCI SSC page and its FAQ were not read; not verified).

Each self-assessment questionnaire ends in an attestation of compliance that the merchant signs. It is a signed statement, not a certificate, and only the merchant's acquirer or provider decides whether it is accepted.

Records: a data flow diagram of the payment path, the provider's attestation of compliance with its date, the completed questionnaire, and the change records for the payment page.

## 6. What an auditor asks for

- [ ] Per release: the SBOM, the licence list, the build run and its provenance.
- [ ] Branch protection and who can release.
- [ ] Dependency vulnerability findings and fix dates.
- [ ] The security contact and disclosure process, and advisories published.
- [ ] For OpenChain: the policy, roles, and the compliance artefacts for a sample release.
- [ ] For PCI DSS: the payment data flow, the questionnaire type the acquirer or provider confirmed in writing, the provider's attestation, and changes to the payment page.
