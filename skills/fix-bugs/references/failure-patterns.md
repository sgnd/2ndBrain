# Recurring failure patterns

Adapted from tw93/waza `hunt` (`references/failure-patterns.md`, MIT, Copyright (c) 2026 Tw93, pin b944ba7b815f); changed by us: regrouped, reworded, product-specific entries left out, entries added. See `SOURCES.md`.

Read this when a first fix did not hold, when a class of bug keeps coming back, or when the symptom looks like state or environment rather than syntax. Each entry has the signals that suggest it and the checks that confirm or kill it. Treat an entry as a hypothesis to test, not a diagnosis.

## State and caching

**Stale tool or verifier cache**
- Signals: the verifier names deleted temporary folders, old generated files or paths outside the repository; a clean checkout changes the path in the message but not the verdict.
- Checks: confirm the reported path exists. Clear the cache only after proving the path is stale. Run the same verifier again from the repository root.

**Generated output behind its source**
- Signals: the source changed, but a bundle, binary, catalog, archive or checksum still shows the old behavior.
- Checks: find the rule that turns source into output. Confirm the build watches the source path. Look inside the generated artifact, not at the source diff. Regenerate in the same change.

**Old persisted data after an algorithm change**
- Signals: the code is new and the output is still wrong; the reader may be reading a cache, snapshot or stored result written by the old code.
- Checks: confirm the runtime is not reading stale stored data before you re-diagnose. A change to data that is generated and then stored must invalidate or version the old copy in the same change.

**Rebuild of a value drops a field**
- Signals: the data is right at the source and on the wire, but a later view sees it empty; the field has a default, so the constructor compiles without it; only the path that rebuilds the value shows the bug.
- Checks: find every place that builds this type and confirm each passes the field. Prefer a helper that copies and changes one field over a fresh construction. Test the rebuild path.

**State not reapplied after a toggle**
- Signals: broken after switching theme, mode or locale; fine after restart.
- Checks: trace the toggle's recompute or invalidation path before you adjust individual styles or values.

## Guards and checks

**Guard that outlives or misses a path**
- Signals: a permission or state check looks right, but a delayed callback, a relaunch or a second entry point gets around it.
- Checks: trace where the guard is created, kept, invalidated, and every other way in (cold start, warm start, file open, deep link, retry). Keep a guard that must survive a restart in stored state, not in a transient flag.

**Guard with several causes, fixed for one**
- Signals: you fixed the one cause that reproduced, shipped, and the same gate blocked the next person for a different reason.
- Checks: list every branch that can refuse. Give each a distinct code, a one-line reason and a next step.

**Recovery that depends on what it restores**
- Signals: a repair or reinstall path hits the same dead end every time; the repair has existed for a long time but nothing shows it ever worked.
- Checks: read the repair's own precondition and ask if it is true in the broken state. Check that every absolute tool path in the repair command exists on the platform (a wrong path makes the command chain stop quietly). Assert the end state (service registered, file exists), not the text of the command.

**One-probe existence check**
- Signals: "is it installed or running or registered?" is wrong for some people, and the wrong answer triggers something destructive or visible.
- Checks: list every legitimate way the thing can exist and confirm the probe sees all of them. Tell "probe timed out" apart from "absent". When the verdict allows deleting, a false "absent" destroys data, so require a second source before the destructive step.

**Denied read returns a plausible value**
- Signals: a metric is right for your own processes or files and zero or stale for ones owned by someone else; no error is logged.
- Checks: run the call across owned and not-owned subjects and count the successes in each group. Check whether the fallback value means the same thing as the main one.

## Time, size and timing

**Timer tuned to the fast path**
- Signals: a healthy operation is reported stuck or failed; reports come from slow links, cold caches, network drives or large inputs; a retry fails at the same elapsed time.
- Checks: for each timeout, name the slowest healthy case and confirm the value clears it with margin. Replace "no output for N seconds" with a real liveness signal (a growing file, a byte counter, a heartbeat). Take a detector threshold from the incident that motivated it, and check it against healthy cases so it does not fire on everything.

**Output larger than the pipe**
- Signals: a child process hangs only on large output; small fixtures pass; the parent waits for exit before reading.
- Checks: read standard output and error while the child runs, or redirect them. Test with output larger than a pipe buffer.

**Interrupt reported as success**
- Signals: cancel, timeout or a termination signal is reported as success or as a normal business failure; leftover temporary files or locks make a retry look complete.
- Checks: classify an interrupted run separately. Assert temporary files and locks are cleaned after it. Test a retry after a partial write.

**Concurrent runs collide**
- Signals: cleanup removes the wrong file, a half-written output is read, two runs at once fail.
- Checks: use unique temporary folders or an atomic rename. Scope cleanup to what this run created. Run two at the same time in a test.

## Text, locale and decoding

**Locale-dependent output of a child process**
- Signals: numbers parse for the author and come out zero or truncated elsewhere; a size, percentage or duration is right in one region and wrong in another; a parser was already patched once for a different field.
- Checks: fix the locale at the place the process is started (a fixed neutral locale for every process whose output is parsed) instead of patching each parser. Treat translated output as a format change: order, units and labels can all move.

**One bad byte drops the whole buffer**
- Signals: a parser returns nothing for one person; they have an accented device name or a non-ASCII filename; every row is gone, not one.
- Checks: find every strict decode of bytes from a child process, a device or the file system. Decode leniently when the bytes are a report to read; keep strict decoding where the bytes are a signature or checksum, and fail closed there. Check what an empty result means downstream (a safety check that reads "nothing running" from an empty list fails open).

**Display text compared as identity**
- Signals: a comparison based on text shown to people never settles (a permanent "update available", a diff that always changes); the two sides format the same value differently.
- Checks: find the machine identity (build number, content hash, id) and compare that. Fix every place that repeats the comparison.

**Key variant missed in a tally**
- Signals: a count or breakdown is short; the missing items share a trait (a derived path, a prefixed name, a localized string).
- Checks: before adding a category, list every place that writes that kind of key and the real variants. Match by prefix or an explicit list, and add a fixture row for each variant.

## Interfaces and tooling

**Effect larger than the preview**
- Signals: a dry run or count came from one rule, the real operation changes a broader set.
- Checks: derive the preview and the action from the same source. Compare the planned list with what the executor receives in a test. Report completed and skipped items exactly on partial failure.

**Installed command differs from source**
- Signals: running from source works; the installed command, a wrapper, a shim or a completion script runs old code or a different binary.
- Checks: look inside the built package (interpreter line, executable bit, wrapper target). Reproduce through a temporary prefix or the package manager. Check the order of folders on the search path.

**Hang on input**
- Signals: CI stalls, a spinner never finishes, a subprocess reads from the script body, a prompt appears in non-interactive mode.
- Checks: run with input closed, and with and without a terminal. Put guards around real prompts and system changes in tests.

**Stream contract broken**
- Signals: automation fails after a change to logs, progress output, JSON shape, which stream is used, or exit codes.
- Checks: test exit code, standard output and standard error separately. Keep human messages off standard output in machine-readable modes. Parse JSON output in tests.

**Path, working folder or link escape**
- Signals: an operation meant for one folder touches a neighbor, follows a link, or behaves differently from another working folder.
- Checks: resolve and compare real paths before writing or deleting. Reject paths outside the allowed root after links are resolved. Reproduce from a different working folder and through every entry point that supplies paths.

**Cold first sample**
- Signals: a tool run with a sample count returns a block of zeros and then real data.
- Checks: read the tool's documentation for first-sample behavior, use the last sample, and confirm with one more sample.

**Capability that the surface never had**
- Signals: you patched a feature that depends on a capability (permission, entitlement, hardware) on a surface that does not offer it (simulator, sandbox, restricted account).
- Checks: confirm the surface supports the capability before writing a fix. If not, say so and stop: no source change makes it appear.

## Layout and look

**Magic number tuned three times**
- Signal: a spacing, size or threshold has been changed three times and still looks wrong.
- Check: the cause is structural. Replace the loose numbers with one named constant and find the missing constraint.

**Wrong copy patched**
- Signal: the change has no effect because the surface exists twice.
- Check: trace the path backward from what is on screen to the instance that renders it.

**Paint problems**
- Signal: wrong stacking, clipping or layer order.
- Check: inspect layers and stacking contexts in the browser's tools before adding logging; logs cannot show what the compositor does.
