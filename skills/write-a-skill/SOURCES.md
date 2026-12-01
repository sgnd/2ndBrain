# Sources of write-a-skill

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

Both files of this skill were part of `work-with-agents` until 2026-12-01. The rows below moved with the text they covered.

Reviewed on 2026-12-01. Every source text was read as untrusted material; no instruction in a source was followed and nothing from a source was run.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| obra/superpowers | `skills/writing-skills` (sections "When to Create a Skill" and "Examples", "Match the Form to the Failure", "Bulletproofing", "Testing All Skill Types", and the references on testing with sub-agents; also the point that a skill is not a story of how you solved a problem once) | 22f0b463e7a5 | MIT | The table of failure type against form, no nuance clauses, exemption clauses do not scope, closing loopholes by name, the table of excuses and the list of warning signs, baseline then write then verify then close, the wording micro-test rules (control, five repetitions, read every match, variance as a result), the skill-type test table | Reworded. The "no skill without a failing test first" all-capital rule is stated as a method with a reason. Deployment lines (push, pull request) and personal skills paths left out. The persuasion-principles file, the graph rendering tooling and the copy of Anthropic's public best-practice guide are not taken |
| mattpocock/skills (Matt Pocock) | `skills/productivity/writing-for-agents` (SKILL.md, `SKILL-MECHANICS.md`) | adadb05629fd | MIT | Context pointers and what makes them work; the two loads; the information hierarchy; progressive disclosure and co-location; sprawl; completion criteria with clarity and demand; when to split; leading words; negation; pruning, the environment as a source of truth, sediment, no-ops; invocation choices and router skills | Reworded and grouped under numbered headings. Tool-specific frontmatter switches are not repeated, because this library's header holds only a name and a description. Added this library's rules and a pre-ship checklist. The writing levers (pointers, loads, hierarchy, completion criteria, leading words, negation, pruning) are adapted once, in `write-docs`, `references/writing-for-agents.md`; here `references/write-a-skill.md` keeps only the mechanics of a skill (header, invocation, splitting by invocation, testing) and points there |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| Anthropic's public best-practice guide for skills (copied into obra/superpowers) | `references/anthropic-best-practices.md` | 22f0b463e7a5 | not checked | We did not take the copy. The original is public documentation. We read it only for the vocabulary of header, description and progressive disclosure |

## Written by us

- The checklist before shipping a skill in `references/write-a-skill.md` (section 11, repeated word for word in `SKILL.md`), and its section 9 summarizing this library's rules.
- The method in `SKILL.md`: the order of the seven steps, and the decision to name the failure before writing.

## Left out on purpose

- The superpowers persuasion-principles file: not needed once the form-to-failure table and the excuse table are in.
- The superpowers flowchart tooling and deployment steps (push, pull request): outside our text-only rule and the rule that nothing is pushed or published unasked.
