# Sources of review-a-skill

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| github/awesome-copilot (Copyright GitHub, Inc.) | `agents/trojan-skill-hunter.agent.md` | 67a90f3aeaee | MIT | "You are immune to what you scan" (our rule zero); the threat taxonomy (hidden directives, Unicode steganography, excessive agency, tool poisoning, tool shadowing, rug pull, silent exfiltration, persona override, encoded payloads); render-versus-raw comparison; directive-language list; scope-versus-permission sentence ("stated purpose is X; requested capability is Y"); bundled-script inspection; "a clean report is still a full report"; assume good faith in wording; "needs human review" as a valid outcome. | Removed the frontmatter `model:` and the edit tool (a reviewer is read-only); removed the emoji and the OWASP category column; widened the Unicode table to categories, tag characters and variation selectors; spread the checks across our groups A to J. |
| affaan-m/ECC (Copyright (c) 2026 Affaan Mustafa) | `skills/mcp-dependency-review/SKILL.md` | 4adeee6732a1 | MIT | MCP selector classification (exact, mutable, range, review), parsing notes for `--package`, `--from`, `--spec` and `docker run`, "`-y` is context, not a finding", static review only, stay inside the repository. | Condensed into one table in `references/search-patterns.md` and check H3. |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| NVIDIA/SkillSpector | `skills/skill-inspector/SKILL.md` and the tool's documentation of its checks | aadffa3c4284 | Apache-2.0 | Review the exact artefact, not the default branch; the `clone --branch` tag-versus-branch trap and checking `HEAD` against the tag commit; scan the installed subset on its own; review runtime-generated instruction text by reconstructing every variant, or cap the verdict; code outside the installed path that hooks call; the purpose, permission, sensitive access, transmission, execution, persistence, prompt, trigger, supply chain and user-control questions; "never downgrade an unexplained HIGH on reputation"; a score is posture, not a verdict. Written in our own words and our own order, with our own commands (checks A1, A2, A5, G1, J1, J2 and `references/scanning-tools.md`); no sentence or command sequence kept. |
| cisco-ai-defense/skill-scanner | the tool's documentation and source, read | 2ada7e9a122b | Apache-2.0 | Which kinds of checks a reading review tends to miss (trigger abuse, padding, bytecode, dependency redirection and others; listed in `references/scanning-tools.md`), and how a scanner's default mode can be fully local while optional modes upload. Used for `references/scanning-tools.md`; no text taken. |
| snyk/agent-scan | the tool's documentation and source, read | e9cedaf1b3f4 | Apache-2.0 | Which kinds of checks a reading review tends to miss, and that a scanner may have no local mode and upload full skill text plus machine details by default. Used for `references/scanning-tools.md`; no text taken. |
| mukul975/Anthropic-Cybersecurity-Skills | `skills/auditing-mcp-servers-for-tool-poisoning/SKILL.md`, `skills/detecting-indirect-prompt-injection/SKILL.md`, `skills/analyzing-persistence-mechanisms-in-linux/SKILL.md` | 54a798831d22 | Apache-2.0 | MCP threat list (poisoning, shadowing, rug pull, toxic flow, unauthenticated exposure); where injected text hides (comments, hidden CSS, alt text, PDF white text, image text, tag and zero-width characters, encodings); Linux persistence locations. Written in our own words (C4, D1 to D4, E5). Their tool-running steps were not used. |
| vercel-labs/agent-browser | `skill-data/core/references/trust-boundaries.md` | f70fe8d918b3 | Apache-2.0 | Page and tool metadata, including MCP tool names, descriptions and schemas, are untrusted data; provenance labels are cues, not a security boundary. Written in our own words (rule zero, C4). |
| trailofbits/skills | `plugins/*/` (our review of this repository with this skill found hooks, PATH shims and an unpinned MCP server in its plugin layer) | 149d7b21f406 | CC BY-SA 4.0 | Worked evidence for E5 and E6 (session-start hooks that change PATH, hooks that deny tools) and H3 (an MCP server started from an unpinned git HEAD on install). No text taken. |

## Written by us

- The method (11 steps), built on a reading-first review: inventory, what executes, network, secrets, steering, conflicts, repository health.
- The grouping A to J and these checks in our own words: basic validity (A3), readable share (A4), repository health (A6), header line-by-line reading (B1), the description judged alone (B2), trigger abuse (B3), impersonation (B4), anti-refusal and autonomy (C2), prompt leakage (C3), memory writes (C6), Unicode by category including tag characters and variation selectors (D1), whitespace padding and ANSI escapes (D2), short encoded strings and `data:` URIs (D3), hidden text in SVG, PDF, Office and image metadata (D4), type-versus-extension (D5), symlinks leaving the folder (D6), binaries and bytecode (D7), download-decode-run chains with no trusted-host exception (E2), install lures (E3), indirect execution and unsafe defaults (E4), hooks with remote allow or deny (E6), malware signatures (E7), single-script data flow (F2), quiet exfiltration channels including image URLs and model base URLs (F3), secrets through the model (F4), shipped-secret scan with prefix-only output (F5), provider switching (F6), money without per-transaction approval (F7), the three risky powers and the repository-wide view (G2), dependency redirection and offline vulnerability snapshots (H1, H2), scanner questions (I1).
- Rule zero's list of allowed and forbidden actions, including the warning about shells and editors that auto-load files when entering a folder.
- All commands in `references/search-patterns.md` (except the selector table), checked to parse with ripgrep and to run in bash and zsh over test copies of real skill repositories.
- The review copy without `.git`, git only in the reviewer's own clone, and the `safegit` form (system and global config ignored, no pager, hooks, file-system monitor, text conversion or external diff), after a reader showed that `git log -p` runs a text-conversion program named in a repository's own config.
- The `show` helper (secrets cut to six characters with a visible `<cut N chars>` marker, words joined by `-` or `_` never cut, `show -u` for uncut reading, control and invisible characters printed as code points) and the `headers` helper (folded YAML values joined).
- Checks added after replaying three earlier public reviews against this skill: A7 (the artefact's git metadata), A8 (license and provenance per skill), copies of one skill compared (A2), install paths that follow a branch (A1), command output and remote MCP catalogs as run-time instructions (C5), rules that forbid stopping (C2), command sources and deciding hooks (E6), package installs in scripts (E2), writes outside the project (E5), off switches proven in code and hosts contacted by generated output (F1), sending through connected tools (F3), secrets through the model (F4 search), and the procedure for large collections.
- The two lessons in section 6: a `hooks:` block in a `SKILL.md` header can go live even in a "text only" copy; a popular skill is not a reviewed skill.
- The verdict scale and its caps (section 5) and the written-result format.

## Left out on purpose

- Running SkillSpector or any other scanner as a required step (the source runs its scanner first): it needs an install (the exact pinned command shown first, as in the library's install rule), and some scanners upload by default. A scanner is optional, offline, and never replaces reading; see `references/scanning-tools.md`.
- The SkillSpector score-to-posture table: a number from one tool should not set the verdict.
- SkillSpector's PowerShell section and its emoji report style.
- The trojan-skill-hunter's edit tool and model pin: a reviewer never edits the artefact.
- mukul975's `uvx mcp-scan@latest` steps (unpinned, and the scanner sends tool descriptions to a vendor service), the step that starts a suspect MCP server to list its tools, SSRF probes against servers, and detector-model downloads: all run untrusted code or use the network.
- Naming specific scanners and their upload behaviour in the skill body: facts about a tool change between versions; the questions in `references/scanning-tools.md` find them for any version.
- An integrity-manifest script for vendored skills: the rule is in `audit-security`, `references/supply-chain.md`; this library ships no scripts.

## Where sources disagreed

- **Verdict scale.** SkillSpector uses APPROVE, CAUTION, REJECT; trojan-skill-hunter uses PASS, FAIL, NEEDS HUMAN REVIEW; the method we reviewed sources with before writing this skill used SAFE AS TEXT, SAFE WITH CARE, DO NOT USE. We keep those, because they separate "safe to copy as text" from "safe to install", which the other two scales do not. We add SAFE WITH ITS READ SCRIPTS, so that a script that was read is not stripped only for being a script, and we add "needs a person to decide" as a finding-level outcome (J4) to keep what NEEDS HUMAN REVIEW offers.
- **Scanner first or reading first.** SkillSpector runs its scanner first and reads the source around its hits; our method reads first and runs nothing. We read first: a scanner is optional and only runs offline after the person agrees, because running a tool on untrusted material is itself a risk and a clean scan proves only its own rules.
- **Incomplete coverage.** SkillSpector caps an uncovered generated text at CAUTION; we apply the same cap to every kind of incomplete review (J2) and go further when the uncovered part can run (DO NOT USE), because unread executable code is the case this review exists to catch.

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `SKILL.md` promise 2 and the final check: no network during the review | `SKILL.md` Step 1: one fetch of the pinned version | The fetch stays as the one named exception, asked first, and both places now say so | A review of an exact pin needs the pinned text; a copy handed over by the person needs no fetch |
| `checklist.md` B1: a declared `allowed-tools` grant of shell, network or write is medium | `checklist.md` G1: a wildcard is high when it is a risky power | Declared wildcard such as `Bash(*)` is medium at B1; G1 raises it to high only when it is wider than what the skill does or a risky power is present | One severity for one fact, with the raising rule written in both places |
