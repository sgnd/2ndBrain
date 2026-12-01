# After a review missed something

Read this when a mistake got past review (or past you) and you want to make the work environment catch it next time.

This is a short retrospective on the current session. It is about the environment around the work (pointers, checks, rules), not about blame. It covers only the session you are in. Do not search other sessions or logs on the machine.

The output is a ranked list of recommendations. You do not apply them yourself: each one goes to the person who owns the rules, as a proposal.

## Why the split matters

All work goes through two stages: implementation and review. The implementing agent carries the most pressure on its context: it explores, writes and debugs. The review stage has the least: it gets a diff and does not need to explore. So rules about standards belong at review, where there is room to enforce them, and not as extra load on the implementer.

## Steps

1. Read what happened in this session: the mistake, how it was found, what the review said and missed.
2. Look for candidates in these categories, and keep only the ones this session gives evidence for:

| Category | Question | Use it when |
|---|---|---|
| Navigation | Was it hard to find the right files? Is there a hidden dependency between files that a short pointer would reveal? | The work took long to find a piece of information |
| Automated checks | Could a lint rule, a type check, a test or a file-layout check have caught it? Read the project's own check command and CI first: an existing check that is not wired in or is silently broken is the finding. A project with no guardrail at all (no hook, no CI job running lint, types and tests) is itself a finding | The mistake was one a machine could catch |
| Coding standards | Should the reviewer get a new rule, or should an existing one be removed or made clearer? | The reviewer missed a mistake |
| Steering files | Is a rule in the always-loaded instructions that should be a standard or an automatic check instead? | The always-loaded file is large |
| Tool cost | Did an expensive tool call have a cheaper form? | A costly call was made |
| No-ops | Are there instructions that change nothing the agent does? | The steering files are long |
| Information access | Was a crucial piece of information out of reach (a log, a read-only view of another service)? | The cause was not visible to the agent |

3. Classify a violation before you choose the fix:
   - **Mechanical** (a fixed pattern in text, a banned call, an import shape, a rule about where files go): build a deterministic check (a lint rule, a hook, a CI job), whichever is cheapest in the language and the existing guardrails. Default to a check over a written rule.
   - **Judgment** (consistency across files, "match the style around it", anything no tool can decide): write it in the standards file that the reviewer reads.
4. Present the candidates to whoever owns the rules, ordered by how much they would have saved, each with the evidence from this session and what it would change. Say which you recommend first.

## Where things go

- **The always-loaded instruction file:** only short pointers to other files. Everything in it costs every session.
- **The coding standards file:** read at review, not at implementation. When it passes about 1000 lines, add pointers to a documents folder.
- **Documents:** reference files that other files point to. Look for an existing document before you write a new one.
- **Skills:** use them for documents whose description should be always visible, or for commands the person invokes. Keep their descriptions short and say when to read them.

## The same lessons, as review habits

These came out of real work and apply to any project:

- A reader of a change does not also write the fix.
- "Not run" is said plainly.
- After the base branch was merged into the change, build and check again before saying ready.
- A red check is rerun once at most; a second red is a bug.
- A test on one operating system proves nothing about another.
- Files generated from changed text are regenerated, and a reviewer reads the generated diff.
- Each finding is labeled new in this change or already there before.
