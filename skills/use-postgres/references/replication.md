# Replication, slots and failover

Adapted from `replication` of the PlanetScale `postgres` skill (MIT). Rewritten and extended by us. See `../SOURCES.md`.

Settings and their versions change between releases; confirm against the documentation of the version you run.

## Streaming replication

Physical replication sends the WAL from a primary to standbys. A standby can serve read-only queries (a hot standby). It needs the same major version and architecture, and ideally the same minor version.

Without a replication slot, the primary may recycle WAL before a standby has received it. The standby then needs a full copy again (`pg_basebackup`). A slot makes the primary keep the WAL a standby still needs.

## Slots: useful and dangerous

Slots are physical (streaming) or logical (logical replication). A slot keeps WAL even if its consumer is offline. An abandoned slot fills `pg_wal` and stops the database.

Controls:

- Changing any of these settings needs the person's yes: ask first.
- `max_slot_wal_keep_size` caps the WAL one slot may hold back (an invalidated slot then forces a resync, which is better than a full disk).
- `idle_replication_slot_timeout` invalidates idle slots on PG18 and later.
- `wal_keep_size` is a simpler way to keep some WAL without a slot.
- Drop an inactive slot you are sure is dead: `select pg_drop_replication_slot('name');`. Ask the person first, because dropping an active or needed slot breaks a consumer and cannot be undone.

```sql
select slot_name, slot_type, active,
       pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) as behind
from pg_replication_slots;
```

## Synchronous commit

| `synchronous_commit` | Waits for | Use |
|---|---|---|
| `off` | Nothing | Non-critical writes. A crash can lose up to three times `wal_writer_delay` of the latest commits (600 ms with the default of 200 ms), with no corruption. |
| `local` | Local WAL flush only | Local durability, no standby wait |
| `remote_write` | The standby's operating system buffer | Risk of loss if the standby's operating system crashes |
| `on` (default) | The standby's WAL on disk when `synchronous_standby_names` is set; otherwise like `local` | The level to use or higher for high availability |
| `remote_apply` | The standby has applied the WAL | Strongest. Reads on the standby see your write. |

Set `synchronous_standby_names`. `ANY N (a, b, c)` is a quorum: any N confirm. `FIRST N (a, b, c)` is by priority: the first N connected in order confirm.

Postgres never commits unless the required standbys confirm, so there is no inconsistency, but if too few are healthy commits hang and clients time out. If you need two confirmations, provide at least three standbys.

## Failover

- `select pg_promote();` (PG12 and later) or `pg_ctl promote` turns a standby into a primary (ask the person first). It is one way: the old primary cannot rejoin as a standby without `pg_rewind` or a rebuild.
- `pg_rewind` can resync the old primary to the new one faster than a full rebuild (it changes the old primary's files: ask the person first). It needs `wal_log_hints = on` or data checksums.
- After promotion: change the connection strings (or the pooler's target), rebuild the old primary as a standby, and repoint the other standbys.
- Promotion and failover are decisions for the person, never a reflex of an agent. Check the old primary is really down before you promote: two primaries cause split brain.

## Monitoring

On the primary, `pg_stat_replication` shows each connected standby: `state` (`streaming` is healthy, `catchup` is behind), `sync_state` (`sync` or `async`) and the positions `sent_lsn`, `write_lsn`, `flush_lsn`, `replay_lsn`:

```sql
select application_name, state, sync_state,
       pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn)) as replay_lag
from pg_stat_replication;
```

On a standby, `pg_stat_wal_receiver` shows the receiver, and the gap between `pg_last_wal_receive_lsn()` and `pg_last_wal_replay_lsn()` is the local replay lag. For lag in time, `now() - pg_last_xact_replay_timestamp()` on the standby (it is meaningful only while the primary is writing).

A standby with long queries and `hot_standby_feedback` can hold back vacuum on the primary. A standby without it can cancel queries that conflict with replay. Know which you chose.

`wal_compression` reduces replication bandwidth (`wal-and-checkpoints.md`).

## Replication is not a backup

A standby copies mistakes at once: a `drop table` or a bad `delete` reaches it in milliseconds. Use backups with point-in-time recovery for that (`backup-and-recovery.md`). A delayed standby (`recovery_min_apply_delay`) gives a short window, but is not a replacement.

## Checks

- [ ] Every slot has an owner and a size cap, and none is inactive without a reason.
- [ ] `synchronous_commit` and `synchronous_standby_names` match the stated loss tolerance, with enough standbys.
- [ ] Lag and standby state are monitored.
- [ ] A failover procedure exists, was rehearsed, and names who decides.
- [ ] Backups do not depend on the standby alone.
