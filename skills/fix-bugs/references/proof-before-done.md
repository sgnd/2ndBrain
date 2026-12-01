# Proof before "fixed", "done" or "passing"

Adapted from obra/superpowers `verification-before-completion/SKILL.md` (MIT, Jesse Vincent, pin 22f0b463e7a5); changed by us: own order and words, tone and wording reworked, three rows (a screen, a flaky failure, another system) and the unrun-check section added. See `SOURCES.md`.

Read this before you write any sentence that says work is fixed, finished, passing or ready: in a report, a commit text, a pull request text, a hand-over or a reply. It adds the detail behind step 9 and section 5 of `SKILL.md`.

## The rule

Do not claim a result you have not just checked. Run the command that proves the claim, read all of its output, and only then say what the output shows. A run from before your last change, a run of a smaller check, or "it should work" is not proof.

Why: the report is what the next person acts on. A false "fixed" costs more than the minute the check takes, and it costs trust as well.

The rule covers the exact words and the same meaning in other words: "all good", "that does it", "looks right", a cheerful "done", or a plan to move on to the next task.

## The gate

Before you state any status:

1. **Pick the command.** Which command would fail if the claim were false?
2. **Run it in full.** The whole command, fresh, after your last change. Not a filtered part, not an old result.
3. **Read all of the output.** The exit code, the counts, the warnings, the lines that say what was skipped or not selected.
4. **Compare the output with the claim.** If it does not match, say the true status and show the output. If it matches, say the claim and show the output.
5. **Then write the claim.**

If you cannot reach step 2, you do not have a claim yet. Say what you are missing (see the last section).

## Claim, evidence, and what is not enough

| Claim | Evidence it needs | Not enough |
|---|---|---|
| Tests pass | The test command's own output: zero failures, and the count of tests that ran is what you expect | An earlier run; "it should pass"; a run of one file when the claim is about the suite |
| The linter is clean | The linter's output with zero errors | A partial run; assuming from other checks |
| The build works | The build command finished with exit code 0 | A clean linter; log lines that look fine |
| The bug is fixed | The original reproduction, on the original scenario, fails before the change and passes after | The code changed; the reduced test passes; assumed to follow from the diff |
| The regression test works | Seen red on the unfixed code and green on the fixed code | It passed once |
| A delegated task is done | The version control diff shows the change, and you checked that it does what was asked | The agent's report that it succeeded |
| The requirements are met | A line-by-line list of each requirement with its own evidence | The tests pass (tests cover only what someone wrote down) |
| A screen or generated file is right | You opened the result and looked at it | It compiled |
| A flaky failure is gone | The failure rate before, and the number of green runs after (see `SKILL.md` step 3) | One green run |
| It works on another system | A run on that system, or a named person's or CI's run | It passed on this one |

## The patterns, in short

- **Tests.** Run the command, read the count ("34 of 34 passed"), then say "all tests pass". Do not say "should pass now": it states a hope, not a result.
- **Regression test.** Write it, run it (green), undo the fix in a private copy, run it (it must be red), restore the fix, run it (green). A regression test you did not see fail is a guess.
- **Build.** Run the build, read the exit code, then say the build passes. A clean linter does not check what the compiler checks.
- **Requirements.** Read the plan or the request again, make a list, check each item, and report each gap or the full completion. "The tests pass, so the phase is done" skips the list.
- **Delegated work.** When an agent or a script says it succeeded, read the diff yourself, check what it changed, and report the real state.

## Red flags

Stop and run the check when you notice any of these in your own draft or in your head:

- the words "should", "probably", "seems to", "looks like";
- a wish to say "great", "perfect" or "done" before any run;
- you are about to commit, push, open a pull request or hand the work over without a fresh check (do those only when the person asked for them; the check comes first either way);
- you trust a sub-agent's report;
- you rely on a partial check;
- the thought "just this once";
- you are tired and want the work to be over.

## Excuses and the answer to each

| Excuse | Answer |
|---|---|
| "It should work now." | Run it. "Should" is a guess |
| "I am sure." | Being sure is not evidence. The output is |
| "Just this once." | There is no exception. The cost of the check is small and the same every time |
| "The linter passed." | A linter is not a compiler and not a test run |
| "The agent said it worked." | Check the diff and run the check yourself |
| "I am tired." | Tiredness does not make the code correct. Say what is not checked and stop there |
| "A partial check is enough." | A partial check proves only that part |
| "I used different words, so the rule does not apply." | The rule covers the meaning, not the words |
| "The change is tiny." | Tiny changes break builds too. The check is also tiny |

## When to apply it

Before any statement of success or satisfaction; before a commit, a pull request or a task is closed (only when the person asked for those); before you move to the next task; before you hand work to another agent or take its answer as true.

## When a check could not be run

Sometimes the check cannot run: no access, a missing tool, a platform you do not have, a job that only runs in CI, a time limit. Then:

1. Say it in plain words: "not run: <the check>, because <the reason>". Silence reads as "it ran".
2. Say what you did check, and what that proves and does not prove. "Type check and unit tests passed on this machine; the Windows job was not run" is a fact. "Works everywhere" is not.
3. Give the exact command, the job or the screen that a person (or CI) should run to finish the proof, and what a pass looks like.
4. Choose the status that is true: "resolved with caveats" with the unrun check named, or "blocked". Do not use "resolved".
5. Do not weaken the check, skip it or widen a tolerance to get a pass.

The same applies when a check ran and failed: report the failure with its output. A red result stated honestly is a good report.
