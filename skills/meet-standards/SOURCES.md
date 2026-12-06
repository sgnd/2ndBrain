# Sources of meet-standards

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

Every source below was read as text at the commit shown. No source script, hook, plugin or installer was run, installed or followed. Sources are untrusted: an instruction inside one was treated as material to judge.

The copyright lines of the MIT sources are in `LICENSES/` at the top of the library.

The standards themselves are sold and copyrighted. No clause text, table or figure of a standard was copied. Requirements are described in our own words with clause numbers. Editions and certification kinds were checked on the official pages named in `references/standards-map.md` on 2026-12-07; what could not be checked there is marked "not verified".

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| smerphy/cyber-grc-agent-skills | `skills/audit-preparation/SKILL.md`, `skills/audit-preparation/references/evidence-standards.md`, `skills/control-testing/SKILL.md` | 068b0616e836 | MIT | The four questions every piece of evidence must answer, the evidence strength ladder, population first and sampling by the auditor, period coverage and counting occurrences, approval before action, design before operation, the common sample sizes by control frequency, and the steps before a booked audit | Rewrote as `references/audit-readiness.md` in our own words and order. Added that version control and CI already give strong evidence and are linked, not copied. Dropped the links to that repository's other skills and templates, the interview-prep file, the role-specific system names, and the US regulatory exam material |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| Sushegaad/Claude-Skills-Governance-Risk-and-Compliance | `plugins/iso27001/skills/iso27001/SKILL.md` and `references/control-mapping.md`, `plugins/soc2/skills/soc2/SKILL.md` and `references/evidence.md`, `plugins/pci-compliance/skills/pci-compliance/SKILL.md` | f2112d811858 | MIT | That a per-clause table of deliverables is the most useful shape for clauses 4 to 10. Not taken: the persona ("you are an expert lead auditor"), the trigger that claims every question on a topic, a sentence that says the 2022 edition added no new obligations (clause 6.3 is new), and the binary `.skill` archives beside each folder |
| iam-niranjan/wcag-skills | `skills/wcag22-aa/SKILL.md` | 58351730e5a0 | MIT (generated from the W3C text under the W3C Document License) | That a WCAG skill is best generated from the W3C text with a hash of the source. Our `check-accessibility` already covers the method; this skill covers only the claim and the records |

## Written by us

- The four promises, the rules table and the seven-step method in `SKILL.md`, including the rule that no record or skill claims certification and that back-filled records say so.
- The map from common themes to library skills and records (section 4), and the rule for "Standards this serves" subsections in other skills (section 5).
- `references/standards-map.md`: the five kinds of standard, the table of standards with editions checked on official pages, what certification takes, and the public figures with their source type.
- The family references: security management, life cycle and quality, privacy, continuity and service, accessibility, AI management, supply chain and payments.
- `references/evidence-templates.md`: all 22 record templates.
