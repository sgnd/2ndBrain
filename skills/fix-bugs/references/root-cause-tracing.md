# Root cause tracing and layered checks

Read this when the bad value appears deep in a call chain, or when you must decide whether to add checks at more than one place.

## Trace backward

A bug often shows up far from where it starts: a command runs in the wrong folder, a file appears in the wrong place, a database opens at the wrong path. The place where the error appears is the last step, not the cause.

Method:

1. **Observe the symptom.** Copy the exact error and the place it appears.
2. **Find the immediate cause.** Which line of code directly produces it?
3. **Ask what called it.** Name the caller, then the caller's caller.
4. **Ask what value was passed at each step.** Is it empty, null, a relative path, a stale copy?
5. **Keep going up** until you find the step where the value first became wrong.
6. **Fix there.** Then decide, using the section below, whether the places in between also need a guard.

Worked example, written without any real project:

- Symptom: a version-control repository was created inside the source folder.
- Immediate cause: the command ran with an empty working-folder argument, which means "current folder".
- Caller chain: the workspace manager received the empty value from the session creator, which got it from the project creator, which got it from a test helper.
- Original trigger: a test read the helper's temporary-folder value at the top of the file, before the setup step had filled it in.
- Fix at the source: make the value a getter that throws when read before setup.

The error was in the command runner. The cause was three levels up, in test setup.

## When you cannot trace by reading

Add instrumentation before the dangerous step, not after it fails:

- print the argument, the current folder, the relevant environment variables and the full call stack (a new error object's stack, or the language's stack-printing call);
- use standard error in tests, because a logger may be silenced;
- run once and read where it came from: which test file, which line, which argument.

If something shows up during a test run and you do not know which test causes it, bisect the list of tests (see `feedback-loops.md`).

## Checks at several layers (defense in depth)

Once you have the root cause, ask whether one fix is enough. One check at the entry point can be bypassed by another code path, by a refactor, or by a mock. A short list of layers, from the outside in:

| Layer | Purpose | Example |
|---|---|---|
| Entry | Reject plainly invalid input at the boundary | An empty, missing or non-folder path is refused with a clear message |
| Business | Make sure the value makes sense for this operation | The workspace code requires a non-empty project folder |
| Environment | Stop a dangerous operation in a context where it must not run | In tests, refuse to create repositories outside the temporary folder |
| Evidence | Leave enough information to diagnose if the other layers fail | Log the folder, current folder and stack before the dangerous call |

How much to add:

- **Add layers** when the bad value could arrive by different paths, when tests use mocks that skip the first check, when the harm is data loss or a write to the wrong place, or when different platforms need different guards.
- **Do not add layers** for a plain logic error with one path. A second check that duplicates the first only adds code to read and maintain.
- **Test each layer** by trying to get past the one before it.

The smallest-change rule and this rule agree: one fix at the source first; extra guards only where the failure would be hard to see or costly.

## Compare the two paths

When the bad value is only bad in one path, find a path where it is right and compare the two step by step. The first difference is a candidate cause. Write it as a prediction ("if this difference is the cause, making it the same removes the bug") and run the probe.

## Waiting on a condition

If the failure is a race and your first idea is a longer sleep, stop. Wait for the thing you actually need (an event, a state, a file, a count) with a timeout and a clear error message. The details are in the `test-code` skill under flaky tests.
