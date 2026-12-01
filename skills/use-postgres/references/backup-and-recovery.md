# Backups, point-in-time recovery and restore tests

Merged from `backup-recovery` of the PlanetScale `postgres` skill (MIT) and the PostgreSQL parts of `database-backups` (BagelHole/DevOps-Security-Agent-Skills, MIT). The MySQL, MongoDB, S3-upload and mail-alert parts of the second source were left out. Credential handling, the roles dump, the restore-test checks and the recovery procedure are ours. See `../SOURCES.md`.

Settings and their versions change between releases; confirm against the documentation of the version you run.

**A backup is not real until you have restored it.** Test recovery on a schedule.

Scheduling, host access, storage and incident handling on the server are in `run-servers`. This file covers the Postgres side.

## Rules for the agent

- Taking a backup reads the database. Restoring writes to a database. Run a restore only into a throwaway instance, not over a live database, because a restore overwrites what is there, unless the person asked and named the target.
- Do not print a connection string or a password: it would reach the transcript and the logs. Use a password file the tools read (`~/.pgpass` with mode 0600, or `PGPASSFILE`), a service file, or peer authentication. Do not put a password in a script, a command line or an environment export that you show.
- Backup repositories and archives hold all the data. Encrypt them, restrict access to them, and treat their keys like production secrets.
- Deleting old backups, changing retention, or dropping a restore target needs a yes.
- Do not claim a backup works. Say "restore tested on <date>, result" or "not tested".

## Choose by recovery objectives

| Term | Question | Typical |
|---|---|---|
| RPO (recovery point objective) | How much data may we lose? | Logical dumps only: the backup interval (hours). With WAL archiving: minutes. With synchronous replication: zero. |
| RTO (recovery time objective) | How long may we be down? | Logical restore: hours. Point-in-time recovery: hours. Failover to a standby: seconds to minutes. |

Write the objectives down for each database. Choose from them:

| Tool | Use |
|---|---|
| `pg_dump` and `pg_restore` | Small databases, migrations, restoring a single table. Portable across versions and architectures. |
| `pg_basebackup` | A physical copy of the whole cluster. Same major version and platform. The base for point-in-time recovery. Built in. |
| pgBackRest, Barman, WAL-G | Production backup management: parallel and incremental backups, retention, object storage, verification, point-in-time recovery |
| Standby with synchronous replication | Fast failover. Not a backup (`replication.md`). |
| Filesystem or volume snapshots | Fast full copies. Consistent only if taken with the database quiesced or by the backup API. |

## Logical backups

```bash
# One database, custom format: compressed, supports selective restore
pg_dump -Fc -Z6 --no-password -d mydb -f /backups/postgres/mydb_$(date +%Y%m%d_%H%M%S).dump

# Large database: directory format, parallel dump and restore
pg_dump -Fd -j 4 -d mydb -f /backups/postgres/mydb_dir
```

Formats: `-Fp` plain SQL, `-Fc` custom (compressed, selective restore), `-Fd` directory (parallel with `-j`), `-Ft` tar (avoid). `pg_dump` takes a consistent snapshot of one database without blocking writers.

Connection details come from the environment or the password file. They are not written in the command.

**Roles and tablespaces are not in a database dump.** Dump them separately, or a restore fails with "role does not exist":

```bash
pg_dumpall --globals-only > /backups/postgres/globals_$(date +%Y%m%d).sql
```

The globals file contains password hashes: protect it like the dumps. If you cannot recreate roles first, restore with `--no-owner --no-privileges` and reapply grants.

Restore. Ask the person first, and get the name of the throwaway host from them. `createdb` and `pg_restore` take their server from the environment when `-h` is missing, and that may be production: a "throwaway" restore into production copies all the data onto the live server. So every command below names the host, and you check where you are before the first one.

```bash
# <throwaway host> is the throwaway instance, never a production host. Check it first:
psql -h <throwaway host> -d postgres -Atc "select inet_server_addr(), inet_server_port(), current_setting('data_directory')"
# Stop if this is not the throwaway instance. Then, into an empty throwaway database:
createdb -h <throwaway host> restore_check
pg_restore -h <throwaway host> -d restore_check --exit-on-error -j 4 /backups/postgres/mydb_20260101_020000.dump

# One table
pg_restore -h <throwaway host> -d restore_check -t customer /backups/postgres/mydb_20260101_020000.dump
```

To undo a restore into the throwaway instance, drop `restore_check` there (`dropdb -h <throwaway host> restore_check`) after the person agrees.

`--clean --if-exists` drops objects before recreating them: use it only against a target you meant to overwrite, and ask the person first. Logical backups are slow on large databases, and the data is as old as the dump.

## Physical backups and point-in-time recovery (PITR)

PITR needs two things: a base backup, and every WAL segment written since. Then you can recover to any time, transaction or named restore point, so RPO falls from hours to minutes.

```bash
# A base backup with the WAL it needs, compressed, with progress
pg_basebackup -D /backups/postgres/base_$(date +%Y%m%d) --wal-method=stream \
  --checkpoint=fast -Ft -z -P
```

`pg_basebackup` only reads the database, but it writes a full copy to disk and adds load: ask the person first on a busy server, and check the free space of the target. The role that takes it needs the `replication` attribute. Use a dedicated role and a password file.

A manual alternative is `pg_backup_start()` (named `pg_start_backup()` before PG15), copy the data directory, `pg_backup_stop()` (`pg_stop_backup()` before PG15), and write out the returned `backup_label`. It is easy to get wrong: prefer `pg_basebackup` or a tool.

### WAL archiving

```text
archive_mode = on
archive_command = '<command that copies %p to safe storage as %f>'
```

`wal_level` must be `replica` or `logical`. The archive command must return success only when the file is safely stored. A premature success means data loss. The simple example from the Postgres manual (`test ! -f /archive/%f && cp %p /archive/%f`) shows the contract and does not fsync: use a backup tool's archive command in production.

- Test the archive command as the `postgres` user, not as root: permission problems are the usual failure.
- Watch `pg_stat_archiver` for `failed_count` and `last_archived_time`.
- Failed archiving stops WAL recycling and fills the disk (`wal-and-checkpoints.md`).

### Recovery outline (into a new, empty data directory)

1. Restore the base backup into the empty data directory, with the right ownership and mode.
2. Provide the WAL: set `restore_command` to fetch archived segments, for example by the tool's command.
3. Set the target in the configuration: `recovery_target_time = '2026-01-15 14:30:00+00'` (or `recovery_target_xid`, or `recovery_target_name`), and `recovery_target_action = 'pause'` so you can check the data before you promote (it pauses for inspection only while `hot_standby` is on; otherwise it acts like `shutdown`).
4. Create an empty `recovery.signal` file in the data directory and start the server. It replays WAL up to the target.
5. Check the data. If it is the state you want, promote with `select pg_promote();` (ask the person first). If not, stop the server and start recovery again from the base backup with an earlier target (a recovery that has been promoted cannot go back).
6. Take a new base backup straight after, as the timeline has changed.

Rehearse this before you need it. Choose the target just before the mistake: a time or, better, a transaction id or restore point.

## Retention and integrity

- Keep several generations. A common policy is 7 daily, 4 weekly and 6 to 12 monthly. The sources differ on the monthly count, so choose from your recovery needs and any legal rule.
- Verify a base backup with `pg_verifybackup` (PG13 and later). It checks the manifest and the files, not that the database starts, so it does not replace a restore test.
- Take backups from a standby to spare the primary, if you have one and accept its lag.
- Follow the 3-2-1 rule: three copies, on two kinds of storage, one off site.
- Monitor backup age and archive growth. Alert on any failed run. A silent scheduled job is not monitoring.

## Encrypting and storing offsite

Encrypt backups at rest and in transit. A deduplicating encrypted tool such as restic works for dump files, or use the encryption of your backup tool or storage. The key and the repository password come from the secret store, not from a shell export you print:

```bash
# ask first: this deletes backups for good. Prune policy example: keep 7 daily, 4 weekly, 6 monthly
restic forget --keep-daily 7 --keep-weekly 4 --keep-monthly 6 --prune
```

`forget --prune` deletes data: run it on a schedule you agreed, and check the policy first. Keep the key safe in a second place: lose it and the backups are unreadable.

## The restore test

Do it weekly for the active database, and after any change to backup tooling. Use a throwaway instance (a container, a spare server).

1. Take the newest backup, and the globals file.
2. Start an empty instance of the same major version.
3. Restore roles, then the data, with `-h <throwaway host>` on every command (see "Restore" above), and ask the person first. Use `--exit-on-error` so a failure stops the test.
4. Compare with the source. Do not check that "some rows exist": compare row counts of the important tables with the source taken at about the same moment (they will differ by recent writes, so state the tolerance), check the newest timestamp in the busiest table against the backup time, and run a few application-level queries or the application's own smoke test.
5. For PITR, restore to a chosen time and check that a row written before it is present and one written after is absent.
6. Time the whole thing. That is your measured RTO.
7. Record the date, backup name, duration and result. Alert if the test fails or is overdue.
8. Remove the throwaway instance. Do not leave a copy of production data lying around.

```bash
# Shape of the check (run against the throwaway instance, credentials from a password file)
psql -h <throwaway host> -d restore_check -Atc "select count(*) from customer;"
psql -h <throwaway host> -d restore_check -Atc "select max(created_at) from customer_order;"
```

## Common failures

| Symptom | Cause | Fix |
|---|---|---|
| `pg_dump: too many clients` | The backup competes with the pool | Run off peak or reserve a slot |
| Restore fails with `role does not exist` | Roles are not in the dump | Restore the globals first, or `--no-owner --no-privileges` |
| Restore is very slow | One job, indexes built at the end, big tables | Use `-j`, raise `maintenance_work_mem` for the restore |
| Archiving fails, disk fills | Bad `archive_command`, permissions, full target | Test as the `postgres` user; fix the target; watch `pg_stat_archiver` |
| Recovery stops short of the target | Missing WAL segment | Check the archive for gaps; verify with the tool |
| Backups exist but nobody has restored one | Untested | Do the restore test now |

## Checks

- [ ] RPO and RTO are written down, and the method meets them.
- [ ] Roles (globals) are backed up with the data.
- [ ] Credentials never appear in commands, logs or reports.
- [ ] Backups are encrypted and have an offsite copy; retention is stated.
- [ ] WAL archiving is monitored if PITR is promised.
- [ ] A restore test ran recently, with measured time and a stated comparison against the source.
- [ ] Nothing was restored over a live database, and no backup was deleted, without a yes.
