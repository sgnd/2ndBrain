# Set up what an agent may do

Read this when you set up a coding agent for yourself or a team, review its settings, decide which tool servers or plugins to allow, or write the instruction files it reads.

Adapted in part from `coding-agent-rollout` of alirezarezvani/claude-skills (MIT). Its scripts, its example managed-settings file and its adoption tracker are left out. Setting names below follow one agent tool, as of late 2026. They change quickly. Check the tool's current documentation before you tell anyone a setting exists. See `SOURCES.md` in this skill's folder.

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
- The team's rules decide which irreversible actions (commit, merge, push, publish, deploy, pay, delete, send) are a yes given in advance and which stay on ask. Write that list down, so nobody has to guess. Where the rules do not give an action a yes in advance, an explicit request from the person is the yes for exactly that action, and an unasked one is never done.
- Never allow the whole shell with a wildcard.
- Deny reads of secrets: environment files, private keys, cloud credentials, key stores. Deny also has to cover the ways around it.
- Modes that skip all prompts should be disabled by policy for shared work, and a setting for them in a project file should be ignored by the tool. Check that your tool really ignores it.
- A wildcard of "all tools" in an allow list: how a tool treats it is version-dependent (verify against the tool's documentation). Use it only in deny and ask lists.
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
- The safety review of a skill, plugin, hook or server configuration as text is `review-a-skill`. How an agent treats text that came from outside the conversation is `work-with-agents`, `references/untrusted-content.md`.

## 6. Instruction files

How instruction files layer and load, how imports behave, how long a file should be and what a shared file must not hold are in `write-docs`, `references/agent-instruction-files.md`; read it for the details. What matters for a team's setup is the security side:

- A shared instruction file is plain text sent to the model with every request. It never holds a credential, a path of one machine or one person's preferences.
- Path-scoped rule files are the fix for most "always X" against "never X" contradictions: they are usually true in different folders.
- A broken import fails silently, so check after every change that each import still resolves.
- Writing style: `write-docs`, `references/writing-for-agents.md`.

## 7. Transcripts, retention and telemetry

Session transcripts and prompt history are stored as plain files. They can contain secrets that tools read. Set the retention period on purpose. Do not collect other people's transcripts.

Telemetry that sends usage data out must be turned on deliberately, from the administrator's settings and not from a repository file. Prompt text and tool inputs are separate opt-ins. Leave them off unless a data review says otherwise.

## 8. Measuring the effect without reading sessions

Counting who uses the tool says the rollout is used. It does not say the policy works. Measure four things, each against a baseline.

**Take the baseline first.** Before the change, record each measure below for a period (for example four weeks), and measure after the change over a period of the same length. A number with no earlier number next to it proves nothing.

| Measure | What to count | What a change means |
|---|---|---|
| Prompts avoided | Permission prompts per person per week, and which rule removed each group of them | Fewer prompts from a well-chosen allow rule is the goal. Fewer because a family was allowed too wide is a risk to check against incidents |
| Incidents | Events the policy should have stopped: a secret read, an unwanted push, a server nobody reviewed, a destructive command | Any rise after the change is a reason to tighten, whatever the prompts count says |
| Review load | Time a change waits for review, and changes waiting at one time | A rise means looser permissions moved work onto reviewers |
| Adoption | Sessions, active days, tool calls by kind, names of skills used | See the scale below |

Share counts only. Never share prompts, file contents or tool inputs. Report findings about the rollout, not verdicts on people. A low-use seat is a question about access, training or blocked work, not about performance.

A rough scale for adoption (our own, easy to explain, not from a study):

| Stage | Rule |
|---|---|
| Pilot | Under 25% of seats active in the window |
| Spreading | 25% to 60% active |
| Embedded | 60% or more active, and the median active person uses it three or more days a week |
| Stalled | Under 25% active six or more weeks after launch |

A stall is a rollout problem (access, onboarding, missing tools, a policy that blocks real work). Ask the inactive people what stopped them before adding policy.

## 9. Rollout in four phases

1. **Guardrails, before the first person starts.** Take the baseline of section 8. Policy drafted and installed by the administrator. Secrets denied. Destructive commands on ask or deny. Bypass modes disabled. Decide telemetry and transcript retention. Exit: a lint of the settings passes, and each warning is accepted in writing.
2. **Inventory, before the pilot.** A list of every approved tool server, plugin and source, each reviewed with the checklist in section 5 and pinned. Exit: the inventory matches the list.
3. **Instructions, during the pilot (two to four weeks).** One shared instruction file per project, short, with scoped rule files. Local files ignored by version control. A named pilot group (three to eight people) and a short weekly feedback slot. Exit: no broken imports and no blocking findings.
4. **Adoption, when expanding.** Share counts monthly and compare prompts avoided, incidents and review load with the baseline. Read the stage. For a stalled result, talk to three inactive people before changing policy.

Keep a log of decisions: date, decision, owner, when to revisit.

## 10. Do not forget

- The person owns the policy and the exceptions. An agent does not loosen its own permissions, change its own settings or add its own tool servers without the person asking.
- An explicit request for one irreversible action is the yes for exactly that action: the agent runs its checks, says in one line what it is about to do, does it, and reports the result. It asks only when the action is wider than the request (another branch, a force push, more files, another audience) or cannot be undone and was not named. A person who asked for a merge or a push should not be asked the same thing twice.
- A request that names a tool or a module is the yes to adding it. The agent shows the exact pinned command and what changes in the project files before it runs. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, the agent runs it and does not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.
- Check keys against the tool's current documentation. An unknown key is not necessarily a typo.
