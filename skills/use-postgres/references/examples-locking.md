# Worked examples: locking and queues

Adapted from the `lock-advisory` and `lock-skip-locked` rules of `supabase-postgres-best-practices` (MIT). See `../SOURCES.md`.

Each entry has the rule, the reason, a wrong example, a right example and the impact. The other locking rules (short transactions, deadlock order) already have their examples in `concurrency-and-locking.md`; this file adds the two that had none. Settings and their versions change between releases; confirm against the documentation of the version you run.

The statements below change data or take locks. Ask the person first before you run any of them against a database.

## Advisory locks instead of lock rows

Rule: to let only one worker run a job, take an advisory lock. Do not create a table of rows just to lock them.

Why: a lock table is one more object to create, fill and keep in step, and its row locks and updates make bloat. An advisory lock needs no row and no table.

Wrong:

```sql
create table resource_lock (resource_name text primary key);
insert into resource_lock values ('report_generator');

-- take the lock by locking the row
select * from resource_lock where resource_name = 'report_generator' for update;
```

Right:

```sql
-- released at commit or rollback; safe behind a transaction-mode pooler
begin;
select pg_advisory_xact_lock(hashtext('daily_report'));
-- ... exclusive work ...
commit;

-- do not wait: true if you got the lock, false if another worker has it
select pg_try_advisory_xact_lock(hashtext('daily_report'));
```

Do not use the session forms (`pg_advisory_lock`, `pg_advisory_unlock`) behind a transaction-mode pooler: the next call may run on another connection, so the lock can leak or the unlock can miss. `hashtext` gives a 32-bit key and two names can collide: for a critical lock use the two-key form. See `concurrency-and-locking.md`, "Advisory locks".

Impact: medium (less lock overhead and no helper table).

## Queue workers skip locked rows

Rule: when several workers take the next job from a table, lock with `for update skip locked`.

Why: a plain `for update` makes the second worker wait for the first one's row, so the workers run one after another. A plain `select` without a lock lets two workers take the same job. `skip locked` hands each worker a different row without waiting.

Wrong:

```sql
-- worker 1 and worker 2 both run this
begin;
select * from job where status = 'pending' order by created_at limit 1 for update;
-- worker 2 waits until worker 1 commits, then finds the row already taken
```

Right:

```sql
begin;
select * from job
where status = 'pending'
order by created_at
limit 1
for update skip locked;
-- worker 1 gets job 1, worker 2 gets job 2, nobody waits
update job set status = 'processing' where id = $1;
commit;
```

Or claim and update in one statement, which is the form in `query-patterns.md`, "Queues in a table". Add a lease time and a sweeper for jobs whose worker died. `skip locked` does not keep strict order, so it does not fit work that must run in order.

Impact: medium to high (the source estimates up to ten times the throughput of a worker queue).
