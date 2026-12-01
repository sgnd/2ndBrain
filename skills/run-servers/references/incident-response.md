# Incident response

Read this when a service is down or badly degraded, when you suspect someone got in, or when a credential may have leaked. It works for one operator and for a team. Rules from `SKILL.md` stay in force: read first, name each command, ask before anything destructive. During an incident they matter more, because people are tired and rushed.

## 1. What this skill takes from the sources, and what it leaves

The security-playbook sources are written for large teams with an on-call rota, legal counsel, forensic workstations and a cloud account. Their evidence scripts copy password hashes, capture raw memory and flip cloud network settings. None of that is run by an agent. What stays is the order of work, the severity scale, evidence before change, the message shapes and the credential playbook.

## 2. Phases

| Phase | Goal | Agent's part |
|---|---|---|
| Detect | Confirm it is real; scope it | Read-only checks; write the start time from the clock |
| Contain | Stop the harm from growing | Propose the smallest action; the person approves |
| Preserve | Keep evidence before it changes | Copy logs and listings off the host (read-only) |
| Eradicate | Remove the cause and any foothold | Rebuild from known-good rather than clean by hand |
| Recover | Return to service, watched | Verify from outside; keep extra monitoring |
| Review | Learn and fix | Postmortem (`postmortem.md`) |

Preserve usually comes before contain, because containment changes the state you want to examine. If harm is active, contain first and say that evidence is a casualty.

## 3. Severity

Choose by impact, not by who shouted. Re-rate as facts arrive; say when you do.

| Level | Impact | Examples | Pace |
|---|---|---|---|
| SEV1 | Active data exposure, total outage, or data loss in progress | Confirmed break-in, database gone, ransomware | Drop everything; update every 30 minutes |
| SEV2 | Major feature down or confirmed compromise that is contained | One core service down, stolen credential in use | Same day, update hourly |
| SEV3 | Degraded or suspicious, limited impact | Elevated errors, one failing job, odd logins | Within a working day |
| SEV4 | Minor, no user impact | Blocked scan, policy slip | Next working day |

Response-time targets are for you to agree with the person; the figures above are a starting point, not a promise. The sources disagreed on numbers (15 minutes against "immediate" for the top level, 24 hours against next business day for the bottom); this table fixes the order, not the clock.

## 4. The first 15 minutes

1. **Start the log.** A text file the person can read: time from `date -u`, who reported, what was seen. Append every command and observation with its time.
2. **Confirm and scope with read-only checks.** What is down, since when, for whom; recent changes (deploys, config edits, certificate renewals, cloud events); `uptime`, `df -h`, `free -m`, `systemctl --failed`, the last 100 lines of the service log, error rate and latency graphs if they exist.
3. **Form one hypothesis per check.** Write each hypothesis and the check that would break it. Pick the check that is cheapest and safest.
4. **Suggest a first safe action** if one exists (roll back the last deploy, disable the feature flag, restart a stuck worker, scale up). Give the command and the undo. Wait for the yes.
5. **Tell people.** A short first message (section 7). Silence breeds rumours and duplicate work.

## 5. Evidence before change (suspected compromise)

Read-only listings, saved to a location off the host, each with a time from the clock. Do not run them as one blind script: run each, read it, say what it shows.

| What | Command (read-only) |
|---|---|
| Time and identity | `date -u; uname -a; hostname; whoami; uptime` |
| Logged-in users and recent logins | `who; last -n 30; lastb -n 30` (the last one needs root) |
| Processes with full command lines | `ps -eo pid,ppid,user,lstart,args --sort=start_time` |
| Network listeners and connections | `ss -tulpn; ss -tnp` |
| Scheduled jobs | `crontab -l -u <user>` for each login user, `ls -la /etc/cron.*`, `systemctl list-timers --all` |
| Services and units added lately | `systemctl list-unit-files --state=enabled`; `find /etc/systemd/system -newermt "<date>" -type f` |
| SSH keys and sudo rights | `ls -la ~/.ssh /home/*/.ssh`, `cat` of public `authorized_keys` files only, `sudo -l -U <user>` |
| Recently changed files in sensitive places | `find /etc /usr/local/bin /usr/local/sbin -type f -newermt "<date>" -ls` |
| Files in world-writable temp locations | `find /tmp /var/tmp /dev/shm -type f -ls` |
| Logs | Copy `/var/log/auth.log` (or stream the journal straight off the host to your own machine, `ssh <host> 'sudo journalctl --since ...' > local-file`, so the evidence is not written onto the suspect disk), web server logs, the app log |
| Integrity | `sha256sum` of what you copied, recorded in the log |

Rules for this step:

- Copy files off the host with `scp` or `rsync` to a directory the person names. Do not leave collected data in `/tmp` on the host.
- Do not copy password hash files (`/etc/shadow`) or private keys. Hashes are not needed to scope an incident, and you must not carry secrets through this transcript.
- Memory capture and disk imaging are forensic work: propose them to the person and let a specialist or the person run them. They need tools installed and make changes of their own.
- Evidence found in the process or network listing may be a live attacker. Do not kill or block anything until the person has said yes, unless harm is spreading and the person told you to act.

## 6. Contain, eradicate, recover

**Contain** with the smallest effective action, one at a time, each with the person's yes:

- revoke the token or key that was used; rotate it (see section 8);
- block one address or stop one service;
- take one host off the network (a provider-side firewall rule or detaching it is cleaner than powering it off, which loses memory);
- disable one account (`usermod -L` and `passwd -l` lock a password login but not SSH keys: remove or restrict the keys as well, and kill that user's sessions).

**Eradicate** means removing the cause. For a compromised host that means rebuild from a known-good source and restore data from a verified backup (`backups-and-restore.md`), because hand-cleaning cannot prove the host is clean. For a bug, deploy the fix.

**Recover:** bring the service back in stages, check from outside after each, and keep elevated monitoring for a week. Say when the incident is resolved with a time from the clock.

## 7. Messages

Short, factual, same shape each time. No speculation, no blame, no promises you cannot keep.

First message:

```text
Incident <id>: <one-line summary>
Severity: <SEV level>     Status: investigating
Detected: <UTC time>      Reported by: <who or what>
Impact: <who or what is affected>
Doing now: <what is being checked or done>
Next update: <UTC time>
```

Update:

```text
Incident <id> update <n> (<UTC time>)
Status: <investigating | contained | recovering | resolved>
Known: <facts>
Not yet known: <open questions>
Done since last update: <actions>
Next: <actions and expected time>
Decisions needed: <if any>
```

Notices to customers or regulators have legal content. Draft them for the person; they decide whether and what to send, and whether counsel reviews. Say what happened, what data was involved, what you are doing, and what affected people can do. State only what you know.

## 8. Playbook: a credential may have leaked

Applies to an API key, a token, a password, an SSH key or a signing key found in a repository, a log, a paste, a chat, or an unexpected place.

1. **Treat it as compromised** from the moment it was exposed, even if nothing odd has happened.
2. **Find what it grants.** Which system, which permissions, which environments.
3. **Revoke and replace**, in this order: create the new credential, deploy it to what needs it, revoke the old one. Revoking first causes an outage; replacing without revoking leaves the hole. For something with no downtime tolerance, ask the person to choose the order.
4. **Check whether it was used.** Read the provider's audit log or the service's access log for the credential's identifier from the time of exposure onward: unknown source addresses, unusual actions, data reads, new keys, new users, new webhooks, changed permissions.
5. **Look for persistence** where the credential could have written: new keys, new users, scheduled jobs, new deploy hooks, changed DNS, new OAuth apps.
6. **Remove it from where it leaked.** In a repository, rotating comes first; rewriting history is a team decision because it changes every later commit and does not remove copies that were cloned. Clean logs and pastes where you can.
7. **Find why it leaked** and close that path (a missing ignore rule, a log line printing a header, a debug endpoint, a shared chat).
8. **Record it** for the review: timeline, scope, who was told.

Never print the credential while you do this. Refer to it by its provider identifier (a key ID, a token name, a fingerprint).

## 9. Playbook: outage without suspicion of attack

1. What changed in the last hour? Deploys, config, certificates, DNS, provider notices.
2. Is it everywhere or one place? (One region, one host, one customer.)
3. Resource exhaustion: disk (`df -h`, `df -i`), memory, file descriptors, database connections, queue depth, certificate expiry, clock skew.
4. Dependency state: database, cache, object store, third-party API status pages (ask the person to check them).
5. Roll back the last change if one is a plausible cause and rollback is safe (not after an irreversible migration). Say the command and wait for the person's yes.
6. Verify from outside, and watch for the same fault returning.

For network faults use `connectivity-triage.md`.

## 10. Checks before closing an incident

- [ ] The log has a start time, an end time, and each action with its time from the clock.
- [ ] Evidence is saved off the host, with checksums, and the person knows where.
- [ ] Every credential the incident could have touched is rotated or confirmed not exposed.
- [ ] Verified from outside, and monitoring is raised for a week.
- [ ] Customers or other affected parties were told what the person decided to tell.
- [ ] A postmortem is scheduled with a date, and actions will have owners.
