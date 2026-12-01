# Slice a plan into tickets

Read this when a plan or spec must become work items that people or agents can pick up. Briefing and running them is in `work-with-agents`.

## 1. Gather

Work from what is already in the conversation, the spec and the glossary. If the person points at a spec or an issue, read its whole text and the comments. If you have not looked at the code, look now, so that titles use the project's words and respect decisions already recorded.

Look for preparation that makes the change easy: "make the change easy, then make the easy change." Any such prefactoring comes first.

## 2. Draft vertical slices

A slice is a thin path through every layer (data, interface, screens, tests), not a horizontal piece of one layer.

Rules:

- A finished slice can be shown or verified on its own.
- A slice fits in a single fresh working session. If it does not, cut it again.
- Prefactoring comes first.
- A ticket describes behavior from the user's side, not a list of layers.
- A ticket avoids file paths and code snippets, which go stale. The exception is a snippet from a prototype that says a decision more exactly than prose (a state machine, a schema, a type shape): keep only that part and say where it came from.

Give each ticket its **blocking edges**: the tickets that must finish before it can start. A ticket with no blockers can start now. Only list a blocker that truly gates the work. False edges slow everything.

The **frontier** is every ticket whose blockers are done. Work the frontier. For a straight chain, that is top to bottom.

## 3. The wide-change exception

A wide change is one mechanical edit whose reach covers the whole code base (rename a column, change the type of a shared symbol). One edit breaks thousands of call sites at once, so no thin slice can land green.

Do not force it into a slice. Sequence it as expand, migrate, contract:

1. **Expand**: add the new form beside the old one so nothing breaks.
2. **Migrate**: move call sites in batches sized by reach (by package or folder). Each batch is a ticket blocked by the expand. The checks stay green because the old form still exists.
3. **Contract**: remove the old form once no caller is left. This ticket is blocked by every migrate batch.

If even the batches cannot stay green alone, keep the order but let them share one integration branch that all block a final integrate-and-verify ticket. Green is promised only there.

## 4. Show the breakdown to the person

Present a numbered list. For each ticket: title, blocked by, what it delivers. Ask:

- Is the size right: too big, too small?
- Does each ticket depend only on tickets that truly gate it?
- Should any be merged or split?

Iterate until the person approves.

## 5. Write the tickets

Write one file per ticket, numbered from 01 in dependency order (blockers first), in a folder the project chooses and with names that follow its neighbours. Do not put several tickets in one combined file, because they can no longer be ordered, blocked or closed one by one.

Ticket template:

```
# 03: Export a report as a file

What to build: the end-to-end behavior, from the user's side. "A user on the
report page can download the report as a file that opens in a spreadsheet."

Blocked by: 01 (report page), 02 (data query). Or "None (can start now)".

Status: ready for an agent

Acceptance criteria
- [ ] The file contains the same rows as the screen.
- [ ] A report with no rows downloads a file with only the header.
- [ ] A report over the size limit shows a clear message, not a broken file.

Out of scope
- Other file formats.
- Scheduled exports.
```

If the project uses an outside tracker, the same fields become the issue body and the blocking edges become the tracker's own links. Creating the issues is an outside action: draft them. A request to publish them is the yes for exactly those issues: say in one line where they go, create them, report. Ask only when the request is wider (more issues than named, another tracker, another audience) or cannot be undone and was not named. Never publish unasked. Do not close or change a parent issue.

## 6. Hand over

Every ticket marked "ready for an agent" must pass the brief checks in `work-with-agents`: goal, files it may touch, checks it must pass, what is already ruled out, behavior rather than steps, and acceptance criteria that can be checked one by one.
