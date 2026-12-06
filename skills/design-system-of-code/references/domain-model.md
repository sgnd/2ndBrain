# Domain model: glossary and decision records

Adapted from the `domain-modeling` skill of mattpocock/skills (MIT), with the supersede rule changed by us. See `../SOURCES.md`.

Build and sharpen the project's domain model while you design. This is the active discipline: challenge terms, invent edge cases, and put the glossary entries and decisions into words the moment they settle, then write them to the files once the person agrees. Merely reading a glossary for vocabulary is a one-line habit, not this.

## File layout

Most repositories have one context:

```
/
  GLOSSARY.md
  docs/
    adr/
      0001-event-sourced-orders.md
      0002-relational-store-for-the-write-model.md
  src/
```

If a `GLOSSARY-MAP.md` exists at the root, the repository has several contexts. The map says where each lives:

```
/
  GLOSSARY-MAP.md
  docs/adr/                    system-wide decisions
  src/
    ordering/
      GLOSSARY.md
      docs/adr/                decisions of this context
    billing/
      GLOSSARY.md
      docs/adr/
```

Create files lazily, only when you have something to write, and only once the person has asked for it or agrees: offer the file and its first entry, and write it after a yes. A request to create the glossary or to keep the docs up to date is that yes. If no glossary exists, offer one when the first term is settled. If no `docs/adr/` exists, offer it when the first record is needed. When several contexts exist, infer which one the topic belongs to. If unclear, ask.

## During a design session

**Challenge against the glossary.** When a term conflicts with the glossary, say so at once: "The glossary defines 'cancellation' as X, but you seem to mean Y. Which is it?"

**Sharpen fuzzy language.** When a word is vague or overloaded, propose one precise word: "You say 'account'. Do you mean the Customer or the User? They are different things."

**Use concrete scenarios.** When relationships are discussed, test them with specific cases that probe edges: a refund after the order is closed, an invoice with two payers, a booking that spans midnight. Cases force precision where abstract talk does not.

**Cross-check with the code.** When someone says how something works, check whether the code agrees. If not, say so with the line: "The code cancels whole Orders, but you just said partial cancellation exists. Which is right?"

**Update the glossary inline.** When a term settles, put the entry in your reply right then (term and meaning), and write it to the file once the person agrees or has asked you to keep the docs up to date. Do not batch.

A glossary is a glossary and nothing else. It holds no implementation details. It is not a spec, a scratch pad or a place for decisions.

## Glossary format

```md
# {Context name}

{One or two sentences: what this context is and why it exists.}

## Language

**Order**:
A request from a customer to buy something, which the business agrees to fulfil.
_Avoid_: Purchase, transaction

**Invoice**:
A request for payment for an **Order**, sent to its **Customer** after delivery.
_Avoid_: Bill, payment request

**Customer**:
A person or organisation that places an **Order**.
_Avoid_: Client, buyer, account
```

Rules:

- Be opinionated. When several words name one concept, pick the best and list the others under `_Avoid_`.
- Keep definitions tight: one or two sentences. Define what a thing is, not what it does.
- Bold other glossary terms inside a definition and let the sentence say how they relate.
- Include only terms specific to this project's context. General programming ideas (timeouts, error types, utility patterns) do not belong, even if the project uses them a lot. Ask: is this concept unique to this context?
- Group terms under subheadings when clusters appear. A flat list is fine when all terms belong to one area.

### The map file for several contexts

```md
# Glossary map

## Contexts

- [Ordering](./src/ordering/GLOSSARY.md): receives and tracks customer orders
- [Billing](./src/billing/GLOSSARY.md): creates invoices and takes payment
- [Fulfilment](./src/fulfilment/GLOSSARY.md): picks and ships

## Relationships

- Ordering to Fulfilment: Ordering emits `OrderPlaced`; Fulfilment consumes it to start picking.
- Fulfilment to Billing: Fulfilment emits `ShipmentDispatched`; Billing consumes it to create invoices.
- Ordering and Billing share the types `CustomerId` and `Money`.
```

## Decision records

A decision record (often called an ADR) lives in `docs/adr/` with a sequential name: `0001-slug.md`, `0002-slug.md`. Scan the folder for the highest number and add one.

### When to write one

All three must hold:

1. **Hard to reverse.** Changing your mind later costs real effort.
2. **Surprising without context.** A future reader will wonder why it was done this way.
3. **The result of a real trade-off.** There were genuine alternatives and you chose for stated reasons.

If it is easy to reverse, skip it: you will just reverse it. If it is not surprising, nobody will ask. If there was no real alternative, there is nothing to record beyond "we did the obvious thing".

What usually qualifies:

- The shape of the architecture ("one repository for all services", "writes are event-sourced, reads are projected into a relational store").
- How contexts talk ("Ordering and Billing exchange events, not synchronous calls").
- A technology choice with lock-in: the database, the message bus, the sign-in provider, the deployment target. Not every library, only the ones that would take a quarter to swap.
- Boundary and scope decisions, including the explicit no's ("customer data is owned by Customers; others hold only its id").
- A deliberate deviation from the obvious path ("hand-written SQL instead of an ORM because of X"). It stops the next engineer from "fixing" it.
- A constraint the code does not show ("response under 200 ms because of a partner contract", "no cloud provider X for compliance reasons").
- A rejected alternative whose rejection is not obvious, so nobody proposes it again in six months.

### Format

```md
# {Short title of the decision}

{One to three sentences: the context, what was decided, and why.}
```

That is enough. A record may be one paragraph. The value is in recording that a decision was made and why, not in filling sections. Add these only when they carry real value:

- **Considered options**: when the rejected alternatives are worth remembering.
- **Consequences**: when downstream effects are not obvious.

### When a decision changes

The code says what the program does and stays the source of truth for it. A record adds why. When the code moves on:

1. Write a new record for the new decision. In its Considered options, list the old approach: "we did this, and dropped it, because ...".
2. Remove the old record in the same change. Version control keeps it. The new record names the old one by number and title, so a reader who follows an old link can find it in the history. Update links to it from code comments and docs in the same change.
3. Delete a record that fails the three-part bar above only when the person asks for it. That is cleanup, not a replacement.

A project that keeps its records in a notes folder outside version control moves the old record to the notes' trash folder instead, and the new record links to it (`write-docs`, section 4, "Replace, do not stack").

## Checks

- [ ] Every domain noun in the task matches a glossary term, or a new term was settled and offered (written once the person agreed).
- [ ] No two words in code or docs name one concept; no one word names two.
- [ ] The glossary holds no implementation detail.
- [ ] A record exists only where all three conditions hold.
- [ ] A replaced record is gone from the folder in the same change, and the new record names it.
