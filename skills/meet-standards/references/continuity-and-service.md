# Continuity and service

ISO 22301 (business continuity) and ISO/IEC 20000-1 (service management). Both are certifiable management systems with the same structure of clauses 4 to 10 (the harmonized structure) as 27001 (`security-management.md`, section 1). What follows is what each adds.

## 1. ISO 22301: business continuity

22301 asks an organisation to know which activities matter most, how long each can be down, and to have plans that are tested. In our words, clause 8 (operation) asks for:

| Clause | What it asks for | Record (`evidence-templates.md`) | Skill |
|---|---|---|---|
| 8.2.2 | A business impact analysis: the activities, the impact of their loss over time, and for each a maximum tolerable downtime and a recovery time objective | Continuity plan (impact table) | `meet-standards`, `run-servers` |
| 8.2.3 | A risk assessment of disruption | Risk register (disruption rows) | `meet-standards` |
| 8.3 | Strategies and solutions to recover within those times, including the resources needed | Continuity plan | `run-servers` |
| 8.4 | Plans and procedures: who decides, who acts, how people are told, how work is restored | Continuity plan, runbooks | `run-servers`, `write-docs` |
| 8.5 | Exercises and tests at planned intervals, with reports | Exercise record | `run-servers` |
| 8.6 | Evaluation of the plans after exercises and real incidents | Corrective action record | `meet-standards` |

For a software service the core is technical: backups that restore (`run-servers`, backups), a recovery point and recovery time objective per service that the restore test measures, a way to run when one provider or region is down, and contact paths that do not depend on the systems that failed. A restore test with its measured time is the strongest single piece of evidence.

## 2. ISO/IEC 20000-1: service management

20000-1 asks for a service management system around the services you deliver. In our words, its operation clause covers: the service catalogue; agreements with customers and with suppliers; capacity and availability; service level management and reporting; incident management; service requests; problem management (finding root causes of repeated incidents); change management; release and deployment; configuration management; information security; and continuity of the service.

| Topic | Skill | Record |
|---|---|---|
| Service catalogue and service levels | `plan-product`, `run-servers` (SLOs) | Service list with targets, monthly service report |
| Incidents, requests, problems | `run-servers`, `fix-bugs` | Incident record, postmortem, bug record with root cause |
| Change, release, deployment | `review-code`, `ship-releases` | Change record, release record |
| Configuration | `run-servers`, `ship-releases` | Asset list, configuration in version control |
| Capacity and availability | `run-servers` | Monitoring and alert list, capacity notes in the management review |
| Suppliers | `meet-standards` | Supplier list |

## 3. What an auditor asks for

- [ ] The business impact analysis, with recovery objectives per service.
- [ ] The continuity plan, who holds it, and how it is reached when systems are down.
- [ ] Exercise and restore test records with measured times against the objectives.
- [ ] For 20000-1: the service catalogue, service level reports for the period, and a sample of incidents, problems, changes and releases traced end to end.
