---
name: plan-product
description: "Use when a product or feature is still an idea or a plan: to understand the problem, write the requirements, choose what to build first, or test the plan before launch. Also use to review an existing requirements document, roadmap or backlog."
---

# plan-product

A product plan exists to let a team decide and start. This skill takes a vague idea to a short, checked plan: who has the problem, what we build first, what we leave out, how we will know it worked, and what could make it fail.

## When to read this skill

- Someone has an idea, a request or a complaint and no written plan yet.
- A requirements document (PRD, spec) must be written or reviewed.
- There are more ideas than time and an order is needed.
- A roadmap lists features and should state outcomes.
- A launch or a large build is near and the plan has not been attacked.
- The plan or a design hangs on one question that is cheaper to try than to argue about: whether a state model holds up, or how a screen should look.

## The method

Work the steps in order. Skip a step only when its output already exists, and say that you skipped it.

### 1. Name the decision

Write one sentence: "The decision this plan supports is ... , and ... decides." If nobody can say what is being decided, ask once with your recommended sentence (see the rules for gathering below), write the plan on that recommendation marked as an assumption, and do not call the plan ready until the person confirms the decision. A plan without a decision turns into a document nobody uses.

### 2. Understand the problem before the solution

Collect what is known: files, notes, support messages, interviews, numbers. Then answer the seven questions below, each in one or two lines. A question you cannot answer is an open assumption, not a blank to fill with a guess.

| # | Question | A good answer |
|---|---|---|
| 1 | Who has the problem? | A specific kind of person in a specific situation. "Developers" fails. "A solo developer who deploys by hand on Fridays" passes |
| 2 | What is the pain? | How often, how bad, what they do today, what it costs in time or money |
| 3 | Why now? | What changed that makes this possible or necessary |
| 4 | What is the smallest version that proves the idea? | One path, one kind of person, finished |
| 5 | What are we not building? | At least two named things |
| 6 | How will we know it works? | One metric with a number and a date, not a feeling |
| 7 | What is the best alternative today? | What they use instead, including "do nothing" |

Rules for gathering:

- Ask the person only what only they know: their evidence, their users, their success measure. Read everything else yourself: the files, notes and code you have. The web is different: a search or a page fetch sends text out of this session. Before you use it, tell the person which sources or search terms you would use, and ask first. Keep private details of the product out of search terms. Without a yes, list the sources you would check and mark each fact that depends on them as open.
- When you must ask, send all questions in one round, number them, and give your recommended answer to each, worded so that "yes" accepts it. Then carry on with the recommendation, mark it as an assumption, and change course if the answer differs. Do not wait idle.
- Facts about the market or competitors come from sources you can name. Read `references/market-research.md` before putting a number about a market into a plan.
- Customers describe problems well and solutions badly. Record the problem they describe, not the feature they ask for.

For a deeper method (interview rounds, jobs to be done, the opportunity tree, ideal customer profile, assumption lists), read `references/understand-the-problem.md`.

### 3. Pick the first segment

Define segments by the job people are trying to do and the problem in the way, not by age or job title. Choose one or two for version one and say why those first. Everything for the other segments goes under "later".

### 4. Write the requirements

Use the lean PRD in `references/prd-template.md`: eight sections, about one to two pages (roughly 600 to 1,000 words). The two sections that carry the plan are the market segments and one value proposition per segment, written in six parts: who, why, what before, how, what after, alternatives.

Rules for the document:

- Complete means no gap that blocks a decision about version one. It does not mean every question answered.
- A section with little to say gets a line or two. A section with nothing to say is left out. Do not write "TBD": it hides a gap that a reader would otherwise see and decide on.
- What you do not know goes under assumptions and open questions, marked as such. It never appears in the body as fact, because a reader will build on it as if it were checked.
- Write short sentences in plain words, for a reader who was not in the room.
- A fuller spec, user stories and acceptance criteria are written when the person asks for them. The template says how.
- Save the file where the project keeps its notes and give it a name that follows its neighbours. If there is no such place, propose one and ask.

To review a document someone else wrote, use the review questions at the end of the template. Return the gaps first, then the cuts.

### 5. Choose what comes first

Order problems before features. Use the right tool for the job:

| You are ordering | Use | Formula |
|---|---|---|
| Customer problems | Opportunity score | Importance x (1 - Satisfaction), both on a 0 to 1 scale |
| A handful of ideas, quickly | ICE | Impact x Confidence x Ease, each 1 to 10 |
| Many ideas with different reach | RICE | (Reach x Impact x Confidence) / Effort |
| Understanding what delights or only satisfies | Kano | Must-be, performance, attractive, indifferent. Understanding only, not ranking |
| Requirements for a fixed release | MoSCoW | Must, should, could, won't. Use with care: it comes from project management, not product discovery |

Details, worked numbers and the traps are in `references/prioritize-and-roadmap.md`. When you have no customer data, the items are one person's own tasks, the main question is risk, or several people must agree on several criteria, use the Eisenhower matrix, impact against effort, risk against reward or the weighted decision matrix in `references/prioritize-with-matrices.md`, which also holds a blank template for each method. Three rules hold for every method:

- Score alone first, or collect votes before the discussion, so the loudest opinion does not anchor the rest.
- A score is a way to start the conversation. If the order surprises you, find out why before you change the numbers.
- Write the order down with the reason for each of the top three and for the first thing left out.

Turn a feature roadmap into an outcome roadmap: each line reads "Enable [segment] to [outcome] so that [business result]", with a metric and a time window (quarters, not dates). The same reference shows how, how to pick a north star metric with three to five input metrics, and holds a nine-box strategy canvas for when the plan needs a strategy first.

Incoming requests (issues, ideas, feedback) go through the triage states in the same reference: needs triage, needs info, ready for an agent, ready for a person, will not do. A rejected idea is written down once with its reason so it is not argued again.

### 6. Slice the work into tickets

Cut the plan into thin vertical slices: each slice goes through every layer, can be shown or verified on its own, and fits one fresh working session. Give each slice the tickets that block it. A wide mechanical change (a rename across the whole code base) is the exception and follows the expand, migrate, contract order. See `references/slice-into-tickets.md`. Hand the tickets to `work-with-agents` for briefing and running.

### 7. Test the plan

Do these three attacks, in this order, before the plan is called ready. They find different things.

1. **Assumptions.** List what must be true across eight risk areas (value, usability, viability, feasibility, ethics, go-to-market, strategy, team). Give each a confidence and the cheapest test.
2. **Red-team.** List the claims the plan stands on. State the strongest version of each, then attack that. Keep three to five. For each: "Fails if ...", evidence to get this week, a kill criterion, the cheapest test. Say plainly what is well reasoned. Do not invent a weakness: a false one sends the team to fix something that is fine.
3. **Pre-mortem.** Imagine launch is in 14 days and it failed. Sort the reasons into tigers (real, act on them), paper tigers (overblown, write down why), elephants (nobody has said them out loud; say them, then sort again as tiger or paper tiger; a risk you are unsure about counts as a tiger). Sort the tigers into launch-blocking, fast-follow within 30 days, and track. Every launch-blocking tiger gets a mitigation, an owner and a date.

Templates and a worked example are in `references/test-the-plan.md`. When the cheapest test of an assumption is a throwaway prototype of the logic or of the look, follow `references/prototype-to-answer-a-question.md`.

### 8. Record

Write down the decisions taken (what, why, how to undo), the assumptions still open, and what was deferred with the reason and what it waits on. Deferred work stays on the list until it is done or the person drops it in so many words.

## How sources disagreed and what this skill chose

| Question | Choice | Reason |
|---|---|---|
| Interview the person at length, or ask at most three questions? | One round of numbered questions, each with a recommended answer, then continue on the recommendation | Long interviews block work; asking only what only the person knows keeps it moving, and the recommendation makes a wrong guess cheap to undo |
| ICE: multiply by ease, or divide by effort? | Multiply by ease (higher is better) | One direction for every score. Ease is effort turned round |
| One prioritization method or nine? | Opportunity score for problems, ICE or RICE for solutions, the others only for their narrow job | A method fits a kind of thing to rank |
| Long, exhaustive user story lists, or lean? | Lean: only the stories that decide version one, more on request | A long list hides the few decisions that matter |
| Pre-mortem or red-team? | Both, red-team first | The red-team tests claims now; the pre-mortem finds what nobody said |
| Publish the spec and tickets to a tracker | Draft them as text. A request to publish them is the yes for exactly those items: say in one line where they go, publish, report. Ask only when the request is wider (more items than named, another tracker, another audience, a change that cannot be undone and was not named); `SPEC.md` section 1 of this library has the full list | Publishing is an outside action that cannot be taken back, and a person who asked should not be asked twice |

## Checks before saying "done"

- [ ] The decision the plan supports and who decides are written.
- [ ] The seven questions are answered or marked as assumptions.
- [ ] Segments are defined by job and problem, and version one names one or two.
- [ ] Every value proposition names the alternative the customer would use without us.
- [ ] The key results measure the "what after" of the value propositions, and the solution delivers the "how". If they do not line up, fix that first.
- [ ] At least two things are named as not built.
- [ ] Every number in the plan has a source or is marked as an estimate.
- [ ] The order of work has a stated reason for the top three.
- [ ] The three attacks were done, and every launch-blocking tiger has an owner and a date.
- [ ] Open assumptions and deferred work are listed.
- [ ] Your reply says what you left out on purpose, so the person can ask for it.

### Standards this serves

- Serves: ISO/IEC/IEEE 29148 (requirements); ISO/IEC 25010 (quality characteristics for non-functional requirements); ISO/IEC/IEEE 12207 technical processes; ISO 9001 8.2; OWASP ASVS as security requirements.
- Leaves: the requirements document with IDs, sources and verification methods, and the traceability table, linked from the evidence register.
- How a standard maps to this work, and what an auditor asks for: `meet-standards`.

## What this skill does not cover

| Need | Use |
|---|---|
| Positioning, copy, pricing, launch, search, app store listing | `grow-product` |
| Splitting work between agents, briefing them, keeping plans in files, handing over | `work-with-agents` |
| Structure, type, colour and states of an interface | `design-interface` |
| Module boundaries, interfaces between parts of the code | `design-system-of-code` |
| Writing the code and tests | the language and test skills of this library |
| Reviewing a change once code exists | `review-code` |
| Legal text (terms, privacy policy, contracts) | a lawyer; this skill does not draft them |

## Reference files

| File | Read it when |
|---|---|
| `references/prd-template.md` | Writing or reviewing a PRD, a spec, or user stories |
| `references/understand-the-problem.md` | The problem is vague: interview rounds, jobs to be done, customer profile, opportunity tree, assumptions, competitor analysis |
| `references/market-research.md` | A plan needs a market size, a competitor table, or a claim with a number |
| `references/prioritize-and-roadmap.md` | Ordering work, rewriting a roadmap, picking a metric, the strategy canvas, triaging requests |
| `references/prioritize-with-matrices.md` | No customer data, one person's own tasks, risk is the main question, or several people must agree on several criteria: Eisenhower, impact against effort, risk against reward, weighted decision matrix, and blank templates for all nine methods |
| `references/slice-into-tickets.md` | Turning a plan into tickets |
| `references/test-the-plan.md` | Assumptions, red-team, pre-mortem, a worked example, the gate before launch |
| `references/prototype-to-answer-a-question.md` | One question about a state model or a look is cheaper to try than to argue: a logic prototype or UI variants, and what to do with the answer |
| `SOURCES.md` | Where each part came from, under which license |
