# Vacuum, bloat and transaction id wraparound

Merged from `mvcc-vacuum` and `mvcc-transactions` of the PlanetScale `postgres` skill (MIT) and `monitor-vacuum-analyze` of `supabase-postgres-best-practices` (MIT). See `../SOURCES.md`.

Settings and their versions change between releases; confirm against the documentation of the version you run.

## What MVCC does to tables

Each `update` writes a new version of a row and marks the old one dead. Each `delete` marks a row dead. Dead rows pile up until `vacuum` reclaims their space for reuse. Each transaction that writes gets a 32-bit transaction id (XID). Comparison is circular, so about 2 billion (2^31) is the real danger distance. `vacuum` must freeze old row versions, which marks them as visible to everyone, before the counter wraps.

## Wraparound: the failure to avoid

If old rows are not frozen and the counter wraps, they appear to be "in the future" and vanish from every query. The data is still on disk but invisible, which looks like total data loss. To prevent it Postgres starts to warn when the oldest transaction id is some tens of millions of transactions from the limit, and it refuses new write transactions when only a few million remain. The exact figures and the recovery steps are in the manual section "Preventing Transaction ID Wraparound Failures" of the version you run; they have changed between releases, so read that section instead of trusting a number here. Recovery is a vacuum of the oldest tables (older manuals call for single-user mode). It can take hours or days on a large database, and it is a change that needs the person's yes: ask first.

Monitor the age every day (read-only):

```sql
select datname,
       age(datfrozenxid) as xid_age,
       round(100.0 * age(datfrozenxid) / 2147483648, 2) as pct_of_limit
from pg_database order by age(datfrozenxid) desc;
```

Alert when it passes 40 to 50% (about 800 million to 1 billion). Per table, look at `age(relfrozenxid)` in `pg_class`.

Settings that matter:

| Setting | Default | Meaning |
|---|---|---|
| `autovacuum_freeze_max_age` | 200 million | Age at which an anti-wraparound vacuum is forced |
| `vacuum_failsafe_age` | 1.6 billion (PG14 and later) | Last-resort mode: throttling off, index cleanup skipped, to finish before wraparound |

Do not disable autovacuum. It is the protection against wraparound.

## Vacuum, vacuum full, and online alternatives

| Command | Lock | Effect |
|---|---|---|
| `vacuum` | `share update exclusive`: does not block reads or writes | Marks dead space reusable. Does not shrink the file in most cases. Ask the person first (rule 3 in `SKILL.md`): it adds I/O load. |
| `vacuum full` | `access exclusive` for the whole run | Rewrites the table and returns space to the operating system. A last resort: ask first. |
| `pg_repack` or `pg_squeeze` (extensions) | Short locks | Online bloat removal, needs about twice the disk and (for `pg_repack`) a primary key. Installing one: a named request is the yes to adding it. Show the exact package command with the pinned version and what changes on the host. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes. Ask before `create extension`. |

`analyze` refreshes planner statistics. Run it after large data changes: `analyze orders;` or per column `analyze orders (status, created_at);`. It is cheap but it does write to the statistics catalogue, so it is on the ask-first list in `SKILL.md` (rule 3): ask first.

## When autovacuum starts a table

A table is vacuumed when its dead rows exceed `autovacuum_vacuum_threshold + autovacuum_vacuum_scale_factor * reltuples`. Newer releases may add a cap on that trigger for very large tables. To see whether your server has one, run `show autovacuum_vacuum_max_threshold;` (an error means it does not exist on your version).

Tables that only receive inserts are also vacuumed, so that their rows get frozen, when inserts exceed `autovacuum_vacuum_insert_threshold + autovacuum_vacuum_insert_scale_factor * reltuples`. Insert-triggered autovacuum exists from PG13; later releases changed how that trigger counts pages that are already frozen, so read the release notes of the version you run before you rely on the formula.

The default scale factor of 0.2 means a 100-million-row table waits for 20 million dead rows. Tune large or hot tables one by one, not globally:

```sql
-- ask first: changing a table's storage parameters takes a brief lock
alter table orders set (
  autovacuum_vacuum_scale_factor = 0.02,      -- vacuum at 2% dead rows (default 20%)
  autovacuum_analyze_scale_factor = 0.02      -- analyse at 2% changed rows (default 10%)
);
```

Other per-table levers: `autovacuum_vacuum_cost_delay` (default 2 ms; 0 on fast storage) and `autovacuum_vacuum_cost_limit` (default effectively 200; 1,000 to 2,000 on fast storage). Changing a table's storage parameters takes a brief lock: it is a change, so ask the person first.

Principles:

- Fix transaction scope in the application before you tune vacuum.
- Tune per table for the write-heavy ones. Do not change global defaults first.
- Do not disable autovacuum globally: dead rows pile up and the transaction id counter is no longer frozen, which ends in a forced shutdown.

## Long transactions: the usual cause

A single long-running transaction stops vacuum from removing dead rows across the whole database, whatever table it touches. Result: bloat, more disk, slower queries, cold caches. An "idle in transaction" connection is the most common operational MVCC problem.

- Set `idle_in_transaction_session_timeout` (30 seconds to 5 minutes). Changing a server setting needs the person's yes: ask first.
- A replication slot, a prepared transaction or a standby with `hot_standby_feedback` can also hold the oldest-transaction horizon back. Check them (`pg_replication_slots`, `pg_prepared_xacts`) when vacuum cannot clean up although no long transaction shows.

```sql
select pid, state, now() - xact_start as tx_age, left(query, 80) as query
from pg_stat_activity where xact_start is not null order by xact_start;
```

## Monitoring queries (read-only)

Dead tuples:

```sql
select relname, n_dead_tup, last_autovacuum, last_autoanalyze
from pg_stat_user_tables order by n_dead_tup desc;
```

A vacuum in progress: `select * from pg_stat_progress_vacuum;`.

Last vacuum and analyse times, oldest first:

```sql
select relname, last_vacuum, last_autovacuum, last_analyze, last_autoanalyze
from pg_stat_user_tables order by last_analyze nulls first;
```

## Serialization failures

Applications must retry `could not serialize access` errors. Smaller, faster transactions cause fewer. See `concurrency-and-locking.md`.

## Checks

- [ ] XID age is below 40 to 50% on every database, and checked on a schedule.
- [ ] Autovacuum is on; large hot tables have their own settings.
- [ ] No transaction idles for minutes; the timeout is set.
- [ ] Slots and prepared transactions were checked when vacuum lags.
- [ ] Nothing like `vacuum full` ran without a yes and a window.
