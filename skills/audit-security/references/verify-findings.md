License of this file: CC BY-SA 4.0
Author: Trail of Bits (Part 3 is adapted by Trail of Bits from William Woodruff's "Brocards for vulnerability triage"). Source: https://github.com/trailofbits/skills (commit 149d7b21f406). License: https://creativecommons.org/licenses/by-sa/4.0/

# Verifying findings

This file is adapted from the Trail of Bits "skills" repository at the commit above: the `fp-check` skill and its `standard-verification.md`, `gate-reviews.md`, `false-positive-patterns.md` and `bug-class-verification.md`, and the `vulnerability-triage-brocards` skill. The brocards in Part 3 are themselves adapted by Trail of Bits from William Woodruff's "Brocards for vulnerability triage" (2026). Changes: merged into one guide, shortened, task-tracking and agent orchestration removed, the deep-verification path folded into the standard one, client- and firm-specific lines removed, verdicts aligned with the confirmed / needs-validation / rejected states of the `audit-security` skill. You may share and adapt this file under the same license, with credit to Trail of Bits, William Woodruff and this project. The rest of the `audit-security` skill is under MIT except the files that say otherwise.

Use Part 1 and Part 2 for a candidate you might report. Use Part 3 first for incoming reports (advisories, bug-bounty submissions, scanner or agent output) to dismiss the obvious non-issues cheaply.

## Rationalizations to reject

| Thought | Why it is wrong | Do instead |
|---|---|---|
| "Quick pass over the remaining bugs" | Each bug needs the full check | Verify the next one completely |
| "The pattern looks dangerous, so it is a vulnerability" | Recognising a pattern is not analysis | Trace the data flow first |
| "The code looks unsafe, no need to trace" | Upstream checks may make it unreachable | Trace from source to sink |
| "Similar code elsewhere was vulnerable" | Each place has its own callers and checks | Verify this instance on its own |
| "This is clearly critical" | Models are biased toward seeing bugs and overrating them | Argue against it and prove it |

## Part 1: The verification steps

### Step 0: Restate the claim

Before analysis, write the claim in your own words. If you cannot, ask the reporter. Many false positives collapse here.

- The exact vulnerability ("heap overflow in `parse_header()` when `content_length` exceeds 4096").
- The root cause ("no bounds check before the copy at line 142").
- The trigger ("a request with an oversized Content-Length").
- The claimed impact ("remote code execution").
- The threat model: what privilege the code runs with, whether it is sandboxed, what the attacker can already do.
- The bug class (Part 2 lists the extra checks per class).
- How the code is reached in normal use, who calls it and what they constrain, what protection layers surround it, and its recent history.

When many candidates arrive at once, do Step 0 for all of them first, then verify each, and at the end look for chains: findings that fail alone may combine.

### Step 1: Data flow

- Map the trust boundaries crossed between source and sink.
- List every validation and sanitisation step on the path.
- Read the API contracts involved; many APIs bound their own writes.
- Note environmental protections (compiler, runtime, OS, framework) that prevent exploitation entirely, not just make it harder.
- Do not analyse the line in isolation: earlier conditions may make the vulnerable state impossible.

If the path crosses three or more trust boundaries, involves callbacks or asynchronous control flow, or the validation chain is ambiguous, slow down: map each hop explicitly and, if you are an agent, hand it to a fresh reviewer as well.

### Step 2: Exploitability

- **Attacker control:** prove the attacker controls the data that reaches the vulnerable operation. Values set by trusted components (installation, internal config stores) are not attacker-controlled.
- **Bounds:** for integer and bounds issues, write the algebra: if the validation passes, does the bound hold? Show the case where it does not.
- **Races:** prove concurrent access is possible. Single-threaded initialisation and correctly synchronised code cannot race.

### Step 3: Impact

- Separate security impact (code execution, privilege gain, disclosure across a boundary) from robustness issues (a crash that restarts cleanly, a failed cleanup).
- Separate primary controls from backup layers. A failed backup layer is not a vulnerability while the primary control holds; record it as a hardening note.

### Step 4: Proof sketch

```
Data flow:  <source> -> <validation?> -> <transform?> -> <vulnerable operation> -> <impact>
Attacker controls: <which input, how>
Trigger: <pseudocode of the path>
```

An executable proof is better when it can run inside the sandbox described in `../SKILL.md`; a pseudocode sketch is the minimum.

### Step 5: Argue both sides

Against the finding:

1. Am I seeing a vulnerability because the pattern looks dangerous?
2. Am I assuming attacker control over trusted data?
3. Have I proven the condition can actually occur?
4. Am I confusing a missing backup layer with a broken primary control?
5. Am I imagining this? Models over-report bugs.

For the finding (protection against false negatives):

6. Am I dismissing it because the exploit is complex or seems unlikely?
7. Am I crediting a mitigation or validation I have not read in the actual source? Re-read the code after reaching a conclusion.

If any answer leaves real uncertainty you cannot resolve with evidence, the candidate is not ready: keep working it, or classify it as `needs validation` if one external fact decides it.

### Step 6: Gates

A candidate is confirmed only if all six gates pass:

| Gate | Passes when | Fails when |
|---|---|---|
| 1. Process | Every step above has concrete evidence | A step has no evidence |
| 2. Reachability | The attacker can reach and control the data, shown by the trace and the proof | Control or reachability cannot be shown |
| 3. Real impact | Code execution, privilege gain or disclosure across a boundary | Only a robustness issue |
| 4. Proof | The sketch or test shows control, trigger and impact | It does not show the path or the impact |
| 5. Arithmetic | The vulnerable condition is shown to be possible | The arithmetic shows validation prevents it |
| 6. Environment | No environmental protection removes the vulnerability entirely | A protection blocks it completely |

If a gate fails, still finish the remaining steps and record the evidence, then reject (or mark `needs validation` if the failing gate depends on one fact outside the source). Record each verdict in one line:

```
#3 REJECTED: integer underflow in packet_handler.c:142
  Gate 5 failed: validation at line 98 ensures packet_size >= 16, so packet_size - header_size >= 8.
```

### The false-positive checklist

Apply every item to every candidate:

1. Trace the whole validation chain backwards from the dangerous operation.
2. Map the conditions that must hold to reach the line; do they make the vulnerable state impossible (for example, an index `length - 4` only reachable when `length > 12`)?
3. Tell defensive checks and assertions apart from vulnerabilities.
4. Report only data paths you traced step by step.
5. Identify the real source of the data and its trust level: API return values, compile-time constants and network data differ.
6. Look for arithmetic relations between checks and later operations (`size >= MIN` and `MIN >= header` mean `size - header` cannot underflow).
7. For a check-then-use claim, prove the value can change between the two.
8. Read the API contract before claiming an overflow; some APIs cannot write past their buffer.
9. Values written by trusted components at install time are not attacker input.
10. Do not mistake a scary-looking pattern for a vulnerability.
11. For races, prove the threading model allows concurrent access.
12. Ask whether the impact is real or theoretical.
13. Separate backup layers from primary controls.

Red flags of a false positive: reporting the validation code itself as vulnerable; ignoring earlier validation; assuming network data reaches the operation without tracing; flagging error handling, cleanup, test-only or debug-only paths as production bugs; claiming overflow where bounds are fixed at compile time; claiming races in single-threaded code; ignoring framework or language guarantees.

## Part 2: Extra checks per bug class

**Memory corruption** (overflow, out-of-bounds, use after free, double free, type confusion). First the language check: memory corruption in safe Rust, in Go without `unsafe` or cgo, or in managed languages is almost always a false positive unless there is an unsafe block, native interop or a known soundness bug. One Go exception: a data race on a multi-word value (an interface, a slice, a string) can corrupt memory without `unsafe`. Then: what exactly is corrupted, how large and at what offset, can the attacker control them, is it a useful primitive or only a crash, what allocator hardening applies, and for use after free, what frees the object and what can take its place.

**Logic bugs** (authentication bypass, access control, state transitions, confused deputy). Compare with the specification or design, not only the code. Map all state transitions. Find assumptions nothing enforces. Check every authentication and authorization path, not only the one that looks broken. Logic bugs pass every bounds check; clean static analysis does not clear them.

**Race conditions.** Size the window (nanoseconds or seconds) and whether the attacker can widen it. Verify the threading or process model and every synchronisation primitive. For filesystem races, can the attacker swap the path between check and use?

**Integer issues.** Exact types and ranges at every step; signed (undefined in C and C++) or unsigned wraparound; every cast and promotion; whether the bad value is then used as a size, index or loop bound.

**Crypto weaknesses.** Parameters against current standards; whether randomness is cryptographic and seeded; for nonce reuse, whether the same nonce can really occur twice; for timing, whether an attacker can measure with enough precision; comparison with reference test vectors.

**Injection** (SQL, XSS, command, template, path). Trace input to the sink and every encoding step; check that framework protection is enabled and not bypassed; for XSS, identify the output context; for paths, check canonicalisation happens before the check.

**Information disclosure.** What exactly leaks and whether it helps an attacker (an address that defeats ASLR, a session token, a key) or is worthless; whether uninitialised memory is really uninitialised on the path; whether an error message reaches the attacker or stays in server logs.

**Denial of service.** The ratio of attacker effort to server cost; whether the resource is reclaimed; the real worst-case input for complexity claims; whether a crash is reliable; how quickly the service recovers.

**Deserialisation.** Whether the attacker controls the bytes; whether a usable gadget chain exists in the code that is loaded; library and version; type allowlists or filters. Without a gadget chain it is a design smell, not an exploitable bug.

## Part 3: Intake triage tests

For incoming reports, apply seven tests in order. Each ends in pass, dismiss (with the reason) or needs more information (name what is missing). By default stop at the first dismiss; run all seven when asked for a full evaluation.

1. **No vulnerability without a threat model.** The report must say who the attacker is, what capability they have, how they use the behaviour, and what harm follows. Quick test: can it be stated as "an attacker with X can do Y to achieve Z"?
2. **No exploit from the heavens.** If the attack needs powers equal to or greater than what it gains, it is redundant. Quick test: does triggering it require capabilities that already include its impact?
3. **No vulnerability outside of usage.** The path must be reachable in real use. Quick test: does any real caller exercise it? For a library, consider whether downstream use should be checked.
4. **No vulnerability from standard behaviour.** Behaviour a specification requires or permits is a problem of the standard, not the implementation. Exception: if the implementation promises stricter behaviour than the standard and fails at it, it is vulnerable.
5. **No vulnerability from documented behaviour.** Behaviour documented with its security implications is not a bug in the component. A downstream project that ignores the documentation may have the bug instead.
6. **No cure worse than the disease.** Weigh the real severity against the cost and blast radius of the fix. If fixing causes more harm, dismiss or lower the priority.
7. **The report is neither necessary nor sufficient.** Remove the CVE number and the score. Does the technical description alone justify action? Absence of a report does not prove safety either.

Output:

```
Triage: <report id or title>

| # | Test | Verdict | Reason |
|---|------|---------|--------|
| 1 | Threat model | pass / dismiss / needs info | ... |
| 2 | Exploit from the heavens | ... | ... |
| 3 | Outside of usage | ... | ... |
| 4 | Standard behaviour | ... | ... |
| 5 | Documented behaviour | ... | ... |
| 6 | Cure worse than disease | ... | ... |
| 7 | Report sufficiency | ... | ... |

Overall: accept / dismiss / needs more information
Reason: <one to three sentences>
Next: <verify with Part 1 / request information / close>
```

Mistakes in both directions:

- Wrongly dismissing: "only reachable in debug mode" (check production really never enables it); "needs local access" (often realistic, especially in containers); "nobody uses that API" (check real usage); "the spec allows it" (check whether the implementation promised more).
- Wrongly accepting: "it has a CVE"; "the score is high" (a score is a formula, not a verdict); "better safe than sorry" (test 6 asks for the cost); "we cannot prove it is not exploitable" (the reporter carries the burden of a threat model); "other projects patched it" (their usage differs); padding a report with findings to look thorough.

Accepted reports go through Part 1 before they become findings.
