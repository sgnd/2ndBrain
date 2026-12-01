# Lean code and simplification

Read this when you look for code that should not exist, when a review asks for a simplification, or when you are asked to simplify.

Lean is the last axis of a review, but it still matters: every extra line must be read, tested and fixed later. The aim is fewer concepts and fewer obligations for the next reader, not fewer lines. Fewer lines is a supporting sign.

## 1. The lean findings in a review

For each new file, option, fallback, layer or abstraction in the change ask: would the change still hold with it removed? Report each one that would. Kinds of lean finding:

| Kind | What it is | Example |
|---|---|---|
| Delete | Dead code, unused options, speculative features | A flag nothing sets |
| Reuse | The repository already has this; name the path | A second date helper |
| Standard or native | The standard library or the platform already does it | A dependency for a few lines |
| Not needed yet | An abstraction with one implementation; config nobody sets; a wrapper that only passes calls on | An interface with a single class behind it |
| Merge | Near copies that must change together | Two functions that differ by one constant |
| Split | One function doing several unrelated jobs, so it is hard to read or test | A request handler that parses, calculates and writes |

Split by job, never by line count, and never into helpers that exist only to make a function shorter.

Rules:

- Before you call code unused, search the whole tree for it, including tests, fixtures, configuration, and references built from strings.
- For a new public setting, flag, environment variable or command, ask who will change it and why one good default could not serve all users. Without evidence of two kinds of users, treat the knob as drift and fix the default.
- Propose the smallest fix; prefer fixes that delete code. Do not propose layers, frameworks or configuration that the problem does not need.
- Count it: "Lean: about -40 lines, -1 dependency possible."
- No taste. A lean finding needs a reason in terms of obligations ("this adds a second place that must change with the first"), not "I like it shorter".
- Lean findings on planned work or on parts the project has said it keeps on purpose, or on features on the plan are reported, never acted on. Decisions to remove such things belong to whoever owns the plan.

## 2. Shortcuts with a stated limit

A deliberate shortcut is allowed when it names its limit and when to revisit. A fixed comment form makes them searchable:

```text
shortcut: <the limit>, <when to upgrade>
```

Example: `shortcut: reads the whole file into memory, upgrade when files pass 50 MB.`

In a review:

- A shortcut marked this way is a decision, not a finding, unless the real load already crosses its limit.
- A marker with no limit or no trigger to revisit is a finding of its own, because those are the ones that rot.
- A "ledger" of deferred work is one search for the marker. Group the hits by file with the limit and the trigger, flag the ones with no trigger, and count them. Use the same single marker spelling across the project; do not add a second spelling.
- Do not let anyone fake a marker to pass a review. Check that the limit is true and the trigger is reachable.

## 3. Simplifying a change or a module

Use this when the work is to simplify, or when a review asks for it.

### Five principles

1. **Preserve behavior exactly.** Same output for every input, same errors, same side effects and order, existing tests pass without modification. If you are not sure a simplification keeps behavior, do not make it. A simplification that needs a test changed probably changed behavior.
2. **Follow the project.** Match the neighboring code: names, error handling, imports, structure. Imposing outside preferences is churn.
3. **Prefer clarity over cleverness.** Explicit code beats compact code when the compact version makes the reader stop and decode. A chain of nested conditional expressions is clearer as a few `if` lines or a lookup; a chained reduce with inline logic is clearer as a loop with a named step.
4. **Keep balance.** Over-simplification is a failure too: inlining a helper that gave an idea a name, merging unrelated logic into one function, removing an abstraction that exists for testing or for a real extension, optimizing for line count.
5. **Stay in scope.** Simplify recently changed code. Do not make drive-by refactors of unrelated code unless asked. They add noise to the diff and risk regressions.

### Before you touch anything (the fence)

If you see a fence across a road and do not know why it is there, find out before you tear it down. Ask:

- What is this code responsible for? What calls it, and what does it call?
- What edge cases and error paths does it handle? Which tests define its behavior?
- Why might it have been written this way: speed, a platform limit, history? Read the log and blame of the lines.

If you cannot answer, you are not ready to simplify.

### Signals worth acting on

| Pattern | Signal | Simplification |
|---|---|---|
| Deep nesting (3 or more levels) | Hard to follow | Guard clauses, extracted conditions |
| Very long function (about 50 lines or more) | Several responsibilities | Split into functions with honest names |
| Nested conditional expressions | Needs a mental stack | `if` chains, a switch, a lookup table |
| Boolean flag parameters | `do(true, false, true)` | Options or separate functions |
| Same check in several places | Repeated conditions | A named predicate |
| Generic names | `data`, `result`, `tmp` | Names that say what they hold |
| Abbreviations | `usr`, `cfg` | Full words, unless the abbreviation is universal |
| A name that lies | `get` that also changes state | Rename |
| Comments that say what | `// add one` above `n++` | Delete |
| Comments that say why | `// retry: the API is flaky under load` | Keep |
| Duplicated logic (5 or more lines) | Copies | Extract, if the copies change for the same reason |
| Wrapper that adds nothing | Pass-through | Inline it |
| Pattern with one case | A factory with one product | The direct approach |

### Process

1. One simplification at a time.
2. Run the tests after each one. Pass: keep it and go on. Fail: undo it and rethink.
3. Do not batch several untested changes. If something breaks you must know which one did.
4. Submit refactoring separately from feature or bug-fix changes.
5. If a refactor would touch more than about 500 lines, use automation (a code-modifying script that you review, or the editor's refactoring tool) rather than doing it by hand.
6. At the end compare before and after: is it easier to understand? Is the diff clean? Would a teammate approve it? If it is harder to understand, revert. Not every attempt succeeds.

Red flags: tests had to change; the "simplified" code is longer and harder; names were changed to your taste; error handling was removed "for cleanliness"; code you do not understand was simplified; one large unreviewable commit.

## 4. Simplifying a whole area with proof

Use this when the work is a simplification audit (find what can go) rather than polishing one change. There are two modes:

- **Survey:** read-only. Return ranked evidence.
- **Change:** prove each cut, implement it within what was authorized, validate.

Deleting something that is reachable (a capability, a supported interface, a stored form, a compatibility path) is a product decision. Describe the consequence and get a decision unless one was already given.

### Establish the contract

1. Read the project's instructions, architecture notes and decision records, manifests, test guidance and generated-file rules.
2. Check the version-control state and keep other people's work. Identify vendored, generated, migration, fixture and public-package areas before you classify them.
3. Trace the running path from entry points through configuration, registration, dispatch, storage, processes and boundaries. Note the contracts that are public, dynamic, stored, generated or kept for compatibility.
4. In change mode, find the real checks and take a baseline. A failing baseline limits what the final checks can prove.

Always protect: authorization, validation at trust boundaries, security isolation, accessibility basics, prevention of data loss, compatibility of stored formats, and cleanup that establishes quiet. Changing these is its own explicitly authorized goal, never a side effect of simplifying.

### Look for burdens

- **Dormant contract:** an export, hook, event, option or command that nothing in production uses.
- **Split truth:** several states, caches or formats that encode one fact and must be kept in sync.
- **Ownerless flexibility:** a strategy, fallback, flag or extension point nobody owns.
- **Relay layer:** a wrapper, package or route that forwards without reducing coupling.
- **Parallel state machine:** flags, queues and callbacks describing one transition.
- **Boundary theater:** validation or copying on a trusted internal hand-off, where there is no real trust boundary. (Defense on a real boundary stays.)
- **Local infrastructure:** custom parsing, retry or scheduling that the platform or an installed dependency already provides.
- **Support drag:** tests, examples or docs that are the only reason an unused thing stays.
- **Feature fossil:** a removed feature whose schema, config, tests or compatibility code remain.

Do not equate similar-looking code with duplication. Independent implementations may protect different owners or different contracts.

### Evidence ladder

1. Smell: complexity is visible.
2. Static lead: a search or an analyzer reports little or no use.
3. Consumer map: every hit is classified and callers and callees have been read.
4. Contract proof: dynamic loading, outside use, stored data, compatibility, ownership and history are settled.
5. Behavior proof: a decisive check and a way back show what would reveal a wrong cut.

Smells and static leads are not authority to delete. A high-confidence cut needs steps 4 and 5.

Classify every hit of a search instead of counting it: runtime (shipped code, configuration, migrations, loaders, scripts), support (tests, docs, comments, snapshots) and uncertain (public exports, plug-in registration, reflection, string dispatch, generated code, outside consumers).

### Proof record per candidate

```text
Candidate:      the exact contract, representation or layer to remove or merge
Burden:         the concepts, syncing or testing it costs
Reachability:   production, non-production, dynamic, outside and stored consumers
Rationale:      why it exists, and whether that reason still holds
Cut:            declarations, code, branches, artifacts, docs, dependencies affected
Consequence:    the capability or compatibility given up
Confidence/risk: strength of the evidence, size of the impact, how reversible
Proof:          the smallest check that would expose a wrong cut
Net effect:     concepts removed minus any replacement or migration machinery added
```

Keep or downgrade the candidate when a real consumer exists, dynamic reach is unresolved, a current decision owns the design, the change only moves complexity, the result is out of scope, or the available check cannot tell success from accidental breakage. Rank confidence separately from benefit: a high-value guess does not outrank a smaller proved cut. "No safe candidate" is a valid result.

### Change mode

- Prefer one high-confidence ownership boundary per batch.
- Remove the obligation completely: public declaration, registration and dispatch, implementations and state, imports and exports, migrations, fixtures, examples, docs, configuration, tests of the retired behavior and tests of the surviving contract, and the dependencies and scripts that are no longer needed.
- Delete compatibility glue when no compatibility obligation exists. Where one exists, keep it, or provide an explicit migration with an end date. Do not replace two representations with a new layer that syncs them.
- Stored data is different from code: do not remove a migration for old stored data until every place that has such data has been migrated.
- Verify in widening rings: search for what was removed; run the decisive check; re-run the analyzer that produced the lead; the package's own gates; the broader suite if the scope justifies it; compare public output, stored form and behavior; audit the diff (every file, white space, generated files, lockfiles). Report each ring separately.
- If a check fails after the change, compare with the baseline and decide: older failure, incomplete change, or load-bearing candidate. Repair the batch or undo it. Do not weaken the check to make the deletion pass.
- Simplifying is not a request to commit, push, publish or deploy, so do none of these unasked. If the person asked for exactly one of them, do that one after the checks above and say in one line what you are about to do.

Receipt of a change:

```text
Scope:        the ownership boundary changed
Baseline:     the commands and the failures that were already there
Retired:      the contract, state, layer or dependency removed
Artifacts:    files and generated outputs changed
Net effect:   concepts, files, lines, dependencies removed minus what was added
Behavior:     what stays, and what changed on purpose
Verification: exact commands and results
Residual risk: untested boundaries, outside uncertainty
Kept:         high-value candidates not cut, and why
Undo:         the files or commit range to reverse and any data to restore
```

### Boundaries and lifecycles

For validators, copies, retries, rollbacks and cleanup, find the real boundary first: where the value comes from, who owns it now, who gets it next, who may change it. Defense on an owned boundary (untrusted input, configuration, queues, storage, networks, plug-ins, workers, subprocesses) stays. Defense on a borrowed hand-off inside one component may go.

For flags, promises, queues and callbacks that look redundant, map each to its owner, the transition it stands for, the race it prevents and the cleanup it completes. Two mechanisms are redundant only when they stand for the same transition for the same owner and guard the same failure window. For asynchronous cleanup, "done" means no owned task can publish, change stored state, hold a resource or call back after the end point.

### Decision records

If a cut invalidates a decision record, update the record's current owner and links. Move the lasting reasons of a fully displaced record to the record that now owns the decision (alternatives, consequences, what was given up, when to bring it back). Keep a record when it still guards against a mistake. Do not turn a code audit into a documentation purge.
