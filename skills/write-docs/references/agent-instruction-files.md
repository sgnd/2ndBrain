# Instruction files for agents: layers, size and what stays out

Read this when you create or edit an `AGENTS.md`, `CLAUDE.md`, a rules file or any file an agent loads at the start of a session. Writing style for these files is in `writing-for-agents.md`.

The loading rules below come from one source that checked them against the Claude Code documentation at its commit. Tools change. Before you rely on a detail (a path, an import depth, a size limit), check the current documentation of the tool you are writing for, or tell the person it is unverified.

## 1. The layers, and why they matter

One person's setup is a preference. A team's is a policy. Instructions can come from several places, concatenated and in a fixed order, and nobody can read the effective instructions from a single file. When two layers disagree, the agent sees both, and the result is unpredictable. So find out what loads, and in what order, before you add a line.

A typical order for Claude Code, from the broadest to the narrowest:

1. A managed or organisation-wide file (installed by the administrator).
2. The user's own file in their home configuration folder (and rule files there).
3. Every `CLAUDE.md` from the filesystem root down to the working directory, concatenated root first, plus the project one (`./CLAUDE.md` or `./.claude/CLAUDE.md`).
4. A local, uncommitted file next to each (for personal notes about one project; add it to the ignore file; whether your tool reads one is version-dependent, so verify against its documentation).
5. Rule files under the project's configuration folder; a rule file can carry a path scope in its header so it loads only for matching files.

Files in subdirectories load on demand when the agent works there. A tool may read `AGENTS.md` only when no tool-specific file exists (verify against the tool's current documentation). Check how your tools treat them, and avoid keeping two files that say the same thing.

Where the layers meet:

- Put what applies to every project in the user layer, what applies to this repository in the repository layer, and what applies to one folder in that folder or in a path-scoped rule.
- Most "always do X" against "never do X" contradictions are true in different places. Scoping the rule to a path settles them.
- If an instruction in a broader layer must win, say which layer wins in the files themselves ("this file's rules win over skills").

## 2. Imports

Many tools let one file import another (`@path/to/file`), resolved from the importing file, to a limited depth (the depth differs between tools and versions; check the tool's current documentation). Imports inside code spans and fenced blocks are ignored. A **broken import fails silently**: the instruction is simply missing. After you add or move an imported file, check that the path resolves, that nothing is circular, and that the chain is within the depth.

## 3. Size

Everything resident is sent with every request. A 25,000-token instruction file is paid for on every turn of every session. Documentation of the source tool recommended keeping each file under about 200 lines. Treat that as a design limit:

- Put steps and always-needed rules in the file; move longer reference behind pointers (`writing-for-agents.md`, section 3).
- Move instructions that apply to part of the repository into a path-scoped rule file.
- Delete sediment: rules for tools you no longer use, workarounds for fixed bugs, repeated rules.

## 4. What a shared instruction file must not hold

- **Credentials of any kind.** The file is plain text sent to the model, and often committed.
- **Machine-specific paths** (a path in one person's home folder): wrong for everyone else.
- **Personal preferences**: they go in the user layer or the local file.
- **Facts the environment provides**: the content of a manifest, command output, a directory listing. They go stale.
- **Copies of other documents.** Point to them.
- **Instructions that hand an agent permission to skip a check**, or to commit, merge, push, publish, deploy, pay, delete or send on its own, beyond the yeses given in advance that the team decided and wrote down (a yes given in advance is a written permission for a named kind of action, so the agent does not ask each time; see `set-agent-permissions`). An explicit request from the person is already the yes for exactly that action, so the file does not need to grant more.

A committed settings file with literal secrets, and a committed local override file, are findings in any review.

## 5. What does belong

- The project's purpose in two sentences, and how its parts fit.
- The commands that are not obvious from the repository, and when to run which (build, test, check, release), or a pointer to where they live.
- Conventions that no tool enforces and that an agent would otherwise guess: naming, file layout, writing style, language.
- The reasons behind choices that look odd, and traps that no configuration reveals.
- Where decisions are recorded (a pointer to the decision records).
- Which irreversible actions (pushes, merges, deletes, spending, anything visible to others) have a yes given in advance by the team, and which the agent does only on an explicit request for exactly that action, and what counts as wider than a request (another branch, a force push, more files, another audience). A project may add actions that need their own yes; it does not remove a check the person asked for.
- A short list of "if you are about to X, read Y" pointers (`writing-for-agents.md`, section 1).

A rule that a tool can enforce (a linter, a type checker, a hook, a test) is better enforced by the tool than by a sentence. Write the rule down only where it cannot be checked mechanically, or to explain the check.

## 6. Review checklist for an instruction file

- [ ] I know which other layers load for this project, and none contradicts this file; where one does, the winner is stated.
- [ ] Every import resolves and is within the depth the tool allows.
- [ ] The file is short enough to carry on every turn; the rest sits behind pointers.
- [ ] No credentials, no machine-specific paths, no personal preferences.
- [ ] It states which irreversible actions have a yes given in advance and which the agent does only on an explicit request, and what counts as wider than a request.
- [ ] It does not restate what a script, a config file or the directory layout already shows.
- [ ] Each rule can be followed the same way every run, and has a completion criterion where it is a step.
- [ ] Details of the tool (paths, depth, limits) were checked against its current documentation, or are marked unverified.
