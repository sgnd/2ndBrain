# Life cycle and quality

The software and systems engineering standards (ISO/IEC/IEEE 12207, 15288, 29148, 29119, 42010, 26514, 26515), the quality models (ISO/IEC 25010, 5055), ISO 9001, and IEEE 730 and 1012. Apart from ISO 9001, none of these can be certified (`standards-map.md`). Following them is still worth it: a customer, a tender or a regulator may ask how the work is done, and ISO 9001, 27001 and SOC 2 auditors look for the same records.

Clause numbers below are from the edition named in `standards-map.md`. ISO lists a 2026 edition of 12207 that replaces 2017; its numbering was not checked (not verified).

## 1. ISO/IEC/IEEE 12207 and 15288: life cycle processes

12207 (software) and 15288 (systems) name the processes of a life cycle and the outcomes each should produce. They do not prescribe a method: agile work conforms when the outcomes exist. A project claims "full conformance" (every process and outcome) or "tailored conformance" (a written list of what was left out and why).

| Process group (12207:2017 clause 6) | Processes, in short | Skill | Record |
|---|---|---|---|
| Agreement (6.1) | Acquiring from and supplying to others | `meet-standards` | Supplier list, contracts |
| Organisational project-enabling (6.2) | Life cycle model, infrastructure, portfolio, people, quality, knowledge | `meet-standards`, `work-with-agents` | Policy, training record |
| Technical management (6.3) | Planning, assessment and control, decisions, risk, configuration, information, measurement, quality assurance | `plan-product`, `ship-releases`, `write-docs` | Plan, decision records, risk register, release record |
| Technical (6.4) | Business or mission analysis, stakeholder needs and requirements, system and software requirements, architecture, design, analysis, implementation, integration, verification, transition, validation, operation, maintenance, disposal | `plan-product`, `design-system-of-code`, `secure-code`, `test-code`, `ship-releases`, `run-servers` | Requirements with traceability, architecture description, change records, test evidence, release record, runbooks |

The record that ties a life cycle together is **traceability**: each requirement has an ID; each design decision, change and test names the requirement IDs it serves; and a release record lists which requirements it delivers and which tests prove them (`evidence-templates.md`, traceability).

## 2. ISO/IEC/IEEE 29148: requirements

29148 describes what makes a single requirement good (necessary, appropriate, unambiguous, complete, singular, feasible, verifiable, correct, conforming) and what makes a set good (complete, consistent, feasible, comprehensible, able to be validated). It describes three documents: stakeholder requirements, system requirements and software requirements, and the attributes a requirement carries (ID, priority, source, rationale, verification method, status).

- Work: `plan-product` writes the requirements. Give each one an ID, its source (who asked or which rule), a rationale, and how it will be verified (test, inspection, analysis, demonstration).
- Record: the requirements document with IDs, plus the traceability table.
- A user story with acceptance criteria can serve as a requirement when it has an ID, a source and a verification method.

## 3. ISO/IEC/IEEE 29119: testing

29119 has parts for concepts (1), test processes at organisation, management and dynamic test levels (2), test documentation (3), test design techniques (4) and keyword-driven testing (5). Part 3 lists the documents: test policy and practices at organisation level; test plan, status report and completion report for a project; and test design, test cases, test procedures, data and environment readiness, execution log and incident report at test level. It allows these to be combined and kept in tools: a CI configuration plus its run logs can be the test procedure and execution log.

- Work: `test-code` (method, what to test, mutation), `fix-bugs` (a regression test per fix).
- Records: a short test policy (what is tested before a merge and before a release); per release, a test completion summary (what ran, what passed, what was not tested and why); the CI run as the execution log; a bug record as the incident report.
- Part 4 names techniques (equivalence partitions, boundary values, decision tables, state transitions, and others). Name the technique in the test or the test plan when it was chosen on purpose; an auditor reads that as a designed test, not a guess.

## 4. ISO/IEC/IEEE 42010: architecture description

42010 says what an architecture description contains: the system and its environment, the stakeholders and their concerns, the viewpoints chosen to address those concerns, the views made under each viewpoint, how views correspond, and the rationale for decisions. It does not prescribe a notation.

- Work: `design-system-of-code` designs; `write-docs` records decisions.
- Record: an architecture description with a stakeholder and concern table, two to four views (for example context, containers and deployment, data), and decision records for the rationale.

## 5. ISO/IEC/IEEE 26514 and 26515: information for users

26514 covers planning, writing, reviewing and testing documentation for users: know the audience and their tasks, structure by task, keep it accurate to the version, review and test it. 26515 applies the same in agile work: documentation is part of the definition of done for each story.

- Work: `write-docs`.
- Record: user documentation with the product version it describes, its last review, and in each change record a line on whether user documentation changed.

## 6. ISO/IEC 25010 and 5055: product quality

- **25010:2023** names the characteristics a product's quality is judged on: functional suitability, performance efficiency, compatibility, interaction capability, reliability, security, maintainability, flexibility and safety, each with sub-characteristics. Use it as a checklist when writing non-functional requirements in `plan-product`: for each characteristic, write a measurable requirement or write why it does not apply.
- **5055** defines automated measures of source code quality for reliability, security, performance efficiency and maintainability, counted as occurrences of known weakness patterns. Static analysis that reports weakness identifiers (CWE) gives comparable evidence. Details not verified.

## 7. ISO 9001: quality management

9001 has the same structure of clauses 4 to 10 (the harmonized structure) as 27001 (`security-management.md`, section 1). The parts that differ for a software company:

| Clause | What it asks for, in our words | Skill | Record |
|---|---|---|---|
| 8.2 | Know the customer's requirements before committing, and review changes to them | `plan-product` | Requirements, change requests |
| 8.3 | Plan design and development, define inputs, run reviews, verification and validation, control outputs and changes | `plan-product`, `design-system-of-code`, `review-code`, `test-code` | Requirements, change records, test evidence, release record |
| 8.4 | Control what suppliers provide | `meet-standards` | Supplier list |
| 8.5, 8.6 | Control delivery and release; release only after planned checks pass | `ship-releases` | Release record |
| 8.7 | Control nonconforming outputs | `fix-bugs` | Bug record with root cause |
| 9.1.2 | Monitor customer satisfaction | `grow-product` | Feedback summary in the management review |

## 8. IEEE 730 and IEEE 1012

- **IEEE 730** describes software quality assurance: a plan for how the project assures that its processes and products conform, product and process assurance activities, and records of them. The library's checks before "done" in each skill, and the review and release records, are those activities. Edition after 2014 not verified.
- **IEEE 1012 (2024)** describes verification and validation: assign an integrity level to each component by the consequence of its failure, then choose V&V tasks per life cycle activity by that level. For a small company, write the integrity level of each product in the asset list (for example payments and identity high, a marketing page low) and let the level decide the depth of review and testing.

## 9. What an auditor or assessor asks for

- [ ] The life cycle you follow, written in one page, with what you tailored and why.
- [ ] Requirements with IDs, sources and verification methods, and the traceability from requirement to test to release.
- [ ] An architecture description and decision records for the systems in scope.
- [ ] The test policy, and per release a test completion summary with the CI run.
- [ ] Change records showing review and testing before merge.
- [ ] Release records showing checks passed before release.
- [ ] Bug records with root cause and the regression test.
- [ ] User documentation tied to the product version.
- [ ] For ISO 9001: customer requirements reviewed before commitment, supplier control, customer feedback, internal audit and management review.
