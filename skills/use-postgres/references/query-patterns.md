# Query patterns

Merged from the `query-`, `data-` and `lock-skip-locked` rules of `supabase-postgres-best-practices` (MIT) and `query-patterns` of the PlanetScale `postgres` skill (MIT). See `../SOURCES.md`.

Each pattern shows the problem and the fix. Run any of them against a real database under the rules in `SKILL.md`.

## Select what you need

```sql
-- Bad: pulls every column, defeats index-only scans, drags in large TOAST values
select * from app_user where status = 'active';
-- Good
select id, name, email from app_user where status = 'active';
```

## Keep predicates searchable

A function around a column stops the planner from using a plain index on it.

```sql
-- Bad: full scan
select * from app_user where date_trunc('day', created_at) = '2026-01-01';
-- Good: a range on the bare column
select * from app_user
where created_at >= '2026-01-01' and created_at < '2026-01-02';
```

If you must filter on an expression, create an expression index that matches the query exactly: `create index on app_user (lower(email));` (ask the person first: it blocks writes while it builds) serves `where lower(email) = $1` and nothing else.

`like '%word%'` cannot use a b-tree index. Use text search or a trigram index (`text-search-and-jsonb.md`).

Comparing columns of different types (a `text` column to a number, a `bigint` to a `numeric`) can force a cast on the column and a scan. Match the types.

## Bound results

Put `limit` on any query whose result size is not already bounded. `order by ... limit` needs a matching index to be cheap.

## Subqueries, joins and exists

A correlated subquery in the select list runs once per row. A join with a group is usually better:

```sql
-- Bad: one count per user
select id, (select count(*) from customer_order o where o.customer_id = u.id) from app_user u;
-- Good
select u.id, count(o.order_id)
from app_user u left join customer_order o on o.customer_id = u.id
group by u.id;
```

`exists` stops at the first match, so use it for "has any":

```sql
select id, name from app_user u
where exists (select 1 from customer_order o where o.customer_id = u.id and o.total > 100);
```

Use `union all` instead of `union` when duplicates are impossible or acceptable, because `union` sorts to remove them.

## N+1: a query per item

```text
for user_id in user_ids:
    select name from app_user where id = $1        -- N round trips
```

Send one query with an array:

```sql
select id, name from app_user where id = any ($1::bigint[]);
```

Or join. With an ORM, use its eager loading for the relation you iterate.

## Pagination

`offset` makes the server read and discard every skipped row, so page 10,000 costs 200,000 rows. Use a keyset (cursor): remember the last row's sort values and ask for the rows after them.

```sql
-- First page
select id, title, created_at from article
order by created_at desc, id desc limit 20;

-- Next page, given the last row's (created_at, id)
select id, title, created_at from article
where (created_at, id) < ($1, $2)
order by created_at desc, id desc limit 20;
```

Needs an index on `(created_at desc, id desc)` or one the planner can scan backwards. Include a unique tiebreaker (the id) in both the sort and the cursor, or rows repeat or vanish between pages. `offset` is fine for small, bounded lists that people jump through by page number.

## Insert or update, atomically

The `insert`, `update` and `create index` statements from here to the end of this file are patterns for application code. They change data or take locks: ask the person first before you run any of them against a database.

A select-then-insert is a race: two requests both find nothing, both insert, one fails.

```sql
insert into setting (user_id, key, value)
values (123, 'theme', 'dark')
on conflict (user_id, key)
do update set value = excluded.value, updated_at = now()
returning *;

-- Insert if missing, ignore otherwise
insert into page_view (page_id, user_id) values (1, 123)
on conflict (page_id, user_id) do nothing;
```

The conflict target needs a matching unique index.

## Bulk writes

One `insert` per row is one round trip and one commit each. Batch:

```sql
insert into event (user_id, action) values (1, 'click'), (1, 'view'), (2, 'click');
-- hundreds to a thousand rows per statement is a good batch size
```

For large loads use `copy` (from the client with `\copy` or the driver's copy API). Server-side `copy ... from '/path'` reads a file on the database server and needs privileges, so prefer the client side.

## Queues in a table

Workers that pick the next job must not block each other. `for update skip locked` skips rows another worker holds.

```sql
update job
set status = 'processing', worker_id = $1, started_at = now()
where id = (
  select id from job
  where status = 'pending'
  order by created_at
  limit 1
  for update skip locked
)
returning *;
```

A partial index on the pending rows keeps this cheap: `create index job_pending_idx on job (created_at) where status = 'pending';`. Add a way to recover jobs whose worker died (a lease time and a sweeper). See `concurrency-and-locking.md`.

## Keep transactions small

Do not call another service inside a transaction that holds a row lock. Call first, then open the transaction, make the change with a guard in the `where` clause (`where id = $2 and status = 'pending'`), and commit. See `concurrency-and-locking.md`.

## Aggregation belongs in the database

Fetching whole tables to count or average in code transfers everything to compute a few numbers. Use `group by`, `count`, `sum`, window functions. See `over-fetching.md`.

## Parameterise every statement

Pass values as bind parameters. Do not join user input into SQL text, because the input can then change the statement. Identifiers (table or column names) cannot be bound: pick them from an allow-list in code. This is also the first defence against injection (see `secure-code`).

## Checks

- [ ] No `select *` in application queries.
- [ ] No function wrapped around an indexed column in a hot predicate.
- [ ] No query inside a loop.
- [ ] Lists are bounded, and deep lists use keysets with a unique tiebreaker.
- [ ] Insert-or-update uses `on conflict`.
- [ ] All values are bound parameters.
