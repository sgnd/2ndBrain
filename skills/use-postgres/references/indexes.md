# Indexes: choose, create, audit

Merged from the `query-` index rules of `supabase-postgres-best-practices` (MIT), `indexing` and `index-optimization` of the PlanetScale `postgres` skill (MIT) and the indexing notes of `postgresql-table-design` (wshobson/agents, MIT). See `../SOURCES.md`.

An index speeds reads and costs on every write, in disk and in memory. Add one for a query you have seen a plan for. Remove one only with the person's yes.

## Rules for the agent

- Show the plan (`explain.md`) before you propose an index to speed up a query. Two kinds need no plan, because they follow from the schema: an index on a foreign key column, and the index behind a unique or primary key constraint. On a table in use they are still changes: ask first and build them concurrently.
- Build with `create index concurrently`, which does not block writes for the whole build. It cannot run inside a transaction block, takes longer, and leaves an `invalid` index if it fails.
- Ask before dropping any index, even an apparently unused one. Statistics may be young, and some indexes serve rare but critical jobs (month-end reports, failover paths).
- A statistics reset is a separate decision. Do not reset to "get a clean count".

## Core rules

1. Index foreign key columns. Postgres does not.
2. Index the columns in `where`, `join` and `order by` of queries that matter.
3. Do not over-index. Each index slows inserts, updates and deletes and uses space. Measure on your own workload: write throughput falls as the index count rises.
4. Confirm with the plan that the index is used.
5. Name indexes consistently: `{table}_{column}_idx`.

## Composite indexes

The `create index` statements in this file are examples. Creating an index changes the database: ask the person first, and in a real migration use `create index concurrently` (`migrations.md`).

When queries filter on several columns, one composite index beats several single-column ones.

```sql
create index orders_status_created_idx on orders (status, created_at);
-- serves: where status = 'pending'
-- serves: where status = 'pending' and created_at > '2026-01-01'
-- does not serve: where created_at > '2026-01-01'   (leftmost prefix rule)
```

Order of columns: put columns compared with equality first, and the range or sort column last. Among several equality columns, put first the one every query uses, and then the more selective. (One source says "most selective first". That is a tiebreaker among equality columns, not a general rule: an unselective equality column ahead of a range still works, while a range column ahead of an equality column stops the later columns from narrowing the scan.)

An index on `(a, b)` makes a separate index on `(a)` redundant, unless `(a)` is unique or backs a constraint (the constraint needs its own index), or the smaller index is wanted for scans of `a` alone. Ask the person first before dropping either.

## Partial indexes

Index only the rows queries ask for. Smaller, faster to write, faster to scan.

```sql
create index app_user_active_email_idx on app_user (email) where deleted_at is null;
-- used by: where email = $1 and deleted_at is null

create index job_pending_idx on job (created_at) where status = 'pending';
```

The query must include the same condition (or one that implies it).

## Covering indexes

`include` adds columns that are only read, not searched, so the query is answered from the index (an index-only scan, which also needs a recently vacuumed table, see `vacuum-and-wraparound.md`).

```sql
create index app_user_email_idx on app_user (email) include (name, created_at);
```

Use on hot read paths that return a few columns. Do not include wide columns.

## Expression indexes

```sql
create unique index customer_email_lower_idx on customer (lower(email));
-- used by: where lower(email) = lower($1), and enforces case-insensitive uniqueness
```

The query's expression must match the index expression.

## Index types

| Type | Use for | Notes |
|---|---|---|
| B-tree (default) | `=`, `<`, `>`, `between`, `in`, `is null`, sorting | Right for most columns |
| GIN | arrays, `jsonb` containment, full-text, trigram | Slower to update than a b-tree. See `text-search-and-jsonb.md`. |
| GiST | ranges, geometry, exclusion constraints, nearest neighbour | |
| BRIN | very large tables whose physical order follows the column (append-only time series) | Tiny, but only useful when the rows are stored in column order |
| Hash | equality only | Rarely better than B-tree. Not for ranges or sorting. |

A b-tree cannot serve `jsonb @>` or `like '%x%'`. Use GIN with the right operator class.

## Audit (read-only queries)

Run these to find what to review. They only read. Acting on the result is a separate step that needs the person's decision.

### Unused indexes

Check how old the statistics are first: `select stats_reset from pg_stat_database where datname = current_database();` and `select pg_postmaster_start_time();`. An index with no scans since last week's restart is not evidence.

```sql
select s.schemaname, s.relname as table_name, s.indexrelname as index_name,
       pg_size_pretty(pg_relation_size(s.indexrelid)) as index_size
from pg_catalog.pg_stat_user_indexes s
join pg_catalog.pg_index i on s.indexrelid = i.indexrelid
where s.idx_scan = 0
  and 0 <> all (i.indkey)                 -- skip expression indexes
  and not i.indisunique                   -- skip unique indexes
  and not exists (                        -- skip indexes that back a constraint
    select 1 from pg_catalog.pg_constraint c where c.conindid = s.indexrelid)
order by pg_relation_size(s.indexrelid) desc;
```

Treat the rows as candidates. A replica's index usage is recorded on the replica, not the primary: check there too. Ask before dropping.

### Duplicate indexes

```sql
select schemaname || '.' || tablename as table_name,
       array_agg(indexname) as duplicate_indexes,
       pg_size_pretty(sum(pg_relation_size((quote_ident(schemaname) || '.' || quote_ident(indexname))::regclass))) as total_size
from pg_indexes
where schemaname not in ('pg_catalog', 'information_schema')
group by schemaname, tablename,
         regexp_replace(indexdef, 'INDEX \S+ ON ', 'INDEX ON ')
having count(*) > 1;
```

Some "duplicates" differ in operator class, collation, predicate or sort order and may be needed. Read the definitions. Ask before dropping.

### Invalid indexes

A failed `create index concurrently` leaves an index that is still maintained on every write but never used for reads. `create index concurrently if not exists` silently does nothing if the invalid one exists, so look first, and drop the invalid index before retrying (ask the person first).

```sql
select s.schemaname, s.relname, s.indexrelname
from pg_stat_user_indexes s
join pg_index i on s.indexrelid = i.indexrelid
where not i.indisvalid;
```

Drop (with a yes, using `drop index concurrently`) and rebuild in a controlled window.

### Index count per table

```sql
select relname as table_name, count(*) as index_count
from pg_stat_user_indexes group by relname order by count(*) desc;
```

| Count | Meaning |
|---|---|
| fewer than 5 | Normal |
| 5 to 10 | Review for unused and duplicate indexes |
| more than 10 | Audit: write overhead is significant |

### Index bloat

`vacuum` removes dead entries but does not give empty index pages back to the operating system. Only `reindex` or `pg_repack` compacts them. Measure with `pgstattuple` (an extension: ask before creating it):

```sql
select avg_leaf_density from pgstatindex('index_name');
```

Below about 70% is notable bloat. 80 to 90% or more is healthy. Rebuild with `reindex index concurrently` (PG12 and later) for an index alone. `pg_repack` handles table and indexes, needs a primary key and about twice the disk. Both lock or load the system: ask first.

### HOT updates

An update that changes no indexed column and fits on the same page is "heap only" and skips index work. Aim above 90% on frequently updated tables.

```sql
select relname, round(100.0 * n_tup_hot_upd / nullif(n_tup_upd, 0), 1) as hot_pct
from pg_stat_user_tables where n_tup_upd > 0 order by n_tup_upd desc;
```

Levers (changing `fillfactor` is a change to the table: ask the person first): `fillfactor` 70 to 80 on write-heavy tables, do not index columns that change often, use partial indexes to narrow scope.

### Write cost

If writes are slow and a table has many indexes, count the indexes and look at the unused ones above. WAL volume rises with index count. `wal_compression` can reduce it (see `wal-and-checkpoints.md`).

## Checks

- [ ] The plan is attached and shows the problem the index solves.
- [ ] The column order follows equality first, range last.
- [ ] The statement is `create index concurrently`, in a migration outside a transaction.
- [ ] You know the expected size and write cost.
- [ ] You did not drop or reset anything without a yes.
- [ ] After creation the plan was shown again, and the index is valid (`indisvalid`).
