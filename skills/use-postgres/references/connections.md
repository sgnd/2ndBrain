# Connections, pooling and memory per connection

Merged from the `conn-` rules of `supabase-postgres-best-practices` (MIT), `pgbouncer-configuration`, `process-architecture` and `memory-management-ops` of the PlanetScale `postgres` skill (MIT) and, adapted from neondatabase/agent-skills (Apache-2.0; changed by us), the pooled-versus-direct note of `neon-postgres`. See `../SOURCES.md`.

Settings and their versions change between releases; confirm against the documentation of the version you run.

## Why connections are expensive

Postgres uses one operating-system process per client connection. The base cost is roughly 5 to 10 MB plus whatever the queries use (`work_mem`). 1,000 connections are 1,000 processes. Context switching and memory use then hurt more than the work itself. A database running 20 to 50 active backends usually serves more requests than one with 1,000.

Put a pooler between application and database. A pooler such as PgBouncer multiplexes many client connections onto a small number of server connections. Typical: 1,000 application connections, 20 to 50 database backends.

## Limits

- `max_connections` default is 100. Changing it needs a restart. Do not raise it blindly: set up pooling first.
- Memory worst case grows with connections. See "work_mem multiplication" below.
- `superuser_reserved_connections` (default 3) keeps slots for an emergency superuser login. Non-superusers are refused before the limit is fully reached.
- Alert when used connections pass 80% of `max_connections`, and treat 95% as critical.
- Because `max_connections` must hold every pool plus direct connections:

  `max_connections >= (sum of all pooler pools) + (expected direct connections) + 20% margin`

Read-only usage view:

```sql
select state, count(*) from pg_stat_activity
where backend_type = 'client backend' group by state;

select count(*) as used,
       (select setting::int from pg_settings where name = 'max_connections') - count(*) as free
from pg_stat_activity where backend_type = 'client backend';
```

## Sizing a PgBouncer pool

| Setting | Meaning | Guidance |
|---|---|---|
| `default_pool_size` | Server connections per user and database pair. Default 20. | One or few pairs, OLTP: 25 to 50. Many active pairs: 10 to 25. |
| `max_user_connections` | Server connections per user over all databases. Default 0 (unlimited). | About 70 to 85% of the database's `max_connections`, leaving headroom for direct access |
| Database `max_connections` | | Must cover all pools plus direct plus margin |

Pools multiply: 2 users times 3 databases with a pool size of 45 can open up to 270 server connections.

The sources give two starting points that look different. A common rule of thumb for the number of server connections that keeps a database busy without thrashing is about two to four times the number of CPU cores (for example 10 for a 4-core machine). The 25 to 50 figure above is a ceiling per user and database pair. Start with the lower figure, watch the pooler for waiting clients (`show pools;`, column `cl_waiting`), and raise only when clients wait while the database is not saturated. The sum over all pairs must still fit under `max_connections`.

Examples: one user and database, `default_pool_size = 45`. Several users and databases: `default_pool_size = 25`, `max_user_connections = 150`, database `max_connections = 200`.

## Pool modes and what breaks

| Mode | A server connection is held | Use |
|---|---|---|
| Transaction | Only for the length of a transaction | Best for most web applications |
| Session | For the whole client session | Needed when you rely on session state |

In transaction mode the next transaction of one client may run on a different server connection. Anything that lives in a session breaks, often with errors that do not name pooling:

| Feature | Failure | What to do |
|---|---|---|
| Named prepared statements | `prepared statement "s0" already exists`, or `does not exist` | Use unnamed statements, or turn off prepared statements in the driver (`prepare: false` in postgres.js, `prepareThreshold=0` in JDBC; in node-postgres, do not pass `name` in the query config; or equivalent), or use a pooler version that tracks protocol-level prepared statements (PgBouncer 1.21 and later has `max_prepared_statements`; check your version), or session mode |
| `set` and `set search_path` | The setting does not last past its transaction; the next query reports `relation "x" does not exist` | Use `set local` inside the transaction, or set it on the role or database |
| Session-level advisory locks (`pg_advisory_lock`) | The lock is held by a connection another client may now use | Use `pg_advisory_xact_lock` inside a transaction |
| `listen` / `notify` | Notifications are lost | Use a direct connection |
| Temporary tables, cursors held across transactions | Missing or wrong data | Keep them inside one transaction, or use a direct connection |
| A transaction that inherits another client's read-only setting | A write fails with SQLSTATE 25006 intermittently | Do not set session defaults through the pooler |

### Use a direct connection for

Schema migrations, `pg_dump` and `pg_restore`, logical replication, `listen` and `notify`, and anything that depends on `set` or other session state. Migration tools usually accept two URLs: one for the application (pooled) and one for the tool (direct). Give the tool the direct one, rather than swapping the application's URL and losing pooling.

Store both URLs in the secret store the project uses. Do not print them.

## Idle connections

Idle connections waste slots. An idle-in-transaction session holds locks and blocks vacuum for the whole database.

```sql
-- ask first (every statement here): they change server settings and the reload applies them to every session
alter system set idle_in_transaction_session_timeout = '30s';  -- 30 seconds to 5 minutes
alter system set idle_session_timeout = '10min';
select pg_reload_conf();
```

These are server settings: ask the person first before changing them. `idle_session_timeout` exists from PG14, and behind a pooler it ends the pooler's server connections, which the pooler then has to reopen: test it with the pool in place. In a pooler: `server_idle_timeout = 60`, `client_idle_timeout = 300`.

## work_mem multiplication

`work_mem` is per operation, per process, not per query or per connection. The worst case is

`work_mem * operations_per_query * (parallel_workers + 1) * connections`

(hash operations can use `hash_mem_multiplier`, default 2.0 on PG15 and later and 1.0 on PG13 and 14, times `work_mem`). Example: 128 MB `work_mem`, two sorts and one hash join, two parallel workers, 100 connections: 2 sorts at 128 MB is 256 MB, one hash join at 128 MB times 2 is 256 MB, so 512 MB per process, times 3 processes is about 1.5 GB per query, times 100 connections is about 150 GB. It is rare for all to hit the limit together, but high concurrency with large data approaches it, and it is a common cause of out-of-memory kills in containers. Plan with a 1.5 to 2 times safety margin.

Rules:

- Reduce `work_mem` globally, and raise it per session for the few heavy queries that need it.
- Scale connections and parallelism before raising `work_mem`.
- Raise memory only after you see spilling: `temp_blks_written > 0` in `pg_stat_statements`, or `Sort Method: external merge` in a plan.
- Lower `max_parallel_workers_per_gather` on high-concurrency systems.
- Set `statement_timeout` so runaway queries end.
- `maintenance_work_mem` can be much larger (1 to 2 GB) because few processes use it. Cap autovacuum separately with `autovacuum_work_mem`, since `autovacuum_max_workers` times `maintenance_work_mem` can spike.

## Common problems

| Problem | Fix |
|---|---|
| `too many clients already` | Pool; find idle connections and leaks; do not just raise the limit |
| High memory or out-of-memory kills | Lower `work_mem`; pool; set `statement_timeout`. Look for `killed process` in the system log. |
| A stuck query | `pg_cancel_backend(pid)` first, then `pg_terminate_backend(pid)`. Ask the person first before either: cancelling or ending a session aborts its work. |
| Slow connection set-up | Use a pool or persistent connections |
| `pg_dump: too many clients` | Backups compete with the pool: schedule off peak or give the backup its own reserved slot |

## Checks

- [ ] The application connects through a pooler (or has a reason not to) and the mode is known.
- [ ] `max_connections` covers all pools, direct connections and a margin.
- [ ] Session-state features are not used behind a transaction-mode pool.
- [ ] Migrations and dumps use a direct connection.
- [ ] Idle-in-transaction timeouts are set.
- [ ] No connection string was printed.
