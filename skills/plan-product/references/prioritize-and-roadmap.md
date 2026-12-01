# Choose what comes first

Read this when you must order problems, ideas or requirements, rewrite a roadmap, pick a metric, set a strategy, or triage incoming requests.

## 1. The principle

Prioritize problems, not features. Do not let customers design the solution, because they describe their own problem well and a fix badly: ask about the problem, the situation and what they do today, then choose the solution yourself.

When a group scores or ranks, collect each person's numbers alone before any discussion, so the most senior voice does not anchor the rest.

## 2. Which method for which job

| Framework | Best for | Key idea |
|---|---|---|
| Opportunity score | Customer problems | Importance x (1 - Satisfaction), on a 0 to 1 scale |
| ICE | Ideas and initiatives, quick | Impact x Confidence x Ease |
| RICE | Many ideas where reach differs | (Reach x Impact x Confidence) / Effort |
| Kano | Understanding expectations | Must-be, performance, attractive, indifferent, reverse. Not a ranking |
| Weighted matrix | Multi-factor decisions, buy-in | Weight each criterion, score each option |
| Impact against effort | Fast triage of tasks | A two-by-two. Not rigorous for big decisions |
| Risk against reward | Initiatives under uncertainty | Like impact against effort, with the chance of being wrong |
| Urgent against important | One person's own tasks | Not for a product backlog |
| MoSCoW | A fixed release scope | Must, should, could, won't. Comes from project management |

Default pairing: opportunity score to choose the problem, then ICE or RICE to choose among solutions for that problem.

## 3. Opportunity score

Ask customers two things about each need, on the same scale: how important is it, and how satisfied are you with how you meet it today. Normalize both to 0 to 1.

| Measure | Formula |
|---|---|
| Current value | Importance x Satisfaction |
| Opportunity score | Importance x (1 - Satisfaction) |
| Customer value created | Importance x (S2 - S1), where S1 is satisfaction before and S2 after |

High importance with low satisfaction gives the highest score. Plot importance against satisfaction: the upper-left corner is the sweet spot.

Worked example: need A has importance 0.9 and satisfaction 0.3, so the score is 0.9 x 0.7 = 0.63. Need B has importance 0.6 and satisfaction 0.2, so 0.6 x 0.8 = 0.48. Need C has importance 0.95 and satisfaction 0.9, so 0.95 x 0.1 = 0.10. Work on A, then B. C is already well served.

## 4. ICE and RICE

**ICE.** Impact x Confidence x Ease. Each 1 to 10. Higher is first. Impact may be the opportunity score times the number of people affected. Confidence is how sure you are, which accounts for risk. Ease is the opposite of effort, which accounts for cost. Keep all three on "higher is better". If a source divides by effort instead, convert: ease is effort turned round.

**RICE.** (Reach x Impact x Confidence) / Effort. Reach is the number of people in a period. Impact is the value per person (the opportunity score works). Confidence is 0 to 100 percent. Effort is in person-months. Use it when reach differs a lot between items.

Worked example:

| Idea | Reach (per quarter) | Impact | Confidence | Effort (person-months) | RICE |
|---|---|---|---|---|---|
| Faster import | 800 | 0.6 | 80% | 2 | 800 x 0.6 x 0.8 / 2 = 192 |
| New report | 200 | 0.9 | 50% | 3 | 200 x 0.9 x 0.5 / 3 = 30 |
| Fix signup bug | 1,500 | 0.3 | 100% | 0.5 | 1,500 x 0.3 x 1 / 0.5 = 900 |

The bug fix wins by a wide margin. Check the surprise before trusting it: is the 0.3 really right?

Traps:

- False precision: a 7 against a 6 is not a difference. Treat scores within about 20 percent of each other as a tie and break the tie with strategy or risk.
- Confidence is a guess. Raise it only by evidence (a test, a number), not by the owner of the idea.
- Effort is almost always underestimated. Ask the people who will build it.
- Do not score items that are really dependencies of each other. Merge them.

## 5. Kano, weighted matrix and the rest

**Kano.** Classify a feature by asking how people feel with it and without it. Must-be features cause anger when missing and no delight when present. Performance features give more satisfaction the more you have. Attractive features delight when present and are not missed when absent. Indifferent ones do not matter. Reverse ones annoy some people. Use Kano to understand what kind of value something carries. Do not rank with it.

**Weighted matrix.** List the criteria (value, cost, risk, fit with strategy), give each a weight that adds to 100, score each option 1 to 5, multiply and add. Its use is buy-in: people see why. Agree the weights before scoring.

**MoSCoW.** Must (the release fails without it), should (important, not vital), could (nice if cheap), won't (this time). Cap the musts at about 60 percent of capacity or the plan has no room for surprise. Use for a fixed deadline, not for choosing what to explore.

## 6. Writing the order down

For the top three items write the reason. Write the first item left out and the reason. List what each item waits on. Deferred items stay on the list with the reason and what they wait on. Only the person who owns the product drops an item, and says so in writing.

## 7. From a feature roadmap to an outcome roadmap

An output roadmap lists features and invites false precision. An outcome roadmap lists the change you want and leaves room to choose how.

For each item:

1. Name the output (the feature or project).
2. Ask "so what?" until you reach a change for the customer or the business.
3. Write it as: **Enable [segment] to [outcome] so that [business result]**.
4. Add the metric that will show it, a target, and the window (a quarter or a phase, not a date).

Example:

| Output (before) | Outcome (after) |
|---|---|
| Build advanced search filters | Enable shoppers to find a product in half the time so that fewer leave without buying |
| Add recommendations | Raise average order value by 20 percent through relevant suggestions |
| Redesign the dashboard | Let operators see system state in under two seconds |

Add to the whole roadmap: how outcomes tie to strategy, the assumptions about customers, dependencies and sequence, and flexible release windows. An outcome is testable. Several outputs can reach one outcome.

## 8. North star metric

One metric that reflects the value customers get and leads long-term success. It is not revenue, not a list of metrics, not an objective (an objective can aim at it) and not a strategy.

First decide the kind of game the product plays:

| Game | Value measured by | Typical metric |
|---|---|---|
| Attention | Time spent | Minutes of use per week |
| Transaction | Completed exchanges | Orders, bookings, payments completed |
| Productivity | Work done well | Tasks completed, documents shipped |

Check a candidate against seven criteria: easy to understand; customer-centric; shows lasting habits; fits the vision; numeric; teams can influence it; leads revenue rather than lagging it. A candidate that fails two is not ready.

Then pick three to five input metrics: leading indicators that move the north star and are easier to move in a short time. Write for each who owns it and how it is measured.

## 9. Strategy canvas

When the plan needs a strategy, fill the nine boxes. Each is one to three lines.

| Box | Answer |
|---|---|
| 1. Vision | What are we aiming for, and what do we stand for |
| 2. Market segments | Defined by problems and jobs. Which first, and why |
| 3. Relative costs | Do we win by low cost or by unique value? Where do we sit against competitors |
| 4. Value propositions | Per segment: what before, how, what after, alternatives |
| 5. Trade-offs | What we will not do. How saying no creates focus |
| 6. Key metrics | The north star and the single metric that matters this quarter |
| 7. Growth | Sales-led or product-led. Main channels. Unit economics |
| 8. Capabilities | What we must be good at. What we build and what we partner for |
| 9. Defensibility | Why competitors cannot copy it easily: network effects, switching costs, rights |

Then check the boxes fit each other. List the hypotheses that must be true for the strategy to work, and the cheapest experiment for each. Revisit each quarter.

## 10. Triage of incoming requests

Give every issue, idea or request exactly one category and one state.

| Category | Meaning |
|---|---|
| bug | Something is broken |
| enhancement | New feature or improvement |

| State | Meaning |
|---|---|
| needs triage | Nobody has evaluated it |
| needs info | Waiting for the reporter |
| ready for an agent | Fully specified, safe to hand to an agent working alone |
| ready for a person | Needs a human (judgment, outside access, design decision, manual testing) |
| will not do | Closed, with the reason |

Moves: new goes to needs triage; from there to any other state; needs info returns to needs triage when the reporter answers. A person may override any move. Flag moves that look unusual.

To triage one item:

1. **Gather context.** Read the whole item, its history and the related code or docs. Check two things: is it already built (search by the idea, not by the words of the request), and was it rejected before (read the record of rejected ideas).
2. **Recommend** a category and a state with reasons, and say what you found. Wait for direction from the person who owns triage.
3. **Verify the claim.** For a bug, reproduce it from the reporter's steps. For a pull request, check that the change does what it says. Report: confirmed, failed, or not enough detail. Confirmed bugs make better briefs.
4. **Sharpen if needed** with a round of questions (see `understand-the-problem.md`).
5. **Apply the result:**
   - Ready for an agent: write a brief (see `work-with-agents`, brief template) with current and desired behavior, key interfaces, acceptance criteria and out of scope.
   - Ready for a person: the same, plus why it cannot be handed over.
   - Needs info: list what is settled and what you still need, as specific questions.
   - Will not do: if it is already built, point to where. If it is a rejected enhancement, write the record. If it is a bug you could not reproduce, say so politely and close.

Text posted to an outside tracker states that an agent wrote it. Posting is an outside action: draft it. A request to post it is the yes for exactly that post: say in one line where it goes, post, report. Ask only when the request is wider (more posts than named, another thread, another audience) or cannot be undone and was not named. Never post unasked.

**Record of rejected ideas.** One file per concept, not per request, in a folder the project chooses. Each file: the idea, the decision, the reason written like a short design note (not a database row), and the list of requests that asked for it. When a new request matches, show the earlier decision instead of arguing again. A person confirms the match.
