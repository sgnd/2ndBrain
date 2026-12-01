License of this file: CC BY-SA 4.0
Author: Trail of Bits. Source: https://github.com/trailofbits/skills (commit 149d7b21f406). License: https://creativecommons.org/licenses/by-sa/4.0/

# Variant hunting

This file is adapted from the Trail of Bits "skills" repository at the commit above: the `variant-analysis` skill and its `root-cause.md`, `searching.md`, `triage.md` and `reporting.md` references. Changes: shortened, the parallel workflow command removed, pointers to other plugins removed, the severity rule for unreachable variants aligned with the `audit-security` skill (see "Unreachable today"), a Go example added. You may share and adapt this file under the same license, with credit to Trail of Bits and to this project. The rest of the `audit-security` skill is under MIT except the files that say otherwise.

Find the other instances of a bug you already found. One root cause usually has several instances, and they are rarely in the module where the first one was.

Use it right after a real finding, or when someone asks "are there others like this?" Do not use it for first discovery with no bug in hand.

## Why variants exist

- The same developer makes the same mistake again.
- Copy and paste spreads boilerplate and its bugs.
- A complex API is misunderstood the same way at every call site.
- Framework idioms produce predictable shapes.
- A fix was applied in one place and missed elsewhere.

Knowing why predicts where: a copy-paste bug clusters in sibling files; an API misuse appears at every call site of that API.

## Step 1: State the root cause

Answer four questions: what operation is dangerous, what data makes it dangerous, what protection is missing, what context enables it. Then write one sentence:

> This vulnerability exists because [untrusted data] reaches [dangerous operation] without [required protection].

For logic bugs without a data flow, state the broken invariant: "this function must return false for unauthenticated callers, and it returns true when both IDs are null."

That sentence is the search pattern.

## Step 2: List the expansion axes

Before searching, list every direction a variant could take:

1. **Related identifiers:** if the bug involves `isAuthenticated`, also look at `isActive`, `isAdmin`, `isVerified`; if `userId`, also `ownerId`, `creatorId`, `authorId`. Confirm each name exists in the codebase before searching for it.
2. **Other shapes of the same logic error:** inverted conditions, a wrong default return (`return true` on the fall-through path), `or` where `and` was meant.
3. **Data-type edges:** null compared with null, empty string versus null, zero versus null, empty collections.
4. **Name and behaviour mismatches:** functions named `deny`, `restrict`, `block`, `check`, `validate` whose return value means the opposite of the name.

A good axis names concrete identifiers or constructs, does not overlap another axis, and exists in this codebase.

## Step 3: Match the known instance exactly

Write a search that matches only the known bug and confirm it hits. If it matches nothing, you have misunderstood the bug, and every broader search would be calibrated wrong.

## Step 4: Climb the abstraction ladder one step at a time

| Level | What changes | Typical matches | Noise |
|---|---|---|---|
| 0: exact | The literal code | 1 | none |
| 1: variables | Names become placeholders | 3 to 5 | low; finds copy-paste |
| 2: structure | The surrounding shape is generalised | 10 to 30 | medium |
| 3: semantics | Source-to-sink taint for the security property | 50 to 100+ | high; needs real triage |

Example, from a Go handler that builds SQL by concatenation:

```
Level 0:  rg -n 'db\.Query\("SELECT \* FROM users WHERE id=" \+ r\.URL\.Query\(\)\.Get\("id"\)'
Level 1:  any  $DB.Query("..." + $X)
Level 2:  any  $Q := "..." + $X  followed later by  $DB.Query($Q) / QueryRow / Exec
Level 3:  taint from r.URL.Query(), r.FormValue(), json.Decode into structs  ->  Query, QueryRow, Exec, Prepare
```

Rules:

- Change one element per step, run the search, read every new match, then decide to continue or revert. Jumping straight to level 3 gives a pile of results with no way to tell which abstraction brought the noise.
- Abstract a name only if other names can carry the same bug; abstract a literal only if any value triggers it; add taint tracking only when presence of the pattern is not enough evidence.
- Search from the repository root, never only the directory of the first bug. Narrow scope is the most common reason a hunt finds nothing.
- Stop climbing when more than about half the matches are noise. Revert and try a different abstraction instead of pushing further.

Tools: a text search for reconnaissance; a structural pattern tool for iteration; an interprocedural query tool for precision. Use what is already installed; ask before installing anything.

Acceptable noise by purpose:

| Purpose | Acceptable false-positive rate |
|---|---|
| A rule that blocks CI | under 5% |
| A warning to developers | under 20% |
| Audit triage | under 50% |
| Exploration | under 80% |

Filter noise as you go (test trees, already-sanitised forms, literal arguments, dead code), and note which abstraction produced it.

## Step 5: Triage each candidate

Argue against it. Read the surrounding function, its callers and the types involved, and look for what makes it safe: an earlier guard or middleware, a sanitiser or parameterised API, a type that excludes the dangerous value, a caller set that never passes attacker input. A candidate survives only if you looked for these and found none.

For each survivor establish: reachable from an external entry point, controllable by an attacker, and unprotected (the protection named in the root cause is really absent here). Reachable and controllable but protected differently: record as a ruled-out match, not a finding.

Edge cases that hide real variants:

- **Null equality:** if both sides of an ownership comparison can be null at once (an anonymous user and an orphaned record), the check passes for the wrong reason. Ask what each side can hold and who can make both null.
- **Name and behaviour mismatch:** a function documented as "returns true if access should be denied" that returns true when the user has the permission. Every caller is then suspect, even where the call site looks right.
- Anonymous callers, empty versus null, zero versus null, empty collections, values at the limits of the type.

Then verify each survivor with `verify-findings.md` before it is reported.

### Unreachable today

Code that nothing reaches today but that lacks the protection is still unprotected. Do not drop it and do not call it dead. Report it in the variants section as "unprotected, not reachable today", with what would make it reachable (a new caller, a route, a config change). Under the finding rule of `../SKILL.md` it is a hardening note until a path exists; the source of this file treats it as a lower-severity finding instead. We keep the finding rule so severities stay comparable, and keep the entry so nothing is lost.

## Step 6: Report

- The root cause statement and the expansion axes.
- Confirmed variants with location, trace, severity and confidence (separately).
- Ruled-out matches grouped by the reason they are safe. These let the next person refine the pattern instead of re-triaging.
- The patterns tried, including the ones that failed or were too noisy.
- A proposed CI rule at the level of abstraction with acceptable noise for CI, so the pattern cannot return unnoticed.

## Why hunts fail

1. Searching only the module of the first bug.
2. A pattern so specific it misses the family.
3. Chasing one manifestation of the root cause.
4. Testing only the happy path, never null, empty and boundary values.
5. Generalising several elements at once.
