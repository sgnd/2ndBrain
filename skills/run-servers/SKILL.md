---
name: run-servers
description: Use when a task touches a remote or production server, a service on one, a backup, a certificate, a firewall or proxy, a connectivity fault, a password, token or key reset for someone, an incident or a postmortem, or when writing a shell script that will run on a server. It keeps changes read-first, confirmed and reversible.
---

# run-servers

A server holds other people's data and uptime. A wrong command there costs more than a wrong edit in a repository, and often cannot be undone. This skill keeps four promises:

1. You read before you change, and you say what you saw.
2. You name the exact command you are about to run, and why, before you run it.
3. A command that destroys, restarts, locks out or exposes something waits for the person's yes.
4. "Done" is backed by a check you ran after the change and output you read.

## 1. When to read this skill

Read it when you are about to:

- connect to a server, change its SSH, firewall, proxy, certificate, service or timer settings;
- write, review or schedule a backup, or test a restore;
- diagnose "it is down", "it is slow", "I cannot reach it" or a certificate warning;
- reset, set or rotate a password, token or key for someone;
- respond to an incident (outage, suspected break-in, leaked credential) or write its postmortem;
- write a shell script that will run unattended or with privileges.

Read it most carefully when you are in a hurry, when the fix looks obvious, and when the change cannot be tried twice.

## 2. The rules that hold for every server task

| Rule | What it means in practice |
|---|---|
| Read first | Inspect state with read-only commands before proposing a change. Quote what you found, not what you assume. |
| Say the command | Before any command that changes state, write the exact command, what it changes, and how to undo it. |
| The person says yes | Restart of a production service, firewall change, package upgrade, deleting data or backups, restoring a backup into a live system, rotating a credential, changing SSH access, any `--force` or `--yes`: ask first, once, with the exact command. A yes covers that command, not the next one. |
| One change at a time | Change one thing, verify, then the next. Two changes at once make a failure impossible to attribute. |
| Keep a way back | Before editing a config file, keep a copy (`cp -p file file.bak-<UTC time>`). Before a firewall change over the connection you depend on, confirm a second way in (section 4, move 4). |
| Never lock yourself out | Remote access changes (sshd, firewall) are tested from a second session while the first stays open. |
| Secrets stay out of the transcript | Do not read, print or paste a private key, token, password or `.env` file. Scripts you write name the path of a credential file (mode 0600), never the value. Never pass a secret as a command-line argument: it shows in `ps` and shell history. |
| Times come from the clock | Take every time in a report from `date -u +%Y-%m-%dT%H:%M:%SZ` on the host or from log lines, never from memory or "about". Say which clock. |
| Installs show the exact command first | You may name a tool (restic, certbot, shellcheck). A request that names it is the yes to adding it. Show the exact package-manager command with the pinned version (for example the `apt install` line with the version) and what changes on the host (packages added, services started, repository files). If the person gave that exact command with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes. Adding a repository follows the same rule. Piping a download into a shell is not part of this method. |
| Commit and push follow the request | Server work ends with a report. Configuration kept in a repository is changed as a diff. An explicit request to commit or push it is the yes for exactly that action: run the checks first, say in one line what is about to go, do it, report. Ask only when the action is wider than the request (another branch, a force push, more files) or cannot be undone and was not named. Never commit or push unasked, so that a person who asked is not asked twice. Applying a change on a server is not covered by this row: it keeps the rules above (exact command, second way in, the person's yes). If pushing applies the change to a host (a pipeline or agent that deploys from the repository), it is a change on the host: the rules above apply. |

## 3. Method for any server task

1. **Orient.** Which host, which environment (production or not), which service, what changed recently, who depends on it. Run `date -u`, `hostname`, `uptime`. If you cannot tell whether it is production, treat it as production.
2. **Read the state.** Use the read-only commands in the reference for the area (table in section 5). Record the output you rely on.
3. **State the diagnosis or plan in one paragraph.** What is wrong or what must change, the evidence, what could go wrong.
4. **Propose the exact commands.** In order, each with its effect and its undo. Mark which ones need a yes (anything in the rules table). When the person will sit at the screen to run or approve them on production, first read production's real shape with read-only commands (the file layout, the form of the config, which settings are present) and check every command of the list against it. A list written from the repository or from memory fails at the first step where production differs, while the person waits.
5. **Wait for the yes** on the marked ones. Carry on with read-only work while you wait.
6. **Make the change, one step at a time.** After each step, run the verification command, not just the change command.
7. **Verify from outside.** Check the way a user or a dependent service would: a request to the endpoint, a second SSH session, a test restore, `systemctl is-active` plus a health check. A service that is "active" and answers nothing is not fixed.
8. **Report** in this shape: what changed, what you checked and the result, what is still open, what you need from the person. List commands that ran, with times from the clock.

## 4. Four moves worth knowing by heart

**1. Config edit with a safety net.** Copy the file, edit, validate with the tool's own checker (`sshd -t`, `nginx -t`, `systemd-analyze verify`, `visudo -c`, `nft -c -f`), then reload (not restart) where the service supports it, then verify.

**2. Remote access change.** Keep session A open. Make the change. Open session B and log in. Only then close A. If B fails, fix it from A. For SSH, `reload` keeps existing sessions alive; a `restart` may not on every system.

**3. Destructive command guard.** Before `rm`, `find ... -delete`, `DROP`, `prune`, `truncate`, `--force`: run the same selection as a read-only listing first (`find ... -print`, `ls`, `--dry-run`), show the count and a sample, and wait for the yes. Check that every variable in the path is set (`${VAR:?}`), because `rm -rf "$DIR/"` with an empty `DIR` is `rm -rf /`.

**4. Firewall change over the connection you depend on.** It needs the person's yes to the exact command. Before it, the person confirms a second way in that does not pass through this firewall (the provider's console or out-of-band access) and has used it today; without one, do not make the change. Read the rules and which program owns what, change one rule at a time, never flush or reset first, and test from a second session while the first stays open. Prefer the platform's own tested rollback where it has one; where there is none, the tested timed revert `fw-try` is the second net, never the first: see `references/edge-firewall-tls-proxy.md`, "Changing a firewall over the connection you depend on".

## 5. Where to look for each kind of task

| Task | Read | Highlights |
|---|---|---|
| SSH keys, client config, sshd hardening, tunnels, bastion | `references/ssh-and-access.md` | Key types, hardened sshd block, safe change procedure, troubleshooting table |
| Service will not start, restarts, timers, resource limits, logs | `references/systemd-services.md` | Unit file with sandboxing, timers instead of cron, journalctl recipes, exit-code table |
| Backups, restore tests, retention, offsite copies | `references/backups-and-restore.md` | Restore test is the test, retention trap, credentials, monitoring |
| "I cannot reach it", DNS, latency, timeouts, 502 | `references/connectivity-triage.md` | Evidence labels, fault domains, read-only probes, result format |
| Firewall, TLS certificate, reverse proxy | `references/edge-firewall-tls-proxy.md` | Changing a firewall over the connection you depend on, certificate expiry checks, nginx essentials |
| Reset, set or rotate a password, token or key for someone | `references/credential-change.md` | Take what the request says, the method asked for, value made inside the secret manager, passed by reference, the tool's approval stays the person's, a no ends it, verify without the value |
| Outage, suspected compromise, leaked credential | `references/incident-response.md` | First 15 minutes, severity, evidence before change, credential playbook, updates |
| Break-in or a security test that spread over many hosts, a code platform and stored credentials | `references/fleet-incident.md` | Skip list first, indicators checked against your own hosts, scripts that print no values, where persistence hides, quarantine and lock instead of delete, one rotation batch, clean your own temp files |
| Writing the review after an incident | `references/postmortem.md` | Blameless method, timeline, causes, action items, templates |
| Shell script for a server or cron | `references/defensive-shell.md` | Strict mode, cleanup, dry run, safe delete, locking |
| Alerts, uptime targets, what to page on | `references/slo-and-alerts.md` | SLI choice, error budget, burn-rate alerts, budget policy |

## 6. Incidents in one page

When something is on fire, the order matters more than the cleverness.

1. **Write the start time** from the clock and who reported it. Open a running log (a text file the person can read) and append to it as you go.
2. **Stabilise before you investigate** when users are being hurt and a known safe action exists (roll back the last deploy, disable the feature flag, restart a stuck worker). Each of these still needs the person's yes if it touches production.
3. **Preserve evidence before you change** anything on a machine you suspect is compromised: copy the relevant logs and a process and connection listing to a place off the host. Reading is free, changing is not.
4. **Contain with the smallest action** that stops the harm: revoke a token, block one address, stop one service, take one host off the network. A person approves each.
5. **Do not clean a compromised host by hand.** Rebuild from known-good sources, restore data from a verified backup, rotate every credential the host could reach. When the person rules out a rebuild, or the incident spans many hosts, follow `references/fleet-incident.md`.
6. **Update on a schedule**, short and factual (what we know, what we do not, what we do next, when the next update comes).
7. **Review afterwards**, blameless, with a timeline built from logs. See `references/postmortem.md`.

## 7. Backups in one page

A backup that has never been restored is a hope. For any database or data store:

- **Know the target.** How much data may be lost (RPO) and how long recovery may take (RTO). Write both down. A nightly dump gives an RPO of up to a day.
- **Keep three copies, on two kinds of storage, one off the host** (3-2-1). Encrypt before it leaves the host. Keep the encryption key or password somewhere that survives the loss of the server, and ask the person where.
- **Restore it, on a schedule, somewhere else.** Restore into a throwaway instance of the same major version, then run checks: row counts against expectation, a business query, schema present. This restore test is the real backup test.
- **Alert on absence.** A backup job that stops running does not fail loudly. Alert when no successful backup is newer than the window, not only when a run fails.
- **Make retention safe.** Age-based deletion (`-mtime +7 -delete`) removes every backup if the job has been silently failing for a week. Keep a minimum count regardless of age.

Details and a restore-test outline: `references/backups-and-restore.md`.

## 8. A starter kit of read-only commands

Safe to run on any Linux host you may log in to, and enough to orient. Each one only reads.

| Question | Command |
|---|---|
| What machine, what time, how long up | `hostname; date -u; uptime` |
| Disk and inodes | `df -h; df -i` |
| Memory and load | `free -m; cat /proc/loadavg` |
| What is failing | `systemctl --failed --no-pager` |
| What listens | `ss -tlnp` |
| Recent errors | `journalctl -p err -b --no-pager \| tail -50` |
| Who is logged in, recent logins | `who; last -n 10` |
| Pending reboot or updates (Debian family) | `ls /var/run/reboot-required 2>/dev/null; apt list --upgradable 2>/dev/null \| head` |
| Time sync | `timedatectl` |

Prefix with `sudo` only when a command needs it, and say so. Do not pipe their output into a file on the server unless the person asked.

### Report shape, worked example

```text
Changed:  nginx on app-1: raised proxy_read_timeout from 60s to 120s on /api/ only.
Command:  sudo cp -p /etc/nginx/sites-available/app /etc/nginx/sites-available/app.bak-2026-05-04T09:12:40Z
          (edit) ; sudo nginx -t ; sudo systemctl reload nginx        (approved 09:14Z)
Checked:  nginx -t passed; reload exit 0; GET /api/report returned 200 in 74 s (before: 504 at 60 s).
Open:     the report query itself takes 74 s; needs a ticket with the owner of the API.
Needs:    your decision whether to keep 120 s or fix the query first.
Undo:     restore the .bak file, nginx -t, reload.
```

## 9. Checks before saying "done"

- [ ] I read the state before I changed anything and quoted it in the report.
- [ ] Before a sitting at production, the list of commands was checked against production's real shape, read with read-only commands.
- [ ] Every state-changing command was named in advance and, where the rules table requires it, approved.
- [ ] A copy of every edited config file exists, and I said where.
- [ ] I validated the config with the tool's own checker before reloading.
- [ ] I verified from outside (a second session, a request to the endpoint, a test restore), not only with `status`.
- [ ] No secret was printed, pasted or put on a command line.
- [ ] Times in the report came from the clock or from log lines.
- [ ] What is still open, and what I need from the person, is written down.
- [ ] Nothing was installed before the exact command was shown, and nothing was committed, pushed or deployed unasked.

### Standards this serves

- Serves: ISO/IEC 27001 Annex A 5.24 to 5.30, 8.13, 8.15, 8.16; ISO 22301 8.4 and 8.5; SOC 2 CC7; ISO/IEC 20000-1 incident management.
- Leaves: incident records and postmortems, backup and restore test records, continuity exercise records, access reviews, the asset list, linked from the evidence register.
- How a standard maps to this work, and what an auditor asks for: `meet-standards`.

## 10. What this skill does not cover

| Need | Use instead |
|---|---|
| Tuning queries, schema, indexes, migrations | `use-postgres` |
| Reviewing a server's hardening or a codebase for vulnerabilities | `audit-security` |
| Writing code that handles secrets, input and defaults safely | `secure-code` |
| Build, CI, release notes, tags, deploy pipelines | `ship-releases` |
| Prose quality of runbooks and READMEs | `write-docs` |
| A bug in the application code found during an incident | `fix-bugs` |

Kubernetes, cloud-provider consoles and Terraform are out of scope here. The rules in section 2 still apply to them.

## 11. Reference files

- `references/ssh-and-access.md`
- `references/systemd-services.md`
- `references/backups-and-restore.md`
- `references/connectivity-triage.md`
- `references/edge-firewall-tls-proxy.md`
- `references/credential-change.md`
- `references/incident-response.md`
- `references/fleet-incident.md`
- `references/postmortem.md`
- `references/defensive-shell.md`
- `references/slo-and-alerts.md`

Sources, licenses and what changed: `SOURCES.md`.
