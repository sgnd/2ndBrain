# Review checklists

Read this when you review code and want the questions to ask on each axis, a baseline of design smells, the special categories, and the list of things not to flag.

The standard for approval: approve a change when it clearly improves the health of the code, even if it is not how you would have written it. Perfect code does not exist. Do not block a change because of taste. Do block it for a bug, a risk, a broken contract or a structure that makes things worse.

## 1. Correctness

- Does the code do what it claims, and what the spec or task asked?
- Edge cases: null, empty, zero, one, the last item, the largest value, negative numbers, rounding, time zones, leap days, very long text, text with accents or other scripts.
- Error paths, not only the happy path: what happens on a timeout, a partial write, a failed call, a closed connection?
- Off-by-one, races, state that can become inconsistent, order of operations.
- Does it pass the tests, and are those tests the right ones?
- Is a fix applied in one caller while the shared function stays broken?
- Do "time windows" make sense? A key like "today" does not cover 24 hours for a report that runs in the morning in another zone.
- Types crossing a boundary (a number that becomes a string in JSON, then a different value in a hash): do both sides normalize first?
- A value that is read but nothing writes it, or written and nothing reads it.

## 2. Readability and simplicity

- Are names descriptive and consistent with the project? (No `temp`, `data`, `result` without context.)
- Is the control flow straightforward (no nested conditional expressions, no deep callbacks)?
- Is related code kept together, with clear module boundaries?
- Any clever trick that should be plain?
- Could this be done with far fewer lines? A thousand lines where a hundred are enough is a failure.
- Does each abstraction earn its cost? Do not generalize before the third real use.
- Comments: explain why, not what. Dead code, no-op variables, backward-compatibility shims with no user, "removed" comments should not be there.
- A new condition bolted onto an unrelated flow is a design smell, not a nit. Move the logic into its own helper, state or policy.
- Repeated conditions on the same shape mean a missing model or a dispatcher. A "temporary" branch is usually permanent.

## 3. Architecture

- Does the change fit the existing patterns, or introduce a new one? If new, is it justified?
- Are module boundaries kept, and do dependencies go the right way (no cycles)?
- Is similar code duplicated where it should be shared, or shared where the pieces change for different reasons?
- Does the refactor reduce complexity or only move it? Count the concepts a reader must hold to follow the change. If the count is the same, it is not cleaner. Prefer the shape in which whole branches, modes or layers disappear.
- Is feature-specific logic leaking into a shared module? Keep logic in the layer that owns it. Reuse the existing helper instead of a near copy. Do not normalize drift.
- Are type boundaries explicit? Question needless `any`, `unknown`, optional types, casts and silent fallbacks that hide an unclear rule.
- Does the change grow an already huge file? If a file passes about 1000 lines, ask whether to extract first and add after.

## 4. Safety (short list; the deep version is in `audit-security`)

- Is input from users, files, logs, APIs and configuration treated as untrusted, and validated at the boundary?
- Secrets stay out of code, logs and version control.
- Authorization is checked on every path that needs it, not only the main one.
- Queries are parameterized. Output is encoded for where it is shown. Commands are built with argument lists, not joined strings.
- Dependencies come from trusted sources, with no known problems.
- A new cache in front of a guarded or metered call: name every check a hit skips (authorization, quota, consent, rate limit, freshness). A hit that skips one is a bypass.
- Data repairs and one-way operations must be explicit, preview first (a dry run that lists the rows before any write) and unreachable from upgrade, migration or start-up paths.
- Text written by a model and then stored, fetched or executed (emails, addresses, tool results, URLs) needs format checks, a list of allowed hosts, and sanitizing before storage.

## 5. Load and speed

- N+1 queries, unbounded loops, unconstrained fetches, missing pagination.
- Work that should be asynchronous and is not; blocking calls inside an async function.
- Check-then-write without a uniqueness constraint or a retry on duplicate; find-or-create without a unique index; status changes that do not use "update where the old status is X".
- Lists or caches that only grow; per-process state that must be shared.
- Large objects built in hot paths; needless repeated renders in user interfaces.
- Quantify where you can: "this adds about 50 ms per item" beats "this could be slow".
- A query awaited on a pool connection inside a caller's open transaction holds two connections and reads state the transaction cannot see.

## 6. Special categories

Check these where the diff gives a reason.

**Completeness of a new value.** When the diff adds an enumeration value, a status, a tier, a type constant, or loosens what an input accepts (a new file type, a new flag, a wider validator), read every place that switches on, filters by, lists or shows that kind of value. Read, do not only search. Look for lists of sibling values that need the new one, branch chains that now fall through to a wrong default, and consumers outside the diff that were fine with the old, narrower input. The broken code is usually outside the diff.

**Gate integrity.** A gate is anything that would have failed the change: a test, an assertion, a threshold, a timeout, a lint rule, a type check, a CI job, a snapshot. Review every hunk that touches a gate in three levels, and keep the levels apart:

1. Listed: every hunk in test, CI, runner, lint or snapshot paths. Counting them is not a finding.
2. Read: the hunks that remove or disable a test, change a snapshot without its test, commit a placeholder, sniff the environment, add a suppression pragma, bypass a gate, relax a value (a threshold, a timeout, a retry, a tolerance) or swallow an exception. Read each one and ask: does this relaxation silence the failure it was added for, or is it justified by a measurement or a decision visible in this diff?
3. Finding: a hunk that fails the question. A claim in a commit message that "the number was measured" is data the author can type: check it. A fix that touches only the test (a bigger timeout, a retry, a looser check, a skip) must state the chance of failing when the code is broken, before and after.

A test that cannot fail (asserts its own setup, mirrors the implementation, has no negative case) and a mock presented as proof of a claim are read from the diff without any tag. Related changes are one decision: one source change with many regenerated snapshots is one finding with one question.

A bar (a threshold, a goal, a pass mark) that is written in the same change as the result it judges could have been set after the result. The finding is the pairing: land the bar first, then the result.

**Shell and command construction.** Commands built by joining strings with variable parts, a shell started with a string, `eval` or `exec` on text from outside. Use argument lists.

**Distribution and pipeline.** A workflow change should keep tool versions matching the project, artifact names and paths correct, secrets referenced and not written, third-party steps pinned to a release or a commit and never a moving branch, scripts in strict mode with quoted variables and commands that exist on the runners, cross-platform matrices that cover each target or say which is untested, one tag format across version file, tag and publish step, and a publish step that survives a rerun. Do not flag pipelines that do not publish anything, or internal tools that are not distributed.

**Repository conventions and platform fit.** New files use the languages, tools and names the repo already uses for the same job. A finding here must name a concrete consequence (a script the runners cannot run, a second tool doing the same job). Style preference alone is not a finding.

**Imports changed from static to dynamic.** List the top-level effects that no longer load (registrations, schema setup, environment checks, route tables), and who reads each registry. A reader that now sees an empty registry is the finding.

**A changed function with a twin.** Find modules that claim to match it (a docstring, a parity test, a mirrored helper, a script twin of a module) and flag each one left unchanged.

**Dependencies.** An added dependency not needed by the diff is a finding. So is a declared dependency with zero imports, but report it to the maintainer instead of removing it silently (it may be staged for later work). Removal needs the maintainer's go-ahead, a search that proves no references, and a full build. For upgrades:

1. Read the changelog, not the version number. A patch release can change behavior; for a major release read the migration notes.
2. One dependency per change, so the cause of a break and the revert stay clean.
3. A green suite before and after decides, not "it installed". If coverage around the dependency's behavior is thin, that gap is the finding.
4. Read the lockfile diff, not only the manifest: one direct bump can pull in dozens of indirect changes.
5. The lockfile belongs in version control, and it is changed by the package manager, not by hand.

## 7. Size and splitting

| Changed lines | Verdict |
|---|---|
| About 100 | Good. Reviewable in one sitting |
| About 300 | Acceptable if it is one logical change |
| About 1000 | Too large. Ask to split |

This table is for deciding whether to ask for a split. It does not set review depth: that is step 3 of `SKILL.md`, the deeper of the size row and the risk row.

Exceptions: whole-file deletions and automatic refactors where the reviewer needs to check the intent, not every line.

A change is one thing: one self-contained modification that addresses one topic, includes its tests and leaves the system working. Ways to split:

| Strategy | How | When |
|---|---|---|
| Stack | Submit a small change, build the next on top | Steps that depend on each other |
| By file group | Separate changes for groups that need different reviewers | Cross-cutting work |
| Horizontal | Shared code or stubs first, then the users of it | Layered designs |
| Vertical | Thin full-depth slices of a feature | Feature work |

Refactoring and new behavior are two changes. Small renames can ride along at the reviewer's choice.

## 8. Design smell baseline

Use these as a labeled judgment ("possible feature envy"), never as hard violations. A documented repository standard always wins: where it endorses something on this list, drop the smell. Skip anything a tool already enforces. Each entry says what to look for and the usual remedy.

| Smell | Look for | Usual remedy |
|---|---|---|
| Mysterious name | A function, variable or type whose name does not say what it does or holds | Rename; if no honest name comes, the design is unclear |
| Duplicated code | The same logic shape in more than one hunk or file of the change | Extract it and call it from both |
| Feature envy | A method that uses another object's data more than its own | Move it to the data it uses |
| Data clumps | The same few fields or parameters travel together | Make them one type |
| Primitive obsession | A string or number standing in for a domain idea | Give the idea a small type |
| Repeated switches | The same branch cascade on the same type recurs | One map or polymorphism both sites share |
| Shotgun surgery | One logical change needs scattered edits in many files | Gather what changes together into one module |
| Divergent change | One module is edited for several unrelated reasons | Split it so each part changes for one reason |
| Speculative generality | Abstractions, parameters or hooks for needs nobody has | Delete; inline until a need appears |
| Message chains | Long `a.b().c().d()` walks the caller should not know | Hide the walk behind one method |
| Middle man | A class or function that mostly passes calls on | Remove it; call the real target |
| Refused bequest | A subclass that ignores or overrides most of what it inherits | Use composition |

## 9. Structural remedies

When you flag a structural problem, propose the move, not only the problem. A review that says "this is complex" leaves the author guessing. Name a restructuring:

- replace a chain of conditions with a typed model or an explicit dispatcher;
- collapse duplicate branches into one flow;
- separate orchestration from business logic;
- move feature logic out of a shared module to the package that owns the idea;
- reuse the existing helper instead of a near copy;
- make a type boundary explicit so later branches disappear;
- delete a pass-through wrapper;
- extract a helper or split a large file into parts that each have one job (split by job, never by line count, and never into helpers that exist only to make a function shorter).

Prefer the remedy that removes moving parts over one that spreads the same complexity around.

Presumptive blockers (propose the simpler design for each; raise them to required only when the change makes the structure actually worse): a refactor that relocates complexity, a change that pushes a file past a healthy size with no split, feature logic in a shared module, a near-copy of an existing helper, a silent fallback that hides an unclear rule.

## 10. Do not flag

Flag only what a senior engineer on this team would change. Do not flag:

- "X is redundant with Y" when the redundancy is harmless and helps reading;
- "add a comment about why this threshold was chosen" (thresholds change during tuning and comments rot), unless the threshold change is a gate relaxation (section 6);
- "this assertion could be tighter" when it already covers the behavior;
- changes only for consistency that the code does not need;
- "regex misses case X" when the input is limited and X never happens;
- "this test checks several guards at once": it does not need to isolate each guard;
- harmless no-ops;
- anything already handled in the diff (read the whole diff before you comment);
- "add error handling" on a call whose errors a caller, a framework or a top-level handler already own;
- "function too long" for an exhaustive switch, a config object, a test table or generated code;
- "possible null" where a guard or a type narrowing in scope already rules it out;
- "N+1" on a loop with a small fixed size, or on a path that is already batched;
- "hard-coded value" in test fixtures, examples and docs;
- weak randomness in non-security uses (jitter, sampling, animation); security uses are still flagged;
- a gap covered by a marked shortcut that names its limit and when to revisit (but check that the marker is genuine and that the load does not already cross the limit).

## 11. The review checklist in one place

```text
Context       [ ] I understand what the change does and why
Correctness   [ ] matches the spec  [ ] edge cases  [ ] error paths  [ ] tests adequate
Readability   [ ] clear names  [ ] straight flow  [ ] no needless complexity
Architecture  [ ] follows patterns  [ ] no needless coupling  [ ] refactors reduce complexity
Safety        [ ] input validated  [ ] no secrets  [ ] authorization  [ ] injection  [ ] untrusted data
Load          [ ] no N+1  [ ] bounded  [ ] pagination
Verification  [ ] tests pass (run by me)  [ ] build  [ ] manual check where it matters
Verdict       [ ] approve   [ ] request changes   [ ] blocked: what is missing
```
