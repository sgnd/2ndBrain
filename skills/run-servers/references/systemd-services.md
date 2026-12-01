# systemd services, timers and logs

Read this when a service will not start or keeps restarting, when you add or change a unit, or when you replace a cron job. Rules from `SKILL.md` apply: read first, validate before reload, one change at a time.

## 1. Read-only checks first

```bash
systemctl status <unit> --no-pager -l           # state, main PID, last log lines
systemctl is-active <unit>; systemctl is-enabled <unit>; systemctl is-failed <unit>
systemctl show <unit> -p ActiveState,SubState,Result,ExecMainStatus,NRestarts,MemoryCurrent,MainPID
systemctl cat <unit>                            # the unit as systemd sees it, drop-ins included
systemctl list-units --type=service --state=failed
systemctl list-timers --all
journalctl -u <unit> -n 100 --no-pager          # last lines
journalctl -u <unit> --since "30 min ago" -p warning --no-pager
journalctl -b -p err --no-pager | tail -50      # errors since boot
systemd-analyze verify /etc/systemd/system/<unit>.service
systemd-analyze security <unit>                 # exposure score of a unit, lower is tighter
```

`systemctl cat` shows drop-ins from `/etc/systemd/system/<unit>.d/`. A setting that "does nothing" is often overridden there.

## 2. A service unit with sandboxing

```ini
# /etc/systemd/system/myapp.service
[Unit]
Description=MyApp server
Documentation=https://example.com/docs/myapp
After=network-online.target
Wants=network-online.target
StartLimitIntervalSec=300
StartLimitBurst=5

[Service]
Type=simple
User=myapp
Group=myapp
WorkingDirectory=/opt/myapp
EnvironmentFile=/etc/myapp/env
ExecStart=/opt/myapp/bin/server --config /etc/myapp/config.yaml
ExecReload=/bin/kill -HUP $MAINPID
Restart=on-failure
RestartSec=5
TimeoutStartSec=30
TimeoutStopSec=30

# Sandboxing
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true
PrivateDevices=true
ProtectKernelTunables=true
ProtectControlGroups=true
RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6
StateDirectory=myapp
LogsDirectory=myapp
CapabilityBoundingSet=
AmbientCapabilities=

StandardOutput=journal
StandardError=journal
SyslogIdentifier=myapp

[Install]
WantedBy=multi-user.target
```

Decisions behind it:

- **`Wants=` before `Requires=`.** `Requires=postgresql.service` stops or restarts your service together with the database (an explicit stop or restart of the required unit reaches yours; check systemd.unit(5)). Use it only when your service cannot survive without the dependency, and then add `After=` too. Ordering (`After=`) and dependency (`Wants`, `Requires`) are separate; you usually need both.
- **`Type=notify` only if the program calls `sd_notify`.** Otherwise systemd waits until the timeout. Use `simple` for a foreground program, `forking` only for a classic daemon that forks.
- **`StartLimit*` belong in `[Unit]`** in current systemd. Some older guides put them in `[Service]`.
- **`StateDirectory=` and `LogsDirectory=`** create `/var/lib/myapp` and `/var/log/myapp` with the right owner, and they stay writable under `ProtectSystem=strict`. Prefer them to `ReadWritePaths=` for the program's own data.
- **Empty `CapabilityBoundingSet=`** drops every capability. A program that binds a port below 1024 then needs `AmbientCapabilities=CAP_NET_BIND_SERVICE` and `CapabilityBoundingSet=CAP_NET_BIND_SERVICE`, or listens on a high port behind a proxy.
- **Do not run migrations in `ExecStartPre`.** A slow or failing migration blocks every restart and every restart retries it. Run migrations as a separate, supervised step.
- **`WatchdogSec=`** only if the program pings the watchdog; otherwise systemd kills a healthy service.
- **Order of hardening.** Add sandboxing options one or two at a time, restart, read the log. `systemd-analyze security myapp` lists what is left to tighten. "Failed to set up mount namespacing" or status 226 means an option is not supported here or blocks a path the program needs: relax that one option.

## 3. Secrets for a service

- Put them in a file only root can read: `sudo install -m 0600 -o root -g root /dev/null /etc/myapp/env`, then the person fills it. systemd reads `EnvironmentFile=` as root, so the service user needs no access.
- Do not write secrets in `Environment=` lines of a unit: `systemctl show` and `systemctl cat` print them, and unit files are often world-readable.
- For stronger isolation use `LoadCredential=name:/etc/myapp/secret`, which hands the file to the service in a private directory (`$CREDENTIALS_DIRECTORY`).
- A secret that must live in a repository is encrypted first with a tool such as SOPS with an age key; the key lives off the repository. Adding such a tool follows the install rule in `SKILL.md`: show the exact command with the pinned version and what changes on the host, and run it when the person gave that exact command with a pinned version, or says yes to the one shown, without asking again.

## 4. Changing a unit

1. `sudo systemctl cat <unit>`; copy the file or drop-in you will change.
2. Prefer a drop-in over editing the packaged unit. `systemctl edit` opens an interactive editor, which you cannot drive, so write the file yourself: `sudo mkdir -p /etc/systemd/system/<unit>.d`, then write `/etc/systemd/system/<unit>.d/override.conf` with `sudo tee` (the content shown to the person first). (`systemctl edit --stdin` exists in newer systemd versions: verify with `systemctl --version`.) To revert, delete the file.
3. `systemd-analyze verify` the unit.
4. `sudo systemctl daemon-reload`. Without it systemd runs the old definition and `status` warns that the unit changed on disk.
5. `sudo systemctl restart <unit>` (needs the person's yes for production). Then `systemctl is-active`, the log, and a real request.
6. If it fails to start, read `journalctl -u <unit> -n 50` before touching anything else.

Enabling at boot (`enable --now`), masking and disabling are state changes: say the command and wait for the yes.

## 5. Timers instead of cron

```ini
# /etc/systemd/system/backup.timer
[Unit]
Description=Daily backup

[Timer]
OnCalendar=*-*-* 02:30:00
Persistent=true
RandomizedDelaySec=900

[Install]
WantedBy=timers.target
```

```ini
# /etc/systemd/system/backup.service
[Unit]
Description=Daily backup job
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
User=backup
ExecStart=/usr/local/bin/run-backup.sh
```

- `Persistent=true` runs a missed job when the machine comes back. `RandomizedDelaySec` spreads load.
- Check the schedule: `systemd-analyze calendar "Mon..Fri *-*-* 09:00"` prints the next elapse times.
- Timers use the host time zone unless `OnCalendar=... UTC` is written. Say which zone in the report.
- `systemctl start backup.service` runs the job now. For a backup, that is a real backup: it is a state change.
- A failed oneshot leaves the unit in `failed` state and the timer keeps going. Alert on `systemctl is-failed`, or have the job report success to a monitor.
- Advantages over cron: logs in the journal, dependencies, resource limits, no silent mail failure. Keep cron if the job must run on a machine without systemd.

## 6. Resource limits

Add to a drop-in, not the packaged unit:

```ini
[Service]
MemoryHigh=768M      # throttle above this
MemoryMax=1G         # hard cap, the kernel kills above this
CPUQuota=200%        # two cores at most
TasksMax=512
LimitNOFILE=65535
```

`OOMPolicy=` decides what systemd does with the unit after the kernel kills one of its processes (`stop`, `kill`, or `continue`). It does not switch the OOM killer off. To check for OOM kills: `journalctl -k | grep -i 'out of memory'` and `systemctl show <unit> -p Result`.

`systemd-cgtop` shows live usage per unit. Raise a cap only after you know whether the program leaks or the cap is simply too small.

## 7. Logs

```bash
journalctl -u myapp -f                        # follow
journalctl -u myapp -b                        # this boot
journalctl -u myapp --since "2026-01-15 08:00" --until "2026-01-15 12:00"
journalctl -u myapp -p err                    # error and worse
journalctl -u myapp -o json-pretty -n 20 --no-pager
journalctl --disk-usage
```

Time ranges use the host's local time unless you add `UTC`. State the zone when you copy times into a report.

`journalctl --vacuum-time=7d` or `--vacuum-size=...` deletes logs. It is destructive: show `--disk-usage`, say what will go, wait for the yes. Journal logs vanish at reboot if `/var/log/journal` does not exist (volatile storage): check before an incident relies on old logs.

## 8. Troubleshooting

| Symptom | Read | Usual cause and fix |
|---|---|---|
| Fails at start | `systemctl status`, `journalctl -u <unit> -n 50` | Wrong `ExecStart` path, missing execute bit, config syntax, port in use |
| Restarts in a loop | `journalctl -u <unit> --since "5 min ago"`, `systemctl show -p NRestarts` | Crash on start; `StartLimitBurst` reached then `start-limit-hit`: fix the cause, then `systemctl reset-failed <unit>` |
| status=217/USER | `id <user>` | User or group in the unit does not exist |
| status=203/EXEC | `ls -l` the binary | Missing binary or not executable, or wrong architecture |
| status=200/CHDIR | `ls -ld` the directory | `WorkingDirectory` missing |
| status=226/NAMESPACE or "mount namespacing" | Which sandbox option | Path in `ReadWritePaths` missing, or option unsupported; relax one option at a time |
| status=1 right after start | The program's own log lines | Application error, usually config or a dependency not ready |
| Timer never fires | `systemctl list-timers`, `systemctl status <name>.timer` | Timer not enabled, calendar wrong, service name mismatch |
| Starts before the database | `systemctl list-dependencies <unit>` | Add `After=` and `Wants=` for the dependency |
| Killed, `Result=oom-kill` | `journalctl -k`, `systemctl show -p Result` | `MemoryMax` too low or a leak |
| Cannot bind to port 80 | `journalctl -u <unit>` | Needs `CAP_NET_BIND_SERVICE` or a high port behind a proxy |
| Config change has no effect | `systemctl cat`, did you `daemon-reload`? | Drop-in override or missing reload |
