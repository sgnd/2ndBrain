# AI management

ISO/IEC 42001:2023 specifies an AI management system for organisations that develop, provide or use AI systems. It is certifiable by accredited bodies (ISO lists it as a management system standard). It has the same structure of clauses 4 to 10 (the harmonized structure) as 27001 (`security-management.md`, section 1) and has its own Annex A of reference controls, included or excluded through a statement of applicability as in 27001.

A software company that uses AI coding agents and ships products with AI features is in scope as a user and as a provider. Both count.

## 1. What it adds, in our words

| Topic | What it asks for | Record (`evidence-templates.md`) | Skill |
|---|---|---|---|
| AI policy and roles | A policy on how AI is developed and used, and who is accountable | Policy (AI section) | `meet-standards` |
| AI risk assessment | Risks of AI systems to the organisation and to others, assessed and treated | Risk register (AI rows) | `meet-standards` |
| AI system impact assessment | Effects of each AI system on people and groups: fairness, safety, privacy, transparency | AI impact assessment | `meet-standards` |
| Inventory | Which AI systems and models are used or provided, for what, from which supplier | AI system inventory (in the asset list) | `meet-standards` |
| Data | Where training, tuning or prompt data comes from, its quality and rights to use it | Data inventory | `use-postgres`, `meet-standards` |
| Life cycle | Requirements, design, verification and validation, deployment and monitoring of AI systems | Requirements, test evidence, release record | `plan-product`, `test-code`, `ship-releases` |
| Third parties | Responsibilities split with model providers and customers | Supplier list | `meet-standards` |
| Information for users | Users are told when they deal with AI and what its limits are | User documentation | `write-docs` |
| Use of AI agents in our own work | What agents may do, which tools and data they reach, how their work is reviewed | Agent permission settings, change records | `set-agent-permissions`, `work-with-agents`, `review-code` |

## 2. What an auditor asks for

- [ ] The AI policy and the AI system inventory.
- [ ] The AI risk assessment and an impact assessment for each AI system that affects people.
- [ ] The statement of applicability for Annex A.
- [ ] Evidence that AI output in products is tested and monitored, and that users are told.
- [ ] Evidence that code and documents written by agents went through the same review and testing as other work.
- [ ] Supplier records for model providers: data use terms, where data is processed.
