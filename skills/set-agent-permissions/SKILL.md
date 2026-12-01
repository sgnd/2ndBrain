---
name: set-agent-permissions
description: Use when you set up a coding agent for yourself or a team: its permission rules, which tool servers and plugins to allow, the instruction files it reads, transcripts and telemetry, and how to tell whether a rollout is used.
---

# set-agent-permissions

One engineer's setup is a preference. A team's setup is a policy. Settings come from several places, lists from different files add up, and a strict rule at one level does not tighten a loose rule at another, so nobody can read the effective policy from one file. This skill is the method for writing the policy down, making it readable and checking it.

## When to read this skill

- You set up a coding agent for yourself or a team, or review its settings.
- You decide which tool servers (MCP), plugins, hooks or skill sources to allow.
- You write or change the instruction files an agent reads in a shared project.
- You decide how long transcripts are kept, or what usage data is collected.
- You plan the rollout of an agent to a group.

## The method

### 1. Know where each setting comes from

List the scopes your tool merges (administrator, command line, one person's local project file, the shared project file, the user file) and which one is strongest. Two facts cause most surprises: lists from different scopes add up instead of overriding, and a deny rule beats an ask rule beats an allow rule wherever it is written. A guardrail that sits in a file anyone can edit is a suggestion, so put the policy where only the administrator can change it. Detail: `references/agent-permissions.md`, section 2.

### 2. Write permission rules for the smallest thing that does the job

- An allowed command prefix runs without asking, every time. Treat an allow for a shell command as "this family runs unasked", not as a sandbox, because rules on the arguments of a shell command are fragile.
- Put destructive families on ask or deny: force pushes, recursive deletes, privilege escalation, piping a download into a shell, publishing, infrastructure apply.
- Do not allow the whole shell with a wildcard.
- Deny reads of secrets: environment files, private keys, cloud credentials, key stores.
- Disable the modes that skip every prompt for shared work.
- A literal secret never goes in a shared settings file, a committed tool-server config or a committed instruction file.

Detail: `references/agent-permissions.md`, section 3.

### 3. Treat hooks, tool servers and plugins as code that runs with someone's credentials

- Allow only hooks the administrator installs. A hook from a repository you do not control runs with your permissions.
- Approve a tool server by its address or exact command, never everything in a project's config.
- Pin what runs: a version for a package, a fixed revision for a plugin source. Update it on purpose.
- Review each new server or plugin with the six questions in section 5 of the reference: who maintains it, what credentials it gets, which tools it exposes, whether it is pinned, whether it sends data off the machine, and who owns it on your side.
- Keep one readable list of what is approved, and compare the real inventory against it.

Do not install or add anything on your own initiative to carry out this method. A request that names a tool is the yes to adding it, not to running the install: show the exact command with the pinned version and what changes in the project files, and run it only after the person confirms that command. This holds even when the request says run it or gives a command: a command the person typed with a pinned version is not yet the confirmation.

### 4. Keep the instruction files safe

A shared instruction file is plain text sent to the model with every request. It holds no credential, no path of one machine and no one person's preferences. Use path-scoped rule files when "always X" and "never X" are true in different folders. After every change, check that each import still resolves, because a broken import fails silently. How files layer, load and how long they should be is `write-docs`, `references/agent-instruction-files.md`.

### 5. Decide on transcripts and telemetry

Session transcripts and prompt history are plain files that can hold secrets the tools read. Set the retention period on purpose and do not collect other people's transcripts. Turn telemetry on only from the administrator's settings, never from a repository file, and keep prompt text and tool inputs off unless a data review says otherwise.

### 6. Measure use without reading sessions

Share counts only: sessions, active days, tool calls by kind, names of skills used. Never share prompts, file contents or tool inputs. Report findings about the rollout, not verdicts on people. A low-use seat is a question about access, training or blocked work. The scale and the four-phase rollout (guardrails, inventory, instructions, adoption) are in the reference, sections 8 and 9.

### 7. Keep the person in charge

The person owns the policy and the exceptions. An agent does not loosen its own permissions, change its own settings or add its own tool servers unless the person asks. Setting names follow one tool and change quickly: check the tool's current documentation before you tell anyone a setting exists.

## Checks before saying "done"

- [ ] The scopes and their order are written down for the tool in use, and the policy sits in the administrator's scope.
- [ ] Secrets are denied, destructive command families are on ask or deny, and the prompt-skipping modes are off for shared work.
- [ ] Every approved tool server, plugin and source is on a list, was reviewed with the six questions, and is pinned.
- [ ] No literal secret is in any shared settings, tool-server or instruction file.
- [ ] Every import in the instruction files resolves.
- [ ] Transcript retention and telemetry were decided on purpose and written down.
- [ ] Measurement uses counts only.
- [ ] Each setting name was checked against the tool's current documentation, or marked as not checked.
- [ ] Nothing was installed, enabled or changed without the person.

## What this skill does not cover

| Need | Use |
|---|---|
| Whether a skill, plugin, hook or server config is safe to install as text | `review-a-skill` |
| Writing a skill, and how the text of an instruction file reads | `write-a-skill`, `write-docs` |
| Plans in files, briefs, sub-agents, handover, reading untrusted content | `work-with-agents` |
| Securing the code of a product, including its own tool-server configs and dependency pins | `secure-code`, `audit-security` |
| CI and release pipelines | `ship-releases` |

## Reference files

| File | Read it when |
|---|---|
| `references/agent-permissions.md` | You set the policy: scopes, permission rules, hooks, tool servers and plugins, instruction files, transcripts, measurement, rollout |
| `SOURCES.md` | You want to know where each part came from, under which license |
