Parts of this file (the options, consequences and review structure, and the notes on honest options) are adapted from the markdown-mermaid-writing skill by Clayton Young / Superior Byte Works, LLC (Apache-2.0, https://github.com/SuperiorByteWorks-LLC/agent-project), as distributed in K-Dense-AI/scientific-agent-skills at commit 4c84072e38c3; changed by us. See `SOURCES.md`.

# Decision records (ADRs)

Read this when you record why a technical choice was made, when someone asks "why is it like this?", or when you are about to change a decision that already has a record. Decisions go stale faster than code. Six months on, someone will ask why you chose this; if nobody remembers, the choice is as good as random. A decision record keeps the reasoning.

## 1. When to write one

Write a record when the decision:

- is expensive to reverse (data model, database, authentication scheme, hosting platform, public API shape, a major dependency);
- would surprise a newcomer reading the code;
- was a real trade-off between options that reasonable people would argue about;
- will be cited by later work.

Do not write one for obvious choices, throwaway prototypes, or things the code makes plain. A short record saves a long debate about the same question later.

## 2. Match the project first

Before you create a record, look for an existing convention: existing records, project instructions, tooling configuration (for example an `.adr-dir` file), the folder where decisions live. An established convention beats the template here. Match:

- **Location and format**: the directory, the file extension, the markup.
- **Numbering and naming**: continue the sequence and the file name pattern (`0004-use-postgres.md`, `ADR-004-...`). Do not restart at 001 or add a second scheme.
- **Headings**: reuse the project's heading set.

If the evidence conflicts (two folders, two numbering schemes), say so and ask which is current. Use the default below only when no convention exists: `docs/decisions/NNNN-short-title.md`, numbers with leading zeros, titles in the imperative or as a noun phrase, lowercase hyphenated file names.

## 3. Template

```markdown
# NNNN: <Decision title, specific>

## Status
Proposed | Accepted

## Date
YYYY-MM-DD

## Deciders
<Names or roles who made the decision; who was consulted; who must be told>

## Context
What prompted this? What changed, what problem appeared, what opportunity? Include the
constraints (budget, time, team size, compliance, compatibility) and the requirements the
decision must meet, stated so that they can be checked. Include numbers or incidents that
triggered it. Describe the situation as it was then.

## Decision
We will <do X>. Two or three sentences on the core reason: which criteria mattered most.

## Options considered

### Option A: <name> (chosen)
- What it is.
- Pros: specific, with evidence where you have it.
- Cons: specific.
- Effort and cost, if relevant.

### Option B: <name>
- What it is.
- Pros.
- Cons.
- Rejected because: a reason a reader can check ("it cannot store the audit trail we are required to keep"), not a verdict such as "worse".

### Option C: <name> (if there is one)
...

## Consequences
- Good: what improves, and how we will see it.
- Bad: what becomes harder or what we give up.
- Risks and how we handle them.
- What this decision makes necessary next (follow-up work, with owners).

## Review
When to look at this again, or what would make us revisit it (a trigger, such as "if write
volume passes N per second").
```

Notes on the parts:

- **Context first.** A record without the situation cannot be judged later. Write for someone who was not there.
- **Treat each option fairly.** An option written only to lose teaches the reader nothing. If you cannot say why Option B was rejected, the analysis is not finished. Include "do nothing" when it is a real choice.
- **Consequences include the bad.** A record with only benefits is advocacy.
- **Alternatives rejected for reasons that may change** (cost, a missing feature) say so, so a later reader can see when to look again.
- **A decision matrix** (criteria with weights, options scored) helps when many criteria compete. Skip it when two criteria decide it. Scores without reasons add nothing.
- **A diagram** of current and new structure is worth including when the change is structural (`diagrams.md`).
- **Length.** One page is typical. If it runs long, link to the research instead of copying it.

## 4. Lifecycle

```text
Proposed -> Accepted -> replaced by a new record
```

- The code says what the program does and stays the source of truth for it. A record adds why.
- When the code moves on from a record, write a new record for the new decision. List the old approach among its options ("we did this, and dropped it, because ..."), and name the old record by number and title.
- Remove the old record in the same change. Version control keeps it, including decisions that turned out wrong, and the name in the new record lets a reader find it in the history. Update links to it from code comments and docs in the same change.
- Records kept in a notes folder outside version control: move the old record to the notes' trash folder and link it from the new record. Never delete one for good without the person's word.
- A proposed record that is never accepted or rejected is a sign the decision was made by default. Settle it.
- Accepted does not mean permanent. Use the Review section.

## 5. Where decisions otherwise hide

- **Code comments** record small local reasons (`code-comments-and-api-docs.md`). A reason that spans modules belongs in a record, and the comment points to it ("see 0007").
- **Commit messages** record why a change was made at that moment (`commit-messages.md`). A decision that outlives the change gets a record.
- **Pull request discussions** vanish into the tracker. Pull the conclusion into a record.
- **Instruction files for agents** can point to the records so agents do not re-decide settled questions (`agent-instruction-files.md`).

## 6. Worked example

```markdown
# 0003: Use PostgreSQL as the primary database

## Status
Accepted

## Date
2026-01-15

## Deciders
Product owner (decided), two backend developers (consulted)

## Context
We need a primary database for the task manager. Requirements: relational model (users, tasks,
teams), transactions for state changes, full-text search on task text, managed hosting available
because the team has little operations capacity.

## Decision
Use PostgreSQL, accessed through the project's query layer. Hosting: managed service.

## Options considered

### PostgreSQL (chosen)
- Pros: relational, transactions, built-in full-text search, wide tooling.
- Cons: needs some database knowledge on the team.

### MongoDB
- Pros: flexible schema, quick to start.
- Rejected because: our data is relational; we would rebuild joins and constraints in code.

### SQLite
- Pros: no server, fast reads.
- Rejected because: limited concurrent writes, and no managed multi-user hosting for production.

## Consequences
- Good: one engine covers relational data and search.
- Bad: we operate schema migrations and backups ourselves (see the backup runbook).
- Risk: managed-service price changes. Mitigation: nothing in the code depends on provider-only features.

## Review
Revisit if write volume exceeds what one primary can handle, or if the provider changes terms.
```

## 7. Checks

- [ ] The project's existing format, location and numbering were found and followed (or there was none).
- [ ] The context lets a newcomer understand the situation without asking.
- [ ] At least two real options are given, each with a concrete pro and con, and each rejected option has a concrete reason.
- [ ] Consequences list both good and bad outcomes.
- [ ] Status and date are present.
- [ ] A replaced record was removed in the same change (or moved to the trash folder in a notes folder), and the new record names it.
- [ ] Nothing was rewritten in earlier records that still hold.
- [ ] Facts (numbers, versions, requirements) were checked against the sources.
