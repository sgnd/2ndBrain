# Storage layout, TOAST, fillfactor and memory areas

Adapted from `storage-layout`, `memory-management-ops` and `process-architecture` of the PlanetScale `postgres` skill (MIT). Rewritten by us. See `../SOURCES.md`.

Settings and their versions change between releases; confirm against the documentation of the version you run.

Connection and `work_mem` sizing is in `connections.md`. This file covers where data lives and which memory settings exist.

## The data directory (PGDATA)

| Folder | Holds |
|---|---|
| `base/` | The databases, one folder each (named by OID) |
| `global/` | Cluster-wide catalogues (roles, databases, tablespaces) |
| `pg_wal/` | The write-ahead log |
| `pg_xact/` | Commit status of transactions |

A "cluster" in Postgres means one server instance with one data directory. It does not mean a high-availability group.

Each table and index is one or more files, split into 1 GB segments. A table has a free space map (`_fsm`, where an insert finds room) and a visibility map (`_vm`, pages where all rows are visible, which vacuum skips and which makes index-only scans possible). Indexes have a free space map only (hash indexes aside).

Do not edit or delete files in the data directory.

## TOAST

When a row grows beyond about 2 kB, large values are compressed or moved into a side table (`pg_toast.pg_toast_<oid>`). Strategies per column:

| Strategy | Behaviour |
|---|---|
| `plain` | No TOAST |
| `extended` (default for text and bytea) | Compress, then move out of line |
| `external` | Move out of line, no compression: for already-compressed data |
| `main` | Compress and keep in line if possible |

`alter table t alter column c set storage external;` changes it for new data (ask the person first: it is a change to the table and takes a lock). A toast table bloats like any table and needs vacuum. `select *` reads the large values too, so select only the columns you need. Move large, rarely read columns to a separate table.

## Fillfactor

`fillfactor` says how full each page is packed (default 100). A lower value (70 to 90) leaves room on the page for updates that stay on the same page (HOT updates, which skip index work and cause less bloat). Use it on update-heavy tables. Keep 100 for insert-only and read-mostly tables.

```sql
-- ask first: it changes the table's settings and takes a lock
alter table orders set (fillfactor = 80);   -- applies to new pages; a rewrite is needed for old ones
```

## Tablespaces

`pg_default` and `pg_global` always exist. A custom tablespace is a symbolic link in `pg_tblspc/` to another location, for example to keep hot data on fast disks and archives on slow ones. Moving a table to another tablespace takes an exclusive lock. Ask first.

## Measuring size (read-only)

```sql
select pg_size_pretty(pg_database_size(current_database()));
select pg_size_pretty(pg_total_relation_size('orders'));   -- with indexes and TOAST
select pg_size_pretty(pg_relation_size('orders'));         -- table only
```

Disk above 80% is at risk and above 90% is critical: vacuum may fail, and so may writes. Check inodes (`df -i`), which can run out while space remains. If `pg_wal` is suddenly large, check slots and archiving (`wal-and-checkpoints.md`).

## Memory areas

| Area | Setting | Notes |
|---|---|---|
| Shared | `shared_buffers` | The main cache, shared by all processes. A change needs a restart. |
| Per operation, per process | `work_mem` | Sorts, hashes, joins. Changeable per session. Hash operations may use `hash_mem_multiplier` (default 2.0 on PG15 and later, 1.0 on PG13 and 14) times this. |
| Maintenance | `maintenance_work_mem` | Vacuum, index builds, adding foreign keys. Can be 1 to 2 GB. Cap autovacuum with `autovacuum_work_mem`. |
| Temporary tables | `temp_buffers` | 8 MB per session by default |
| Planner hint only | `effective_cache_size` | Not allocated. About 50 to 75% of memory. |

Data is cached twice: in `shared_buffers` and in the operating system's page cache. A miss in the first may hit the second. A very large `shared_buffers` can hurt: less operating system cache, slower start, heavier checkpoints. The best split depends on the workload.

Rules:

- Tune per session first and globally last.
- Suspect memory trouble when usage spikes with high concurrency, dashboards or large batch jobs.
- Raise memory only after you see spilling (`temp_blks_written > 0`).
- Reduce backend count with a pool (`connections.md`).

## Out-of-memory kills

The operating system's out-of-memory killer ends a backend and Postgres restarts all sessions. Signs: `killed process` in `dmesg -T`, sudden restarts in the log. Causes: too many connections times `work_mem`, a runaway parallel query, a container memory limit below the settings. Remedies: pool, lower `work_mem` globally, lower `max_parallel_workers_per_gather`, set `statement_timeout`, and make the container limit and the settings agree.

## Checks

- [ ] No one edits the data directory by hand.
- [ ] Wide, rarely used columns are not read by `select *`.
- [ ] Update-heavy tables have a considered `fillfactor`.
- [ ] Disk and inode use are watched.
- [ ] Memory settings were computed against connections and the container limit.
