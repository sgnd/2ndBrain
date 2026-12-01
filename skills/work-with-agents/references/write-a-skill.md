# Write a skill or an agent instruction file

Read this when you create or edit a skill, an `AGENTS.md`, a `CLAUDE.md` or any document that an agent reads before it works.

Adapted from mattpocock/skills `writing-for-agents` and its skill mechanics (MIT), and from the sections on choosing a rule's form and on testing skills in obra/superpowers `writing-skills` (MIT). The superpowers persuasion-principles file, its flowchart tooling and its deployment steps are left out. See `SOURCES.md`.

## 1. What this is about

The packaging differs (a skill, an instruction file, a document reached by a pointer). The writing does not. The same levers make each one predictable, because the agent takes the same process every run, even if the output differs.

A skill is a reference for proven techniques, patterns or tools. It is not a story of how you solved a problem once.

## 2. When to write one

Write a skill when:

- the technique was not obvious to you,
- you would use it again across projects,
- it applies broadly, and
- others would gain from it.

Do not write one for a one-off fix, for a practice that is well documented elsewhere, for conventions that belong to one project (put those in the project's instruction file), or for a mechanical constraint that a script or a pattern check can enforce. Automate what can be checked. Save writing for judgment.

## 3. The header and the description

The header of a skill holds only a `name` and a `description`. Nothing else: no tool permissions, no model setting, no hooks, no commands. Anything in a header is always in the agent's context, so the description holds no order, no address and no install step.

The description says when to read the skill, in one or two sentences. State the cases that should trigger it. Do not summarize the method: an agent that reads a summary of the steps may follow the summary instead of reading the skill.

Names use lowercase letters and hyphens, in English, and name the job.

## 4. Context pointers

A **context pointer** is a reference held in the agent's context that names material outside it and says when to reach for it. A skill's description is one. A line in an instruction file that names a document is the same thing.

The wording of the pointer, not the target, decides when and how reliably the agent reaches the material. If a must-have target sits behind a weak pointer, that is a bug of variance. Sharpen the wording first. Put the material inline only if sharpening fails.

A pointer does two jobs: it says what the material is, and it lists the branches that should trigger it. A branch is a distinct case the document handles.

- Put the leading word first, where the pointer does its triggering.
- One trigger per branch. Synonyms for one branch are one branch written twice. Keep only genuinely different branches.
- Cut identity that the body already carries.

Every word of an always-loaded pointer costs on every turn, so it needs harder pruning than the body.

## 5. The two loads

Every document and pointer spends one of two budgets:

- **Context load**: the cost of always-loaded material on the agent's window: a line in an instruction file, a skill description. It costs tokens and attention whether or not it fires.
- **Cognitive load**: the cost on the person: which documents exist and when to reach for each. The person is the index. It is not a cost to minimize. It is the price of human agency. Spend it where human judgment matters and remove it where it does not.

Material that is reached only through a pointer avoids the context load at the price of the pointer's own line. Material with no pointer at all rides entirely on the person's memory.

## 6. The information hierarchy

A document is built from two kinds of content:

- **Steps**: the ordered actions the agent takes.
- **Reference**: definitions, rules and facts consulted on demand.

They mix freely. A recipe is all steps. A review's rules are all reference. The core decision is where each piece sits on a ladder, ranked by how soon the agent needs it:

1. **An in-file step**: the main tier. What the agent does, in order.
2. **In-file reference**: consulted when needed. Often a flat set of peers (every rule of a review on one rung). That is fine.
3. **Disclosed reference**: moved to a separate file, reached through a pointer, loaded only when the pointer fires.

Push too little down and the top grows heavy. Push too much and you hide material the agent needs. That tension is the whole decision.

**Progressive disclosure** is moving material down the ladder so the top stays readable. It is how the hierarchy is protected, not mainly a way to save tokens. The test is branching: put inline what every branch needs, and put behind a pointer what only some branches reach. When a document has steps, reference that should be disclosed but sits in the file buries the steps and makes attending to them a coin flip.

**Keep things together.** Keep a concept's definition, rules and caveats under one heading. Reading one part then brings its neighbors. Scattered material reads badly. (This differs from duplication, which repeats one meaning in two places. Scattering breaks one meaning across many.)

**Sprawl** is a document that is simply too long, even if every line is live and unique. Attention thins across the excess. The cure is the ladder: disclose reference behind pointers, and split by branch or sequence, so that each path carries only what it needs. This library's rule: a skill file of about 150 to 400 lines, longer material in reference files.

## 7. Steps and completion criteria

Every step ends on a **completion criterion**: the condition that tells the agent the work is done. It has two properties:

- **Clarity**: can the agent tell done from not done? A vague bound ("understanding reached") invites **premature completion**: ending the step early because attention slips to being done. The steps still ahead pull. A clear criterion resists. First sharpen the bound. Only if it stays vague and you see the agent rush, hide later steps by splitting the sequence. Hiding works only across a real context boundary (a hand-off or a separate agent). An inline call leaves later steps in view.
- **Demand**: how much it requires. "Every modified model accounted for" forces more careful work than "produce a list of changes". Demand drives the legwork inside a step. It also works on flat reference: "every rule applied" sets an exhaustiveness bar as "every step done" does for a sequence.

The strongest criteria are checkable and exhaustive.

## 8. When to split

Splitting one document in two spends one of the two loads, so split only when the cut earns it:

- **By sequence**: split a run of steps where the later steps tempt the agent to rush the one in front. Keeping them out of view drives more work on the current task. Merging sequences exposes each step to what follows, which invites premature completion.
- **By invocation**: split off a separate skill when there is a distinct trigger word you really use, or when another skill must be able to reach it. You pay a new always-loaded description, so the independent reach has to be worth it.

In this library each skill does one job, and a stage may get a second skill when one passes about 400 lines. Split by job, not by source.

## 9. Leading words

A **leading word** is a compact concept that already lives in the model's training, which the agent thinks with while it follows the document: a "lesson", "fog of war", "tracer bullets". Used as a token, repeated and not explained each time, it builds a clear meaning and anchors a whole region of behavior in a few tokens.

It anchors twice. In the body it shapes execution: the agent reaches for the same behavior whenever the word appears, and inside reference it focuses attention on a class of thing to look for. In a pointer it shapes invocation: when the same word appears in your prompts, your documents and your code, the agent links that shared language to the material.

Look for places to use them. A triad spelled out at three sites, a pointer that spends a sentence on one idea: each can collapse to one token. "Fast, deterministic, low-overhead" becomes "tight". "A loop you believe in" becomes "red" (the loop goes red on the bug, or it does not). You gain twice: fewer tokens and a sharper hook.

Coining a new word works if you define it clearly, but a made-up word recruits no priors. Reach for an existing word first.

## 10. Negation and positive wording

Steering by prohibition brings the forbidden behavior into context and makes it more available, not less. "Do not think of an elephant" leaves only the elephant. State the target behavior ("write one-line comments"). A prohibition earns its place only as a hard guardrail that you cannot phrase positively, and even then pair it with the positive target.

## 11. Match the form to the failure

Before you write guidance, name the failure you saw in the agent's behavior. The form that stops one kind of failure can make another worse.

| What the agent does wrong | Right form | Wrong form |
|---|---|---|
| Skips or breaks a rule under pressure (it knows better and does it anyway) | A prohibition, a table of the excuses it uses with the answer to each, and a short list of warning signs | Soft advice ("prefer", "consider") |
| Obeys, but the output has the wrong shape (bloated, buried verdict, restated spec) | A positive recipe: state what the output is, its parts, in order | A list of "do not" |
| Leaves out a required element of something it does produce | Structure: a required field or slot in the template it fills | Reminders in prose near the template |
| The behavior should depend on a condition | A conditional on something the agent can observe ("if the brief file exists, point to it") | An unconditional rule with exemption clauses |

Why prohibitions fail on shaping problems: under a competing aim ("make the prompt self-contained"), agents negotiate with "do not X". In comparisons of wordings, the prohibition version produced clearly more of the unwanted content than the recipe version, and sometimes more than no guidance at all. Test your own case. Do not reach for a prohibition by habit.

Rules for either form:

- **No nuance clauses.** "Do not X unless it matters" reopens the negotiation. Adding one nuance clause to a recipe that worked made it noisy. Put a real exception in its own conditional on something observable.
- **Exemption clauses do not scope.** "This limit does not apply to code blocks" still suppresses code blocks. If part of the output must be exempt, restructure so the rule cannot reach it.

## 12. Closing loopholes (for discipline rules)

When the failure is that the agent knows the rule and skips it under pressure:

- **Close each loophole by name.** Do not only state the rule. Forbid the workarounds: "do not keep it as a reference", "do not adapt it while you write tests", "delete means delete".
- **Cut off "spirit against letter" arguments** early: breaking the letter of a rule breaks its spirit.
- **Build a table of excuses.** Every excuse the agent used in testing goes in a two-column table: the excuse, and the reality.

  | Excuse | Reality |
  |---|---|
  | "Too simple to test" | Simple code breaks. A test takes seconds |
  | "I will test after" | A test that passes at once proves nothing |

- **Make a list of warning signs** the agent can check itself against ("code before the test", "I already tested it by hand", "this case is different"), followed by one line saying what to do.
- **Add the symptoms of being about to break the rule** to the description, so the skill fires at the right moment.

## 13. Test the skill

Writing a skill is like writing code: you test it. If you did not watch an agent fail without the skill, you do not know whether the skill fixes the right failure.

The cycle:

1. **Baseline (watch it fail).** Run a realistic scenario with a fresh agent and no skill. Write down what it did and the excuses it gave, word for word. For a discipline rule, use pressure: time, sunk cost, authority, tiredness, several at once. A scenario with no pressure ("what does the skill say?") only tests recital.
2. **Write the smallest skill** that addresses those exact failures. Do not add text for imagined cases.
3. **Run the same scenarios with the skill.** The agent should now comply. If it does not, the skill is unclear or incomplete.
4. **Close loopholes.** Where the agent found a new excuse, add an explicit answer and test again, until it holds.

Cheap wording tests come first, before full scenarios:

1. One fresh sample per call. The context is the realistic one in which the guidance will live (the full skill or template, not the sentence alone). The task tempts the failure.
2. Always include a control with no guidance. If the control does not show the failure, there is nothing to fix. Stop. Do not write the guidance.
3. At least five repetitions per wording. One sample lies.
4. Read every flagged match by hand. Automatic counts mistake echoes and quoted bad examples for hits.
5. Variance is a result. When guidance works, the repetitions come out in the same shape. Five different readings of five tries means the wording does not bind. Tighten the form before adding words.

Wording tests check the wording. They do not replace pressure scenarios for discipline skills.

Different skill types need different tests:

| Type | Test with | Success is |
|---|---|---|
| Discipline (rules) | Questions about the rules, pressure scenarios, several pressures at once | The agent follows the rule under the most pressure |
| Technique (how-to) | New scenarios to apply it, variations, missing-information cases | The agent applies it correctly to a new case |
| Pattern (a mental model) | Recognition scenarios, application, counter-examples | The agent knows when it applies and when it does not |
| Reference (facts, commands) | Retrieval scenarios, application, gaps | The agent finds the right fact and uses it correctly |

Do not pressure-test pure reference with no rule to break.

## 14. Examples

One excellent example beats many middling ones. Make it complete, commented on why, from a real case, and ready to adapt. Do not write the same example in five languages. Do not write fill-in-the-blank templates. Do not put code in flowcharts. Use meaningful labels, not "step 3" or "helper 2".

## 15. Pruning

- **One source of truth.** Keep each meaning in one place, so a change is a one-place edit. Duplication costs upkeep and tokens, and inflates a meaning's prominence beyond its real rank.
- **The environment is a source of truth.** Scripts, configuration files, directory layout and `--help` output are sources. A document that restates them is a cache. A cache earns its load only when the lookup is expensive. Write down what the agent cannot find by looking: the unwritten convention, the reason behind a choice, the trap no config file admits.
- **Check relevance.** Does each line still bear on what the document does? A line loses relevance by never bearing on the task, or by going stale as the world changes. Short documents stay relevant more easily. Without pruning the default is **sediment**: stale layers that build up because adding feels safe and removing feels risky.
- **Hunt for no-ops** sentence by sentence. An instruction the model already follows by default says nothing and costs load. The test is whether it changes behavior against the default. It is relative to the model, not to the reader: two people who disagree about a no-op disagree about the default, and settle it by running the document, not by debate. When a sentence fails, delete the whole sentence, not some of its words. A leading word too weak to beat the default ("be thorough") is also a no-op. The fix is a stronger word, not another technique.

## 16. Rules for skills in this library

- A skill is text: a main file and reference files. No hooks, no scripts that run by themselves, no plugin manifests, no tool configuration, no binaries.
- A skill never tells the agent to fetch rules or code from an address at run time. What it needs is in its folder.
- A skill never tells the agent to install anything, add a tool server or run an unpinned download. It says "ask the person first" and names a pinned version.
- A skill never tells the agent to commit, push, publish, deploy, pay, delete or send without being asked.
- A skill never has the agent read, print or paste a key, token, password or private file.
- No paid product as the default answer. A tool is named when the work needs it.
- Plain words. Short sentences. No emoji headings. No capital-letter shouting where a reason would do.
- Each skill says: when to read it; the method as numbered steps; the checks before "done"; what it does not cover and which skill does; and pointers to its reference files.
- A source's license decides what text may be copied. Credit is not enough on its own. Keep a record of sources, with commit, license, what you took, what you changed, what you left out and why.

## 17. Skills that people invoke by hand

A skill can be read by the agent on its own, because its description is always in context, or only by a person who types its name. The first spends context load for discoverability. The second spends cognitive load, because the person must remember it exists.

Choose agent-invoked only when the agent must reach it by itself or another skill must reach it. A skill that only fires by hand costs nothing in context when it is person-invoked. Shared reference that two person-invoked skills both need lives in neither: with no descriptions, neither can fire the other. Put it in a plain file outside the skill system that any skill can point to.

When person-invoked skills multiply past what anyone can remember, write one **router skill** that names the others and when to reach for each. It can only hint, never start them.

(Which of these your tool supports depends on the tool. Skills in this library have a header of only a name and a description, so they are agent-invoked.)

## 18. Checklist before you ship

- [ ] The failure the skill addresses was seen in a baseline run (for discipline rules), or the need was checked another way.
- [ ] The header holds only `name` and `description`. The description says when to read the skill.
- [ ] Each branch has one trigger word in the description.
- [ ] The main file is 150 to 400 lines. Longer material is in reference files, each reached by a pointer.
- [ ] Every step ends in a criterion the agent can check.
- [ ] The wording is positive. Any prohibition is paired with the target behavior.
- [ ] The form matches the failure type.
- [ ] Every meaning is in one place.
- [ ] No sentence is a no-op.
- [ ] One excellent example, not many.
- [ ] No fetch at run time, no install, no secret, no publish.
- [ ] A second reader or a fresh agent used it on a new case and it held.
- [ ] The sources record is complete.
