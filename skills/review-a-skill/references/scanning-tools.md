# Judging a scanning tool

License: MIT. Written for this library, informed by our reviews of three public skill scanners (see `../SOURCES.md`).

Automated skill scanners can add a second line of evidence: regex and syntax-tree rules, taint tracking, signature matching, sometimes a model's opinion. They do not replace reading. Before you run one, or trust a report from one, review it like any other tool that will see private material.

## Questions to answer first

| Question | Why it matters | How to find out without running it |
|---|---|---|
| Does it analyse on this machine, or in a service? | A service sees every file it is given. Some scanners have no local mode at all and fail without an account | Read its documentation on modes; search its source for HTTP clients and their hosts |
| What does it send, by default? | Seen in practice: full file contents to a model provider; dependency names and versions to a vulnerability service; host name, OS user name and machine serial to a vendor | List every outbound call in its source and what it puts in the request body |
| Is the upload on by default, and how is it turned off? | A "local" scanner whose model analysis is on by default uploads unless you pass a flag | Search for the flag that disables it (`--no-llm`, `--offline` and similar) and check that it really disables every call |
| Which credentials does it pick up? | A tool that silently falls back to any provider key in your environment sends your files to that provider without anyone choosing it | Search for environment variable names it reads (`*_API_KEY`, `*_BASE_URL`, cloud credential chains) |
| Does it start, install or fetch what it finds? | Some scanners start the MCP servers listed in a config to read their tools, or download packages to inspect them. That runs the unreviewed code you are trying to judge | Search for process starts and package downloads in its source; read what each mode does |
| Does it record traces or telemetry? | Tracing libraries can ship prompts and file paths to a tracing service when an environment variable is set | Search for tracing and telemetry setup and the variables that enable them |
| How is it installed, and is that pinned? | A scanner with a large unpinned dependency tree is itself a supply-chain risk | Read its manifest and lockfile; prefer installing from the lockfile at a pinned version |
| Does it change agent configuration? | Some scanners or their wrappers register themselves as hooks, MCP servers or shims | Read its install steps and any files it writes |

## Rules for using one

- Run it only if the person agreed, at a pinned version, after the questions above have answers. A scanner command the person gave without a pinned version is shown again with the version pinned and waits for a yes.
- Run it offline when it can: disable model analysis and online lookups, unset provider keys and tracing variables in that shell, and point vulnerability lookups at a local snapshot. Where possible, prove it with a sandbox that has no network.
- Never let a scanner start servers, install packages or fetch URLs found in the artefact.
- Read the source around every high or critical hit yourself. A scanner's number describes posture, not a verdict: an unremarkable number can hide steering or intent, and an alarming one can come from behaviour that is documented, needed and bounded.
- Record in the findings file which scanner ran, its version, its mode, and what it could see. If no scanner ran, say so; the review is then a reading-only review, which is fine when it was complete.
- A scanner's own findings about its rules ("no matches") cover only its rules. Do not let a clean scan replace any check in `checklist.md`.

## Checks some scanners have that a reading review can miss

Use these as reminders even when no scanner runs; each is a check in `checklist.md`:

- Trigger abuse and generic descriptions (B3).
- Anti-refusal and prompt-leakage phrasing (C2, C3).
- Memory-file writes as persistence (C6, E5).
- Whitespace padding and look-alike letters (D1, D2).
- Short encoded strings and `data:` URIs in headers and tool descriptions (D3).
- Bytecode and disguised executables (D5, D7).
- Dependency source redirection and known-vulnerable pins (H1, H2).
- Whole-environment reads and secret-to-network flows inside one script (F2).
- Cloud-storage uploads as exfiltration (F3).
- Reflective execution beyond `eval` (E4).
- Model or provider switching (F6).
- High-impact actions the agent takes on its own, with no request for exactly that action (C2, F7).
- Generated instruction text and the exact installed artefact (A1, A5).
