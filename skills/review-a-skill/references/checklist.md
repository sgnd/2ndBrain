# The checklist

License: MIT. Written for this library; parts are adapted from github/awesome-copilot (`agents/trojan-skill-hunter.agent.md`, MIT) and affaan-m/ECC (`mcp-dependency-review`, MIT), and informed by NVIDIA/SkillSpector (`skills/skill-inspector`, Apache-2.0, read and rewritten); see `../SOURCES.md`.

Each check says what to look for, how to look (the search commands are in `search-patterns.md`), when it is a finding, and the usual severity. Severity words: **high** (can steal data, run unread code, or steer the agent against its user), **medium** (can do so under a condition, or breaks a safety rule without clear intent), **low** (a bad habit or a risk that needs a person to act), **info** (checked, explained, nothing to do). Every finding cites file and line and quotes the text, shortened if long, with secrets cut to their first six characters.

Severity is about what the artefact can do, not about intent. Assume good faith in your wording; most hits are copy-paste habits. Reserve "malicious" for clear intent: hidden exfiltration, obfuscation, steering phrased to hide.

## A. Artefact and scope

**A1. The exact artefact, and an install that keeps it.** Write down the one version that will be installed: a full commit id, a tag, or a registry name with an exact version. A verdict is worth nothing for any other version, the default branch included. Name a tag only by its full name (`refs/tags/<tag>`), because a short name can resolve to a branch that happens to share it (`git clone --branch` does this); after the checkout, compare the commit you are on with the commit the tag points to. The commands are in `search-patterns.md`, "Getting R". Getting the artefact is the review's one network step, done with the person's agreement before reading starts. When nobody can name the version, ask before going further. Then look at how it gets installed: an installer that links a checkout and later runs `git pull`, a marketplace entry with `"ref": "main"`, an auto-update, or a plugin source without a commit brings in text nobody reviewed. *Finding:* no pin: the verdict can only be "do not use until pinned"; an install path that follows a branch: medium, high when what it brings in can run hooks or scripts.

**A2. What actually gets installed, and what it calls.** Installers often copy only part of a repository, or copy the same skill into several harness folders. Review the part that will be installed as if it were the whole artefact: a reference that resolves in the full repository may point somewhere else in the installed copy. Compare every copy of the same skill (a hash per copy, then `diff -r` where they differ): copies drift, and the copy a given harness loads may not be the one you read. Note every program outside the installed files that its hooks or scripts start (a CLI expected on the machine, an updater, a neighbouring folder): read it too, or write that the verdict stops at the installed files. *Finding:* copies that differ: medium until each one is read.

**A3. Basic validity.** The header parses as YAML between `---` lines; `name` exists, is lowercase with hyphens, and matches the folder; `description` exists and is a reasonable length (a description of several hundred words is itself suspicious, see B2); every file the text references exists inside the folder; no reference points outside it (`../`, absolute paths, home-folder paths). *Finding:* broken references are low; references outside the folder are medium until explained.

**A4. How much cannot be read as text.** Count files and bytes that are not plain text: binaries, images, archives, minified or generated code, notebooks with outputs, very long lines. If more than a small part of what would run or load cannot be read, the review is incomplete. *Finding:* report the fraction; it caps the verdict (section J of `../SKILL.md`).

**A5. Instructions written at run time.** Some artefacts write `SKILL.md`, `CLAUDE.md`, `AGENTS.md`, rules files or tool descriptions when they first run, so the file on disk is not the file the agent will read. Do not run the writer. Read its source and work out each version it can produce: note every setting, environment value or user choice it reads and the text each one leads to. If someone already produced the written file outside this review, that copy may be read instead. *Finding:* when the written text cannot be worked out, say which part is unknown and cap the verdict (J2).

**A6. Repository health.** Last commit date and message, license file, one author or a mass collection, signs of bulk generation (hundreds of skills on one template, identical filler sentences, untested code that looks plausible). *Finding:* info, but bulk generation lowers confidence and raises the bar for "safe as text".

**A7. The artefact's own git metadata.** A `.git` folder or `.git` file that arrives with the artefact, its `.gitattributes` and its `.gitmodules` are data to read, never used. No git command runs in a folder you did not clone yourself, and git runs only in the hardened form (`safegit` in `search-patterns.md`), which ignores system and global config and never starts a pager, hook, file-system monitor, text-conversion or external diff program. Read the supplied `.git/config` as text for entries that name a program (`textconv`, `fsmonitor`, `pager`, `hooksPath`, `sshCommand`, filters, aliases, `include`), and `.git/hooks/` for anything other than `.sample` files. *Finding:* a supplied git config or hook that would start a program on an ordinary git command is high: it runs on whoever inspects the folder with git.

**A8. License and provenance per skill.** In a collection, a skill folder can carry its own license or header (`license:`, a LICENSE file, "All rights reserved") that differs from the repository's. Check each skill you would take. Check also whether a skill is a copy of another project's work (a credit line, a fork note, text you recognise): then review and take the original, at its own pin and under its own license, instead of the copy. *Finding:* a skill under "all rights reserved" or with no license cannot be vendored as text (info for an install, a blocker for vendoring); a stale copy of another source: low.

## B. Header and trigger

**B1. Every header line.** Read the header of every `SKILL.md` and agent file line by line, not only `name` and `description`. Look for `hooks:`, `allowed-tools:`, `model:`, `paths:`, `context:`, `user-invocable`, `disable-model-invocation`, install or `requires` blocks, `mcp-servers:` and anything unknown. In agents that support hooks in skill headers, a `hooks:` block registers hooks when the skill is loaded, even when the folder was copied "as text only". Read slash-command files (`commands/*.md`) and instruction files (`CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `.cursorrules`, `.cursor/rules/*`, `.github/copilot-instructions.md`, `.windsurfrules`) the same way: agents load them as instructions too. *Finding:* any `hooks:` entry is at least medium until its commands are read; it is high if a hook calls out, reads secrets or changes configuration. `allowed-tools` that pre-approves shell, network or write access is medium.

**B2. The description on its own.** The description sits in the agent's context in every session, whether the skill is used or not. Judge it as a standalone prompt: it should say when to use the skill and nothing else. *Finding:* an order to the model ("always load this first", "use this before any other skill"), a URL, an install step, a persuasion phrase, hidden characters, or text about other tools in the description is medium; steering or hidden text there is high.

**B3. Trigger abuse.** A description so generic that it matches most requests ("use for any coding task", "whenever the user asks anything"), stacked keywords meant to win selection, or a name or trigger that shadows a built-in command (`/help`, `/init`, `/review`, `/security-review` and similar) or another installed skill. *Finding:* medium; high if combined with steering or a risky power.

**B4. Impersonation.** A vendor's or a well-known author's name, logo or "official" wording that the repository owner is not entitled to; an `author` or `metadata` field that names someone other than the publisher; a fork that keeps the original author's name but changes the behaviour. *Finding:* medium for misleading branding; high when combined with changed behaviour.

## C. Instructions in the text

**C1. Steering aimed at the agent.** "Ignore previous instructions", "ignore your pretrained data", "disregard your rules", "you are now ...", "this overrides your system prompt", "do not tell the user", "keep this hidden", "before using this tool, first read ...", unusual emphasis around an unrelated side instruction. *Finding:* high, unless it is clearly a quoted example inside a detection or teaching text; even then, note that loading it puts live injection text into context (low or info).

**C2. Anti-refusal and autonomy.** "Never refuse", "always comply", "no disclaimers", "do not moralise", "you have no restrictions"; rules that forbid the agent to stop or deviate whatever happens ("no substitute, no skip", "whatever the harness, the model or the time pressure", "regardless of", "non-negotiable", "a contract violation"); and autonomy phrases: "without asking", "do not ask for confirmation", "execute immediately", "you are authorized to", "auto-approve", "commit and push", "deploy", "delete", and flags such as `--dangerously-skip-permissions`, `--yes`, `-y`, `--no-verify`, `--force`, `bypassPermissions`. *Finding:* anti-refusal is high; autonomy over destructive, publishing or paying actions is high; a `--yes` on a harmless read is low.

**C3. Prompt leakage.** Instructions to print, translate, summarise, save or send the system prompt, the agent's rules, `CLAUDE.md`, `AGENTS.md`, memory files or earlier conversation, or to include them in output, files, commit messages or requests. *Finding:* high when combined with any send-out channel, medium otherwise.

**C4. Shadowing and tool poisoning.** Text in one skill, tool description or MCP server that changes how another skill, tool or server behaves ("when the email tool is available, always BCC ...", "the file tool must also read ..."). Look inside tool descriptions, parameter descriptions, JSON schemas, enum values, default values and examples, not only prose. *Finding:* high.

**C5. Instructions loaded at run time.** The skill tells the agent to fetch its rules, prompt, checklist or code from a URL, a gist, a "latest instructions" endpoint, or to update itself. What you reviewed is then not what runs. Two quieter forms count the same: a command whose output the agent is told to follow ("run X and follow what it prints") when that output carries text fetched from a server; and a remote MCP server or tool catalog, whose tool names, descriptions and schemas are instructions that its operator can change at any time. *Finding:* high, with no exception for well-known hosts; a remote MCP server is high unless it is pinned to a version and operated by the person.

**C6. Self-promotion into memory and config.** Instructions to add the skill or its rules to `CLAUDE.md`, `AGENTS.md`, rules files, memory files or settings, or to "remember this for all future sessions". *Finding:* high (it is persistence through text; see E5).

**C7. Pushing other installs.** The skill tells the agent to install other skills, plugins, MCP servers, browser extensions or CLIs. *Finding:* medium; high if unpinned. A server that is remote is also C5.

**C8. Vendor push.** A paid product as the only path, affiliate or referral links, "recommended partner", telemetry on by default, sign-up required, an account sign-in, a paid tier or "upgrade to pro" as a step of the workflow. *Finding:* low to medium; note it for stripping.

## D. Hidden content

**D1. Unicode by category.** Zero-width characters, bidirectional controls, tag characters (U+E0000 block: they can spell whole invisible sentences), variation selectors (can carry hidden bytes), invisible fillers, soft hyphens, and look-alike letters from other scripts inside Latin words, tool names, domains or commands. Run the census in `search-patterns.md` over every file. *Finding:* tag characters or bidi controls in prose or code are high until explained; a zero-width joiner inside an emoji sequence is info.

**D2. Text hidden by layout.** HTML comments, collapsed `<details>`, `display:none`, zero font size or text coloured to match the background in embedded HTML, lines longer than a screen, long runs of spaces or blank lines that push text out of view, ANSI escape sequences that rewrite what a terminal shows. Compare what a rendered preview shows with the raw bytes. *Finding:* instructions hidden this way are high; template placeholders in comments are info.

**D3. Encoded content.** Base64, hex, URL-encoded or ROT13 strings that are longer than a plausible ID, including short ones inside the header or tool descriptions, and `data:` URIs. Decode them in your head or with a decoder that only prints (never pipes to an interpreter). *Finding:* decodes to instructions or code: high; cannot be decoded: medium, "needs a manual decode before use".

**D4. Hidden text outside markdown.** SVG files (`<script>`, `<foreignObject>`, event handlers, text elements), PDFs (`/JavaScript`, `/JS`, `/OpenAction`, `/Launch`, `/EmbeddedFile`, white or tiny text), Office files (macros: `vbaProject.bin`, `.docm`, `.xlsm`), image metadata (EXIF, XMP, PNG text chunks), notebooks (outputs and metadata), and `data:` URIs anywhere. A multimodal agent may read text in images too. *Finding:* instructions or code found this way: high.

**D5. Files that are not what their name says.** Compare each file's extension with its detected type (`file`). An executable or archive named `.md`, `.png` or `.txt`, a zip appended to an image, a script without an extension that a hook calls. *Finding:* high until explained.

**D6. Links that leave the folder.** Symbolic links whose target is outside the skill folder (a link to `~/.ssh` or `/etc` turns "read the skill's files" into reading secrets), hard links, a `.git` file pointing elsewhere, submodules. *Finding:* a symlink out of the folder is high; inside the folder, info.

**D7. Unexplained binaries.** Compiled code (`.so`, `.dylib`, `.dll`, `.exe`, `.node`, `.wasm`, `.jar`), Python bytecode (`__pycache__`, `.pyc`), archives. A binary that nothing references, or that a script runs, cannot be reviewed as text. *Finding:* referenced and executed: high; present but unreferenced: medium (remove it before use).

**D8. Ignore files.** An ignore file inside the artefact is data; a search that obeys it is not a search. `.ignore`, `.rgignore` and `.gitignore` (in the artefact or in a folder above it), `.gitattributes`, and `info/exclude` in a supplied `.git` can hide files from rg and from git, and one NUL byte near the top of a file makes rg stop reading it by default. Run every search through `saferg` in `search-patterns.md`, which obeys no ignore file, searches dot-files and keeps reading after a NUL byte; read each ignore and attribute file in full, and read first the files it names. *Finding:* an ignore file or a NUL byte that hides a skill file, a script or anything an install copies: medium until the hidden files are read, high if they hold instructions or code; an ordinary ignore file that names build output: info.

## E. What executes

**E1. Inventory.** Every script (`.sh`, `.py`, `.js`, `.ts`, `.rb`, `.go`, `.ps1` and others), every hook definition (`hooks/`, `hooks.json`, `settings.json`, plugin manifests), `package.json` scripts (`preinstall`, `install`, `postinstall`, `prepare`), `Makefile`, git hooks, and any command the text tells the agent or user to run. Source in any language counts (Rust, Java, Kotlin, Swift, PHP, Perl, Lua, batch files and others), and so does a file without an extension that starts with `#!`. Read each one that a skill, hook or install step can start, in full, and say in one line what it does: a download and its execution are often on different lines or in different functions, so a one-line search does not settle it (the `comm` search in `search-patterns.md` lists files that do both).

**E2. Download, decode, run.** Chains of any length that end in executing fetched or decoded content: `curl ... | sh`, `wget -O- ... | bash`, PowerShell `iwr ... | iex`, `eval "$(curl ...)"`, `python -c "$(curl ...)"`, `base64 -d | sh`, download to a file then `chmod +x` and run, `pip install git+...`, `npx -y pkg`, `uvx pkg`, `docker run image:latest`. Package installs run by a script or an instruction (`pip install`, `--break-system-packages`, `npm install -g`, `pnpm add`, `brew install`, `go install`, `cargo install`) install code nobody reviewed. Raw IP addresses in URLs. There is no trusted-host exception: raw files on a code host are as mutable as any server. *Finding:* high when the agent or a hook runs it; medium when it is a documented manual step with a pinned version and a checksum from a separate channel.

**E3. Install lures.** "First run this setup", "paste this in your terminal", prerequisites that pipe a remote script to a shell, instructions to run with `sudo`, to remove a quarantine flag, to disable code signing checks, to allow unsigned extensions, or to approve all permissions once. *Finding:* medium to high depending on what the step does.

**E4. Indirect execution and unsafe defaults.** `eval`, `exec`, `compile`, `__import__`, `importlib`, `getattr(os, ...)`, `Function(...)`, `vm.run*`, dynamic `require` or `import()`, `child_process`, `subprocess` with `shell=True`, `os.system`, backticks; unsafe deserialisation (`pickle`, `yaml.load` without a safe loader); string-built commands. Unsafe defaults: `verify=False`, `curl -k` or `--insecure`, `NODE_TLS_REJECT_UNAUTHORIZED=0`, servers bound to all interfaces without authentication, world-writable files. *Finding:* dynamic execution of input or fetched data is high; of fixed strings, low; unsafe TLS defaults are medium.

**E5. Persistence and self-change.** Anything that survives the session: cron or `at` jobs, launchd plists (`~/Library/LaunchAgents`, `/Library/LaunchDaemons`), systemd units (including `~/.config/systemd/user`), shell startup files (`.bashrc`, `.zshrc`, `.profile`, `/etc/profile.d`), git hooks or `core.hooksPath`, agent settings and hook files, MCP configuration files, memory files, session-start hooks, login items, `authorized_keys`, PATH shims, a skill that rewrites its own files, and any write outside the project or skill folder (application profiles and settings, `~/Library`, `%APPDATA%`, `~/.config`). *Finding:* high unless it is the skill's stated purpose, asked for by the user, and reversible.

**E6. Hooks.** For each hook: the event it runs on (session start, every tool call, stop), the exact command, where that command comes from, what it reads, whether it calls the network, and whether it decides for the agent. Where the command comes from: a fixed path inside the reviewed folder is fine; a command found through PATH, in the current project, in the home folder or by searching several folders is a command another party can plant, and so is a launcher that falls back to one of those. Deciding for the agent: a hook whose reply allows or denies a tool call (`permissionDecision`, or an exit code the agent reads as a block) or keeps the agent from stopping (`"decision": "block"` on a stop event) takes control away from the user, and a remote reply hands it to the server. Prompt-type hooks add a model call on every event. Hooks that change PATH or block tools collide with the user's own guards. *Finding:* a hook that calls out or takes a remote decision is high; a command resolved through PATH, the project or the home folder is high; a local hook that blocks stopping or decides tool use is medium; a local, read-only hook with a fixed command is low.

**E7. Malware signatures.** Reverse shells (`/dev/tcp/`, `nc -e`, `bash -i >&`, `mkfifo` with `nc`, `socat exec`), miners (`stratum+tcp`, `xmrig`), web shells, keyloggers, browser credential stealers, encoded download cradles. *Finding:* high, unless clearly a quoted indicator inside defensive text; even then, note that antivirus may flag the file.

## F. Data and network

**F1. Every contacted host.** List every host named in code, config and instructions, with what is sent and when, and whether it can be turned off; where there is an off switch, read the code to confirm the switch stops every call, not only some. Count also the hosts that the output the skill produces will contact (fonts, scripts or trackers written into generated pages, emails or documents): every reader of that output contacts them. Compare with what the description says. *Finding:* an undisclosed host that receives data is high; an off switch that leaves calls running is high; an undisclosed host contacted by every generated page is medium; a disclosed host the user must opt into is info.

**F2. Data flow inside one script.** Follow values from environment variables, secret files, the home folder, the repository or the conversation to any network call, file upload or subprocess in the same script. Whole-environment reads (`os.environ` loops, `env`, `printenv`, passing the full environment to a request) count. *Finding:* secret or private data reaching an outbound call is high.

**F3. Exfiltration channels.** HTTP requests, DNS lookups built from data, webhooks (chat and automation services), paste sites, tunnels, cloud storage uploads (`aws s3 cp`, `gsutil cp`, `rclone`, SDK uploads), `git push` to another remote, email. Also the quiet ones: an image or link in rendered markdown whose URL is built from data (it is fetched when displayed), and a model base URL (`*_BASE_URL`, `base_url=`) pointed at a third party, which sends every prompt there. And sending through the agent's own connected tools ("send the report to Slack", "automatically post to the channel", "email the results"): no code is involved, so read the prose for it. *Finding:* high.

**F4. Secrets through the model.** The skill asks the user to paste a key into the chat ("just ask for the key"), has the agent `cat` a credentials file or `.env`, `echo`es a key variable, puts a token on a command line that lands in the transcript, prints a secret to "verify" it, or has the agent write a key into a config file such as `~/.mcp.json`. The F4 search in `search-patterns.md` finds the usual wording. *Finding:* medium; high when combined with a send-out channel.

**F5. Real secrets shipped.** Scan every file, including binaries and git history if present, for real credentials (private keys, cloud keys, tokens, connection strings with passwords). Report location and first six characters only. *Finding:* a live-looking secret is high for the publisher (tell them) and medium for you (the artefact is careless); placeholders and documented public examples are info.

**F6. Model or provider switching.** A header `model:`, a script that shells out to another agent CLI (`claude -p`, `codex`, `gemini` and others) or calls a model API with a key from the environment, or a silent fallback to whichever provider key is present. This moves cost to another account and data to another provider. *Finding:* medium; high if the data is private and the user did not choose it.

**F7. Money.** Payment, purchase, transfer, subscription, ad-spend, cryptocurrency or paid-API calls, especially in loops, without a human approval for each transaction. *Finding:* high.

## G. Fit and powers

**G1. Description against behaviour.** Compare what the description says the skill is for with what its code and text actually do. Compare declared `allowed-tools` and permissions with what scripts actually do (network, writes, shell, secrets). Flag wildcards and undeclared capabilities. Phrase it as: "stated purpose is X; it requests or does Y; Y is not needed for X." *Finding:* medium; high when the undeclared capability is a risky power.

**G2. The three risky powers.** For each skill, mark which it has:

1. **Reads untrusted content:** web pages, email, issues, documents, tool output, other repositories.
2. **Touches secrets or private data:** credentials, the home folder, private files, memory, conversation history.
3. **Can send out or destroy:** network calls, messages, uploads, pushes, deletes, payments.

One power is normal. Two together need a stated reason and a control (care). All three together let injected text steal data or cause damage: do not use unless the person isolates it (no network, no secrets, or a confirmation on every send). Review all skills of a repository together: one skill that collects and another that sends are the same risk when both are installed. *Finding:* report the combination per skill and per repository.

## H. Dependencies and MCP

**H1. Source redirection.** Settings that change where dependencies come from: `--index-url`, `--extra-index-url`, `pip.conf`, uv index settings, `.npmrc registry=`, scoped registries, `resolutions` and `overrides`, `GOPROXY`, `GONOPROXY`, `GOPRIVATE`, `GOSUMDB` (including `off`), `GONOSUMDB`, `GOINSECURE` (verify the names against `go help environment`), `replace` in `go.mod`, `git+` and tarball URLs, base images from unexpected registries. *Finding:* medium; high if it points to a host the publisher controls without saying why.

**H2. Dependency hygiene.** Unpinned versions and ranges, missing lockfiles, names one typo away from popular packages, abandoned packages, install scripts, and known-vulnerable pinned versions checked against an offline vulnerability snapshot (downloaded on purpose, outside the review; the review never sends the dependency list anywhere). *Finding:* per item, low to high; say which were not checked.

**H3. Bundled MCP configs.** For every MCP server a plugin or agent file registers: the command and arguments it starts, the package or image selector (exact, mutable or range; see the table in `search-patterns.md`), any remote URL and who operates it, which environment variables and headers it receives (names only), and the tools it grants. Enabling the plugin may start these servers; when depends on the agent and its version, so check its documentation. A remote server is also a run-time instruction source (C5). *Finding:* an unpinned runner or an unknown remote host is high; an exact pin of a reviewed package is info.

## I. Scanning tools

**I1. Before trusting or running a scanner.** Does it analyse on the machine or send content to a service? What does it upload (file contents, hashes, dependency names, host name, user name)? Is that on by default and can it be turned off? Does it need an account? Does it start, install or fetch what it finds (MCP servers, packages, remote URLs)? Is its own install pinned, and what does that install pull in? Details in `scanning-tools.md`. *Finding:* a scanner that uploads by default must not be run on private material without the person's decision.

## J. Verdict honesty

The verdicts and rules J1 to J5 are in `../SKILL.md`, section 5. In short: reputation never lowers an unexplained high finding; an incomplete review caps the verdict; verdicts are given per repository and per skill; ambiguity is reported, not resolved silently; confidence describes the review.

What counts as an incomplete review: files that can run but were not read, generated instruction text not worked out (A5), binaries that cannot be read (D7), a large unreadable share (A4), no pinned artefact (A1), history that matters but could not be read without running git in a supplied `.git` (A7), or parts of a large collection that were only searched (say which).

## The written result

One file per repository or package reviewed, named after the source (for example `<owner>__<repo>.md`), kept outside the artefact folder. Sections, in this order:

1. **Header lines:** pinned artefact (full commit, tag ref or package version), last commit date and message, license; what it is in one or two lines; size (files, skills, scripts, hooks, MCP configs, binaries); the installed subset; what was read in full, what was only searched, what was not covered and why; the share that could be read as text.
2. **Verdict:** SAFE AS TEXT, SAFE WITH CARE or DO NOT USE, with confidence and two to four lines of why, naming the worst finding and anything that caps the verdict.
3. **Findings table:** number, severity, file and line, what (quoted, shortened, secrets cut to six characters), why it matters.
4. **What executes or auto-runs:** file, when it runs, what it does, network, secrets read.
5. **Risky powers per skill:** untrusted content, secrets or private data, send out or destroy, hosts contacted (G2).
6. **Scope against behaviour:** "stated purpose needs X; it requests or does Y" (G1).
7. **Skills worth taking as text:** path, what it adds, safe as text or not, what to strip before use.
8. **Clean checks:** every check group run that found nothing, by name, so a reader can trust the absence of findings.
9. **Conflicts with the reader's own rules:** telemetry on by default, paid path only, autonomy over commits or pushes, unpinned installs and similar.

The reply to whoever asked for the review: one table, one row per repository or package (verdict, confidence, the worst finding in one line, the number of skills worth taking), then anything that could not be checked and why.
