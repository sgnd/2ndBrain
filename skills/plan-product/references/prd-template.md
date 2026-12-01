# Requirements: the lean PRD, the spec, and user stories

Read this when writing or reviewing a product requirements document. It holds the template, the six-part value proposition, a spec variant for work handed to agents, and user stories with acceptance criteria.

## 1. Lean by default

A first PRD is the shortest document that lets the team decide and start: about one to two pages, roughly 600 to 1,000 words. A PRD with two or three segments may run longer. Every section stays as short as it can be. Write a longer version only on request.

- Complete means no gap that blocks a decision about version one.
- The questions under each section below are a menu. Answer the ones that matter for this plan.
- A section with little to say gets a line or two. Contacts can be left out entirely when unknown. Do not list roles to fill in later.
- Market segments and value propositions are always included. They are the spine.
- Do not invent. What you do not know goes in section 7.4, marked as an assumption or a question.

## 2. Before writing

Think these through first. They stay out of the document.

1. What problem, for whom?
2. How will we know it worked?
3. What is the smallest first version that tests it?

If the problem, the target people or the success measure is missing, ask once: send all the questions in one round, numbered, each with your recommended answer, and ask only what only the person knows. Then write the draft on your recommendations, mark each one as an assumption, and change course if the answers differ. Do not wait idle, and do not hand the plan on or publish it until the person has confirmed it.

Research where it helps: market, alternatives, rules, what changed recently. Use what the person gave you. For the web, name the sources you would use and ask first (the web rule in `SKILL.md`). Name the source next to each claim. A finding goes into the document only if it changes a decision. Everything else goes in your reply as notes.

## 3. The eight sections

**1. Summary** (2 to 3 sentences). What is this, for whom, and why now?

**2. Contacts** (optional). Name, role, comment for key people. Leave out when unknown.

**3. Background.** What the initiative is about. Why now: what changed or became possible.

**4. Objective.** What it is and why it matters to customers and to the company. One line on fit with the strategy, if relevant. One to three key results, each measurable, in the form "from X to Y by date".

**5. Market segments** (always). For whom are we building? Define segments by the problem or job, not by demographics. Focus version one on one or two segments, because a first version that serves many segments is hard to test and serves none well. List constraints.

**6. Value propositions** (always, one per segment). Six parts, starting from the customer and naming the alternatives:

| Part | Question |
|---|---|
| Who | Which segment from section 5 |
| Why | What job are they trying to get done, and what is in the way |
| What before | How they do it today and what hurts |
| How | How our solution gets the job done (the key capability; section 7 holds the features) |
| What after | The better result, and what becomes possible that was not |
| Alternatives | What they would use without us, and why they would pick us |

Finish each with a statement of one or two sentences. The lean version gives each part a line or two. A fuller version may add a comparison against the alternatives on the factors buyers weigh.

This section is the spine. Section 7 delivers the "how". The key results in section 4 measure the "what after". If they do not line up, fix that before anything else.

**7. Solution**

- 7.1 Experience: the key flow, or a link to sketches. Skip if there are none yet.
- 7.2 Key features: the must-haves for version one, a line or two each.
- 7.3 Technology: optional, only if it changes the plan.
- 7.4 Assumptions and open questions: what we believe but have not proven, and what we still need to find out.

**8. Release.** What is in version one, what comes later, what we are explicitly not doing. A rough duration in relative terms (weeks, quarter), not exact dates.

## 4. Writing rules

- Plain words. Write for a reader who is not an expert. Short sentences.
- A number or a named group beats an adjective.
- Non-goals matter as much as goals.
- Put the file where the project keeps notes; name it like its neighbours. Do not create a new naming pattern.
- In your reply, add one line naming what you skipped on purpose (for example competitor analysis, detailed flows, rollout plan), so the person can ask for it.

## 5. Reviewing an existing PRD

Ask, in this order:

1. Is anything missing that blocks a decision about version one?
2. Are market segments there? Does each have a six-part value proposition?
3. Does the solution deliver the "how", and do the key results measure the "what after"?
4. Are assumptions marked as assumptions?
5. What could be cut without losing anything the team needs?

Return the gaps first, then the cuts.

## 6. The spec variant (work for agents or a build team)

A PRD says what and why. A spec adds what a builder needs to start without asking. Write it from what is already known. Do not interview again; synthesize.

1. **Problem statement**, from the user's side.
2. **Solution**, from the user's side.
3. **User stories**: the stories that decide version one (see section 7). A long, complete list only when asked.
4. **Decisions already made**: choices about modules, interfaces, data, and behavior that a builder should not reopen. Describe them as behavior and contracts, not file paths or code snippets, which go stale. Where a prototype produced a snippet that says a decision more exactly than prose (a state machine, a schema, a type shape), include only that part and say it came from a prototype.
5. **Testing decisions**: where the feature will be tested. Prefer existing test seams over new ones, use the highest seam that can show the behavior, and aim for as few seams as the feature needs. Check the choice with the person.
6. **Out of scope**: named, so nobody gold-plates.
7. **Open questions**.

Use the words of the project's glossary and respect the decisions already recorded in the area. A spec is a draft text until the person asks to publish it to a tracker; that request is the yes for exactly that spec (see the publishing row in `SKILL.md`).

## 7. User stories

A story has three parts (the three C's): a **card** (title and one line), a **conversation** (the intent, discussed), and **confirmation** (acceptance criteria that anyone can check).

Check each story against INVEST: independent, negotiable, valuable, estimable, small, testable.

Template:

```
Title: Recently viewed
As a shopper, I want to see a "Recently viewed" section on a product page,
so that I can get back to items I looked at.

Acceptance criteria:
1. The section shows at the bottom of the product page for any user who has viewed at least one product.
2. It is hidden on the first product page of a session.
3. The current product is not in the list.
4. Each card shows image, title and price.
5. Each card says when it was viewed ("5 minutes ago").
6. Clicking a card opens that product page.
```

Rules:

- Four to six criteria per story. Each is observable and has a clear pass or fail.
- Include one edge case and, where it applies, one note on speed or accessibility.
- Stories are independent: they can be built in any order. Each is sized for a short build cycle.
- Link to the design if there is one. Do not describe pixels in the story.
- Write in plain words a newcomer understands.
