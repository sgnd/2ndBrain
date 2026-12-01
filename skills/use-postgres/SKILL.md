---
name: use-postgres
description: Read before you design a Postgres schema, write or tune a query, add an index, write a migration, set up connection pooling, or look after a running Postgres (vacuum, WAL, replication, backups, point-in-time recovery). Includes rules for running SQL safely against a real database.
---

# Use Postgres

How to design, query, change and operate a PostgreSQL database so that it stays correct, fast and recoverable. The skill is short on purpose. The detail is in `references/`, one file per topic. Read the file for the job in front of you, not all of them.

## When to read this

- You create or alter tables, columns, keys, constraints or types.
- You write a query, or a query is slow, or the database is busy, locked or out of connections.
- You add, change or drop an index.
- You write a migration, or must change a table that is in use.
- You set up or tune a connection pool.
- You are asked about vacuum, bloat, transaction id wraparound, write-ahead log (WAL), replication, backups or point-in-time recovery.
- You must read or profile data in a table.

## Rules for running SQL against a database

Some tasks have you run statements against a real database. These rules apply every time.

1. **Read-only unless the person asked for a change.** Open the session read-only (`set default_transaction_read_only = on;` or `begin read only;`) or use a role that cannot write. A request to "look at" or "find out why" is not a request to change anything.
2. **Never print a connection string.** It holds a password. Take it from the environment or a service file the tool reads itself, and do not echo, log, paste or write it into a file, a message or a report. Redact it from error output before you show that output.
3. **Ask the person first before any of these** (and name the lock or the effect when you ask):
   - `CREATE EXTENSION`, or anything else that changes which code runs inside the server;
   - a statistics reset (`pg_stat_statements_reset()`, `pg_stat_reset()`, and the like). Resetting destroys the baselines you need to find unused indexes and regressions;
   - any `DROP` (index, table, partition, column, constraint, schema, database, role, replication slot) and any `DELETE`, `UPDATE`, `INSERT`, `TRUNCATE` or `COPY ... FROM` that you were not asked to run, whatever the reason;
   - any change of a server setting or a reload of the configuration (`ALTER SYSTEM`, `pg_reload_conf()`), and any `ALTER ROLE`, `GRANT` or `REVOKE`;
   - `ANALYZE` and plain `VACUUM`: they write statistics or add I/O load, even though they do not block reads or writes. `EXPLAIN ANALYZE` has its own rule below;
   - ending or cancelling a session (`pg_cancel_backend`, `pg_terminate_backend`);
   - promoting a standby (`pg_promote()`, `pg_ctl promote`) and any other failover step;
   - a restore onto an existing target (`pg_restore --clean`, a restore over a database that holds data), and deleting or pruning backups (`restic forget --prune` and the like);
   - anything that takes a strong lock on a table: `ALTER TABLE`, `CREATE INDEX` without `CONCURRENTLY`, `REINDEX` without `CONCURRENTLY`, `VACUUM FULL`, `CLUSTER`, `LOCK TABLE`, `TRUNCATE`, `ENABLE ROW LEVEL SECURITY`.
   When the person says yes, run exactly what you described and tell them the way back (the reverse statement, the backup it needs, or "none: restore from a backup").
4. **Show the plan before you propose an index to speed up a query.** Run `EXPLAIN` on the slow statement and show it. Propose such an index only from what the plan shows. See `references/explain.md`. Two kinds of index need no plan, because they follow from the schema and not from a slow query: the index on a foreign key column, and the index behind a unique or primary key constraint. Add them when you design the table. On a table that is in use they are still a change: rule 3 applies, and they are built with `concurrently` (`references/migrations.md`).
5. **`EXPLAIN ANALYZE` runs the statement.** For a `SELECT` on a busy production database, start with plain `EXPLAIN` and ask before `ANALYZE`. For a statement that writes, run `ANALYZE` only inside a transaction you roll back, and only after the person agreed.
6. **Bound every exploratory query.** Add `limit`, and set `statement_timeout` for the session (for example `set statement_timeout = '30s';`) so a mistake cannot hold a server for an hour.
7. **Treat the data as private.** Count and summarise. Do not print rows that hold personal or secret data. If sample rows are needed, ask, and mask the sensitive columns.
8. **Prefer a copy.** For anything heavy or risky (a migration rehearsal, a restore, a load test) use a throwaway instance restored from a backup, not the live one.

## Method

### 0. Find out what you are working with

Run these read-only checks first. Many rules depend on the answer.

```sql
show server_version;                 -- features differ by major version
select extname, extversion from pg_extension order by 1;
show max_connections;
select current_user, current_database();
```

Find out how the application connects (directly, or through a pooler such as PgBouncer in transaction mode), whether there are replicas, how backups are taken, and which migration tool is in use. Follow the project's existing naming and migration conventions before you apply the defaults in this skill.

### 1. Design a schema

Quick defaults (reasons and exceptions in `references/schema-design.md`):

| Topic | Default |
|---|---|
| Names | lowercase `snake_case`, unquoted; one choice of singular or plural per database; avoid reserved words (`user`, `order`) |
| Primary key | `bigint generated always as identity`; time-ordered UUID (`uuidv7()` on PG18, or an extension) only when ids are created outside the database or must be opaque; avoid random UUIDs as keys on large tables |
| Text | `text`, with a `check` on length when a limit is real; not `varchar(n)` or `char(n)` |
| Time | `timestamptz`, stored as the instant; not `timestamp` |
| Money | `numeric`, or integer minor units; never `float`, which rounds binary fractions and drifts |
| Booleans | `boolean not null` |
| Enumerations | `text` with a `check`, or a lookup table; a native `enum` only for small, stable sets |
| Nulls | `not null` wherever the value is required; add a default where it makes sense. On an existing populated table use the one recipe in `references/migrations.md`, "Set not null on an existing column" |
| Foreign keys | declare them; index the referencing column yourself (Postgres does not); this index needs no query plan (rule 4) |
| Uniqueness | declare it as a constraint; use `nulls not distinct` (PG15+) when one null should count as one value |
| Semi-structured data | `jsonb`, for optional attributes only; keep core relations in columns |
| Audit columns | `created_at timestamptz not null default now()`, and `updated_at` where rows change |
| Partitioning | when maintenance or retention follows a key and the table is large; not before |
| Several customers in one database | a `tenant_id` on every tenant-owned table, in the keys and in the leading column of the indexes; isolation tested as the application role (`references/schema-design.md`, "Multi-tenant tables") |

Normalise to third normal form first. Denormalise only for a read path you have measured. Wrong-and-right examples for types, keys and names: `references/examples-schema.md`.

### 2. Write a query

1. Select the columns you need, not `*`.
2. Keep predicates searchable: compare the column to a value, do not wrap the column in a function (`created_at >= $1 and created_at < $2`, not `date_trunc('day', created_at) = $1`), unless an expression index matches.
3. Replace loops of queries with one query: `where id = any($1)` or a join. Look for N+1 in code that uses an ORM.
4. Page with a keyset (`where (created_at, id) < ($1, $2) order by created_at desc, id desc limit 20`) for large or deep lists. `offset` is fine for small bounded lists.
5. Use `insert ... on conflict` for insert-or-update. A select followed by an insert is a race.
6. Batch writes: multi-row `insert`, or `copy` for bulk loads.
7. Push aggregation into SQL. Do not fetch whole tables to sum them in the application.
8. Parameterise. Do not build SQL by joining strings with user input, because the input can then change the statement (injection).

More patterns, including the data-transfer audit: `references/query-patterns.md` and `references/over-fetching.md`. Wrong-and-right examples for indexes: `references/examples-indexes.md`.

### 3. A query is slow

1. Get the actual statement, with realistic parameters, and the current plan (`EXPLAIN`, see the rules above).
2. Read the plan: sequential scan on a large table, a large "rows removed by filter", an estimate far from the actual rows, a sort spilling to disk, a nested loop with many loops. `references/explain.md` shows how.
3. Check the statistics are fresh. `analyze` is cheap and does not block reads or writes, but it writes to the statistics, so it is on the ask-first list (rule 3): ask the person first.
4. If an index would help, propose it with the plan as evidence, the exact statement, the size you expect, and the write cost. Create it with `concurrently` in a migration. See `references/indexes.md`.
5. After the change, run the same `EXPLAIN` again and show the difference. If the person can measure real time, ask for the number before and after.
6. If the database as a whole is slow, look at `pg_stat_statements` ordered by total time first (if the extension is already installed; asking before creating it) and at the live activity view for waiting or blocked sessions. `references/monitoring.md`.

### 4. Change a schema

Every schema change is a migration file in the project's tool, not a manual change on production: a manual change leaves no record and cannot be repeated on the next environment.

1. Decide if the change is additive. Additive changes are the low-risk kind, but they still take locks (see step 2). Renames, retypes and drops follow expand, migrate, contract (`references/migrations.md`, and the design view in `design-system-of-code`).
2. Look up the lock the statement takes and how long it holds it. Set `lock_timeout` for the migration so it fails fast instead of queuing behind a long transaction and blocking everyone behind it.
3. Build indexes with `concurrently`, in their own migration, outside a transaction. Add check and foreign key constraints with `not valid` and then `validate constraint`; build unique, primary key and exclusion constraints from a concurrent index (`references/migrations.md`).
4. Keep data changes (backfills) in separate migrations from schema changes, in batches.
5. Write the way back, and run both directions on a copy of realistic data.
6. After a failed concurrent index build, look for an `invalid` index, drop it (ask the person first) and retry.

### 5. Connections

Each connection is a server process using memory. Put a pooler between the application and the database for anything with many clients, keep `max_connections` modest, and set timeouts for idle transactions. In transaction-mode pooling, session state does not survive: named prepared statements, `set`, advisory session locks, `listen` and temporary tables break. Use a direct connection for migrations, dumps and replication. See `references/connections.md`, and `references/examples-connections.md` for wrong-and-right examples.

### 6. Concurrency

Keep transactions short and free of network calls. Take locks in a consistent order. Use `for update skip locked` for queues. Retry on serialization failures and deadlocks. See `references/concurrency-and-locking.md`, and `references/examples-locking.md` for advisory locks and queue workers.

### 7. Security and roles

The application connects as a role with the least privilege it needs, not as the owner and not as a superuser, because a flaw in the application then cannot drop tables or read what the role cannot see. Revoke default public access. If you use row-level security, remember that the owner and superusers bypass it, views bypass it unless declared `security_invoker`, and a `security definer` function bypasses it when its owner is a superuser, has `bypassrls`, or owns the table without `force row level security`. See `references/security-and-roles.md`.

### 8. Look after a running database

A read-only health check, with thresholds, is in `references/monitoring.md`. Settings and their versions change between releases; confirm against the documentation of the version you run. The short version:

| Signal | Look at | Worry when |
|---|---|---|
| Connections | sessions by state | used above 80% of `max_connections`; sessions "idle in transaction" for minutes |
| Transaction id age | `age(datfrozenxid)` per database | above 40 to 50% of the 2 billion limit (about 800 million to 1 billion; this is our own alert level, the server's warnings start much later, see `references/vacuum-and-wraparound.md`) |
| Dead tuples | `pg_stat_user_tables` | a large `n_dead_tup` with an old or empty `last_autovacuum` |
| Checkpoints | requested versus timed | more than 10% requested: raise `max_wal_size` |
| WAL disk | `pg_wal` size, slot lag, `pg_stat_archiver` | growing without bound, failed archives, an inactive slot |
| Replication | lag in bytes and seconds | lag grows; a standby is not `streaming` |
| Disk | data and WAL volumes, inodes | above 80% (act), above 90% (critical) |
| Backups | age of last backup and last restore test | no restore test in the last quarter |

Details: `references/vacuum-and-wraparound.md`, `references/wal-and-checkpoints.md`, `references/replication.md`, `references/storage-and-memory.md`.

### 9. Backups and recovery

A backup is real only when it has been restored. Decide the recovery point objective (how much data you may lose) and the recovery time objective (how long you may be down), then choose: logical dumps for small databases and migrations, base backups plus continuous WAL archiving for point-in-time recovery, a standby for fast failover. Encrypt, copy offsite, monitor, and restore on a schedule into a throwaway instance. See `references/backup-and-recovery.md`.

### 10. Look at the data in a table

To profile a table (size, nulls, distinct counts, ranges, duplicates, freshness) without scanning more than needed, and without printing private rows, follow `references/profile-a-table.md`.

## Checks before you say done

- [ ] You ran only read-only statements unless the person asked for a change, and you did not print a connection string.
- [ ] You asked before an extension, a statistics reset, `analyze` or `vacuum`, any drop or data change, a setting change or reload, a cancel or termination, a promotion, a restore onto an existing target, a backup deletion or a strong lock. (This is the list in rule 3.)
- [ ] Any index you proposed to speed up a query came with the plan that justifies it and the migration that builds it concurrently. Foreign key and constraint indexes are the exception (rule 4).
- [ ] New tables have a primary key, `not null` where required, indexed foreign keys, and `timestamptz` times.
- [ ] Queries are parameterised, bounded and use searchable predicates; no N+1.
- [ ] Each migration sets `lock_timeout`, separates schema from data, has a tested way back, and was run on realistic data.
- [ ] A change that renames, retypes or drops is split into expand, migrate and contract.
- [ ] The application role is not an owner or superuser; public access is revoked; row-level security was tested as the application role.
- [ ] Pooling mode and the session-state rules were checked against how the application connects.
- [ ] For operations work, the thresholds in the table above were checked against numbers, not guessed.
- [ ] For backups, a restore was tested, or "not tested" is stated plainly.

## What this skill does not cover

| Need | Skill |
|---|---|
| Module boundaries, API and event design, how to change a contract over time | `design-system-of-code` |
| Server access, services, host-level scheduling and incident handling | `run-servers` |
| Safe handling of inputs, secrets and dependencies in application code, including injection | `secure-code` |
| A security review of a change or codebase | `audit-security` |
| Test design, property tests, mutation testing | `test-code` |
| Root-cause method for a bug that is not about the database | `fix-bugs` |
| Release pipelines, tags and notes | `ship-releases` |
| Vendor-specific managed services, their consoles and their extensions | Not covered. Check the vendor's own documentation. |
| Other databases (MySQL, MongoDB, Redis) | Not covered |

## Reference files

| File | Read it when |
|---|---|
| `references/schema-design.md` | You design or review tables, types, keys, constraints, partitions |
| `references/query-patterns.md` | You write or review queries and data access |
| `references/over-fetching.md` | Data transfer is high, or queries return more than they use |
| `references/examples-schema.md` | You want wrong-and-right examples for column types, primary keys and names |
| `references/examples-indexes.md` | You want wrong-and-right examples for a missing index, a foreign key index or an index type |
| `references/examples-connections.md` | You want wrong-and-right examples for the connection limit, pooling or prepared statements behind a pool |
| `references/examples-locking.md` | You want wrong-and-right examples for advisory locks or queue workers |
| `references/explain.md` | You read a plan, or must justify an index |
| `references/indexes.md` | You choose, review or audit indexes |
| `references/text-search-and-jsonb.md` | You search text or query semi-structured data |
| `references/migrations.md` | You write or review a migration or a backfill |
| `references/connections.md` | You size or configure connections and pooling |
| `references/concurrency-and-locking.md` | You see locks, deadlocks, queues or isolation questions |
| `references/security-and-roles.md` | You set privileges or row-level security |
| `references/monitoring.md` | You check health, find slow queries or read statistics views |
| `references/vacuum-and-wraparound.md` | You see bloat, vacuum lag or transaction id age |
| `references/wal-and-checkpoints.md` | You tune write-ahead logging, or WAL fills the disk |
| `references/replication.md` | You set up or monitor a standby, a slot or failover |
| `references/storage-and-memory.md` | You deal with disk layout, TOAST, fillfactor, `work_mem` or out-of-memory |
| `references/backup-and-recovery.md` | You plan backups, point-in-time recovery or a restore test |
| `references/profile-a-table.md` | You profile a table or check how fresh its data is |
