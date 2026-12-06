---
name: write-a-skill
description: "Use when you create, restructure, split or test an agent skill: its folder, its header, its description, the form of its rules, and proving with a fresh agent that it works."
---

# write-a-skill

A skill is text an agent loads before it does a kind of work. It earns its place only if an agent behaves better with it than without it. This skill covers the mechanics of a skill: when one is worth writing, its folder and header, the form of a rule, when to split it, and how to test it with a fresh agent. It does not cover how the text reads: that is `write-docs`.

## When to read this skill

- You are about to write a new skill, or restructure or split an existing one.
- You are writing or changing the header or the description of a skill.
- An agent skips a rule of a skill, and you have to change the rule so that it holds.
- You need to show that a skill works before it is shared.

## The method

### 1. Decide whether a skill is the right thing

Write a skill when the technique was not obvious to you, you would use it again across projects, it applies broadly and others would gain from it. A skill is a reference for proven techniques, not the story of how you solved one problem once.

Do not write one for a one-off fix, for a practice that is well documented elsewhere, for conventions of one project (they go in the project's instruction file), or for a constraint that a script or a pattern check can enforce. Automate what can be checked. Save writing for judgment.

### 2. Name the failure first

Before you write a line, name the failure you saw in an agent's behavior, in its own words if you can. For a rule the agent breaks under pressure, run the baseline of step 6 first. If you cannot show a failure, check the need another way and say how.

### 3. Set up the folder and the header

- The folder is named with lowercase letters and hyphens, in English, and says the job.
- `SKILL.md` has a header with `name` and `description` only. No tool permissions, no model setting, no hooks, no commands. A header is always in the agent's context, so it holds no order, no address and no install step.
- A description that holds ": " (a colon and a space) or " #" is put in double quotes, with the same words. Unquoted, it is not valid YAML, and GitHub and strict readers refuse the whole header. `sh skills/check-headers.sh` checks every header of the library (`references/write-a-skill.md`, section 2).
- The description says when to read the skill, in one or two sentences, and lists the cases that should trigger it. It does not summarize the method: an agent that reads a summary of the steps may follow the summary instead of the skill.
- The main file says: when to read it, the method as numbered steps, the checks before "done", what the skill does not cover and which skill does, and the reference files. Longer material goes in `references/`. Keep the main file under about 400 lines.

How the text reads (pointers, the two loads, the information hierarchy, completion criteria, leading words, negation, pruning) is `write-docs`, `references/writing-for-agents.md`. How instruction files load and how long they should be is `write-docs`, `references/agent-instruction-files.md`.

### 4. Match the form of a rule to the failure

The form that stops one kind of failure can make another worse. Use `references/write-a-skill.md`, section 5, to choose:

| What the agent does wrong | Right form |
|---|---|
| Skips a rule under pressure | A prohibition with its reason, a table of the excuses it used with an answer to each, a short list of warning signs |
| Obeys, but the output has the wrong shape | A positive recipe: what the output is, its parts, in order |
| Leaves out a required element | A required field or slot in the template it fills |
| The behavior depends on a condition | A conditional on something the agent can observe |

Two rules for either form: write no "unless it matters" clause, because it reopens the negotiation; and do not rely on an exemption clause to scope a rule, because the rule still reaches what it exempts. When the failure is a skipped rule, close each loophole by name (section 6 of the reference).

### 5. Decide whether to split

Split off a separate skill when there is a distinct trigger you really use, or when another skill must be able to reach it. You pay a new always-loaded description for each skill. In this library a skill does one job, and a stage may get a second skill when one passes about 400 lines. Split by job, not by source.

A skill that only a person invokes by hand costs no context. A skill another skill must reach has to be agent-invoked and carry a description. Section 10 of the reference explains the two kinds and the router skill.

### 6. Test it with a fresh agent

1. **Baseline.** Run a realistic scenario with a fresh agent and no skill. Write down what it did and the excuses it gave, word for word. For a discipline rule, add pressure (time, sunk cost, authority, tiredness, several at once). A scenario with no pressure tests only recital.
2. **Write the smallest skill** that answers those failures. Add no text for cases you only imagined.
3. **Run the same scenarios with the skill.** If the agent still fails, the skill is unclear or incomplete.
4. **Close loopholes.** Add an explicit answer for each new excuse and test again, until the result holds.

For a cheap test of one wording, use a fresh sample per call, a control with no guidance, at least five repetitions, and read every flagged match by hand. If the control shows no failure, stop: there is nothing to fix. Variance is a result: five different readings of five tries means the wording does not bind. The full rules and the table of test types by skill type (discipline, technique, pattern, reference) are in `references/write-a-skill.md`, section 7.

### 7. Check the rules of this library

Before the skill is shared, read it against section 9 of the reference (and, where the library has a `SPEC.md`, its section 1). The checks are:

- Text only, and a clean header.
- Nothing fetched at run time.
- Nothing installed before the exact pinned command and its effect on the project files are shown. A named request is the yes to adding the tool. A command the person gave with a pinned version, or a yes to the one shown, is the yes to run it. A command without a pinned version is shown again with the version pinned and waits for a yes.
- No commit, merge, push, publish, deploy, payment, deletion or send on the agent's own. An explicit request for one is the yes for exactly that action, after the checks and one line on what is about to happen.
- No secret through the agent, no paid product as the default answer, and plain words.

`SPEC.md` section 1 has the full wording of the install and irreversible-action rules. Record the sources: the commit, the license, what you took, what you changed, what you left out and why. The license decides what may be copied; credit alone is not enough.

For the safety review of a skill that someone else wrote, use `review-a-skill`.

## Checks before saying "done"

The same list is in `references/write-a-skill.md`, section 11.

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

## What this skill does not cover

| Need | Use |
|---|---|
| How the text reads: pointers, hierarchy, completion criteria, tone, the length of `AGENTS.md` or `CLAUDE.md` | `write-docs` |
| Whether someone else's skill, plugin, hook or server config is safe to install or copy | `review-a-skill` |
| What an agent may do: permissions, tool servers, plugins, instruction files for a team | `set-agent-permissions` |
| Plans in files, briefs, sub-agents, handover, reading untrusted content | `work-with-agents` |

## Reference files

| File | Read it when |
|---|---|
| `references/write-a-skill.md` | You write or test a skill: when to write one, header, form of a rule, closing loopholes, testing, examples, invocation, the checklist before shipping |
| `SOURCES.md` | You want to know where each part came from, under which license |
