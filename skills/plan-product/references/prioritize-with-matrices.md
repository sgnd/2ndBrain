# Four more ways to order work, and blank templates

Read this when opportunity score, ICE, RICE, Kano or MoSCoW (in `prioritize-and-roadmap.md`) do not fit: you have no customer data, the choice is about one person's own tasks, the uncertainty is the main problem, or several people must agree on several criteria. It also holds a blank template for each of the nine methods.

## 1. Pick the method by the question

| The question | Method | Section |
|---|---|---|
| What should I do first today or this week (my own tasks)? | Eisenhower matrix | 2 |
| Which of these items is a cheap win? | Impact against effort | 3 |
| Which of these items is a safe bet, and which needs a test first? | Risk against reward | 4 |
| Several people must pick one option on several criteria | Weighted decision matrix | 5 |
| Which customer problem matters most? | Opportunity score | `prioritize-and-roadmap.md` |
| Which of many ideas, with different reach? | ICE or RICE | `prioritize-and-roadmap.md` |
| What kind of value is this feature? | Kano (understanding, not ranking) | `prioritize-and-roadmap.md` |
| What goes into a release with a fixed date? | MoSCoW | `prioritize-and-roadmap.md` |

Every method here is a way to start a conversation. If the result surprises you, find out why before you change a number.

## 2. Eisenhower matrix (urgent against important)

**Use it for** one person's own tasks, a day or a week. Not for ranking a product backlog: urgency says when something is due, not how much it is worth.

**Steps**

1. List the tasks.
2. For each, answer two yes or no questions. Important: does it move a goal I own? Urgent: does something bad happen soon if it waits?
3. Place it in a quadrant and act on the quadrant's rule.

| | Urgent | Not urgent |
|---|---|---|
| **Important** | Do now | Put on the calendar with a date |
| **Not important** | Hand to someone, or answer in one line | Drop, or leave it out of the list |

**Worked example.** Tasks on a Monday: the sign-in page is down (important, urgent: do now). Write next quarter's roadmap (important, not urgent: calendar slot on Wednesday morning). A teammate asks for a number you already have (not important, urgent: send the link, two minutes). Tidy the old tags in the tracker (not important, not urgent: drop it this month).

**Caution**

- Other people set most urgency. A task is not important because someone is loud about it.
- The important and not urgent corner is where plans, learning and repairs live. It loses to the urgent corner every day unless it has a date.
- Re-sort at the start of each day. A task moves to urgent as its date comes close.

## 3. Impact against effort

**Use it for** a fast first cut of a list of 10 to 30 items of the same size and kind (tasks, small features). It is not rigorous enough for a big, costly or hard-to-undo decision: use ICE, RICE or the weighted matrix there.

**Steps**

1. Write the items on one list. Make sure they are the same level (not "payments" next to "change a label").
2. Score impact 1 to 5: what changes for the customer or the business if it works. Score effort 1 to 5: how much work, from the people who will build it.
3. Draw the two-by-two. Scores of 4 to 5 are high and 1 to 2 are low. Talk about every 3 and move it one way with a reason.
4. Order inside a quadrant by impact divided by effort.

| | Low effort | High effort |
|---|---|---|
| **High impact** | Quick wins: do first | Big bets: plan, slice, maybe test first |
| **Low impact** | Fill-ins: do when there is a gap | Money pits: do not do |

**Worked example**

| Item | Impact | Effort | Quadrant | Impact / effort |
|---|---|---|---|---|
| Saved filters | 4 | 2 | Quick win | 2.0 |
| Rewrite billing | 5 | 5 | Big bet | 1.0 |
| Change button colour | 1 | 1 | Fill-in | 1.0 |
| Custom themes | 2 | 5 | Money pit | 0.4 |

Order: saved filters, then plan the billing rewrite as slices, then fill-ins in spare time. Custom themes waits on evidence that people ask for it.

**Caution**

- Both scores are guesses. Effort is nearly always underestimated: ask the builders, and add a day for anything touching old code.
- Items that depend on each other must be scored together as one item.
- A quick win with no real impact is still a waste. Check that "impact" names a person who benefits.
- It does not show uncertainty. Two items with the same scores can differ a lot in how sure you are: that is what the next method is for.

## 4. Risk against reward

**Use it for** initiatives where the chance of being wrong is the main question: a new market, a new kind of feature, a partner, a rewrite. It is impact against effort with the chance of failure in place of cost.

**Steps**

1. Score reward 1 to 5: the value if it works.
2. Score risk 1 to 5: how likely it is to fail, and how bad it is when it does. Look at four kinds of risk: will people want it (value), can they use it (usability), can we build it (feasibility), can the business carry it (viability).
3. Place it in a quadrant.
4. For the high risk items, name the cheapest test that would lower the risk (a manual trial, a mock-up, five interviews, a small prototype) and rate again after the test.

| | Low risk | High risk |
|---|---|---|
| **High reward** | Do it | Test cheaply first, then decide |
| **Low reward** | Do it only if it is almost free | Do not do |

**Worked example**

| Initiative | Reward | Risk | Quadrant | Next step |
|---|---|---|---|---|
| Bulk edit for the list view | 4 | 1 | Do it | Build |
| Integration with a partner's service | 5 | 4 | Test first | Two partner calls and one manual trial with three customers |
| Rewrite the import in a new language | 3 | 5 | Do not do | Leave on the list with the reason |
| Export to a spreadsheet | 2 | 1 | Only if almost free | Do it if a slice fits in a day |

**Caution**

- Risk is a feeling until you name what could go wrong. Write the failure in one sentence for every score of 4 or 5.
- A high risk and high reward item is not a no. It is a test. Many teams drop these, or build them whole.
- Do not average risk into one number with effort. Keep the two apart or you hide a cheap but doubtful item.
- Rate again after every test. A risk that dropped moves the item to the left.

## 5. Weighted decision matrix

**Use it for** a choice between a few options (three to seven) where several criteria matter and several people must agree. Its main value is that people see why an option won.

**Steps**

1. List the options and the criteria. Choose three to six criteria, each independent of the others (value and cost, not value and benefit).
2. Give each criterion a weight. The weights add to 100. Agree them before anyone scores an option, so the weights do not follow a favourite.
3. Make every score point the same way: 5 is always best. A cost criterion is scored as cheapness, a risk criterion as safety.
4. Each person scores alone, then compare. Talk about every gap of 2 or more.
5. Weighted total = sum of (weight x score), divided by 100. The result is on the same 1 to 5 scale.
6. Run a check: move 10 points of weight from one criterion to another. If the winner changes, say that it is a close call.

**Worked example**

| Criterion | Weight | Self-serve billing | Team workspaces | Dark mode |
|---|---|---|---|---|
| Customer value | 40 | 5 | 4 | 2 |
| Cheapness | 25 | 2 | 3 | 5 |
| Safety (low risk) | 20 | 3 | 4 | 5 |
| Fit with strategy | 15 | 4 | 5 | 2 |
| **Weighted total** | 100 | **3.70** | **3.90** | **3.35** |

For self-serve billing: 40 x 5 + 25 x 2 + 20 x 3 + 15 x 4 = 370, so 3.70. Team workspaces: 160 + 75 + 80 + 75 = 390, so 3.90. Dark mode: 80 + 125 + 100 + 30 = 335, so 3.35.

Check: move 10 points of weight from cheapness to customer value (value 50, cheapness 15). Self-serve billing becomes 250 + 30 + 60 + 60 = 400, team workspaces 200 + 45 + 80 + 75 = 400. They tie. Team workspaces leads only because cost counts for a lot, so the result is a close call and the people should decide it on the open question: how much does cost matter this quarter?

**Caution**

- Do not add or reweigh criteria after you see the result to make a favourite win. If the total disagrees with your gut, ask what the gut sees that the criteria miss, and add that criterion in the open.
- Two criteria that measure the same thing count it twice.
- A 3.7 against a 3.9 is not a difference. Treat totals within about 0.3 as a tie.
- Weights are a decision about values, not a measurement. The person who owns the product has the last word on them.

## 6. Blank templates

Copy the table, fill it, keep it in the plan or the tracker the project uses. All scales are the ones used above.

**Opportunity score** (one row per customer need, both numbers 0 to 1)

| Need | Importance | Satisfaction | Opportunity = I x (1 - S) | Source of the numbers |
|---|---|---|---|---|
| | | | | |

**ICE** (each 1 to 10, higher is better)

| Idea | Impact | Confidence | Ease | Score = I x C x E | Evidence for the confidence |
|---|---|---|---|---|---|
| | | | | | |

**RICE**

| Idea | Reach (per period) | Impact | Confidence (0 to 100%) | Effort (person-months) | Score = R x I x C / E |
|---|---|---|---|---|---|
| | | | | | |

**Kano** (ask each person two questions per feature: how would you feel if the product had it, and how would you feel if it did not)

Answers for both: I like it, I expect it, I am neutral, I can live with it, I dislike it. Read the pair in this table: rows are the answer with the feature, columns the answer without it.

| With the feature, without it | Like | Expect | Neutral | Live with | Dislike |
|---|---|---|---|---|---|
| **Like** | Doubtful | Attractive | Attractive | Attractive | Performance |
| **Expect** | Reverse | Indifferent | Indifferent | Indifferent | Must-be |
| **Neutral** | Reverse | Indifferent | Indifferent | Indifferent | Must-be |
| **Live with** | Reverse | Indifferent | Indifferent | Indifferent | Must-be |
| **Dislike** | Reverse | Reverse | Reverse | Reverse | Doubtful |

Doubtful means the person misread a question: ask again. Count the categories per feature; the most common one is the kind of value. If two tie, take the one that comes first in this order: must-be, performance, attractive, indifferent. Keep the counts in a table: feature, must-be, performance, attractive, indifferent, reverse, doubtful.

**MoSCoW**

| Requirement | Must, should, could or won't | Why | What happens if left out |
|---|---|---|---|
| | | | |

Total of the musts as a share of capacity: ___ (at most about 60 percent, as in `prioritize-and-roadmap.md`).

**Eisenhower**

| Task | Important (yes or no) | Urgent (yes or no) | Action and date |
|---|---|---|---|
| | | | |

**Impact against effort**

| Item | Impact 1 to 5 | Effort 1 to 5 | Quadrant | Impact / effort |
|---|---|---|---|---|
| | | | | |

**Risk against reward**

| Initiative | Reward 1 to 5 | Risk 1 to 5 | What could go wrong (one sentence) | Cheapest test |
|---|---|---|---|---|
| | | | | |

**Weighted decision matrix**

| Criterion | Weight (adds to 100) | Option A | Option B | Option C |
|---|---|---|---|---|
| | | | | |
| **Weighted total** | 100 | | | |
