# Coordinate agents, report, hand over and close

Read this when you manage other agents, when your session may end before the work does, when you write a report for the person, or when you decide whether a finished session can be closed.

These rules come from running many agent sessions on real work. They are written by us, except the three rules on what goes into a handover summary (section 5) and the dated claims (section 8), which are adapted from an outside source (`SOURCES.md`).

## 1. Roles

A **coordinator** starts workers, hands them briefs, reads their reports, keeps the plan and answers to the person. A **worker** does one task and reports to the agent that started it. A **reviewer** reads work and does not change it.

- A worker sends results, questions and requests for approval to the agent that started it, not past it. That agent passes on what the person must see.
- A coordinator starts only its own workers. It does not reach into another coordinator's workers.
- Start new sessions only while the machine has room (load and free memory), and never many at once. A burst of sessions can overload the machine and lose all of them.

## 2. Never wait idle

While something runs (a test, a build, a worker, a review, an answer from the person), do other useful work for the task: the next independent step, a review, a check, the next phase's preparation. Do not sit polling.

If you wait on a shared resource (a build machine, a queue, a lock, a single test environment), wait at most a few minutes. Five is a good limit. Then withdraw your own queued run, say "not run", report what was not run and why, and move on. The shared check on the main system (CI) then does the run. A queue that is busy for hours should not hold your whole session. The change is not done until that shared check has run green: read its result before you report the change as ready.

## 3. Keep state in a file, after every batch

A coordinator writes its state to a file after every batch of work. The file lets a replacement start in minutes, and it is what survives if the session is cleared, compacted, crashed or stopped by the limit.

- One state file per coordinator, in a place that survives (the project's notes, not a temporary folder). Name it by a pattern the project already uses. If there is none, name it `YYYY-MM-DD-<coordinator>-handover.md`. This is the same file as the handover file in section 5: it is kept current after every batch, and the "Handover summary" section is added to it when the end of the session is near. It is not the ledger of a plan (`run-a-plan.md`), which lives in the plan's task folder.
- It holds what the next agent needs and nothing else: see section 5.
- Update it in the same step as the work, not later.
- Before an agent says a task is done, it checks the state file lists what is still open.

## 4. Reports

A report to the person or to the agent above is short and has the same shape every time:

| Part | Says |
|---|---|
| Done | What changed, with where and the head or version, so the claim can be checked |
| Running | What is in progress and who has it |
| Blocked | What cannot move, on what, and since when |
| Needed | What you need from them, as a concrete question with your recommendation |

Rules:

- Say only what changes what ships or when. Leave out relayed detail, other products' news, and process narration.
- Use tables for lists of similar things.
- Quote facts from the system (a command's output, the host's own status), not from a log tail or from your memory. Say which you checked.
- Never claim "pushed", "merged" or "released" in the same command or message as the action. Do the action, read the result, then report it.
- State open items next to done items. Before you call a phase finished, check the one list of planned work and say what is still open.

## 5. The handover summary

Write a full handover summary when the end of your session is near, for example when your session or budget is nearly used up (name the point when you start, such as nine tenths of it), and any time the work moves to another agent or person. Then keep doing small tasks until the limit. Small means inside the work you were given: a check, a note, a small fix, a review of a small diff. Start no large task and no new branch. The rule for irreversible actions still holds: only what the person explicitly asked for, after the checks, and nothing unasked, however near the limit is. Anything you leave half done goes into the summary before you start it.

The summary stands on its own for an agent that has seen nothing. It holds:

1. **Rules in force**: hard limits, standing rules, and the person's decisions in their own words, with dates.
2. **Open work**: every open change request (number, branch, head, state, what it waits on), and every open ticket.
3. **Every worker**: its id, what it is doing, its last known state, and what it owes.
4. **Merged or finished since the last summary.**
5. **Open questions** for the person, and what the person still owes.
6. **The next three things to do, in order.**
7. **Known traps**: what went wrong and how to avoid it.

Three rules for what goes in:

- **Point, do not copy.** A fact that already lives in a spec, a plan, a decision record, an issue, a commit or a diff is named by its path, address or id, not written out again. The summary then holds only what those cannot: the state of the work and the next steps.
- **Name the skills the next agent should load** before it starts, so it does not have to guess which method applies (for example `fix-bugs` for a failing test, `work-with-agents` for a coordinator). Name only skills the next agent has.
- **Leave out secrets and personal data.** A key, a token, a password or a person's private details are not written into a summary, not even in part. Say where the secret lives and who holds it.

Start the summary with the date and time you wrote it, in the heading. Tell the next agent that every claim was true at that time and may have moved on: it checks any state (branches, change requests, issues, production) with a command before it acts on it. Tell the person in the session where the file is. A worker near its own limit saves its work first, then sends the same kind of summary to the agent that started it.

## 6. Questions and approvals

An agent that is unsure asks. It does not guess. A question carries what is unclear, the options, and a recommendation. The agent carries on with the recommendation where it can and writes the assumption in the plan. It changes course if the answer differs.

- A worker does not ask the person directly. It asks the agent that started it, with its recommendation.
- The coordinator puts each question to the person as a concrete choice, and passes the answer back quoting the person's words.
- Do not ask for what you can look up. Ask only what only the person knows or decides.
- Batch non-urgent questions into one list. Ask urgent ones at once.
- If the person has said that you may decide product or design choices yourself, then carry on with your recommendation, write the choice and the reason where the work is tracked, and tell the person in a short table: the question, what was chosen, why, how to undo it. Without that permission, ask, with your recommendation, and do other useful work while you wait.

A person's "yes" covers one use. When you forward an approval, quote the person's words and the exact commands it covers. The executor marks it "used" or "lapsed" in its notes. A second message about the same approval is checked there before anything runs again.

Irreversible actions follow one rule, whatever the project's other rules say. You never commit, merge, push, publish, release, deploy, pay, delete or send on your own. An explicit request for one of these is the yes for exactly that action: run the checks first, say in one line what you are about to do, do it, and report the result. A person who asked for a merge or a push should not be asked the same thing twice. Ask only when the action is wider than the request (another branch, a force push, more files, another audience) or cannot be undone and was not named. Never skip a check or a confirmation the person asked for.

Some actions are not covered by a request for something else, so each one needs its own explicit yes: deleting data that has no other copy, changing settings of an account or repository, anything that costs money or signs the person up for something, an approval flag that bypasses a safety check, and anything that opens a window on the person's screen. A project may add to this list. For these, say what you will do, the exact command and the way back, then wait while you do other work.

## 7. Readers do not fix

A reviewer, an auditor or an investigator reports. It does not repair what it finds. A reader that also fixes is no longer independent, and its fix skips the review that would have caught its mistakes. The coordinator decides who fixes, and a different worker does it.

The same holds for yourself: do not fix what a reviewer found in the coordinator's own context. Send the findings to the worker.

## 8. Live state beats reports

Before you act on, or repeat, another agent's claim about production, a release, a merge or a build, check it with a command. Say which command you ran. Reports go stale, and a report that was true an hour ago may be wrong now. Where an action cannot be undone, check twice.

Write each claim of this kind with its date, and for code with the commit (and the repository, when there are several), beside it: "On 2026-12-02 the check on `main` at `<head>` was green." A bare "now", "currently" or "is" goes stale and nobody notices. In findings, research notes and decision notes, a claim that changes is not overwritten: add a new dated line and mark the old one superseded, and leave the old line as written, so a reader sees what was believed when. The state file of section 3 is the exception: it is rewritten to the present state after every batch, and each claim in it still says when it was last checked.

## 9. Close finished sessions, and only when safe

A session with no work left is closed. New work gets a new session. Closing is a decision for the coordinator, and it checks with commands, not from the worker's own report:

- Every branch of the session is merged into the main line, or its local head equals the remote head.
- No work folder has uncommitted changes.
- No stashed work is left.
- Its notes are in a place that survives.
- Nothing of it is still running (processes, queued jobs, open requests).
- What it waits on is written in the handover file.

Tell the person what you checked. Do not close what you did not start, and do not stop a process you did not start.

## 10. One list of planned work

Keep one written list of planned work per project. A feature that is planned stays on the list until it is done or the person drops it in so many words. You may recommend doing some first and say why. When you defer something, mark it "deferred" with the reason and what it waits on. Never delete it. When you find a mismatch or an inconsistency that is not part of your task, do not fix it silently and do not leave it: report it with a recommendation so that it goes on the list.

## 11. Consistency

Names of files and folders: follow the pattern of the neighbours. Never add a second pattern beside an existing one. If the existing pattern is wrong, rename all of them in the same change. Put a new file where its kind already lives. Use the same words for the same thing in code, docs, notes and messages. Keep the same order of sections in files of the same kind.

## 12. Pace

If work is consuming a limited allowance (for example a usage limit per time window, or a money budget) faster than the clock, slow down: start no new worker, let running work finish, and read small changes yourself. If it is slower than the clock, start the next independent pieces in parallel and run the reviews you held back. Count your workers' use too.

## 13. Checklist for a coordinator after each batch

- [ ] The state file is updated.
- [ ] Each worker's report was read, and its claims were checked where they matter.
- [ ] Questions to the person went out with recommendations.
- [ ] Work that was waiting has been replaced by other useful work.
- [ ] Finished workers are checked and closed, or the reason they stay open is written.
- [ ] The next three things are written down.
