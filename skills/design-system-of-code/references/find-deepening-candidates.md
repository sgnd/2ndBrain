# Finding deepening candidates

Adapted from the `improve-codebase-architecture` skill of mattpocock/skills (MIT). Its report page, which loaded scripts from content delivery networks and opened a browser window, is replaced here by a plain text report. See `../SOURCES.md`.

A deepening candidate is a refactor that turns shallow modules into a deep one. The aim is testability, and code that a newcomer or an agent can navigate.

## Rules for the survey

- The survey only reads. It edits nothing, fetches nothing from the network and opens no window.
- Write the report as Markdown in the conversation. Write a file only if the person asks for one, and then in the place they name.
- Use the vocabulary of `deep-modules.md` for design, and the project glossary for the domain. If the glossary defines "Order", write "the Order intake module", not "the FooBarHandler" and not "the Order service".

## Step 1: Decide where to look

Scope before you scan. Deepening pays off where code changes, so weight recent change.

- If the person named a module, a subsystem or a pain point, take it and skip the search.
- Otherwise read the history (`git log --oneline`, then by path or with a shortlog of changed files) to find hot spots: files and folders that keep coming up. Let those pull your attention first.
- If changes are scattered with no hot spot, widen the net.
- Read the glossary and any decision records that cover the area before you read code.

## Step 2: Walk the code and note friction

Explore organically. Do not follow a rigid heuristic. Note where you feel friction:

- Understanding one concept needs bouncing among many small modules.
- Modules are shallow: the interface is nearly as complex as the body.
- Pure functions were extracted for testability, but the real bugs sit in how they are called (no locality).
- Tightly coupled modules leak across their seams.
- Parts are untested or hard to test through their current interface.

Apply the deletion test to anything you suspect is shallow: would deleting it concentrate complexity or only move it? "Concentrates" is the signal.

If the codebase is large and the environment has helpers with fresh context, one helper can do this walk and report back. Otherwise do it yourself in passes by directory.

## Step 3: Report candidates

For each candidate give:

| Field | Content |
|---|---|
| Files | Which files and modules are involved |
| Problem | Why the current structure causes friction, with one concrete example from the history |
| Change | What would change, in plain words |
| Benefit | In terms of locality and leverage, and how tests improve |
| Before / after | A small text diagram of the call shape, or a short list of the interfaces |
| Strength | Strong, worth exploring, or speculative |

Text diagram example:

```
Before:  handler_a -> load_template -> resolve_recipient -> pick_channel -> limit -> send
         handler_b -> load_template -> resolve_recipient -> pick_channel -> limit -> send
         (six handlers, five modules, the order lives in the handlers)

After:   handler_a -> notifier.send(event)
         handler_b -> notifier.send(event)
         notifier owns: template, recipient, channel, limit
         notifier has one port: transport (real adapter, in-memory adapter)
```

End with a Top recommendation: which candidate to take first and why. Do not draft new interfaces yet. Ask which candidate the person wants to explore.

## Conflicts with decision records

If a candidate contradicts an existing decision record, list it only when the friction is large enough to justify reopening the decision. Mark it clearly, for example: "contradicts decision 0007, but worth reopening because the constraint it assumed is gone". Do not list every theoretical refactor that a record forbids.

## Step 4: Walk the chosen candidate

After the person picks one, work through the decision tree with them, one question at a time, each with your recommended answer so they can say "yes" and move on:

- the constraints and the callers;
- the dependencies, by category, and the seam;
- the shape of the deepened module and what sits behind it;
- which existing tests survive, which are replaced.

As decisions settle, keep the model current (see `domain-model.md`):

- Naming the deepened module after a concept that is not in the glossary: propose the term (it goes into the file once the person agrees).
- Sharpening a fuzzy term: propose the glossary update on the spot.
- A candidate rejected for a lasting reason: offer to record it as a decision so a later review does not suggest it again. Skip ephemeral reasons ("not worth it this month") and self-evident ones.
- Wanting alternative interfaces: use `design-it-twice.md`.

## Sizing the work

A deepening that touches more than one module's callers is a refactor in steps. Order the steps so that each one leaves the tests green: introduce the new interface, move one caller, move the next, delete the old pieces last, and retire their tests by the test-deletion rule in `deep-modules.md`. The person decides when to start. Make no commit, push or release that was not asked for. If one was asked for, do the checks first, say in one line what you are about to do, do it and report the result.
