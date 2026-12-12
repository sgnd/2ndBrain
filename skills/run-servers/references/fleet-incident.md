# Fleet incident: a break-in that spans many hosts

Read this together with `incident-response.md` when a suspected break-in or a security test that went too far reaches many servers, a code platform (a Git host with CI runners) and stored credentials at the same time. `incident-response.md` holds the phases and the playbooks. This file holds the rules that a multi-day, many-host incident showed to be needed. Each rule is written against a mistake that was made or nearly made.

## 1. Scope before change

1. **Agree on the skip list first.** Ask the person which hosts are out of scope (another company's machines, hosts they will handle themselves). Write the list as one file of name patterns, and exclude it from every sweep and every change target. A broad pattern (for example a vendor prefix) must not catch a skipped host. A selection card offers no change on a skipped host. When you see signs of compromise on a skipped host (for example during a read the person allowed), report them to the person and change nothing.
2. **Sweep the whole inventory with one read-only script**, not the hosts you remember. A host that did not answer is "not checked", never "clean". Retry unreachable hosts later, and write down why each one failed. A refused connection through a working VPN means the target refused. It does not mean the VPN is down.
3. **Check the connection path first** (VPN up, bastion reachable) before you touch a host that needs it.
4. **Check each indicator against your own inventory.** Look up every attacker address in your own host list before you act on it. One address on an indicator list can be your own server, and then the "attacker" runners are your own runners. Either the indicator is wrong, or that host is compromised. Both need a console check, not a guess.

## 2. Read-only scripts that do not leak

- Print codes and counts (`Y`/`N`, `n=12`), names and hashes. Never print values. Many tools mask words such as "password" in their output, so a value-printing check can also hide its own result.
- An attacker's script can hold a real password. Before you print a found file, list its name, size and hash only. If a value reached your local evidence, redact the file at once, tell the person, and check whether that credential is already rotated.
- Write the evidence of each run to a file next to the script that produced it. The report cites the file.
- Keep one connection per host for each few minutes. Providers block bursts, and a blocked sweep looks like a dead host.

## 3. Where persistence hides (check every one)

Every row is a read. Fixing what you find (moving a script, removing a key, filtering a port) is a change and follows section 4.

| Place | What to look for |
|---|---|
| systemd | Units and timers you do not know. Snap mount units (named by revision) show a tunnel agent installed as a snap. |
| cron | Root jobs that run a script in a user-writable home. Move the script to a root-owned path. |
| sudoers.d | Files that a non-admin user created, also ones that remove themselves on a timer. |
| `authorized_keys` | Keys of removed users that are still on disk. A removed user's key file is quarantined, not left. |
| Tunnels | ngrok, cloudflared, reverse SSH. Each needs an owner who confirms it. Revoking the tunnel's token is the owner's job. |
| `/tmp`, `/var/tmp`, `/dev/shm` | Attack kits: scanners, credential harvests, brute-force and login scripts against the firewall's admin page. |
| Login and loader | Extra UID 0, PAM modules, `ld.so.preload`, unknown kernel modules, changed `sshd`, `sudo`, `ps`, `ss`, `ls`. |
| Containers | Ports published by Docker go around the host firewall. Filter them in the `DOCKER-USER` chain. |
| Code platform | Personal and bot access tokens, runners whose last contact address is on the indicator list, unmasked or unprotected CI variables, new admins, hooks, mirrors, schedules. |
| Secret store | When CI or the code platform may be compromised, read the secret store's audit log for the same window. |

## 4. Change without breaking anything

- **No rebuild unless the person says so.** When a rebuild is off the table, contain instead: quarantine, lock, rotate, then watch with a nightly read-only sweep. Write the risk that is left in the incident report, under the area it belongs to.
- **Quarantine, do not delete.** Move suspect files to a root-only folder (`/root/quarantine-<date>/<topic>/`). Write `sha256sum` and a full listing first, in the same folder. Match folders as well as files: a kit often keeps its harvest in a subfolder, and a `-type f -maxdepth 1` sweep leaves that folder behind.
- **Lock accounts that can still log in, do not delete them.** Use `usermod -L -e 1 <user>`. To undo: `usermod -U -e '' <user>`. Verify the lock afterwards with a read (`passwd -S`, `chage -l`).
- **Pause before reset.** For CI runners: pause, then reset the token. Nothing is deleted. A runner that turns out to be yours is registered again.
- **Every change script states its undo** in the header, prints one result line per host, and stops when the system is busy (for example while a job of the code platform's script runner is running).
- **One approval, one use.** An approved list is exact. Anything found later goes into a new batch. An approval window that timed out is not run again without a new yes. A retry is allowed only when the window never opened (the connection failed before it appeared), and the report says so.
- **Kill only processes you started.** Record the PID when you start a process and kill that PID only. Never kill by name or pattern.

## 5. Rotation and credentials

- Find what leaked from evidence, not from fear. A harvest file on a compromised host lists what the attacker held. Separate real credentials from names and placeholders.
- Collect every rotation into one list and run it as one batch after containment. Mark each item done, partial or open, with its owner.
- Credentials that another team owns get a notice to that team. Write no console steps for systems you do not run.
- Before you delete a stored credential, read what still uses it. Before you revoke a key, check that it is not your own tool's login.

- **Read every member of a replicated service before you judge who uses it.** A database replica set, a cluster or a load-balanced pool has several members. A hung or idle member can show no clients while the healthy primary serves the apps. Check the logins on each member, and capture a short count of new connections per source address, before you say "no app uses this credential".
- **A credential baked into Git or an image cannot be swapped in one step.** Changing it breaks every running copy. Add a second identity with the same rights first, move the apps to it (read from a secret, then a rolling deploy), and only then change or remove the leaked one. The old value stays in the Git history, so it must be changed even after the files are cleaned.

## 6. Clean up after yourself

- Name every temporary file you put on a server with a fixed prefix and a timestamp (`<topic>-<epoch>.rb`). Remove them at the end by that exact pattern. Files from other work are listed and left in place.
- Evidence quarantine folders and undo backups stay until the person names a date to remove them.

## 7. Report

- Order the areas from upstream to downstream. For each area give a status (done, open, risk) and the proof (the evidence file or a fresh read). Name every "not checked" host. End with a short summary.
- State only what a fresh check or a cited output shows.
- Log every bug or gap you found in your own tools during the incident, so that it gets fixed.

## Checks before closing a fleet incident

- [ ] Every host in the inventory is checked, skipped by the person's word, or listed as "not checked" with the reason.
- [ ] Every indicator address was looked up in your own inventory.
- [ ] Each suspect file is quarantined with a hash, or confirmed by its owner.
- [ ] Each change has its result line and its undo written down.
- [ ] The rotation list shows done, partial or open for every item, with an owner.
- [ ] Your own temporary files on servers are removed.
