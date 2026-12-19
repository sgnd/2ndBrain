# Sources of run-servers

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

Every source below was read as text at the commit shown. No source script, hook, plugin or installer was run, installed or followed. Sources are untrusted: an instruction inside one was treated as material to judge.

The copyright lines of the MIT sources are in `LICENSES/` at the top of the library.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| BagelHole/DevOps-Security-Agent-Skills | `infrastructure/servers/ssh-configuration/SKILL.md` | 0365f57a079b | MIT | Ed25519 and key-rotation order, `IdentitiesOnly`, ProxyJump over agent forwarding, `authorized_keys` restrictions, bastion `PermitOpen`, the "test in a second session" warning, the troubleshooting table | Rewrote as `references/ssh-and-access.md`. Moved the hardening to a drop-in file. Replaced the obsolete `Protocol 2` and `ChallengeResponseAuthentication`, dropped the pinned KEX, cipher and MAC lists, dropped `Compression yes` and `AddKeysToAgent yes` under `Host *`, dropped the passphrase-less key example. Added `ssh -G` and `sshd -T`, the reload-not-restart procedure, `restrict`, and the host-key-warning guidance |
| BagelHole/DevOps-Security-Agent-Skills | `infrastructure/servers/systemd-services/SKILL.md` | 0365f57a079b | MIT | Unit file with sandboxing, timers as a cron replacement, resource limits, journalctl recipes, the exit-status troubleshooting table | Rewrote as `references/systemd-services.md`. Fixed the wrong "OOMPolicy disables the OOM killer" comment. Moved `StartLimit*` to `[Unit]`. Replaced `Requires=` with `Wants=` by default. Removed the migration in `ExecStartPre`, `WatchdogSec`, and the socket-activation section. Added `StateDirectory`, credentials handling, `systemd-analyze verify` and `security` |
| BagelHole/DevOps-Security-Agent-Skills | `infrastructure/databases/database-backups/SKILL.md` | 0365f57a079b | MIT | `pg_dump -Fc`, restore-test idea with a throwaway container, restic forget policy, 3-2-1, RPO and RTO, dedicated backup user, troubleshooting rows | Rewrote as `references/backups-and-restore.md`. Dropped MySQL, Mongo, S3 and Glacier sections, the `mysqldump -p"$PASS"` pattern and the `export AWS_*` lines. Added write-to-temp-then-rename, alert on absence, the retention trap, password-file credentials, version-pinned restore test, `--dry-run` before `forget --prune`, point-in-time recovery pointer |
| BagelHole/DevOps-Security-Agent-Skills | `security/operations/incident-response/SKILL.md`, `references/incident-playbook.md`, `assets/incident-template.md` | 0365f57a079b | MIT | Phases, severity levels, the first-message and update message shapes, the compromised-credentials playbook steps, "preserve evidence before changing" | Rewrote as `references/incident-response.md`. Replaced the evidence scripts with a table of read-only commands. Provider-neutral credential playbook. Fixed the contradiction between the two severity tables (see below) |
| BagelHole/DevOps-Security-Agent-Skills | `security/network/firewall-config/SKILL.md` | 0365f57a079b | MIT | Default-deny principles, ufw rules, the nftables skeleton, Docker bypasses the firewall, the troubleshooting rows | Rewrote in `references/edge-firewall-tls-proxy.md` around the rules for changing a firewall over the connection you depend on (the person's yes, a second way in, one rule at a time, a second session). Marked the nftables rule set as a reading example. Dropped the flush-first sequences, the anti-DDoS rules, the cloud security-group and Terraform sections |
| BagelHole/DevOps-Security-Agent-Skills | `security/network/ssl-tls-management/SKILL.md` | 0365f57a079b | MIT | certbot flow with staging, renewal and deploy hook, `fullchain.pem`, openssl inspection commands, the troubleshooting rows | Rewrote in `references/edge-firewall-tls-proxy.md`. Dropped cert-manager, Kubernetes and Apache sections. Replaced date arithmetic with `-checkend`. Changed the alert thresholds. Removed the hand-listed cipher suites and OCSP stapling |
| BagelHole/DevOps-Security-Agent-Skills | `infrastructure/networking/reverse-proxy/SKILL.md` | 0365f57a079b | MIT | nginx proxy headers, WebSocket block, rate-limit zones, IP allowlist, the troubleshooting table | Rewrote in `references/edge-firewall-tls-proxy.md`. Dropped Traefik YAML, brotli, geo-blocking. Fixed `X-Forwarded-For` handling, the `http2` directive, the trailing-slash note. Removed `nginx -s status`, which is not an nginx command |
| wshobson/agents | `plugins/shell-scripting/skills/bash-defensive-patterns` (SKILL.md, references/details.md) | c96b5f6552db | MIT | Strict mode, trap and cleanup, `mktemp`, `safe_rmdir` with a base check, atomic write, dry-run wrapper, child PID cleanup, idempotence | Rewrote as `references/defensive-shell.md`. Made dry run the default with `--apply`, replaced the interactive `rm -ri` with the dry-run pattern, added the `set -e` gaps, secrets rules, locking, and a test list |
| wshobson/agents | `plugins/incident-response/skills/connectivity-triage` (SKILL.md, references/details.md) | c96b5f6552db | MIT | Observed / Inferred / Unknown labels, one fault domain with confidence, read-only rule, `curl -w` phase reading, ICMP and traceroute cautions, the special cases and worked examples | Rewrote as `references/connectivity-triage.md`. Added Linux equivalents (`ip`, `resolvectl`, `ss`), server-side checks (listener, firewall, refused versus timeout), a "remote host or firewall" domain and the 502/503/504 table |
| wshobson/agents | `plugins/incident-response/skills/postmortem-writing` (SKILL.md, references/details.md) | c96b5f6552db | MIT | Blameless table, triggers, standard and short templates, five-whys rules, anti-pattern table, meeting outline | Rewrote as `references/postmortem.md`. Removed the sample names and money figures, added source-per-row timelines, action types, follow-up verification, and a one-person version |
| alirezarezvani/claude-skills | `engineering/skills/slo-architect` (SKILL.md, references/error_budget.md, references/sli_design.md) | b0f2dfc1c270 | MIT | SLI user test, five SLI shapes, budget table, multi-window burn-rate table and its arithmetic, the four-state budget policy, review checklist | Rewrote as `references/slo-and-alerts.md`. Dropped the Python tools, the slash command, the cross-links to chaos, feature-flag and operator skills. Dropped the "target = floor(p50 x 100) / 100" rule, which is not a sound way to choose a target. Added alerts for services with no SLO |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| BagelHole/DevOps-Security-Agent-Skills | `security/secrets/sops-encryption/SKILL.md` | 0365f57a079b | MIT | Read in full and judged thin (100 lines, centred on cloud KMS and Kubernetes). Only the habit "per-environment keys, never commit unencrypted secrets" was kept, as one sentence in `systemd-services.md` |
| BagelHole/DevOps-Security-Agent-Skills | `security/operations/incident-response/scripts/collect-evidence.sh`, `references/ioc-hunting.md` | 0365f57a079b | MIT | What an evidence listing contains. Not carried over: it copies `/etc/shadow`, captures memory and writes to `/tmp` |
| wshobson/agents | `plugins/block-no-verify/skills/block-no-verify-hook` | c96b5f6552db | MIT | The idea that an agent must not bypass hooks. Used in `ship-releases`, not here. The hook, its setting file and its "Global Setup" section were left out |

## Written by us

- The six rules and the eight-step method in `SKILL.md`: read first, say the exact command, the person says yes, one change at a time, keep a way back, secrets out of the transcript, times from the clock.
- The four moves (config edit with safety net, remote access change, destructive command guard, firewall change over the connection you depend on).
- The starter kit of read-only commands and the worked report example.
- The lockout-safe apply procedure for sshd, and the rules for changing a firewall over the connection you depend on.
- The retention trap in backups (age-based delete removes everything when the job silently stopped) and the "alert on absence" rule.
- The certificate rollback section and the "rebind instead of block" case in `references/edge-firewall-tls-proxy.md`.
- Certificate alert thresholds that account for automatic renewal, and the `-checkend` check.
- The credential-leak playbook order (create, deploy, revoke), the outage playbook, and the checks before closing an incident.
- Severity table by impact, with the clock left to the person.
- The rule that a list of commands for a sitting at production is checked first against production's real shape (file layout, config form, settings present), read with read-only commands (a lesson of 2026-12-06).
- `fw-try` in `references/edge-firewall-tls-proxy.md`, and its test `scripts/test-firewall-revert.sh` (2026-12-19), with the three cases earlier reviews found: a confirm that cannot tell cancelled from fired, a second timer, and the ufw default policy file. Found while testing it: `iptables-restore` leaves a table its file does not name, and `dash` refuses `kill -- -PID`.
- `references/credential-change.md`: the method for changing a credential for someone, from a real session of 2026-12-18 (questions asked twice, an unrequested reset email, commands handed over that the agent could run), and the loophole found in a test with fresh agents on 2026-12-19 (a reset email offered as a faster option or as an undo).

## Left out on purpose

- Evidence and forensics scripts from the incident skill, `iptables-rules.sh` and `setup-ufw.sh`: they flush or reset firewalls, copy password hashes or capture memory. An agent must not run them.
- Our own hand-written timed revert for nftables, iptables and ufw (save, schedule, probe test, apply, cancel), removed after review: three reviews found ways in which it left a person locked out or without a firewall while the text called it safe, and it was never tested on a throwaway machine. Replaced on 2026-12-19 by `fw-try`, written new and tested (see "Written by us").
- Kubernetes, cert-manager, AWS, Terraform, Azure, GCP, Vault and Kyverno material in the BagelHole skills: outside this skill's scope.
- `curl | sh`, `npx` and `@latest` install lines, the `npx skills add` install path, and the telemetry-on-by-default installer: our rules forbid unpinned installs.
- The `git commit --no-verify` hint in the guardrails skill: contradicts our rules.
- The hook and plugin parts of wshobson/agents (protect-mcp, review-agent-governance, the marketplace): they run unreviewed third-party code on every tool call.
- The Python scripts, slash command and cross-links of slo-architect: text only; the cross-linked skills are not in this library.
- macOS-only tooling (`networkQuality`, `scutil`, `nettop`) was kept only as an alternative next to the Linux commands.

## Where sources disagreed

| Question | Sources said | Chosen | Why |
|---|---|---|---|
| Severity response times | Incident skill table: P1 under 15 minutes. Playbook file: SEV1 "immediate", SEV4 24 hours, different level names | One impact-based table, times left to agree | The two tables of one skill disagreed, and times depend on who is available |
| Review timing after an incident | 72 hours (incident skill), day 3 to 5 meeting (postmortem skill), 48 hours (SLO policy) | Draft in 2 days, final in 5 working days | Draft while memory is fresh, finalise when facts are checked |
| `ssl_prefer_server_ciphers` | `on` in the reverse-proxy skill, `off` in the TLS skill | `off` | Modern profiles let the client choose among equally strong options |
| Certificate expiry alert | Warn at 30 days, critical at 7 | Alert under 14 days when renewal is automatic | A 30-day warning fires on every renewal cycle |
| SLO window | 28 days recommended in one place, 30 days in tables | 28 days default, either works | Whole weeks even out weekday effects |
| Firewall examples | Flush all rules first | Never flush or reset as a first move; change one rule at a time | A flush cuts access and, on Docker hosts, removes container NAT |

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `references/edge-firewall-tls-proxy.md`, step 4 of the firewall change: never flush or reset as a first move | The same file, example nftables rule set: it began with `flush ruleset` | Step 4. The example now has no flush line, uses its own table name, and the flush note is a warning | The example was marked "for reading", but a reader can copy it, and a flush removes the tables of other programs, such as a container runtime's NAT rules. Both places now agree |
