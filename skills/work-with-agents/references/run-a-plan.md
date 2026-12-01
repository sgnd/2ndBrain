# Run a plan

Read this when you have a written plan (see `write-a-plan.md`) and must carry it out, either by handing each task to a fresh agent or by doing the tasks yourself in one session.

Adapted from obra/superpowers `subagent-driven-development` and `executing-plans` (MIT). Their scripts, the "required sub-skill" chains and the clean-up commands are left out. The two methods share one ledger format, so a plan can change executors half way. See `SOURCES.md`.

## 1. Choose the executor

| Executor | How | Costs | Choose when |
|---|---|---|---|
| Controller with a fresh worker per task | You dispatch one worker per task, then a reviewer per task, then one review of the whole branch | A fresh context per task and per review | Tasks depend little on each other, a review gate on every task is wanted, or the plan is long enough that later tasks would run on a squeezed context |
| One agent in one session | You do every task yourself, test first, then one fresh reviewer for the whole branch | One context plus one reviewer | The person chose it, no sub-agent tool exists, or the plan is short and fully specified |

If the tasks are tightly coupled, do not split them across workers. Do them in order yourself. Never dispatch several implementation workers on one branch at the same time.

## 2. What you do not stop for, and what stops you

A running plan does not wait on a person. Conflicts, gaps, plan defects, a cap you would have asked to exceed: decide them. The spec is the binding authority. The plan is its argument. Your judgment settles what neither says. Record every decision as a **ruling**:

```
Ruling: <what you decided> - <why> - <what it costs if wrong>
```

A wrong ruling costs rework that the person can see and undo. A session parked on a question costs their whole day and buys nothing. Deviating from the plan without a recorded ruling is a decision made in secret.

Only the four stops in `SKILL.md` ("What may stop you, and what may not") stop you. For these, stop and ask, with your recommendation. A push, a merge, a publish, a release, a deploy, a payment, a deletion or sending anything out is done only when the person explicitly asked for exactly that; then you do the checks, say in one line what you are about to do, do it and report. It stops for the person when it is wider than the request (another branch, a force push, more files, another audience) or cannot be undone and was not named.

While you wait for an answer, do other useful work (see `coordinate-and-hand-over.md`).

## 3. Set up

1. Work in an isolated area (a separate branch or work folder), never directly on the main line, unless the person says to.
2. **Keep a ledger.** A conversation does not survive compaction. Controllers that lost their place have re-dispatched whole sequences of finished work, which is the most expensive failure seen. Keep a ledger file next to the plan, named `ledger.md` unless the project has a pattern of its own (default names: `plan-in-files.md`, section 2). Its first line names the plan it belongs to:

```
# Ledger - plan: <path to the plan>
```

   One ledger per plan. Another plan's ledger is not yours to read or change. The ledger is your recovery map: the changes it names exist in version control even when your memory of them is gone. After compaction, trust the ledger and the history over your recollection.

3. If a ledger for this plan already exists: tasks with a `complete` line are done and are not redone. A task whose last line is a fix round is mid-loop, so resume at the next round. A ledger whose first line names a different plan is another plan's progress. Leave it and start your own.
4. Read the plan once. Note the context and the global constraints. Make one to-do item per task. If the plan names a spec, read it too. The spec is the authority, and conflicts inside the plan resolve against it. A plan with no reachable spec gets a ledger note, and rulings made without one are provisional.
5. **Pre-flight scan.** Before task 1, check the plan for conflicts and write what you checked. The output is a table, not a verdict:
   - One row for every pair of tasks that share a file or an interface: the two tasks, what one produces and the other consumes, what you found.
   - One row for every task: does its own text agree with itself (the tests it names against the code it names; the files it creates against the files it later touches)?
   - Things the plan requires that a review would call a defect (a test that asserts nothing, copied logic).
   "The scan is clean" without those rows is a scan you did not run. Rule on each conflict before work starts and record the ruling beside its row. If the plan's tasks share nothing, write one line: "Pre-flight: no shared interfaces."

## 4. The task loop (controller with workers)

Record the base (the commit or state before the task) before you dispatch. Reviews and fix rounds need it.

Say little between steps. The ledger and the results carry the record.

**Waiting.** Do not poll with short timeouts, and do not sit in one silent open-ended wait. While you have local work (ledger updates, preparing the next review, reading reports), do it. When you are idle, wait in bounded stretches of five to ten minutes, post one line of status between them, and check that each worker is alive and has not finished without reporting.

### 4.1 Dispatch the worker

- Extract the task's full text into a brief file. The brief is the single source of requirements, with exact values.
- Your dispatch holds: one line on where the task fits; the path of the brief, introduced as "read this first, it is your requirements with exact values"; interfaces and decisions from earlier tasks that the brief cannot know; your resolution of any gap you noticed; the report path and the report contract (see `brief-an-agent.md`).
- Name the report file after the brief (`briefs/task-3-brief.md` gives `briefs/task-3-report.md`).
- Do not paste earlier summaries into a later dispatch. A dispatch describes one task.
- Carry a pointer to any finding an earlier task parked in the same area.
- Record the worker's identity: fix rounds 1 to 3 resume it.
- Set the model explicitly.
- Tell the worker not to start other agents.

### 4.2 Handle the report

See the status table in `brief-an-agent.md`. On DONE, produce the review package and go to review.

### 4.3 Review the task

A review is a gate for one task. The broad review comes once, at the end. Never skip it. Never accept a report that lacks either verdict (spec and quality). The worker's own review of its diff never replaces it.

- Make the **review package** yourself, so it never enters your context: a single file holding the commit list, a summary of changes, and the full diff with surrounding lines, from the recorded base to now. Use the recorded base, never "the previous commit", which silently drops all but the last of a multi-change task. If changes were not saved as commits, produce the diff of the working tree against the recorded base.
- The reviewer gets the brief, the report and the package, plus the global constraints that bind the task, copied exactly.
- Do not add open-ended orders ("check all uses") without a concrete reason. Do not ask a reviewer to rerun tests the worker already ran. Do not pre-judge findings. If your brief to a reviewer says "do not flag", "do not treat X as a defect", "at most minor" or "the plan chose", stop: you are pre-judging, usually to skip a round.
- A **cannot verify from the diff** item is yours to resolve. You hold the plan and the cross-task context that the reviewer lacks. If you confirm it is a real gap, treat it as a failed spec review.

### 4.4 The fix loop

It starts when the review reports a spec failure, any critical or important finding, or a "cannot verify" item you confirmed as a gap.

Two routes leave it at once:

- **Minor findings** are recorded in the ledger (`Task N: minor (deferred): <one line>`) and pointed out to the final review. They never enter the loop. A roll-up nobody reads is a silent discard, so the final review reads that list.
- A finding that conflicts with what the plan requires is yours to rule on. Weigh it against the plan's text, with the spec as the authority, and record the ruling before you act. Do not wave it away because the plan mandates it. Do not dispatch a fix against the plan without a ruling.

Everything else enters the loop. **A round** is one fix dispatch plus one scoped re-review. **At most five rounds** per task:

- **Rounds 1 to 3**: resume the original worker. Send it the open findings word for word. Its context is intact. If you cannot message a live worker, start a fresh one with the brief path, the report path and the findings. The report file is the persistent memory either way.
- **Rounds 4 and 5**: a fresh worker on a stronger model, with the brief, the report, the open findings and this framing: "A prior worker tried this task N times. You own it now. Read the report for what was tried." A loop that survives three resumes usually means the worker cannot see its own problem. A new pair of eyes and a stronger model arrive together.
- **Every round**: the worker fixes, reruns the tests that cover the changed code, appends a fix report to the same report file, and returns the short contract. Before the re-review, check that the fix report holds the covering tests, the command and the output.
- **The re-review is scoped.** The package covers only the fix (from the head the previous review saw). The reviewer gives each finding a verdict of addressed or not addressed and flags new breakage in the fix diff only. New critical or important breakage joins the open list. Observations outside the fix go to the ledger as deferred minors and never extend the loop.
- After each round, write: `Task N: fix round R/5 (X addressed, Y open: <one-liners>; changes a..b)`.
- Never fix findings yourself in the controller. Your context stays clean for coordination, and your fixes would skip review.

**The breaker.** When round 5's re-review still leaves findings open, stop dispatching. Adjudicate each open finding yourself, since you hold the context the reviewer lacks:

- The reviewer is wrong, or the point is arguable: park it with `Task N: parked - <finding> - Ruling: <why the code stands>`. The final review sees both sides.
- Real, but nothing downstream builds on it: park it the same way, with a ruling saying it is real and deferred.
- Real and load-bearing (a later task builds on it, or it shows a plan defect): rule on the smallest change that unblocks the dependent work, record it, and carry it into the next dispatch. Parking a structural failure silently lets every later task build on it.

Adjudicate only at the cap. Adjudicating earlier to end a loop is pre-judging under another name. Every adjudication is a ledger entry. A silent discard is forbidden.

### 4.5 Complete the task

When the review is clean, or every open finding is parked with a ruling at the cap, add the completion line in the same step as your other bookkeeping:

```
Task N: complete (changes <base>..<head>, review clean)
Task N: complete (changes <base>..<head>, K parked)
```

Then mark the to-do done. Do not start the next task while the review has open critical or important issues that are neither fixed nor parked with a ruling at the cap.

## 5. The task loop (one agent, one session)

You are the worker. The brief is the spec, the ledger is your memory, test-first is the gate for each task, and the final reviewer is the second pair of eyes.

1. **Take the task.** Record the base. Read the task's own text, every time, even for tasks you remember from setup. What you remember is a summary. The task has the exact values, signatures and test cases.
2. **Work the steps in order.** Test-first. Write the test, run it, watch it fail. Watching it fail is a step, not a formality: a test that passes before the code exists tells you something is wrong with the test. Every step that runs a command has an expected result. Run it, read the output, compare. Three outcomes:
   - It matches. Go on.
   - The code is wrong. Find the cause. Do not patch the symptom to make the output match.
   - The plan is wrong (a step contradicts the spec, an earlier task's interface does not match what this one consumes, a command cannot work). Rule on the smallest change that satisfies the spec, record `Task N: Ruling: ...`, and continue. Later tasks that touch the same interface read the ruling from the ledger.
3. **Completion contract.** Before a task's ledger line, all of these are true, with evidence from this session and not inferred from a diff that looks right:
   - Every test the task names exists and ran in this task, and you read the output.
   - The final test run for the task passed, and the command and result are in the ledger line.
   - Every expected result in the task was compared against real output.
   - Every deviation has a ruling line in the ledger.
   - "Should pass" is not evidence. The command and its output are.
4. **Record**: `Task N: complete (changes a..b, tests: <command> -> <result>)`. Put the bookkeeping in the same step as the work. Every extra step re-reads your whole context.
5. Long output goes to a file. Read its tail. Everything you print stays in your context.

Saving work as commits: do it only when the person asked for it or the person's rules say so. If they do not, leave the work in the working tree and record, in the ledger, the files and the base, so a diff can be made later.

## 6. The final review

When every task is complete:

1. Make a package for the whole branch: from the point the branch started to now.
2. A fresh reviewer, on the strongest available model, reads it. Give it the plan and the spec, the plan's review focus section word for word, a pointer to the ledger's ruling lines so it can weigh your calls, and the ledger's deferred and parked lines so it can say which must be fixed before merge. This is the one fresh context the run buys. Do not skip it and do not replace it with your own read of the diff.
3. If no sub-agent is available, do the review yourself as a separate pass after the last task. Write `Final review: self-review (no sub-agent)` in the ledger and say so in your final message. A review by the author is weaker, and the person decides whether it is enough before merging.
4. **Sort the findings before you act.** The reviewer's severity labels are advice. The gate is yours. A "declined to judge" item is yours to rule on, just like a plan conflict. Grade by effect: what a reasonable person using the software gets if it ships, not whether the spec names the trigger. A finding set to minor because the spec was silent has graded the spec, not the effect.
5. **Critical and important findings enter one fix pass.** With a controller: one fix worker gets the complete list, not one worker per finding (per-finding workers each rebuild context and rerun suites, and in one run the final fix wave cost more than all the tasks). Then run exactly one scoped re-review. With one agent: fix them yourself in one pass, each by test-first (write the test that reproduces the finding, watch it fail, make it pass, run the whole suite) and record `Final: fixed <finding> - <test> red to green, suite N/N`. No second re-review is needed, because the covering tests answer it.
6. **Minor findings** go to the ledger and to your final message under "Deferred minors". They never enter the pass, and they never become rulings.
7. A finding you decide not to fix is a ruling: `Final: Ruling: <finding> - <why the code stands> - <cost if wrong>`. There is no second fix pass. What is left reaches the person when you finish.

## 7. Finish

Before you delete anything, collect every ledger line that contains `Ruling:` (pre-flight rulings, parked findings, breaker decisions, final rulings), in the order you made them, each with what it costs if wrong, and put them in your final message under "Rulings I made". The list is complete: if the ledger has a ruling, the list has it. Also list "Deferred minors". Your final message is the only place the decisions you took for the person, and the findings you chose not to act on, reach them.

When the final review is clean and its fixes are saved, and the work is committed, you may remove the workspace files you created for this plan, since the history is now the record. Only your own files. Another plan's folder is not yours. If the work is not committed (nobody asked for it and the person's rules did not call for it), the ledger is the only record of the base and the files: keep it until the person has accepted the work, and ask before deleting any workspace file.

Do not merge, push, publish or deploy on your own. If the person asked for one of these, do the checks, say in one line what you are about to do, do it and report the result. If not, say what is ready and let the person decide.

## 8. Common excuses

| Excuse | Reality |
|---|---|
| "Close enough on the spec" | A reviewer who found gaps means not done. Fix, or reach the cap and adjudicate. Those are the only exits |
| "I will fix it myself, dispatching is overhead" | Controller fixes fill your context and skip review. Resume the worker |
| "One more round will converge" | Past the cap, rounds do not converge. The failure is structural. Adjudicate and route |
| "The reviewer will just find something new" | A scoped re-review verifies fixes and cannot wander. New findings on untouched code go to the ledger |
| "This finding is clearly wrong, I will drop it" | You adjudicate only at the cap, and every ruling is a ledger line. Silent discards are forbidden |
| "The fix was small, skip the re-review" | Unreviewed fixes are how regressions land |
| "Ledger bookkeeping is overhead" | The ledger is what survives compaction |
| "The worker started its own reviewer, free assurance" | A duplicate seat on the same diff. The task review is the gate |
| "I remember what task N says" | You remember a summary. The task has the exact values. Read it |
| "The plan's code is right, skip watching the test fail" | A test you never saw fail proves nothing |
| "I will run the whole suite at the end" | Per-step runs tell you which step broke it |
| "The plan is wrong here, I will just do the right thing" | Do the right thing and write the ruling. An unrecorded deviation is a secret decision |
| "Let me check in before the next task" | Only the four stops stop you. Progress prompts spend the person's time |
| "I read my own diff carefully, the reviewer is redundant" | Same author, same blind spots |
| "The reviewer said minor, so it is minor" | The label graded the spec's silence. Grade the effect |
| "I will fix the minors while I am here" | Each is a test, a fix and a run the person did not ask for. Record them |
