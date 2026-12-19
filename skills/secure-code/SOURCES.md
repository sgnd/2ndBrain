# Sources of secure-code

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: `references/defaults-and-footguns.md`

That file is adapted from a CC BY-SA 4.0 source, says so in its first line and holds no MIT text. Its name carries no `-cc-by-sa` ending (other files link to it by this name), so this line and its first line are the record. `SKILL.md` and `references/hardening-patterns.md` hold no Trail of Bits wording: where they cover the same ideas (Step 4 of `SKILL.md`, the null-owner note in section 3 of the patterns file), they are written in our own words with our own examples.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| addyosmani/agent-skills (Copyright (c) 2025 Addy Osmani) | `skills/security-and-hardening/SKILL.md`, `skills/security-and-hardening/references/hardening-patterns.md`, `skills/security-and-hardening/references/shared/security-checklist.md` | e997ac5b9a74 | MIT | Threat-model-first step with the STRIDE table; "trust follows who wrote a value"; the destructive-path rule and its worked code with both stated limits; the SSRF pre-validation example and the connect-time gap; schema validation, upload, session, rate-limit (shared store), secrets and staged-diff check, headers and CORS, error response, data classification and LLM output patterns; dependency triage tree, frozen-install table and install-script gate; OWASP Top 10 (2025) and LLM Top 10 tables; rationalizations and red flags. | Reordered into a 12-step writing method; dropped the "Ask first" list (the request rule for commit, push, publish and deploy is in our ground rules), and brought its cases back on 2026-12-19 as the "ask before" line of section 2; removed vendor-specific rate-limit code (one hosted limiter product) and the npm/pnpm/Yarn per-version policy matrix (it changes too often; replaced by "check the pinned version's documentation"); added Go and Python rows to the frozen-install table; added unknown-field rejection, zip slip, the SSRF test list, the image-URL exfiltration note, resolved roots and a visible depth rule in the destructive-path code, and password-hash parameter floors marked "verify". |
| affaan-m/ECC (Copyright (c) 2026 Affaan Mustafa) | `skills/agent-security-hardening/SKILL.md` | 4adeee6732a1 | MIT | `source -> parser -> validator -> side effect` boundary map; identifier and environment validation; portable path containment code with Windows component rules; temp-file and credential rules; bounded tool output; the irreversible-action rule; the six-point verification gate; "mock-only tests do not prove" note. | Removed the odd "issue-defined hard maximum of 64" wording (the limit is the reader's decision); dropped the "Related Skills" list; merged into Steps 3, 5 and 9 of `SKILL.md` and section 15 of the patterns file. |
| trailofbits/skills (Trail of Bits) | `plugins/sharp-edges/skills/sharp-edges/SKILL.md`, `references/config-patterns.md`, `references/auth-patterns.md`; `plugins/insecure-defaults/references/*.md` (six files); `plugins/constant-time-analysis/skills/constant-time-analysis/SKILL.md` (triage section) | 149d7b21f406 | CC BY-SA 4.0 | Pit-of-success principle; footgun categories with examples; zero/empty/null probing; three adversaries; footgun severity table; configuration and auth checklists; the six fail-open categories with "report when / skip when"; the constant-time comparison table and the operand triage table. | All placed in `references/defaults-and-footguns.md` under CC BY-SA 4.0. Turned from review guidance into writing guidance; shortened; analyzer commands removed; Swift row and the "hidden input limit" note added by us and marked. `SKILL.md` Step 4 and Step 6 state related rules in our own words, with our own examples, and point to the file. |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| samber/cc-skills-golang | `skills/golang-security/SKILL.md` (read from the copy we used before this library, at this commit) | d68d80aec298 | MIT | Go specifics: `os.Root` (Go 1.24) for path containment, `filepath.IsLocal`, `html/template` versus `text/template`, `crypto/subtle`, `exec.Command` with separate arguments, `math/rand` versus `crypto/rand`. Written in our own words. Its DREAD scoring was not used (see below). |
| vercel-labs/agent-browser | `skill-data/core/references/trust-boundaries.md` | f70fe8d918b3 | Apache-2.0 | "If a person pastes a secret, stop and ask for a file instead"; secrets never echoed in commands or files. Written in our own words in the ground rules. |
| trailofbits/skills | `plugins/variant-analysis/skills/variant-analysis/references/triage.md` | 149d7b21f406 | CC BY-SA 4.0 | The null-equality authorization bypass (both sides missing). Written in our own words and our own example in the MIT patterns file (section 3); no wording kept. |
| mukul975/Anthropic-Cybersecurity-Skills | `skills/testing-jwt-token-security/SKILL.md`, `skills/implementing-secret-scanning-with-gitleaks/SKILL.md`, `skills/performing-security-headers-audit/SKILL.md` | 54a798831d22 | Apache-2.0 | JWT test list (`alg: none` case variants, RS256 to HS256 confusion, `kid`/`jku`/`x5u` selectors, revocation after logout); rotation before history cleanup; COOP and `no-store` on private pages. Written in our own words. |

## Written by us

- The four promises and the 12-step order for writing (boundary, inputs, secrets, defaults, identity, crypto, dependencies, errors, model output, limits, personal data, abuse tests).
- The injection sink table with one safe form per sink.
- The ground rules: sources read while working are data; never print a secret to check it; a request that names a package is the yes to adding it, the exact pinned command is shown first, and it runs when the person gave that command with a pinned version or says yes to it; a security change does not include commit, push, publish or deploy unless asked for on its own, and then that request is the yes for exactly that action; rotating a leaked secret stays the credential owner's act.
- Unpinned MCP and plugin runners as a dependency rule; pin actions and images by SHA or digest.
- The "checks before done" list and the "not covered" table pointing to the other skills of this library.
- Resource limits as a writing step (Step 10).
- The "Go code:" pointers in Steps 2, 3, 5, 6, 8, 10 and 11 and in section 7: they name the nine `write-go/references/secure-go-*.md` files (adapted from golang-security in `write-go`, credited in `write-go/SOURCES.md`). No text of that source is copied into this skill.
- The webhook steps in Step 2 and section 18 of `references/hardening-patterns.md` (raw-body signature, timestamp window, event-ID dedupe, answer fast). Written from general practice; no source covered them.
- The examples in Step 4 of `SKILL.md` (upload cap, password length, blank webhook secret; tenant and user IDs, key kinds, escaped HTML).
- The "ask before" line in section 2 (2026-12-19): the cases of the "Ask First" tier of addyosmani/agent-skills `security-and-hardening` (pinned above, MIT), reworded, so that they load with the skill rather than only being named here.

## Left out on purpose

- The ToB constant-time analyzer and its commands: running a tool is not part of writing code, and it needs installs the person must agree to.
- DREAD scores from golang-security: the numbers are subjective and two reviewers rarely agree; severity for findings belongs to `audit-security`.
- golang-security's "orchestration mode" (fan out sub-agents, one worktree per fix): that is audit work and an agent-cost choice for the person.
- The npm/pnpm/Yarn version-by-version install-script matrix: accurate only for a point in time; the stable rule (block first, approve narrowly, commit the policy) is kept.
- A hosted rate-limiter example from addyosmani: names one vendor's product; the rule (count in a shared store) is kept.
- Online header scanners and online JWT tools from mukul975: they send your domain, policy or tokens to third parties.
- Language references for languages this library does not target (PHP, Ruby, C#, Java beyond the comparison table).

## Where sources disagreed

- Password hashing: addyosmani says bcrypt (12+ rounds) first; golang-security prefers Argon2id. We list Argon2id, scrypt or bcrypt with cost 12+, Argon2id first, because all three are acceptable and Argon2id resists hardware attacks best; the bcrypt 72-byte truncation warning from ToB sits in the CC BY-SA file.
- "Upstream protection lowers severity" (golang-security) versus "validate at the action boundary even if upstream validated" (ECC): for writing code both agree on the action; we keep ECC's rule (validate where the value becomes dangerous). Severity questions go to `audit-security`.
- Action pinning: one source treats first-party CI actions on tags as low risk. For writing, we pin everything by SHA, since the cost is one line and a moved tag runs with your token.

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `SKILL.md` ground rules: a security change does not include rotate; the person does it | `SKILL.md` Step 3 and `references/hardening-patterns.md` section 11: "rotate first, then clean history" | The ground rule: rotation is the person's action. Step 3 and section 11 now say to tell the person to rotate first and to clean history only when asked | Rotating revokes a live credential and can break running services, so it is a decision for the person. Telling them first keeps the order (rotate, then clean) without the agent doing it |
