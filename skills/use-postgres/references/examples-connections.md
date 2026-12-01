# Worked examples: connections and pooling

Adapted from the `conn-limits`, `conn-pooling` and `conn-prepared-statements` rules of `supabase-postgres-best-practices` (MIT). See `../SOURCES.md`.

Each entry has the rule, the reason, a wrong example, a right example and the impact. Sizing, modes and the full list of what breaks behind a pooler are in `connections.md`. Settings and their versions change between releases; confirm against the documentation of the version you run.

Changing a server setting (`alter system`, a reload, a restart) needs the person's yes: ask first.

## Keep `max_connections` modest

Rule: set the connection limit from what the machine runs well, not from what clients ask for.

Why: each connection is a server process with its own memory. Past a point more connections slow every query down, and memory runs out under load.

Wrong:

```sql
show max_connections;   -- 500, raised "because clients were refused", on a 4 GB machine
-- 500 processes, each with its own memory and its own work_mem for every sort and hash
-- result under load: out-of-memory kills and a slower database
```

Right:

```sql
-- ask first: changing max_connections needs a restart
alter system set max_connections = 100;

-- keep work_mem small globally and raise it per session for the few heavy queries
alter system set work_mem = '8MB';

-- watch the usage
select state, count(*) from pg_stat_activity
where backend_type = 'client backend' group by state;
```

Then put a pooler in front for the many clients (next entry). The source also gave a formula from memory divided by 5 MB; we did not keep it, because it gives numbers far above what runs well. `work_mem` is per operation, not per connection, so a rule like "work_mem times max_connections under a quarter of memory" understates the worst case: see "work_mem multiplication" in `connections.md`.

Impact: critical (the database stays up).

## Pool connections

Rule: applications connect through a pooler, not with a new connection per request.

Why: opening a connection costs a process start and memory. A pooler keeps a few server connections and shares them among many clients.

Wrong:

```sql
-- application: open a connection for every request
-- 500 users at once: 500 server connections
select count(*) from pg_stat_activity;   -- 487
```

Right:

```ini
# pgbouncer.ini (fragment)
[pgbouncer]
pool_mode = transaction
; server connections per user and database pair
default_pool_size = 20
; clients the pooler accepts
max_client_conn = 1000
```

```sql
select count(*) from pg_stat_activity;   -- about 20, while 500 clients are served
```

Start the pool small, a few times the number of CPU cores, and watch the waiting clients before you raise it (`connections.md`, "Sizing a PgBouncer pool"). Transaction mode suits most web applications; session mode keeps a server connection for a whole session and is needed where session state is used.

Impact: critical (the source estimates 10 to 100 times more concurrent users on the same database).

## Prepared statements behind a transaction pool

Rule: do not use a named prepared statement across transactions when the pooler is in transaction mode.

Why: a prepared statement lives in one server connection. In transaction mode the next transaction of the same client may run on another connection, where the name does not exist.

Wrong:

```sql
prepare get_user as select * from app_user where id = $1;
-- (transaction ends; the pooler gives this client another server connection)
execute get_user(123);
-- ERROR: prepared statement "get_user" does not exist
```

Right, any one of these:

```sql
-- 1. unnamed statements: the driver prepares and executes in one protocol exchange
--    (most drivers do this by default; some need prepared statements turned off for the pool)

-- 2. prepare, execute and deallocate inside one transaction
begin;
prepare get_user as select * from app_user where id = $1;
execute get_user(123);
deallocate get_user;
commit;

-- 3. session mode for the clients that need it
```

Driver switches that turn named statements off: `prepare: false` (postgres.js; in node-postgres, do not pass `name` in the query config), `prepareThreshold=0` (JDBC); the table in `connections.md` has more. Newer PgBouncer versions can track protocol-level prepared statements: check the version you run. The port or name of the session-mode pool depends on the pooler or hosted service in front of the database; for a hosted service, read its documentation.

Impact: high (errors that appear only under load, and rarely name pooling).
