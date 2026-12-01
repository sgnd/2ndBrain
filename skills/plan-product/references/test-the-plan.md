# Test the plan

Read this before a plan is called ready: a PRD, a roadmap, a launch plan. Three attacks, in this order. Each finds something the others miss.

| Attack | Question | Finds |
|---|---|---|
| Assumption list | What must be true? | Untested beliefs, by area |
| Red-team | Which claims does the plan stand on, and are they wrong? | Load-bearing claims and the cheapest test |
| Pre-mortem | Launch is in 14 days and it failed. Why? | Risks nobody said aloud |

The goal is a sharper decision, not a longer list. Five real problems with tests beat twenty generic ones.

## 1. Assumptions

Use the eight areas in `understand-the-problem.md` (value, usability, viability, feasibility, ethics, go-to-market, strategy, team). Write each assumption as a sentence that can be false. For each give:

| Field | Content |
|---|---|
| Assumption | "Small teams will pay for X without a sales call" |
| Area | Viability |
| Confidence | Low, medium or high, and why |
| Cheapest test | The smallest thing that moves the belief |
| Result | Fill in later |

Sort by "dies if wrong" and "cheap to test". Run those tests first.

## 2. Red-team

Not a pre-mortem. A pre-mortem narrates a failure that already happened. A red-team attacks the claims and logic now, while there is still time to test the cheapest one.

1. **Extract every claim** the plan asserts as true: about the user, the market, the limit, the mechanism, the timeline. Separate **load-bearing** claims (if false, the plan dies) from decoration. Attack only the load-bearing ones.
2. **Steelman, then attack.** State the strongest version of why the claim may be true. Then attack that version. An attack on a weak version proves nothing.
3. **Write each failure as "Fails if ..."** Concrete and testable. "Fails if activation is not the real bottleneck" beats "execution risk".
4. **Rank** by (impact if wrong) x (chance it is wrong) x (how cheap to test). The top of the list is what to test this week.
5. **Do not fabricate doubt.** Assume a risk is real unless the plan already cites evidence against it. If a claim is well reasoned, say so. A red-team that manufactures doubt is as useless as one that approves everything.
6. **For each surviving kill-assumption give the operator something to do:**
   - Fails if: the exact condition
   - Evidence to get this week: the data, the query or the conversation
   - Kill criterion: the threshold at which you stop or change course
   - Cheapest test: the smallest experiment

If the person asks for a second opinion and another model is reachable, the same plan can go through it, and differences are flagged. Plan text goes to another provider only on the person's say-so.

Output shape (three to five items):

```
## Red-team: <the plan in one line>

### Top kill-assumptions (ranked)
- Claim: ...
- Fails if: ...
- Evidence to get this week: ...
- Kill criterion: ...
- Cheapest test: ...

### What is well reasoned
<say what holds up and why>

### What I could not assess
<gaps where the plan did not give enough>
```

End with what to do, not only what to fear.

## 3. Pre-mortem

Imagine launch is in 14 days and it failed: people did not adopt, targets were missed, reputation took a hit. Work backward.

Ask: what went wrong, what did we miss, what were we too sure about?

Sort every cause into one of three kinds:

| Kind | Meaning | Action |
|---|---|---|
| Tiger | A real problem you see, based on evidence, experience or clear logic | Act |
| Paper tiger | Others worry, you do not believe it is serious | Write why it is not a risk, so people align |
| Elephant | A worry nobody has said out loud yet | Say it, then sort it again as a tiger or a paper tiger |

Unsure whether a risk is real: treat it as a tiger until you have evidence that it is not, because a wrongly dropped risk costs more than a wrongly kept one. An elephant is a different case: nobody has named it. Once someone does, it is no longer an elephant, so sort it by the same rule. Whatever stays unclear after that gets one cheap check before launch.

Sort the tigers by urgency:

| Urgency | Meaning |
|---|---|
| Launch-blocking | Must be solved before launch (core path broken, a rule blocks you, a key dependency missing) |
| Fast-follow | Must be solved within 30 days after launch |
| Track | Watch after launch, act if it grows |

For each launch-blocking tiger write: the risk, one concrete mitigation, the best owner (a role is fine), and a decision date.

Elephants only come out when people can say them without a name attached. With a team, collect risks alone and in writing before you discuss them, and rank them by how many people named the same worry.

Output shape:

```
## Pre-mortem: <product or release>

### Tigers
- <risk> (area): mitigation, urgency

### Paper tigers
- <concern>: why it is not a real risk

### Elephants
- <worry>: where it was sorted (tiger or paper tiger) and why

### Action plans for launch-blocking tigers
- Risk / Mitigation / Owner / Date
```

Be honest and constructive. The point is launch readiness, not blame. Include views from engineering, design and go-to-market. Look again two to three weeks before launch to see whether mitigations are on track.

## 4. Worked example (short)

Plan: a paid plan for a note-taking tool for freelancers.

- Load-bearing claim: "Freelancers will pay 10 a month for sync across devices."
- Steelman: they already pay for several tools, lose notes when a laptop dies, and bill by the hour, so lost notes cost money.
- Fails if: most freelancers use one device, or they accept free sync from a bigger tool.
- Evidence this week: ask twelve freelancers how many devices they use daily, and what they use for sync now.
- Kill criterion: fewer than 4 of 12 use two or more devices daily.
- Cheapest test: a landing page with the price and a "get access" button that leads to a plain "not available yet, join the waitlist" page. Measure clicks and sign-ups. Do not collect card details or any payment data for a product that does not exist yet, because nothing can be delivered for it.
- Pre-mortem tiger (launch-blocking): sync loses a note on conflict. Mitigation: keep both versions on conflict; owner: the engineer who owns sync; date: before the first invite.
- Elephant: nobody has asked what happens to a freelancer's notes when they stop paying. Said out loud now, it is sorted as a fast-follow tiger: write the export and downgrade rules.

## 5. Gate before launch

Launch only when:

- [ ] The three attacks were run and their results are written.
- [ ] No launch-blocking tiger is open without an owner and a date.
- [ ] Each load-bearing assumption has a test planned or done.
- [ ] The readiness check in `grow-product` (simple, lovable, complete) is passed.
- [ ] The person who owns the decision has seen the open risks in one list.
