# Build and test a skill

Read this when you create, restructure or test a skill: its folder, its header, how it is invoked, how to prove that it works on an agent. The wording of a skill, an `AGENTS.md`, a `CLAUDE.md` or any other document an agent reads is the subject of `write-docs`, `references/writing-for-agents.md` (pointers, the two loads, the information hierarchy, sprawl, completion criteria, leading words, negation, pruning), and of `write-docs`, `references/agent-instruction-files.md` (how instruction files load and how long they should be). This file does not repeat them; it covers what is particular to a skill.

Adapted from the skill mechanics of mattpocock/skills `writing-for-agents` (MIT), and from the sections on choosing a rule's form and on testing skills in obra/superpowers `writing-skills` (MIT). The superpowers persuasion-principles file, its flowchart tooling and its deployment steps are left out. See `SOURCES.md` in this skill's folder.

## 1. What a skill is, and when to write one

A skill is a reference for proven techniques, patterns or tools. It is not a story of how you solved a problem once.

Write a skill when:

- the technique was not obvious to you,
- you would use it again across projects,
- it applies broadly, and
- others would gain from it.

Do not write one for a one-off fix, for a practice that is well documented elsewhere, for conventions that belong to one project (put those in the project's instruction file), or for a mechanical constraint that a script or a pattern check can enforce. Automate what can be checked. Save writing for judgment.

## 2. The header and the description

The header of a skill holds only a `name` and a `description`. Nothing else: no tool permissions, no model setting, no hooks, no commands. Anything in a header is always in the agent's context, so the description holds no order, no address and no install step.

The description says when to read the skill, in one or two sentences. State the cases that should trigger it. Do not summarize the method: an agent that reads a summary of the steps may follow the summary instead of reading the skill.

Names use lowercase letters and hyphens, in English, and name the job.

The header is YAML. A plain (unquoted) value cannot hold a colon followed by a space, and a space followed by `#` starts a comment, so a description such as `Use when a feature is still a plan: to write the requirements` does not parse. GitHub then shows an error in place of the header, and a strict reader drops the skill. Put such a description in double quotes and keep the words the same, because agents match on them. A double quote or a backslash inside the text is escaped (`\"`, `\\`). Keep each key on one line. `sh skills/check-headers.sh` fails when a header is not a mapping of exactly `name` and `description`, when `name` differs from the folder, or when a value is not valid YAML.

## 3. The wording

How a skill is worded decides when the agent reaches it and how reliably it acts: read `write-docs`, `references/writing-for-agents.md`. The points that matter most for a skill are the description (a pointer that fires on the right cases and does not summarize the steps), steps that end in a criterion the agent can check, and a main file that discloses reference behind pointers. This library's size rule: a main file of under about 400 lines, longer material in reference files.

## 4. When to split a skill

Split one skill into two only when the cut earns it. Split off a separate skill when there is a distinct trigger you really use, or when another skill must be able to reach it; you pay a new always-loaded description for it. The other reason to split, by sequence, is in `write-docs`, `references/writing-for-agents.md`. In this library each skill does one job, and a stage may get a second skill when one passes about 400 lines. Split by job, not by source.

## 5. Match the form to the failure

Before you write guidance, name the failure you saw in the agent's behavior. The form that stops one kind of failure can make another worse.

| What the agent does wrong | Right form | Wrong form |
|---|---|---|
| Skips or breaks a rule under pressure (it knows better and does it anyway) | A prohibition, a table of the excuses it uses with the answer to each, and a short list of warning signs | Soft advice ("prefer", "consider") |
| Obeys, but the output has the wrong shape (bloated, buried verdict, restated spec) | A positive recipe: state what the output is, its parts, in order | A list of "do not" |
| Leaves out a required element of something it does produce | Structure: a required field or slot in the template it fills | Reminders in prose near the template |
| The behavior should depend on a condition | A conditional on something the agent can observe ("if the brief file exists, point to it") | An unconditional rule with exemption clauses |

Why prohibitions fail on shaping problems: under a competing aim ("make the prompt self-contained"), agents negotiate with "do not X". The source reports, from its own wording tests (unpublished, so treat it as a lead and not as a result), that the prohibition version produced clearly more of the unwanted content than the recipe version, and sometimes more than no guidance at all. Test your own case. Do not reach for a prohibition by habit.

Rules for either form:

- **No nuance clauses.** "Do not X unless it matters" reopens the negotiation. Adding one nuance clause to a recipe that worked made it noisy. Put a real exception in its own conditional on something observable.
- **Exemption clauses do not scope.** "This limit does not apply to code blocks" still suppresses code blocks. If part of the output must be exempt, restructure so the rule cannot reach it.

## 6. Closing loopholes (for discipline rules)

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

## 7. Test the skill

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

## 8. Examples

One excellent example beats many middling ones. Make it complete, commented on why, from a real case, and ready to adapt. Do not write the same example in five languages. Do not offer a template in place of one worked example. Put code in a code block, not in a flowchart. Use meaningful labels, not "step 3" or "helper 2".

## 9. Rules for skills in this library

- A skill is text: a main file and reference files. No hooks, no scripts that run by themselves, no plugin manifests, no tool configuration, no binaries.
- A skill never tells the agent to fetch rules or code from an address at run time. What it needs is in its folder.
- A skill never tells the agent to add a tool server on its own or to run an unpinned download. A request that names a tool or module is the yes to adding it. Before the install runs, the skill has the agent show the exact command with the pinned version and what changes in the project files. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, the agent runs it and does not ask again. A command the person gave without a pinned version is shown again with the version pinned and waits for a yes (`SPEC.md` section 1 of this library has the full wording).
- A skill never tells the agent to commit, merge, push, publish, deploy, pay, delete or send on its own. An explicit request for one of these is the yes for exactly that action: the skill has the agent do its checks first, say in one line what it is about to do, do it and report the result. It asks only when the action is wider than the request (another branch, a force push, more files, another audience) or cannot be undone and was not named. The reason: a person who asked for a merge or a push should not be asked the same thing twice. A skill never says to skip a check or a confirmation the person asked for (`SPEC.md` section 1 has the full wording).
- A skill never has the agent read, print or paste a key, token, password or private file.
- No paid product as the default answer. A tool is named when the work needs it.
- Plain words. Short sentences. No emoji headings. No capital-letter shouting where a reason would do.
- Each skill says: when to read it; the method as numbered steps; the checks before "done"; what it does not cover and which skill does; and pointers to its reference files.
- A source's license decides what text may be copied. Credit is not enough on its own. Keep a record of sources, with commit, license, what you took, what you changed, what you left out and why.

## 10. Skills that people invoke by hand

A skill can be read by the agent on its own, because its description is always in context, or only by a person who types its name. The first spends context load for discoverability. The second spends cognitive load, because the person must remember it exists.

Choose agent-invoked only when the agent must reach it by itself or another skill must reach it. A skill that only fires by hand costs nothing in context when it is person-invoked. Shared reference that two person-invoked skills both need lives in neither: with no descriptions, neither can fire the other. Put it in a plain file outside the skill system that any skill can point to.

When person-invoked skills multiply past what anyone can remember, write one **router skill** that names the others and when to reach for each. It can only hint, never start them.

(Which of these your tool supports depends on the tool. Skills in this library have a header of only a name and a description, so they are agent-invoked.)

## 11. Checklist before you ship

- [ ] The failure the skill addresses was seen in a baseline run (for discipline rules), or the need was checked another way.
- [ ] The header holds only `name` and `description`, and `sh skills/check-headers.sh` passes. The description says when to read the skill.
- [ ] Each branch has one trigger word in the description.
- [ ] The main file is under about 400 lines. Longer material is in reference files, each reached by a pointer.
- [ ] Every step ends in a criterion the agent can check.
- [ ] The wording is positive. Any prohibition is paired with the target behavior.
- [ ] The form matches the failure type.
- [ ] The wording follows `write-docs`, `references/writing-for-agents.md`: every meaning in one place, no sentence that changes nothing.
- [ ] One excellent example, not many.
- [ ] No fetch at run time, no unpinned install, no secret, no commit, push or publish that the skill has the agent do unasked.
- [ ] A second reader or a fresh agent used it on a new case and it held.
- [ ] The sources record is complete.
