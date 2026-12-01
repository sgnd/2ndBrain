# Profile a table and check how fresh its data is

Adapted from astronomer/agents, the `profiling-tables` and `checking-freshness` skills (Apache-2.0); changed by us: the SQL was rewritten from a warehouse dialect for Postgres, the pipeline-scheduler steps were removed, large-table shortcuts using planner statistics and sampling were added, and rules for private data and safe running were added. See `../SOURCES.md`.

Goal: a profile that a new colleague can use to understand a table: what it holds, how big and how fresh it is, what the columns look like, and what looks wrong.

## Rules for the agent

- Read-only, bounded, with a statement timeout (rules in `SKILL.md`).
- A profile counts and summarises. Do not print rows. If sample rows are needed, ask first, and mask or leave out columns that hold personal data, contact details, tokens or secrets.
- Do not run `count(*)` or `count(distinct ...)` over every column of a large table without a plan: each can scan the whole table. Use planner statistics and sampling first (below).
- Do not print a connection string: it holds a password.

## Step 1: Metadata

```sql
select column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public' and table_name = 'customer_order'
order by ordinal_position;
```

If the table name is not qualified, find it first:

```sql
select table_schema, table_name from information_schema.tables where table_name = 'customer_order';
```

Column comments, if any: `select a.attname, col_description(a.attrelid, a.attnum) from pg_attribute a where a.attrelid = 'public.customer_order'::regclass and a.attnum > 0 and not a.attisdropped;`

## Step 2: Size and shape

Start with the estimate. It costs nothing:

```sql
select reltuples::bigint as estimated_rows,
       pg_size_pretty(pg_total_relation_size(c.oid)) as total_size,
       pg_size_pretty(pg_relation_size(c.oid)) as table_size
from pg_class c
where c.oid = 'public.customer_order'::regclass;
```

`reltuples` is as fresh as the last `vacuum` or `analyze` (-1 means never analysed on PG14 and later; older versions show 0). For an exact count, which scans the table, ask or confirm the table is small: `select count(*) from customer_order;`

## Step 3: Column statistics

Postgres already keeps statistics for each analysed column. Read them before you scan:

```sql
select attname, null_frac, n_distinct, most_common_vals, most_common_freqs, correlation
from pg_stats
where schemaname = 'public' and tablename = 'customer_order';
```

`n_distinct` positive is a count, negative is a fraction of rows (`-1` means every row distinct, so it looks like a key). `most_common_vals` can hold real values, including personal data: do not paste it into a report without checking. Use these figures to choose where an exact query is worth running.

For exact figures on a large table, use a sample:

```sql
select count(*) as sample_rows,
       min(total), max(total), round(avg(total), 2) as avg_total,
       percentile_cont(0.5) within group (order by total) as median,
       count(*) filter (where total is null) as null_count
from customer_order tablesample system (1);     -- about 1% of pages
```

Say that a figure is from a sample and give the fraction.

### Numeric columns

```sql
select min(col) as min_val, max(col) as max_val, avg(col) as avg_val, stddev(col) as std_dev,
       percentile_cont(0.5) within group (order by col) as median,
       count(*) filter (where col is null) as null_count,
       count(distinct col) as distinct_count
from <table>;                    -- add a tablesample clause on large tables
```

### Text columns

```sql
select min(length(col)) as min_len, max(length(col)) as max_len, round(avg(length(col)), 1) as avg_len,
       count(*) filter (where col is null or col = '') as empty_count,
       count(distinct col) as distinct_count
from <table>;
```

### Date and time columns

```sql
select min(col) as earliest, max(col) as latest,
       date_part('day', max(col) - min(col)) as range_days,   -- for a date column the difference is already an integer: use max(col) - min(col)
       count(*) filter (where col is null) as null_count
from <table>;
```

With an index on the column, `min` and `max` are fast.

## Step 4: Cardinality

For columns that look like categories:

```sql
select col, count(*) as frequency,
       round(100.0 * count(*) / sum(count(*)) over (), 2) as percentage
from <table> group by col order by frequency desc limit 20;
```

This shows high-cardinality columns (identifiers), low-cardinality ones (categories and statuses), and skew (one value dominates). The values may be personal data. If a column holds names, emails or similar, report only the distinct count and the share of the top value.

## Step 5: Sample rows (only with a yes)

```sql
select <non-sensitive columns> from <table> tablesample system (0.1) limit 10;
```

Ask first. Leave out or mask sensitive columns. Prefer showing the shape (types, lengths, null rates) to showing values.

## Step 6: Data quality

| Dimension | Questions | How to check |
|---|---|---|
| Completeness | Which columns have nulls, what share, are they expected? | `null_frac` in `pg_stats`, or count of nulls |
| Uniqueness | Does the apparent key have duplicates? Duplicate rows? | `select key, count(*) from t group by key having count(*) > 1 limit 20;` |
| Freshness | When was data last written? Is the rate as expected? | See below |
| Validity | Values out of range, bad formats, orphaned foreign keys? | Range checks; `select ... from child c left join parent p on ... where p.id is null limit 20;` |
| Consistency | Do related columns agree? (an end before its start, a total that does not equal its parts) | Targeted queries on the rule |

Constraints you do not have are the findings: a column that is always filled but allows null, a key with no unique constraint, a reference with no foreign key.

## Freshness check

Find the column that says when rows were written or changed: `updated_at`, `created_at`, `modified_at`, `loaded_at`, `ingested_at`, or a business date such as `event_date`. Use the column names from step 1.

```sql
select max(updated_at) as last_update,
       now() as checked_at,
       now() - max(updated_at) as age
from customer_order;
```

Rows per day over the last week, to see whether the rate is normal:

```sql
select date_trunc('day', created_at) as day, count(*) as row_count
from customer_order
where created_at >= now() - interval '7 days'
group by 1 order by 1 desc;
```

Use an indexed column, or both queries scan the table. If no suitable timestamp exists, say that freshness cannot be determined from the data and look at when the table last changed: `select last_autovacuum, n_tup_ins, n_tup_upd from pg_stat_user_tables where relid = 'public.customer_order'::regclass;`. The counters since the last reset show activity, not time of last write.

### Status scale

| Status | Age | Meaning |
|---|---|---|
| Fresh | under 4 hours | Current |
| Stale | 4 to 24 hours | May be out of date. Check whether that is expected. |
| Very stale | over 24 hours | Probably a problem, unless the source is a daily batch |
| Unknown | no timestamp | Cannot tell |

The thresholds above are the source's defaults. Replace them with the table's real schedule: a table loaded nightly is fresh at 20 hours and very stale at 30. Ask the owner of the table what "fresh" means for it.

A stale result says that something upstream may be late. It does not say why. Name the likely feeder (a job, an import, an application path) and report that it needs checking by its owner.

## Output

Report in this shape:

```text
PROFILE: public.customer_order
Overview: orders placed by customers. About 4.2M rows, 1.8 GB. Last write 2026-01-15 14:32 UTC (2 h ago).

Columns
| Column | Type | Nulls % | Distinct | Note |
|---|---|---|---|---|
| order_id | bigint | 0 | unique | primary key |
| status | text | 0 | 3 | pending 12%, paid 80%, cancelled 8% |
| total | numeric | 0 | ~38k | min 0.00, median 54.00, max 9,800.00 |

Key figures: rows (estimated), date range, last updated, share from a sample (say which figures).
Quality: completeness 10/10, uniqueness 10/10, freshness 9/10, validity 8/10.
Issues: 14 orders with total = 0 (check if free orders are valid); no check constraint on status.
Useful queries: 3 to 5 queries for common questions about this data.
```

The scores are a judgement, not a measurement. Say what each rests on.

## Freshness report for several tables

```text
FRESHNESS
public.customer_order   last 2026-01-15 14:32 UTC   age 2 h 15 m   Fresh
public.event            last 2026-01-14 03:00 UTC   age 37 h       Very stale   (nightly load expected; check the loader)
```

If the person only wants a yes or no ("is X fresh?", "can I use it for the 9 o'clock meeting?"), check, then answer with the status and one line of context.

## Checks

- [ ] Estimates came from `pg_class` and `pg_stats` before any scan; scans were bounded or sampled.
- [ ] Figures from a sample say so.
- [ ] No sensitive values were printed; sample rows were asked about first.
- [ ] Freshness thresholds were set from the table's real schedule.
- [ ] The report lists issues found, not only statistics.
