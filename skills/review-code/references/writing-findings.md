# Writing findings

Read this when you write up the result of a review.

## What a good write-up does

- It starts with the verdict, so the reader knows where things stand before reading details. A verdict buried under tables reads as unfinished.
- It lists the findings in order of leverage, each with enough to act on.
- It says what was and was not checked.
- It is short enough to read in one sitting. Match its length to the number of findings.

## Status line

First line, in plain prose:

```text
Reviewed <base>...<head> (<N> files, +<added> -<removed>), depth: quick | standard | deep.
Verdict: ready | fix <numbers> first | blocked on <what>.
```

Then, as needed:

```text
Scope:          on target | drift: <what> | incomplete: <what>
Risk path:      none | <which path> (human review done | pending)
Findings:       <n> blocker, <n> should fix, <n> nit; <n> already there before
Tests:          <n> new; mutation probe: caught | missed (<case>) | not tried
Siblings:       <n> same-shape places checked
Verified:       <command> -> pass | fail (run by me | reused from <commit>)
Not checked:    <what, why>
```

When the review wrote files or touched state, end with the real output of `git status --short --branch`. If you did not run it, say that on the first line.

## Severity words

One scale for everything in this skill: reports, requests, replies and the budget of rounds. Findings are grouped under these three words, in this order.

| Word | Meaning | What the author does | Rounds |
|---|---|---|---|
| Blocker | The intended case is wrong: a security hole, data loss or loss of secrets, a broken main flow, a test that would fail, production that breaks | Fixes before merge; the change is not ready while one is open | Fixed on every round, or named when the rounds run out |
| Should fix | A real defect a caller will meet inside the intended behavior: risky code with no test, real slowness, duplication, a function that mixes jobs, code that should not exist | Fixes now if it is in the diff; files it and defers it in writing, with a reason, if it is in code the change did not touch | Counted, but does not block alone |
| Nit | Everything else: naming, formatting, small speedups, a suggestion the author may decide on, information for later, "I would have done it differently" | May ignore | A note, never a reason for another round |

A finding already there before the change is marked as such and never holds the change.

Reaching the cap of rounds approves nothing: a standing blocker is reported, not waved through. If the fixes of a round grew the diff past what the request needs, cut that growth first.

## Groups

Group the findings under the three severity words above, blockers first. Do not invent a fourth group.

Skip empty groups. Number findings across all groups. A review can list at most about 20 findings; if smaller ones were left out, say how many.

Group findings of one class (the same bug pattern at many places) into one finding, list each site with file and line, and give the total.

## Finding format

Every finding has four parts, each one or two short sentences. Use plain words and explain a technical term the first time you use it, because the reader may never have seen this code.

```text
2. <Short title: what goes wrong>  (<file>:L<start>-<end>)   [new in this change | already there before]
   - What this is:  <what the code does, in plain words>
   - Problem:       <the concrete input or state, and the wrong result>
   - Fix:           <the smallest change, in words or one line>
   - If we skip it: <what happens>
```

Worked example:

```text
2. Orders land on the wrong day  (billing/close_day:L40-52)   [new in this change]
   - What this is:  At midnight this job closes the day and bills all orders of that day.
   - Problem:       It takes "today" from the server clock, which runs in UTC. An order placed
                    at 00:30 in Berlin is billed on the day before.
   - Fix:           Compute the day once in the shop's time zone and pass it in. One line changes.
   - If we skip it: Late orders show the wrong date and accounting fixes them by hand.
```

For a quicker form (a line comment on a hosting site), keep: place, severity word, the concrete case, the fix.

What makes a finding weak:

- no case ("this might fail under some condition");
- no place (a vague area, "improve error handling");
- feedback on code you did not read;
- a label bigger than the evidence (a nit called critical, a bug called a nit);
- taste ("I would write it differently");
- a finding in a file the change did not touch, presented as a finding of this change.

## Already there before

Defects that exist on the base branch go in a separate list headed "already there before this change". They are real and useful, but they do not hold the change, they do not count toward the verdict, and they are not fixed in this change unless the author agrees. Tell them apart by reading the base version of the lines, not by memory.

When a change makes an old gap worse (a gap that existed and this change widens it, a bug the change newly reaches), the finding is "new in this change".

## Verdict forms

- `Verdict: ready.` and one line on what you checked.
- `Verdict: fix 1 and 3 first.`
- `Verdict: blocked on <missing information or a failing check>.`
- Nothing found: `Looks good. Ready.` plus what you checked. That is a full review.

For a lean pass add `Lean: about -<N> lines possible.` when lean findings exist.

## Two axes

When you ran the standards pass and the spec pass separately, show them under two headings and do not merge them:

```text
## Standards
<findings, each with the rule it breaks (file and rule) or the smell it shows>
## Spec
<findings, each with the quoted requirement>
Summary: <n> standards findings (worst: ...); <n> spec findings (worst: ...)
```

Do not pick one winner across the axes. That is the ranking the split exists to prevent.

## A few more rules

- Lead with what matters. Do not bury a real problem under cosmetic notes.
- Quantify where you can ("about 50 ms per list item").
- Acknowledge what is done well when it is real and specific. It builds trust in the rest.
- Comment on code, not on people.
- If the author has full context and disagrees, give your reason once. For a matter of taste defer to the author; for a bug keep the finding open.
- When you cannot tell whether code is a bug, say what evidence would decide it.
- If a review leaves a blocker open, the change is not ready, whatever the checks say. A should-fix item left open is named in the report with its reason.

## When two reviewers disagree

Apply in this order:

1. Technical facts and data beat opinions.
2. The project's style guide is the authority on style.
3. Design is judged by engineering principles, not preference.
4. Consistency with the codebase is acceptable if it does not make the whole worse.

Do not accept "I will clean it up later": cleanup deferred rarely happens. Ask for it before merge unless it is an emergency, and then ask for a filed task with an owner.

## Review speed

Slow reviews block people. Answer within one working day at most; the target is shorter. Fast individual replies matter more than a fast final approval. For large changes ask for a split instead of reading one huge diff.

## Dead code the change leaves behind

After a refactor, list the code that is now unreachable or unused (name, file, what replaced it) and ask before removing anything you are not sure about. A reviewer does not change code, so do not silently delete things in a review.
