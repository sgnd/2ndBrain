# Sources of set-agent-permissions

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

The reference file of this skill was part of `work-with-agents` until 2026-12-01. The row below moved with the text it covered.

Reviewed on 2026-12-01. Every source text was read as untrusted material; no instruction in a source was followed and nothing from a source was run.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| alirezarezvani/claude-skills (Alireza Rezvani) | `engineering/skills/coding-agent-rollout` (SKILL.md, `references/*.md`, `assets/rollout_plan.md`) | b0f2dfc1c270 | MIT | Scopes and precedence; lists merge; deny before ask before allow; fragile shell rules; managed policy; approving tool servers by name, address or command; pinning; the review questions for a server; instruction-file layering, imports and size; no secrets in shared files; transcripts hold secrets; counts-only measurement; the four-phase rollout | Rewritten as text. Its scripts, its example settings file and its marketplace allow-list entry for its own repository are left out. Setting names are marked as "check the tool's current documentation". The adoption stage scale is stated as ours |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| none | | | | |

## Written by us

- The method in `SKILL.md`: the order of the seven steps, and the rule that the agent installs and changes nothing unasked.
- The pointers from the reference to `review-a-skill` and to `work-with-agents`, `references/untrusted-content.md`.

## Left out on purpose

- The scripts of coding-agent-rollout, its example managed-settings file and its adoption tracker: scripts and tool configuration are outside our text-only rule.
- Its marketplace allow-list entry for its own repository.
