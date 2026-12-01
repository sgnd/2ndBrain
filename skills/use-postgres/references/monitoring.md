# Monitoring and health checks

Merged from `monitoring` of the PlanetScale `postgres` skill (MIT) and the `monitor-pg-stat-statements` and `monitor-vacuum-analyze` rules of `supabase-postgres-best-practices` (MIT). The health-check table and the safety rules are ours. See `../SOURCES.md`.

Settings and their versions change between releases; confirm against the documentation of the version you run.

Every query here only reads, apart from the items marked as needing a yes.

## The first stop: logs

Postgres says a lot when something is wrong. Read the server log before you theorise. Settings that make the log useful (changing them needs the person's yes, so ask first):

| Setting | Suggested | Why |
|---|---|---|
| `log_min_duration_statement` | OLTP 1 to 3 s; analytics 30 to 60 s; development 100 to 500 ms | Logs slow statements |
| `log_checkpoints` | on | See checkpoint frequency and duration |
| `log_connections`, `log_disconnections` | on | Connection churn |
| `log_lock_waits` | on | Waits longer than `deadlock_timeout` |
| `log_temp_files` | 0 | Every spill to disk, which suggests `work_mem` or a missing index |
| log format | CSV (or JSON where available) | For tools such as pgBadger, which makes reports of the log |

Logged statements can contain values. Treat log files as private data.

## The views to know

| View | Tells you |
|---|---|
| `pg_stat_activity` | First stop when something is wrong: running queries, states, wait events |
| `pg_stat_statements` (extension) | Execution statistics per normalised statement. Needs `shared_preload_libraries = 'pg_stat_statements'` and a restart, then `create extension` (ask first). |
| `pg_stat_database` | Cache hits, temp files, deadlocks, connections, `stats_reset` |
| `pg_stat_user_tables` | `seq_scan` against `idx_scan`, dead tuples, last (auto)vacuum and analyse times |
| `pg_stat_user_indexes` | Index scan counts, to find unused indexes |
| `pg_stat_checkpointer` (PG17 and later) | Checkpoint counts: `num_timed`, `num_requested`; before PG17 look in `pg_stat_bgwriter` |
| `pg_stat_io` (PG16 and later) | I/O by backend type and object |
| `pg_stat_replication`, `pg_stat_wal_receiver`, `pg_replication_slots` | Replication state (`replication.md`) |
| `pg_stat_archiver` | WAL archiving success and failure (`backup-and-recovery.md`) |
| `pg_locks` with `pg_blocking_pids(pid)` | Who blocks whom (`concurrency-and-locking.md`) |

Statistics accumulate since the last reset or restart. Check `stats_reset` before you read counts:

```sql
select datname, stats_reset from pg_stat_database where datname = current_database();
```

## Useful read-only queries

Slowest statements by total time (the columns `total_exec_time` and `mean_exec_time` are named so from PG13; older versions call them `total_time` and `mean_time`):

```sql
select calls,
       round(total_exec_time::numeric, 2) as total_ms,
       round(mean_exec_time::numeric, 2)  as mean_ms,
       round(100.0 * shared_blks_hit / nullif(shared_blks_hit + shared_blks_read, 0), 1) as cache_hit_pct,
       left(query, 100) as query
from pg_stat_statements
order by total_exec_time desc limit 10;
```

Total time (sum over calls) usually finds the real cost better than mean time. A statement at 2 ms called 10 million times costs more than one at 2 s called twice. Mean above 100 ms is the usual flag for the individual slow ones. Statement text can hold literal values in some setups: check before you paste it anywhere.

Connection states:

```sql
select state, count(*) from pg_stat_activity
where backend_type = 'client backend' group by state;
```

Tables to look at for vacuum (a null `last_autovacuum` means autovacuum has not run on that table):

```sql
select relname, n_live_tup, n_dead_tup, last_autovacuum, last_autoanalyze
from pg_stat_user_tables order by n_dead_tup desc limit 20;
```

Long transactions:

```sql
select pid, state, now() - xact_start as tx_age, left(query, 80) as query
from pg_stat_activity where xact_start is not null order by xact_start limit 20;
```

Sizes:

```sql
select pg_size_pretty(pg_database_size(current_database()));
select relname, pg_size_pretty(pg_total_relation_size(relid)) as total
from pg_catalog.pg_statio_user_tables order by pg_total_relation_size(relid) desc limit 20;
```

## Resetting statistics needs a yes

`pg_stat_statements_reset()` and `pg_stat_reset()` clear counters. Doing so destroys the baselines you need to find unused indexes and regressions. Reset after a major maintenance or a configuration change, not routinely. Prefer to snapshot the statistics into an external monitoring system, or into a table of your own, and compare snapshots. Ask the person before any reset.

## Host metrics: Postgres cannot report these

Watch the machine too:

| Resource | Worry when |
|---|---|
| CPU | Steal time above 10% on a virtual machine; load above the core count; very high context switching |
| Memory | Any swap in use; out-of-memory kills in the system log (`dmesg -T`) |
| Disk I/O | `iostat -x` shows 100% utilisation, or `await` above about 10 ms |
| Disk space | Above 80% (act), above 90% (critical: vacuum and writes can fail). Check inodes too (`df -i`). |
| Network | Packet loss above 0%, rising retransmits |

## Health check (read-only, do it regularly and after a change)

| Check | How | Act when |
|---|---|---|
| Connections | `pg_stat_activity` count against `max_connections` | Above 80%; many "idle in transaction" |
| Long transactions | Query above | Minutes old, especially idle in transaction |
| XID age | `select datname, age(datfrozenxid) from pg_database order by 2 desc;` | Above 40 to 50% of 2.1 billion (about 800 million to 1 billion). See `vacuum-and-wraparound.md`. |
| Dead tuples and vacuum | Query above | Large `n_dead_tup`, old `last_autovacuum` |
| Checkpoints | `pg_stat_checkpointer` | `num_requested / (num_timed + num_requested)` above 10% |
| WAL volume and slots | `pg_ls_waldir()`, `pg_replication_slots` | Growing, or an inactive slot |
| Archiving | `pg_stat_archiver` | `failed_count` rising, old `last_archived_time` |
| Replication | `pg_stat_replication` | Lag rising, or `state` not `streaming` |
| Cache hit ratio | `pg_stat_database` blocks hit against read | Well below 99% on an OLTP database (a rule of thumb) |
| Invalid or unused indexes | `indexes.md` | Any invalid; large unused ones (ask before dropping) |
| Disk | Host | Above 80% |
| Backups | Age of last backup, date of last restore test | Older than the objective, or never restored |

Write down what you found as numbers with their dates. "Autovacuum is fine" is not a finding. "Largest `n_dead_tup` is 12,000 on `event`, last autovacuum 3 hours ago" is.

## Checks

- [ ] `stats_reset` and server start time were checked before reading counts.
- [ ] No reset, extension creation or setting change happened without a yes.
- [ ] Findings come with numbers and dates.
- [ ] Host metrics were checked, not assumed.
