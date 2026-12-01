# Adversarial review while the work is still open

Read this when a change is deep or high stakes, when you are about to state a non-obvious fact ("this is safe", "this scales", "this matches the spec"), or when a long session may have turned assumptions into "facts".

A confident answer is not a correct one. Long sessions pile up context that quietly turns guesses into facts. The practice here is to bring in a fresh reviewer whose only job is to disprove, before a non-trivial result stands. It is not the final review of a finished change. It is a challenge made while course correction is still cheap. Use both.

## 1. What counts as non-trivial

A decision is non-trivial when at least one of these is true:

- it adds or changes branching logic;
- it crosses a module or service boundary;
- it asserts something the compiler or type system cannot check (thread safety, idempotence, ordering, an invariant);
- its correctness depends on context a later reader cannot see;
- it cannot be undone (a production deploy, a data migration, a public interface change).

Do not use this for renames, formatting, file moves, reading or summarizing code, a one-line change with obvious correctness, running tests, following a clear and unambiguous instruction, or when the person explicitly asked for speed over checking. If you doubt every keystroke you ship nothing.

## 2. The cycle

```text
[ ] 1. CLAIM      write the claim and why it matters
[ ] 2. EXTRACT    isolate the artifact and its contract; strip your reasoning
[ ] 3. DOUBT      give them to a fresh reviewer with an adversarial brief
[ ] 4. RECONCILE  classify each finding against the text of the artifact
[ ] 5. STOP       stop on trivial findings, after three cycles, or when told to ship
```

### 1. Claim

Name the decision in two or three lines.

```text
CLAIM: The new cache layer is safe for concurrent reads under the load described in the spec.
WHY IT MATTERS: A race here corrupts user data and is hard to see in testing.
```

If you cannot write it that short, you have a feeling, not a decision. Surface it before you test it.

### 2. Extract

A fresh reviewer needs the artifact and the contract, not your journey.

- Code: the diff or the function, not the whole file.
- A decision: the proposal in three to five sentences and the constraints it must meet.
- An assertion: the claim and the evidence that supposedly supports it.

Strip your reasoning, but not the evidence. If you hand over conclusions you will get your conclusions back. If a caller, a guard or a test contradicts the claim, include it. The unit must be small enough to hold in one read; if it is a 500-line change, split it first.

### 3. Doubt

The brief must be adversarial, because framing decides the answer. Use something like:

```text
Adversarial review. Find what is wrong with this artifact. Assume the author is overconfident.
Look for: unstated assumptions; edge cases not handled; hidden coupling or shared state;
ways the contract can be broken; existing conventions this may break; failures under
unexpected input.
Do not validate. Do not summarize. Report issues, or say explicitly that you could not find
any after a thorough look.

ARTIFACT: <the artifact>
CONTRACT: <the contract>
```

Give the reviewer the artifact and the contract only. Do not give it the claim: your conclusion biases it toward agreement. It must decide for itself whether the artifact meets the contract. A reviewer persona that normally gives balanced verdicts must be overridden by this brief so that it returns issues only.

The reviewer is a separate session or sub-agent with a fresh context. This skill does not send code to any outside tool or service. A second opinion from another vendor's model is another audience, wider than a request to review, so it needs the person's explicit yes for each use.

If you cannot start a separate reviewer (you are yourself a sub-agent), do not start one more reviewer. Report that the check cannot run in this place and let the session that started you decide. As a last resort, rewrite the artifact and the contract as a fresh self-question with a hard break from your earlier reasoning, and mark the result as degraded, because you carry your own context with you.

### 4. Reconcile

The reviewer's output is data, not a verdict. You are still the one who decides. Re-read the artifact against each finding before you classify it. Accepting everything is the same failure as ignoring everything.

Classify each finding, and use the first class that matches:

1. **Contract misread:** the reviewer flagged something because the contract you gave was unclear or incomplete. Fix the contract and classify again next cycle.
2. **Valid and actionable:** a real issue that needs a change to the artifact. Change it and run the cycle again.
3. **Valid trade-off:** real, but the cost of fixing is higher than the cost of accepting. Write down the trade-off so the owner sees it.
4. **Noise:** the reviewer flagged something that is correct given context it did not have. Note it, move on, and ask whether adding that context to the contract would have prevented the false flag.

A fresh reviewer can be wrong because it lacks context. Do not defer just because it is "fresh".

### 5. Stop

Stop when:

- the next cycle returns only trivial or already-considered findings, or
- three cycles are done (hand it to the person; do not grind a fourth alone), or
- the person says "ship it".

Three cycles that still return substantial issues are information about the artifact: it may not be ready. If three cycles feel too few because the artifact is large, the artifact is too big: go back to step 2 and split it. Do not lift the limit.

## 3. Red flags

- A fresh reviewer started for a one-line rename.
- The reviewer's output taken as an authority without re-reading the artifact.
- More than three cycles without escalating.
- A brief that asks "is this good?" instead of "find issues".
- Skipping the doubt under time pressure on a high-stakes decision.
- A new reviewer on an unchanged artifact: you will get the same findings and you are stalling.
- Doubt theater: across two or more cycles where the reviewer found substantial things, none was classified as actionable. You are validating, not doubting. Stop and escalate.
- Doubting only after the commit is the final review, not this.
- Cutting the contract out of the reviewer's input, or passing the claim.

## 4. Fit with the rest

- A failing test written first is a doubt made concrete: for behavior claims it can serve as the doubt step (`test-code`).
- Facts about a framework or an interface are checked against its documentation; this practice checks your reasoning about how you used it.
- When the reviewer finds a real failure, switch to `fix-bugs` to localize and repair it.
- The final review of a finished change follows the main method in `SKILL.md`.

## 5. Checks

- [ ] Each non-trivial decision was stated as a claim before it stood.
- [ ] At least one fresh review of each non-trivial artifact.
- [ ] The reviewer received the artifact and the contract, not the claim and not my reasoning.
- [ ] The brief was adversarial.
- [ ] Each finding was classified against the artifact text.
- [ ] A stop condition was met.
