# SSH and access

Read this before you connect to a server, change who can connect, or write a client config. Rules from `SKILL.md` apply: read first, say the command, keep a second session open.

## 1. Read-only checks before you change anything

```bash
ssh -V                                  # client version
ssh -G <host> | grep -E '^(hostname|user|port|identityfile|proxyjump) '   # what the client will really use
sudo sshd -T | grep -E '^(port|permitrootlogin|passwordauthentication|pubkeyauthentication|authenticationmethods|allowusers|allowgroups|allowtcpforwarding|allowagentforwarding|x11forwarding) '   # what the server really runs with
ls -la ~/.ssh /etc/ssh/sshd_config.d    # files that feed the config
systemctl is-active ssh sshd 2>/dev/null   # the unit is "ssh" on Debian and Ubuntu, "sshd" on RHEL family
ss -tlnp | grep -E ':22\b'              # who listens
last -n 10; sudo journalctl -u ssh -u sshd --since "1 hour ago" -p warning --no-pager | tail -50
```

`ssh -G` and `sshd -T` print the effective configuration after all includes and `Match` blocks. Prefer them to reading config files, which can be overridden by a drop-in.

## 2. Keys

- Use Ed25519: `ssh-keygen -t ed25519 -C "<who>@<machine> <year>"`. Use RSA 4096 only for a system that cannot read Ed25519.
- Give a personal key a passphrase. A passphrase-less key is acceptable only for an unattended job, and then it is restricted (section 5) and used for one purpose.
- The person generates and handles private keys. You may write the command, you do not read or print the private key file, and you never paste its contents anywhere.
- Add a key to the agent with a lifetime: `ssh-add -t 28800 ~/.ssh/id_ed25519`.
- Rotate in this order: create the new key, add the new public key to `authorized_keys`, log in with it from a second session, only then remove the old public key. Check with `ssh-keygen -lf` and the key comment which line you remove.
- Public keys go on the server with `ssh-copy-id -i <key>.pub user@host`. Permissions: `~/.ssh` 700, `authorized_keys` 600, owned by the user. Wrong permissions are the most common cause of "Permission denied (publickey)".

## 3. Client config (`~/.ssh/config`)

```text
Host *
  IdentitiesOnly yes
  ServerAliveInterval 60
  ServerAliveCountMax 3

Host bastion
  HostName bastion.example.com
  User ops
  IdentityFile ~/.ssh/id_ed25519

Host app-*
  User deploy
  IdentityFile ~/.ssh/id_ed25519
  ProxyJump bastion

Host app-1
  HostName 10.0.1.10

Host app-2
  HostName 10.0.1.11
```

Notes:

- `IdentitiesOnly yes` stops the client offering every key in the agent to every server, which leaks key names and can trip `MaxAuthTries`.
- Prefer `ProxyJump` to agent forwarding. With forwarding (`-A`), anyone with root on the middle host can use your keys while you are connected.
- Connection reuse (`ControlMaster auto`, `ControlPath ~/.ssh/sockets/%r@%h-%p`, `ControlPersist 600`, with `~/.ssh/sockets` at mode 700) speeds repeated commands. Do not set `Compression yes` globally; it helps slow links and hurts fast ones.
- Never set `StrictHostKeyChecking no` or `UserKnownHostsFile /dev/null` to get past a warning.

### Host key warnings

"REMOTE HOST IDENTIFICATION HAS CHANGED" is either a rebuilt server or an attack. Do not run `ssh-keygen -R` as the first move. Ask the person whether the server was reinstalled, compare the new fingerprint (`ssh-keygen -lf` of the host key, read on the console or from the provider) with what ssh shows, then remove the old entry.

## 4. Server hardening block (`/etc/ssh/sshd_config.d/10-hardening.conf`)

Put changes in a drop-in file so the distribution's own file stays untouched and the change is easy to remove. Check that the main file contains `Include /etc/ssh/sshd_config.d/*.conf` and that no earlier file sets the same option (the first value read wins).

```text
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AuthenticationMethods publickey
PermitEmptyPasswords no
PermitUserEnvironment no
MaxAuthTries 3
LoginGraceTime 30
AllowGroups ssh-users
AllowAgentForwarding no
X11Forwarding no
ClientAliveInterval 300
ClientAliveCountMax 2
LogLevel VERBOSE
```

What is deliberately left out: `Protocol 2` (obsolete, OpenSSH only speaks version 2), hand-picked `KexAlgorithms`, `Ciphers` and `MACs` lists (the defaults of a current OpenSSH are good, and a pinned list breaks old and new clients alike; set one only to meet a written compliance rule, and test with each client in use), and `Port` changes (obscurity, not security; use the firewall).

Notes on options:

- `ChallengeResponseAuthentication` is the old name of `KbdInteractiveAuthentication`. Use the new one.
- `AllowTcpForwarding` stays at its default unless the host is not a bastion; set `no` on a host that has no tunnelling role. A bastion restricts with `PermitOpen`.
- `AllowGroups` locks out everyone not in the group, including you if you forget to add yourself. Check `id <user>` first.
- A `Match` block runs to the end of the file or the next `Match`. Put it last.

### Apply procedure (lockout-safe)

1. Keep session A open. Confirm key login already works for your user from another session (B), and that `sudo` works.
   If the block sets `AllowGroups`, check before you reload that the group exists (`getent group ssh-users`) and that every account that logs in is in it: each administrator, and each automation, deploy and backup account (`id <user>`). Anyone missing is locked out the moment sshd reloads, and session A does not help them. Ask the person for the list of accounts that use SSH.
2. Copy: `sudo cp -p /etc/ssh/sshd_config.d/10-hardening.conf{,.bak}` if replacing, or note that the new file is new.
3. Validate: `sudo sshd -t`. A non-zero exit or any output means stop.
4. Reload, not restart: `sudo systemctl reload ssh` (or `sshd`). Existing sessions stay up. On Ubuntu 22.10 and later sshd is started by a socket unit (`ssh.socket`): a change to the listen address or port lives in that unit, not in sshd_config. Verify on the person's release.
5. From a new terminal (session C), log in with the key. Also test that password login is refused: `ssh -o PreferredAuthentications=password -o PubkeyAuthentication=no user@host` must fail.
6. Only now close A. To undo: delete the drop-in, `sshd -t`, reload.

## 5. Restricting a key in `authorized_keys`

Options go before the key type, comma-separated. The range `203.0.113.0/24` below is a documentation range: replace with your own range, or the key cannot log in from anywhere real.

```text
command="/usr/local/bin/run-backup.sh",no-port-forwarding,no-X11-forwarding,no-agent-forwarding,no-pty ssh-ed25519 AAAA... backup-job
from="203.0.113.0/24" ssh-ed25519 AAAA... admin-office
restrict,command="internal-sftp" ssh-ed25519 AAAA... upload-only
```

`restrict` turns off every forwarding and PTY feature at once and is a better start than listing the `no-*` options. A key used by a script gets `command=` so a stolen key can run one thing.

## 6. Bastion and tunnels

```bash
ssh -J ops@bastion.example.com deploy@10.0.1.10                 # one hop
ssh -J ops@bastion,deploy@10.0.1.10 dba@10.0.2.50                # two hops
ssh -N -L 127.0.0.1:5432:10.0.2.50:5432 ops@bastion.example.com   # local forward, loopback only
```

- Bind a local forward to `127.0.0.1` explicitly. Without it some configurations bind to all interfaces.
- On the bastion, limit what it can reach: `PermitOpen 10.0.2.50:5432`, and give jump-only users `PermitTTY no` and `ForceCommand /usr/sbin/nologin`.
- A background tunnel (`-f`) must be found and closed by its own PID: `pgrep -af 'ssh -N -L'`, then kill the process you started. Do not kill processes by name pattern, other users may own similar ones.
- A tunnel to a database is an exposure. Close it when the work is done and say so in the report.

## 7. Troubleshooting

| Symptom | First check | Common cause and fix |
|---|---|---|
| Connection refused | `ss -tlnp \| grep :22` on the server | sshd not running or listening elsewhere; firewall rejecting |
| Connection timed out | `ssh -o ConnectTimeout=5 -v user@host` | Packet dropped: cloud firewall, host firewall, wrong IP, routing. See `connectivity-triage.md` |
| Permission denied (publickey) | `ssh -vvv user@host`, server `journalctl -u ssh` | Key not in `authorized_keys`, wrong user, file modes, home directory writable by others, `AllowGroups` excludes the user |
| Too many authentication failures | `ssh -v` shows keys tried | Agent offers many keys: set `IdentitiesOnly yes` and `IdentityFile` |
| Host key verification failed | Section 3, host key warnings | Rebuilt server or attack; verify before removing the entry |
| Login slow by 10 to 30 seconds | `ssh -v` pauses at a stage | Reverse DNS lookup (`UseDNS no` is the default on current OpenSSH), GSSAPI attempts (`GSSAPIAuthentication no` on the client) |
| Session freezes then drops | Idle timeout on a NAT or firewall | `ServerAliveInterval 60` on the client |
| Works for you, fails in a script | Environment differs | No agent in cron: use a dedicated key file and `IdentityFile` |

Log lines at `LogLevel VERBOSE` show the key fingerprint used for each login. Use that to answer "who logged in with which key".
