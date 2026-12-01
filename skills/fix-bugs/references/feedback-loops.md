# Feedback loops

Read this when you cannot yet name one command that goes red on the bug.

A good loop is the whole job. With it, bisecting, hypothesis testing and logging all have something to read. Without it, nothing helps. Spend more effort here than feels reasonable.

## Ways to build a loop, roughly in order of preference

| # | Loop | Use it when | Watch out for |
|---|---|---|---|
| 1 | Failing test at the seam that reaches the bug | A test layer already exists | A seam that is too shallow gives false comfort |
| 2 | Script that calls a running service (`curl`, a client call) | The bug is behind an HTTP or RPC boundary | Make the script print the status and the exact field that is wrong |
| 3 | Command-line run on a fixture, output compared with a saved good output | The program is a command | Compare the bytes that matter, not a whole noisy log |
| 4 | Scripted browser that asserts on the page, console or network | The bug is on a screen | Wait on a real condition, not a fixed sleep |
| 5 | Replay of a captured request, payload or event log | The input is hard to build by hand | Remove secrets from the capture before saving it |
| 6 | Throwaway harness: the smallest part of the system with fake dependencies | The real system is heavy | Keep the harness outside the product folders, delete it after |
| 7 | Loop over many random inputs | "Sometimes the output is wrong" | Save the failing input; print the seed |
| 8 | Bisection harness | It worked at some earlier commit or version | The harness must give a clean pass or fail with no human step |
| 9 | Old version against new version on the same input, diff the outputs | A refactor or upgrade changed behavior | Pin the versions you compare |
| 10 | A structured script for a person to run, and paste the result back | Last resort: only a person can click or see it | Make it one command in, one block out |

## Tighten the loop

Treat the loop as something you improve. Once you have one, ask:

- **Faster?** Cache setup, skip unrelated start-up, narrow the test selection.
- **Sharper?** Assert the exact symptom, not "did not crash".
- **More deterministic?** Fix the clock, seed the random generator, use a private temporary folder, cut the network.

A 30-second flaky loop is barely better than none. A 2-second deterministic one is what lets you test ten hypotheses in a minute.

## Bugs that are not deterministic

You do not need a clean reproduction. You need a higher reproduction rate.

- Run the trigger 100 times in a loop and count failures.
- Run it in parallel, add CPU or I/O load, shrink the timing window, add small delays at the suspected race.
- Record event order with a monotonic counter, not wall-clock time.
- Keep raising the rate until it fails often enough to debug. Fifty percent is workable. The lowest target is 20 percent (1 failure in 5 runs). Five percent (1 in 20) and one percent are not enough: raise the rate first. Count failures over a stated number of runs.
- If the flake shows only in CI, raising the rate is a CI run (a repeat count, a job on a throwaway branch). That needs the person's instruction to push or start it. If they already gave it, that is the yes: say in one line what you start and do it. If they did not, ask with the branch, the job, the setting and the log lines to paste back, and read the logs of the failed runs you already have while you wait.

For a failure that appears only in the project's test suite, find the polluter by bisecting the list of tests: run the first half with the failing test, then the second half, and halve again. Do it by hand or with a loop you write for the project's runner, and check each step in a private scratch copy.

## Failures that happen only under a runner

When a script fails inside a build tool, a CI job, a harness or a scheduler but passes by hand, do not edit the script with temporary hacks you may forget. Add tracing from outside, through the environment the runner already passes on. For shell scripts that means turning on command tracing for every shell the runner starts and sending the trace to one file that outlives the runner's temporary folders. Run the failing pipeline once with that on. The last traced line is where it died. Command tracing prints every expanded command, including tokens and passwords that were passed as arguments or variables: keep the trace file on this machine, redact it before you show or paste any of it, delete it when you are done, and remove the setting afterwards.

## When the bug is in someone else's environment

If the missing piece is the reporter's machine and you cannot reproduce, the next thing to produce is a read-only probe they can paste and run, not another hypothesis.

A good probe:

- prints the environment (operating system, versions, locale, shell, how it was installed);
- prints the disputed measurement itself;
- prints the state that the hypothesis depends on;
- prints nothing that could carry a secret or a private path (check the output for home folders and tokens);
- assumes none of your own layout: it finds locations instead of hard-coding them;
- is plain text with one command to run and one block to paste back.

## Performance bugs

Logs are usually the wrong tool. Build a measuring loop instead:

1. Pick the metric (wall time, allocations, query time, bytes sent).
2. Make a harness that measures it the same way each run: same input, warm or cold cache stated, same machine load.
3. Record a baseline. Take several runs and report the spread.
4. Bisect or profile to find the step that owns the time.
5. Fix. Measure again with the same harness. Report before and after.

## Native applications that freeze

For a frozen window, a spinning cursor, or a stall after wake or first open, a loop is a capture taken while it is frozen:

- the exact path the person took: first launch or warm, window and tab changes, idle time, permissions, number of displays;
- a sample or stack dump of the process while it is frozen, with the main thread's top frames, CPU, memory and thread count;
- the work done on the first frame (file scans, icon or metadata lookups, notification handlers on the main thread);
- after the fix, a search for the same call shape elsewhere.

Compile-only and source-only checks are not enough for this kind of bug. The report needs the capture, the frame or state transition that is the cause, a focused guard and the sibling matches.

## When you truly cannot build a loop

Stop and say so. Write:

- what you tried and what each attempt showed;
- the one thing that would unblock you: access to the environment that reproduces it, a redacted captured artifact (log, request dump, crash dump, recording with times), or permission to add temporary instrumentation there.

Do not go on to hypotheses. An unverifiable guess that gets shipped becomes the next bug.
