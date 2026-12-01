# Concurrency, locking and isolation

Merged from the `lock-` rules of `supabase-postgres-best-practices` (MIT) and `mvcc-transactions` of the PlanetScale `postgres` skill (MIT). The pooling warning for advisory locks and the diagnosis queries are ours. See `../SOURCES.md`.

Settings and their versions change between releases; confirm against the documentation of the version you run.

## How Postgres handles concurrency

Postgres keeps several versions of a row (MVCC). Readers do not block writers and writers do not block readers. Row writes conflict only when two writers touch the same row, and row locks never escalate to table locks. Other statements still wait for each other: schema changes (`alter table`), foreign-key checks and inserts of the same unique key.

## Isolation levels

| Level | Behaviour |
|---|---|
| Read uncommitted | Treated as read committed. There are no dirty reads in Postgres. |
| Read committed (default) | A new snapshot per statement. Two statements in one transaction can see different data. |
| Repeatable read | One snapshot from the first statement. A write conflict raises a serialization error. |
| Serializable | Transactions behave as if run one at a time. Needs retry logic. |

The application must handle `could not serialize access` (SQLSTATE 40001) and deadlock (40P01) errors by retrying the whole transaction. They are more common at repeatable read and serializable, and fewer with smaller, faster transactions.

## Keep transactions short

A long transaction holds its locks and also stops vacuum from removing dead rows across the whole database. Do not make network calls inside a transaction that holds a row lock.

The statements in this file are patterns for application code. They change data or take locks: ask the person first before you run any of them against a database.

```sql
-- Bad: lock held while the application calls a payment service
begin;
select * from orders where id = 1 for update;
-- (application calls an external service for 2 to 5 seconds)
update orders set status = 'paid' where id = 1;
commit;

-- Good: call first, then take the lock briefly, with a guard
-- (application: charge the payment first)
begin;
update orders
set status = 'paid', payment_id = $1
where id = $2 and status = 'pending'
returning *;
commit;
```

Bound runaway statements: `set statement_timeout = '30s';` (or `set local` in a transaction). Set `idle_in_transaction_session_timeout` so a forgotten transaction ends (see `connections.md`).

## Avoid deadlocks: lock in a consistent order

A deadlock happens when two transactions lock the same rows in different orders. Each waits for the other.

```sql
-- A: update row 1, then row 2        B: update row 2, then row 1     -> deadlock

-- Fix 1: take all the locks first, in a fixed order
begin;
select * from accounts where id in (1, 2) order by id for update;
update accounts set balance = balance - 100 where id = 1;
update accounts set balance = balance + 100 where id = 2;
commit;

-- Fix 2: one statement does both
update accounts
set balance = balance + case id when 1 then -100 when 2 then 100 end
where id in (1, 2);
```

Postgres detects a deadlock after `deadlock_timeout` (default 1 s) and aborts one transaction. Retry it. To see them: `select datname, deadlocks from pg_stat_database where deadlocks > 0;`. Setting `log_lock_waits = on` writes waits longer than `deadlock_timeout` to the log. Changing server settings needs the person's yes: ask first.

## Queues: skip locked

Workers that take the next job must not wait on one another. See `query-patterns.md` for the claim statement with `for update skip locked`. Add a lease (a `locked_until` time) and a sweeper so a crashed worker's jobs return to the queue. `skip locked` gives each worker a different row but does not guarantee strict order, so do not use it where order matters.

## Advisory locks

Advisory locks coordinate application work without a row to lock: a scheduled job that must run on one node only.

```sql
-- Transaction-level: released at commit or rollback. Safe with a pool.
begin;
select pg_advisory_xact_lock(hashtext('daily_report'));
-- ... exclusive work ...
commit;

-- Try instead of wait: returns true or false at once
select pg_try_advisory_xact_lock(hashtext('daily_report'));
```

Session-level locks (`pg_advisory_lock`, `pg_advisory_unlock`) are held until the connection ends or you unlock. Behind a transaction-mode pooler the connection is shared, so a session lock can leak to another client or the unlock can run on a different connection. Use the transaction-level form with a pooler.

`hashtext` gives a 32-bit key and different names can collide. For a critical lock, use the two-key form or a mapped table.

## Seeing who blocks whom (read-only)

```sql
select a.pid,
       a.state,
       now() - a.xact_start as tx_age,
       pg_blocking_pids(a.pid) as blocked_by,
       left(a.query, 80) as query
from pg_stat_activity a
where cardinality(pg_blocking_pids(a.pid)) > 0
   or a.pid in (select unnest(pg_blocking_pids(pid)) from pg_stat_activity);
```

The sessions that block others are the ones to look at: often one "idle in transaction". Ending a session (`pg_cancel_backend`, then `pg_terminate_backend`) aborts its transaction. Ask the person first, before either call, and tell them which application the session belongs to.

## Checks

- [ ] No network call sits inside a transaction that holds locks.
- [ ] Multi-row updates lock in a fixed order or use one statement.
- [ ] The application retries on serialization failure and deadlock.
- [ ] Queue workers use `skip locked` and have a way to recover abandoned jobs.
- [ ] Advisory locks behind a pooler are transaction-level.
- [ ] Statement and idle-in-transaction timeouts exist.
