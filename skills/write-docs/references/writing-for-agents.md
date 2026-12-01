# Writing documents for agents

Read this when you write or edit any document an agent will load: a skill, an `AGENTS.md` or `CLAUDE.md`, a rules file, a prompt template, or a document reached through a pointer. The packaging differs; the writing does not. The same levers make each one predictable, because an agent that reads the document should follow the same process every run, even when the output differs.

For how instruction files are layered and what must stay out of them, read `agent-instruction-files.md`. For the mechanics of skills (header fields, invocation choices, router skills), use `work-with-agents`.

This reference is adapted from the "writing for agents" skill in mattpocock/skills (MIT). See `SOURCES.md`.

## 1. Context pointers

A **context pointer** is a reference held in the agent's context that names some material outside the context and says when to go and get it. A skill's description is one. A line in an instruction file such as "Before a release, read `docs/release.md`" is the same thing.

The wording of the pointer, not the target, decides when and how reliably the material is reached. If a must-have document sits behind a weakly worded pointer, that is a source of variance: sharpen the wording first, and only if that fails, put the material in the main file.

A pointer does two jobs: say what the material is, and list the **branches** (distinct cases) that should make the agent reach for it. Every word of an always-loaded pointer is paid for on every turn, so prune pointers harder than bodies:

- **Put the trigger first.** The leading words do the work.
- **One trigger per branch.** Two phrasings of the same case are one branch written twice. Keep only really distinct cases.
- **Cut what the body already says.** The pointer need not describe the document, only when to open it.

Weak and strong:

| Weak | Strong |
|---|---|
| "This document contains information about our deployment process and may be useful when working with deployments or releases or when you want to know about how we ship." | "Before you deploy or tag a release, read `docs/release.md`." |
| "Database notes (schema, migrations, indexes, queries, performance)" | "Changing a table, an index or a migration: read `docs/database.md`." |

## 2. Two loads

Every document and pointer you add spends one of two budgets:

- **Context load**: material that is always loaded (an instruction-file line, a skill description) uses the agent's attention on every turn, whether or not it is needed.
- **Cognitive load**: on the human. Which documents exist, and when to reach for each. This is not a cost to minimise at all costs: a person must stay able to decide. Spend it where human judgement matters, remove it where it does not.

Material reached only through a pointer avoids context load at the price of one line. Material with no pointer at all depends entirely on someone remembering it exists.

## 3. Information hierarchy

A document has two kinds of content:

- **Steps**: the ordered actions to perform.
- **Reference**: definitions, rules, facts consulted when needed.

They mix freely. A recipe is all steps; a review checklist is all reference. Decide where each piece sits, from most to least immediately needed:

1. **In-file steps**: what to do, in order. The primary tier.
2. **In-file reference**: consulted on demand. A flat set of equal rules (every rule of a review) is fine; it is not a smell.
3. **Disclosed reference**: moved to a separate file, loaded only when a pointer fires.

Push too little down and the top grows. Push too much and you hide what the agent needs. That tension is the whole decision.

**Progressive disclosure** means moving material down the ladder so the top stays readable. It is not mainly about saving tokens: it protects the hierarchy. The cleanest test is branching: what every branch needs stays in the file; what only some branches reach goes behind a pointer. When a document has steps, in-file reference that belongs further down buries the steps, and whether the agent attends to them becomes a coin-flip.

**Co-location** is the within-file partner. Keep a concept's definition, rules and caveats under one heading, so reading one part brings its neighbours along. Scattered fragments of one meaning read badly; so do repeated copies (that is duplication, a different fault).

**Sprawl** is a document that is simply too long even though every line is live. Attention thins. The cure is the ladder: move reference behind pointers, and split by branch or sequence so each path carries only what it needs.

## 4. Steps and completion criteria

Every step should end on a **completion criterion**: the condition that tells the agent the work is done. Two properties matter:

- **Clarity**: can the agent tell done from not done? A vague bound ("until you understand it") invites **premature completion**: the agent drifts toward being finished, pulled by the steps it can see ahead. Sharpen the bound first. Only if it cannot be made sharp, and you can see the rush happening, split the sequence so the later steps are not visible. Hiding later steps works only across a real boundary such as a hand-off or a sub-agent call; an inline call leaves them in view.
- **Demand**: how much it asks for. "Every changed model is accounted for" forces more work than "produce a change list". The digging an agent does inside a step is **legwork**, and the wording of the criterion drives it. The same holds for reference: "every rule applied" sets an exhaustive bar for a list of rules as "every step done" does for a sequence.

The strongest criteria can be checked and cover everything in scope.

| Weak | Strong |
|---|---|
| "Review the changes." | "Every changed file has either a finding or the words 'no finding' next to it." |
| "Make sure tests pass." | "The test command exits 0, and you quote its last line." |
| "Update the docs." | "Each command in the README was run, and its output matches the text." |

## 5. When to split a document

Splitting spends one of the two loads, so split only when the cut earns it.

- **By sequence**: split a run of steps when the steps after the current one tempt the agent to rush it. Keeping them out of view drives more legwork on the current step. The reverse also holds: joining two sequences shows each step what follows and invites hurry.
- **By invocation** (skills only): whether the agent may fire a skill itself or only the person may. See `work-with-agents`.
- **By branch**: when different cases need different material, give each its own file and a pointer to it.

## 6. Leading words

A **leading word** is a compact concept the model already carries from its training and uses to think with while following the document (words like _lesson_, _fog of war_, _tracer bullet_). Repeat it as a term, never as a sentence, and it gathers a distributed definition across the document and anchors a whole region of behaviour in a few tokens.

It works twice: in the body, the agent reaches for the same behaviour each time the word appears; in a pointer, the same word in your prompts, documents and code makes the agent link the material and reach for it more reliably.

Look for passages to collapse:

- "fast, deterministic, low overhead" becomes _tight_ (a tight loop);
- "a loop you trust" becomes _red_, a binary observable (the loop goes red on the bug, or it does not).

You save tokens and give the agent a sharper hook. Inventing a word costs you the definition tokens that a known word gives free, so reach for an existing word first. When you do coin one, define it once, where it first appears.

A word too weak to beat the default is a no-op: "be thorough" changes nothing in an agent that is already thorough-ish. The fix is a stronger word, not a longer sentence.

## 7. Negation

Steering by prohibition drags the forbidden behaviour into the context and makes it more available, not less. Tell a reader not to think of an elephant and the elephant is all there is. The "not" is a weak modifier overrun by the strongly present concept.

Prefer the positive: say the target behaviour ("write one-line comments") so the banned form is never spoken. A prohibition earns its place only as a hard guardrail you cannot phrase positively (never print a secret). Even then, pair it with the positive target so attention lands on what to do ("refer to a secret by its name; print the name").

## 8. Pruning

- **One source of truth.** Keep each meaning in one authoritative place, so a change is a one-place edit. A repeated meaning costs tokens and maintenance and also inflates its prominence beyond its real rank.
- **The environment is a source of truth too.** A script's `--help`, the scripts in `package.json`, a configuration file and the directory layout all answer questions. A document that restates them is a **cache**, worth its load only when the lookup is expensive. Cache what an agent cannot find by looking: the unwritten convention, the reason behind a choice, the gotcha no config admits. Leave one-file, one-command lookups to the environment where they cannot go stale.
- **Relevance.** Check each line: does it still bear on what the document does? A line loses relevance by never bearing on the task (mere exposition, or a branch that should be behind a pointer) or by going stale as the world changes. Shorter documents are easier to keep relevant. Without a pruning habit the default fate is **sediment**: stale layers that stay because adding feels safe and removing feels risky, until you must dig through them to find what is live.
- **No-ops.** An instruction the model already follows by default costs load and changes nothing. The test is whether the behaviour differs without the sentence; and it depends on the model, not on the reader. Two people who disagree about a no-op disagree about the model's default. Settle it by running the document with and without the sentence, not by debate. When a sentence fails the test, delete the whole sentence rather than trimming words.

## 9. A short worked rewrite

Before (an instruction-file section):

```markdown
## Testing
It is very important that you always make sure to thoroughly test your changes before you
consider them complete. We use Go, and tests are run with `go test`. Please do not forget to
run the tests, and don't skip any tests. Be careful and thorough. Tests should be good.
```

Problems: no-ops ("very important", "be careful and thorough"), the command is in the environment (`Makefile` or CI), a prohibition ("don't skip") without a target, and no completion criterion.

After:

```markdown
## Tests
Before you report a change as finished, run `make test` and quote its last line.
A failing test is fixed in code or in the test, with the reason stated; it is not skipped.
New behaviour gets a test that fails without the change.
```

The pointer, if this moved to its own file, becomes: "Before you report a change as finished: `docs/testing.md`."

## 10. Checks before handing over a document for agents

- [ ] Every pointer names the trigger first, with one trigger per distinct case.
- [ ] Always-loaded material is as short as it can be; reference that only some cases need sits behind a pointer.
- [ ] Each step ends on a criterion that can be checked and demands enough.
- [ ] Prohibitions are paired with the behaviour to do instead; the rest is positive.
- [ ] No meaning is stated twice; nothing restates what a command or file already shows.
- [ ] Every line bears on the job; no stale layers; no sentence the agent would follow anyway.
- [ ] A reader who has not seen the project could follow it.
- [ ] No secrets, machine paths or personal preferences (see `agent-instruction-files.md`).
