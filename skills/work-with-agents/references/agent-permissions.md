# Set up what an agent may do

Read this when you set up a coding agent for yourself or a team, review its settings, decide which tool servers or plugins to allow, or write the instruction files it reads.

Adapted in part from `coding-agent-rollout` of alirezarezvani/claude-skills (MIT). Its scripts, its example managed-settings file and its adoption tracker are left out. Setting names below follow one agent tool, as of late 2026. They change quickly. Check the tool's current documentation before you tell anyone a setting exists. See `SOURCES.md`.

## 1. Why this matters

One engineer's setup is a preference. A team's setup is a policy. Settings come from several places, lists from different files add up, and a strict rule at one level does not tighten a loose rule at another. Nobody can read the effective policy from one file. So write it down, make it readable, and check it.

## 2. Scopes and precedence

Most agent tools merge settings from several scopes. In the tool this text was written against, from strongest to weakest:

| Scope | Who controls it |
|---|---|
| Managed (installed by an administrator) | The organization |
| Command line | Whoever starts the agent |
| Project, local to one person (not committed) | One person |
| Project, shared (committed) | The repository, through review |
| User | One person, all projects |

Two facts cause most surprises:

- **Lists merge, they do not override.** An allow list in the user's settings is added to the project's list. A strict shared file does not make a loose personal file stricter.
- **Deny beats ask beats allow**, wherever the rule is written, and the first match wins. Specificity does not matter. A more specific allow cannot carve an exception out of a deny.

A guardrail that lives in a file anyone can edit is a suggestion. Put the policy where only the administrator can change it.

## 3. Permission rules

- Write rules for the smallest thing that does the job. A command prefix that is allowed runs without asking, every time.
- Rules that try to restrict the arguments of a shell command are fragile. Treat an allow for a shell command as "this family of commands runs without asking", not as a sandbox. Put destructive families on "ask" or "deny": force pushes, recursive deletes, privilege escalation, piping a download into a shell, publishing, infrastructure apply.
- Never allow the whole shell with a wildcard.
- Deny reads of secrets: environment files, private keys, cloud credentials, key stores. Deny also has to cover the ways around it.
- Modes that skip all prompts should be disabled by policy for shared work, and a setting for them in a project file should be ignored by the tool. Check that your tool really ignores it.
- A wildcard of "all tools" in an allow list is usually ignored. Use it only in deny and ask lists.
- A literal secret never belongs in a shared settings file, a committed tool-server config or a committed instruction file. Use a reference to an environment variable or a helper that reads a secret store.

## 4. Hooks

A hook runs a command on every tool call or event. It can read everything the agent does. For a team, allow only hooks that the administrator installs. A hook from a repository you do not control is code that runs with your permissions.

## 5. Tool servers (MCP) and plugins

Every tool server is code that runs with someone's credentials. Every plugin can bring hooks, agents and its own servers.

- **Approve by name, address or command. Never approve everything in a project's config.** A blanket approval also approves the server a teammate adds next week. A name alone is not a security control. Prefer the address or the exact command.
- **Pin what runs.** A tool server started with an unpinned download of a package runs whatever version the registry serves today. Pin the version and update it on purpose. Pin a plugin source to a fixed revision so its content cannot change between review and install.
- **Allow only the plugin sources you chose.** An empty allow list can block every source, including the official one.
- **Review checklist for a new server or plugin:**
  1. Who maintains it, and is the source readable?
  2. What credentials does it receive? Limit them to read-only where possible.
  3. Which tools does it expose? Deny the destructive ones by name.
  4. Is it pinned?
  5. Does it send data off the machine, and does your data policy allow that? A tool that fails this is a data-protection question before it is an engineering one.
  6. Who owns it on your side, and when is it reviewed again?
- Keep a readable list of approved components and compare the inventory against it.

## 6. Instruction files

The agent reads instruction files at the start of a session, layered: an organization file, a user file, then the files from the root of the project down to the working folder, then local files that are not committed, then rule files that apply only to matching paths. Files in subfolders load when the agent works there. Some tools read `AGENTS.md` only when there is no tool-specific file.

- **Imports.** A file can import another. Imports resolve relative to the importing file and go only so deep (about four hops in the tool this text was written against). A broken import fails silently: the instruction is simply not there. Check that every import resolves.
- **Size.** Everything loaded is sent with every request, so a very long file is paid for on every turn. Keep each file short (the tool's documentation suggested under about 200 lines). Move instructions that apply to part of the project into path-scoped rule files. That is also the fix for most "always X" against "never X" contradictions: they are usually true in different folders.
- **What a shared file must not hold**: credentials (it is plain text sent to the model); paths specific to one machine; one person's preferences (those go in the user file or the local, uncommitted file).
- **Writing style**: see `write-a-skill.md`. Keep each meaning in one place. Write what the agent cannot find by looking.

## 7. Transcripts, retention and telemetry

Session transcripts and prompt history are stored as plain files. They can contain secrets that tools read. Set the retention period on purpose. Do not collect other people's transcripts.

Telemetry that sends usage data out must be turned on deliberately, from the administrator's settings and not from a repository file. Prompt text and tool inputs are separate opt-ins. Leave them off unless a data review says otherwise.

## 8. Measuring adoption without reading sessions

To see whether a rollout is used, share counts only: sessions, active days, number of tool calls by kind, names of skills used. Never share prompts, file contents or tool inputs. Report findings about the rollout, not verdicts on people. A low-use seat is a question about access, training or blocked work, not about performance.

A rough scale (our own, easy to explain, not from a study):

| Stage | Rule |
|---|---|
| Pilot | Under 25% of seats active in the window |
| Spreading | 25% to 60% active |
| Embedded | 60% or more active, and the median active person uses it three or more days a week |
| Stalled | Under 25% active six or more weeks after launch |

A stall is a rollout problem (access, onboarding, missing tools, a policy that blocks real work). Ask the inactive people what stopped them before adding policy.

## 9. Rollout in four phases

1. **Guardrails, before the first person starts.** Policy drafted and installed by the administrator. Secrets denied. Destructive commands on ask or deny. Bypass modes disabled. Decide telemetry and transcript retention. Exit: a lint of the settings passes, and each warning is accepted in writing.
2. **Inventory, before the pilot.** A list of every approved tool server, plugin and source, each reviewed with the checklist in section 5 and pinned. Exit: the inventory matches the list.
3. **Instructions, during the pilot (two to four weeks).** One shared instruction file per project, short, with scoped rule files. Local files ignored by version control. A named pilot group (three to eight people) and a short weekly feedback slot. Exit: no broken imports and no blocking findings.
4. **Adoption, when expanding.** Share counts monthly. Read the stage. For a stalled result, talk to three inactive people before changing policy.

Keep a log of decisions: date, decision, owner, when to revisit.

## 10. Do not forget

- The person owns the policy and the exceptions. An agent does not loosen its own permissions, change its own settings or add its own tool servers without the person asking.
- Check keys against the tool's current documentation. An unknown key is not necessarily a typo.
