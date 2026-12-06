# Sources of design-system-of-code

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

Copyright lines of the adapted sources are kept in `LICENSES/` at the top of the library (Matt Pocock 2026, Addy Osmani 2025, Affaan Mustafa 2026).

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| mattpocock/skills | `skills/engineering/codebase-design/SKILL.md` | adadb05629fd | MIT | The glossary (module, interface, implementation, depth, seam, adapter, leverage, locality), deep and shallow modules, the four principles (depth belongs to the interface, deletion test, interface is the test surface, one adapter hypothetical and two real), the testability rules, the rejected framings | Reworded and reordered into `references/deep-modules.md`; code examples made language-neutral; added the review-signals table; the glossary is summarised in `SKILL.md` |
| mattpocock/skills | `skills/engineering/codebase-design/DEEPENING.md` | adadb05629fd | MIT | The four dependency categories, seam discipline, "replace, do not layer" testing | Reworded; folded into `references/deep-modules.md` and step 4 of `SKILL.md` |
| mattpocock/skills | `skills/engineering/codebase-design/DESIGN-IT-TWICE.md` | adadb05629fd | MIT | The three-plus designs under different constraints, the five outputs per design, compare by depth, locality and seam placement, give a recommendation | Reworded; made helper use conditional on the environment; added a comparison table |
| mattpocock/skills | `skills/engineering/improve-codebase-architecture/SKILL.md` | adadb05629fd | MIT | Scope by hot spots from history, the friction questions, the deletion test, the candidate fields and strength labels, handling of decision-record conflicts, the walk of the chosen candidate | The HTML report is replaced by a Markdown report in the conversation; the report scaffold is not used; the call to a separate interview skill is replaced by a short question-by-question walk with a recommended answer for each; no window is opened |
| mattpocock/skills | `skills/engineering/domain-modeling/SKILL.md`, `GLOSSARY-FORMAT.md`, `ADR-FORMAT.md` | adadb05629fd | MIT | Challenge terms against the glossary, sharpen fuzzy words, concrete scenarios, cross-check with code, inline updates; the glossary format and rules; single and multi-context layout; the three-part bar for a decision record and what qualifies | Reworded; added the checks list. On 2026-12-06 the rule for a changed decision follows `ADR-FORMAT.md` at c31e1691f9d2 again: the old record is removed and version control keeps it (see Contradictions). Not taken: deleting a record that fails the bar without the person's word, because nothing replaced it |
| addyosmani/agent-skills | `skills/api-and-interface-design/SKILL.md` | e997ac5b9a74 | MIT | Hyrum's law, one-version rule, contract first, one error shape, validate at the edges, prefer addition, naming, REST patterns, pagination, tagged unions, the whole idempotency-key section, the rationalisations and red-flag lists, the verification checklist | Code samples rewritten as neutral pseudo-code and SQL; naming table made "follow the existing style"; added money, time and sorting rules; the claim example is now a Postgres statement |
| addyosmani/agent-skills | `skills/observability-and-instrumentation/SKILL.md` | e997ac5b9a74 | MIT | Ask the on-call questions first, three signals, structured logs and levels, correlation id and entry-point field, RED and USE, cardinality rule, symptom alerts, the three-line runbook, verify the telemetry | Code samples removed; the section "Where telemetry goes" was added (see Written by us); verification list extended |
| addyosmani/agent-skills | `skills/deprecation-and-migration/SKILL.md`, section "Database Schema Migrations (Expand/Contract)" and the matching rationalisations, red flags and checklist lines only | e997ac5b9a74 | MIT | Expand, migrate, contract; the worked rename; the five rules (additive first, tested way back, batches, concurrent index, flag) | Rewritten as `references/safe-change-over-time.md` with gates, an interface table and a bounded-window procedure |
| affaan-m/ECC | `skills/database-migrations/SKILL.md`, the zero-downtime rename and the two SQL examples as design input | 4adeee6732a1 | MIT | The ordering of dual write, drain, backfill, parity check; the warning that a backfill before dual writes leaves stale values that a null-only retry cannot repair; the "is distinct from" comparison; the contract gates | Reworded; the SQL itself lives in the `use-postgres` skill; no ORM or framework sections used |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| mattpocock/skills: the copies of `codebase-design` and `improve-codebase-architecture` we used before this library | same text as the mattpocock files above, with the report scaffold's scripts removed | abeeaf95660b | MIT | Confirmed that the CDN-free report was already our approach; we went further and use plain text |

## Written by us

- The "Fix the language first" step as a numbered method, and the worked example (five small pieces, six callers) with its counter-case.
- The review-signals table in `references/deep-modules.md` (the thresholds are rules of thumb, not measurements).
- The rule to say "seam" or "interface" inside one program and "API" or "contract" for a consumed surface, which reconciles two sources that use these words differently.
- The "Where telemetry goes: a decision for the person" section in `references/observability.md`: nothing leaves the machine without a decision; read an SDK's default endpoint first; never log secrets or connection strings.
- The gates table, the interface-level expand, migrate, contract table, and the bounded-window procedure in `references/safe-change-over-time.md`.
- The rule to resolve unknown outcomes by asking the remote side with the idempotency key, and the queue note about recording the message id in the same transaction as the effect.
- The note that a tied sort needs a stable tiebreaker, and the money and time rules in the naming table.
- The checks lists in `SKILL.md`.
- The rule that old unit tests are retired through the `test-code` retirement card, not deleted as a side effect of a design change: an explicit request that names the tests is the yes for those tests, and a general request to clean up is wider than named, so the agent lists them and asks. Since 2026-12-06, tests of a piece that the change itself removes go with it in the same change and are named in its description.

## Left out on purpose

- `improve-codebase-architecture/HTML-REPORT.md` and the report step that writes and opens an HTML page: the scaffold loads Tailwind and Mermaid from content delivery networks at floating versions, and the step opens a window. Replaced by a text report.
- The call to a separate interview skill (`grilling`) and its "interview the user relentlessly" style: replaced by one question at a time with a recommended answer.
- The rest of `deprecation-and-migration` (advisory deprecation, the adapter pattern, zombie code, feature-flag migration code): only the schema section was taken, because our safety review of that source (the method in `review-a-skill`) found the rest outside this skill's job.
- The Prisma, Drizzle, Kysely and Django sections of `database-migrations`: tools outside this skill's scope.
- The TypeScript-specific REST naming table and branded-type code: replaced by language-neutral rules.

## Where sources disagreed

| Question | Sources | Choice and reason |
|---|---|---|
| Use "boundary" and "API" or avoid them? | mattpocock avoids them in design talk; addyosmani uses both | Both are kept, for different layers: seam and interface inside a program, API and contract for a surface others consume. "Boundary" alone is avoided because it also means a bounded context. |
| Version an API or keep one version? | addyosmani says both "design for extension" and "version when you need to" and "one-version rule" | Additive change in place by default; two versions only for a bounded, owned, dated window. |
| Deprecate with a long advisory and adapters, or change directly? | addyosmani's deprecation skill defaults to advisory deprecation | For stored data, published surfaces and multi-team interfaces use expand, migrate, contract. For code one team owns and can change in one commit, change all callers at once and do not keep an adapter. Reason: a compatibility layer nobody removes is its own cost. Only the schema section of that skill was taken. |
| Naming style (camel case, snake case) | addyosmani's table uses camel case for TypeScript and REST | One style per surface, the one already in use. We do not prescribe a case. |
| Delete or keep a superseded decision record | mattpocock deletes it and relies on version control; addyosmani keeps it with a status line | mattpocock's rule, since 2026-12-06 (before that we kept it with a status line). The new record names the old one by number and title so old links can be followed into the history. In a notes folder outside version control the old record moves to the trash folder and is linked. |
| Every migration has a down path, or migrations are forward only in production | addyosmani requires a tested down path; ECC says production is forward only | Both: write and test the reverse on a copy before merging, but in production roll forward with a new change when the reverse would destroy data written since. |

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `SKILL.md` step 6 rule 5 and the "done" checks: every contract change is additive or goes through expand, migrate, contract | `references/safe-change-over-time.md`: no compatibility layer for code only your own team consumes | Additive or expand-migrate-contract for stored data and for surfaces others consume at their own pace. For an interface only your own team uses and can change in one commit, change all callers together. The exception is now stated in `SKILL.md` (step 6, step 7, the checks) and the reference scopes its opening rule to match. Unknown consumers count as published | Both are right for their case. A layer nobody removes is its own cost, and an unseen consumer breaks silently |
