# Write-ahead log and checkpoints

Adapted from `wal-operations` of the PlanetScale `postgres` skill (MIT). Rewritten and extended by us. See `../SOURCES.md`.

Settings and their versions change between releases; confirm against the documentation of the version you run.

## What the WAL is

Postgres writes every change to the write-ahead log (WAL, in `pg_wal/`) before it changes the data files. At `commit` it flushes the WAL to disk and reports success. The data files are brought up to date later. WAL segments are 16 MB by default (fixed when the cluster is created). WAL records are written for all changes, including those of transactions that roll back.

Never turn off `fsync` in production. A power loss without it can leave the database unrecoverable.

`wal_level`:

| Level | Supports |
|---|---|
| `minimal` | Crash recovery only. No archiving or replication. |
| `replica` (default) | Archiving and streaming replication |
| `logical` | Logical replication, plus everything above |

Changing `wal_level` needs a restart.

## Dirty pages and checkpoints

A page changed in shared memory but not yet written to the data files is dirty. A checkpoint writes all dirty pages and records that in the WAL. After a crash, recovery replays only the WAL written since the last checkpoint.

- `checkpoint_timeout` (default 5 min) and `max_wal_size` (default 1 GB) both trigger checkpoints. Whichever comes first wins.
- `checkpoint_completion_target = 0.9` spreads the writes over 90% of the interval so there are no spikes.
- A log line "checkpoints are occurring too frequently" means raise `max_wal_size`.
- Aim for most checkpoints (more than 90%) to be time-based. Compute `num_requested / (num_timed + num_requested)`. If it is above 10%, raise `max_wal_size`.

```sql
select num_timed, num_requested, write_time, sync_time, buffers_written
from pg_stat_checkpointer;      -- PG17 and later
```

On PG16 and earlier the checkpoint counters are in `pg_stat_bgwriter` (`checkpoints_timed`, `checkpoints_req`). On PG17 they moved to `pg_stat_checkpointer` and the columns were renamed. Writes made directly by backends are in `pg_stat_io` (PG16 and later):

```sql
select writes from pg_stat_io
where backend_type = 'client backend' and object = 'relation';
```

## WAL disk space

Things that keep WAL from being recycled and can fill the disk:

- Replication slots, even for a standby that is offline.
- WAL archiving that fails.
- A very busy period: `max_wal_size` is a soft limit and WAL can pass it.

```sql
-- How much WAL is on disk
select count(*) as files, pg_size_pretty(sum(size)) as total from pg_ls_waldir();

-- How much WAL each slot holds back
select slot_name, active,
       pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) as retained
from pg_replication_slots;

-- Archiving health
select archived_count, failed_count, last_archived_time, last_failed_time from pg_stat_archiver;
```

If `pg_wal` suddenly grows, check slots and archiving first. Do not delete files from `pg_wal` by hand: the server may still need them to recover, and a missing file can make the database unrecoverable. Dropping a slot is a decision for the person (`replication.md`).

## Compression and volume

`wal_compression` (`pglz`; `lz4` and `zstd` on PG15 and later) compresses full-page images in the WAL, which cuts WAL volume and replication bandwidth at some CPU cost. More indexes mean more WAL, since each write maintains them (`indexes.md`).

## Crash recovery trade-off

On a crash, Postgres replays the WAL from the last checkpoint. Longer checkpoint intervals mean less I/O in normal operation and a longer recovery. For most workloads, `checkpoint_timeout = 5min` with `max_wal_size` raised until checkpoints are time-based is the right balance.

## Changing these settings

They are server settings. Ask the person first before you change them, and say which need a restart (`wal_level` and `shared_buffers` do) and which only a reload (`max_wal_size` and `checkpoint_timeout` do; `select pg_reload_conf();`: a reload is a change too, so ask the person first). Look up each one in `pg_settings.context` (`postmaster` needs a restart, `sighup` a reload).

## Checks

- [ ] `fsync` is on and `wal_level` fits the need (archiving or replication means `replica` or `logical`).
- [ ] Time-based checkpoints are more than 90% of all.
- [ ] WAL size, slot retention and archiver status are watched.
- [ ] No file was deleted from `pg_wal` by hand.
