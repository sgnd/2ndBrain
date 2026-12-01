# Backups and restore tests

Read this when you design, write, schedule or review a backup, or when someone asks "are we safe if the server dies". The examples use PostgreSQL because it is the common case; other stores follow the same shape (section 9). This file keeps the host-level job: scheduling, credentials, offsite copies, retention, monitoring, and the discipline of the restore test. The PostgreSQL commands themselves (dump formats, roles, restore options, point-in-time recovery) are in `use-postgres`, `references/backup-and-recovery.md`; read that file for them and do not copy them here.

## 1. The questions before any script

| Question | Why it matters |
|---|---|
| What is the data worth, and what is the maximum loss in time (RPO)? | A nightly dump loses up to a day. If that is too much, you need continuous archiving (section 5). |
| How long may recovery take (RTO)? | Decides dump versus snapshot versus standby. A 500 GB logical restore takes hours. |
| Where do copies live? | 3-2-1: three copies, two kinds of storage, one off the host and off the same account and provider login. |
| Who can delete them? | A backup the same compromised account can erase is not protection. Use a separate credential that can add but not delete, or a bucket with object lock or versioning, if the platform has it. |
| Who holds the encryption key? | If the key lives only on the server that burns, the backups are noise. |
| What proves it works? | A scheduled restore test (section 4), with a recorded result. |

Write the answers into the runbook (see `write-docs`). If the person has not decided, propose numbers and say they are proposals.

## 2. What the job must do

1. Run as a dedicated role with the least access that works (read-only on the data).
2. Take a consistent copy (`pg_dump` uses one snapshot; a file copy of a live data directory is not consistent).
3. Write to a temporary name, check it, then rename. A half-written dump must not look like a good backup.
4. Compress and encrypt before it leaves the host.
5. Copy off the host and check the remote copy exists and has the right size or checksum.
6. Apply retention (section 6) last, and only after steps 1 to 5 succeeded.
7. Report success to a monitor that alerts on absence (section 7).
8. Log the start and end time (UTC), sizes and the result.

## 3. PostgreSQL logical backup, a safe shape

Credentials come from a password file, not from the command line or the environment:

```bash
# ~/.pgpass for the backup user, mode 0600, created by the person:
#   localhost:5432:mydb:backup_ro:<password>
```

```bash
#!/usr/bin/env bash
set -Eeuo pipefail

: "${BACKUP_DIR:?set BACKUP_DIR}"
db=mydb host=localhost user=backup_ro
stamp=$(date -u +%Y%m%dT%H%M%SZ)
final="$BACKUP_DIR/${db}_${stamp}.dump"
tmp="$final.partial"

trap 'rm -f -- "$tmp"' ERR

pg_dump --host "$host" --username "$user" --format=custom --compress=6 \
  --file "$tmp" "$db"

pg_restore --list "$tmp" >/dev/null     # the archive must at least be readable
mv -- "$tmp" "$final"
sha256sum "$final" > "$final.sha256"
printf '%s backup ok %s %s bytes\n' "$(date -u +%FT%TZ)" "$final" "$(stat -c %s "$final")" >&2
```

(`stat -c` is GNU; on macOS use `stat -f %z`.)

Points:

- Roles and tablespaces are not in a database dump: see `use-postgres` for the globals dump, and put it in the job.
- The backup role needs `SELECT` on the data. On PostgreSQL 14 and later, membership in `pg_read_all_data` is the simple way. Ask the person to grant it; you do not.
- A dump holds a snapshot while it runs. A very long dump on a busy database holds back cleanup of old row versions. Run it off-peak and watch it.
- For MySQL and MariaDB use `mysqldump --single-transaction` with an option file (`--defaults-extra-file`) for the password, not `-p"$PASS"`. For MongoDB use `mongodump` with a config file for the URI.

## 4. The restore test

This is the test of the backup. Do it on a schedule (weekly or monthly, by how fast the data changes) and after any change to the backup job.

1. Pick the newest backup and the checksum file. Verify the checksum.
2. Start a throwaway database of the **same major version** as production, on a host or container that is not production and has no route to it. Pin the image or package version.
3. Restore into it with the commands from `use-postgres`, `references/backup-and-recovery.md`, stopping on the first error. Read errors; do not ignore them.
4. Run the checks: expected tables exist; row counts are within a stated tolerance of production counts; the newest row's timestamp is recent enough to meet the RPO; one business query (for example, total of yesterday's orders) matches what the application reports.
5. Record the result with times from the clock: backup file, time to restore (this is your measured RTO), checks and outcome.
6. Destroy the throwaway instance. Stop and remove it by the name you gave it; do not match by pattern.
7. A failed restore test is an incident for the backup system. Open it as one.

### Restoring into a live system (ask first)

A restore over a database or a directory that is in use is the most destructive thing in this file: `pg_restore --clean` drops objects, `restic restore --target /` overwrites files. It needs the person's yes with the exact command and the exact target, every time. The procedure:

1. Ask the person, with your recommendation and what will be lost (everything written after the backup was taken).
2. Keep a copy of what is there now, even if it is damaged: a dump or a file copy, or a provider snapshot. Say where it is.
3. Restore beside the live system first (a new database name, a new directory), and run the checks of the restore test on it.
4. Stop the writers, switch over (rename the database, point the application at the new one, or move the directory), start the writers, and verify with a real request.
5. Keep the old copy until the person says it can go. To undo, switch back to it.

Example skeleton with a container (the person must have a container runtime and approve running it):

```bash
name="restore-test-$$"
trap 'docker rm -f "$name" >/dev/null 2>&1 || true' EXIT
file=/path/to/the/verified.dump
# a container with no published port; trust auth is acceptable only because nothing can reach it
docker run -d --name "$name" --network none -e POSTGRES_HOST_AUTH_METHOD=trust -e POSTGRES_DB=testdb postgres:16.4 >/dev/null
until docker exec "$name" pg_isready -h 127.0.0.1 -U postgres -d testdb >/dev/null 2>&1; do sleep 2; done
docker cp "$file" "$name":/tmp/backup.dump
docker exec "$name" pg_restore -U postgres --exit-on-error --no-owner -d testdb /tmp/backup.dump
docker exec "$name" psql -U postgres -d testdb -tAc "SELECT count(*) FROM orders"
```

Pin the image to the version production runs (`16.4` here is an example; a digest is stricter, because a tag can move). No password appears on a command line, where `ps` and `docker inspect` would show it: the container has no network, so trust authentication exposes nothing. `pg_isready -h 127.0.0.1` waits for the real server, not the temporary one the image starts during initialisation. Read `use-postgres` for the matching restore options.

## 5. Point-in-time recovery

A dump restores to the moment it was taken. To restore to "10 minutes before the bad deploy" you need a base backup (`pg_basebackup`) plus continuous archiving of write-ahead log files (`archive_mode` and `archive_command`, or a tool built for it). It is more to run and to test. Use it when the RPO in section 1 is shorter than the dump interval. Set it up with `use-postgres`; test it with the same restore-test discipline: restore to a target time, verify the data.

## 6. Retention without deleting your only copy

The usual cron line `find /backups -type f -mtime +7 -delete` deletes every backup if the job stopped working seven days ago. Safer rules:

- Keep at least N copies no matter their age (for example, the newest 7), and delete only beyond that.
- Run the selection as a listing first and compare the count with what you expect: `find ... -mtime +7 -print`.
- Delete in the same job that created a new good backup, after it verified, never in a separate unrelated job.
- With restic: `restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --dry-run` first, then the same with `--prune` after the yes. `forget --prune` removes data for good.
- Separate retention for the copy off the host; a ransomware-resistant copy keeps older versions longer.

## 7. Monitoring the job

- The job writes a heartbeat at the end of a successful run (a call to a monitor URL the person provides, or a metric). The monitor alerts if no heartbeat arrives within the window plus a margin. This catches the job that never started.
- Alert on failure too, but do not rely on it: a cron job that fails to start sends nothing.
- A log line with the size of today's backup lets you alert on a sudden drop (an empty dump is a success in exit-code terms).
- Disk usage of the backup target, and the age of the newest offsite copy, are two numbers worth a dashboard line.

## 8. Encrypted, deduplicated copies with restic

When the person approves restic, installing it follows the install rule in `SKILL.md` (show the exact command with the pinned version; run it when the person gave that command with a pinned version, or says yes to the one shown, without asking again). Then:

```bash
export RESTIC_REPOSITORY=<repo URL or path>
export RESTIC_PASSWORD_FILE=/etc/backup/restic.pass      # mode 0600, owned by the backup user
restic init
restic backup /backups/postgres --tag postgres
restic snapshots
restic check                                              # structure check; add --read-data-subset=5% weekly
restic restore latest --target /restore-test --include /backups/postgres
```

- Keep the repository password in the password file and a second copy with the person (offline). Without it the repository cannot be opened.
- Cloud storage keys for the repository go through the platform's credential store or a file with mode 0600, never `export AWS_SECRET_ACCESS_KEY=...` typed into a transcript.
- `restic check` verifies structure. Only a restore verifies the data. Do both.

## 9. Other stores in one line each

| Store | Method | Note |
|---|---|---|
| SQLite | `sqlite3 db ".backup file"` or `VACUUM INTO` | Not `cp` of a live file |
| Redis | RDB snapshot or AOF copy | Decide if the cache is worth backing up at all |
| Object storage | Versioning plus a second bucket in another account | Lifecycle rules can delete versions; read them |
| Whole host | Provider snapshot | Fast to restore, but ties you to the provider; test a restore to a new host |
| Config and secrets | The repository holds config; secrets are encrypted separately | Keep the key off the host |

## 10. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `pg_dump` fails with "FATAL: sorry, too many clients already" | Backup competes with the app pool | Run off-peak; give the backup role its own small connection limit |
| `pg_dump` takes much longer each week | Data growth, or a long lock wait | Measure size and time per run; consider `--jobs` with directory format |
| Restore: "role does not exist" | Roles not in the dump | Restore globals first, or `--no-owner --no-privileges` |
| Restore: "unsupported version" | Older client than server | Use a client of the same or newer major version |
| Upload times out | Large file, slow link | Multipart upload, resumable tool, or a smaller dump with `--jobs` |
| Backup file is tiny | Dump ran against an empty or wrong database | Size alert; check the target name |
| Restic prune takes hours | Many small snapshots | Prune on a schedule, not only after growth |
