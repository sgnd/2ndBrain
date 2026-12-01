# Over-fetching: find and fix queries that move more data than they use

Adapted from neondatabase/agent-skills, the egress-optimization reference of the `neon-postgres` skill (Apache-2.0); changed by us: the vendor-specific notes, the infrastructure-as-code section and the caching service link were removed, the pagination advice was changed to keyset, the safety rules were tied to `SKILL.md`, and the examples were renamed. See `../SOURCES.md`.

Most high data-transfer bills, slow pages and busy networks come from the application fetching more than it uses. Work in four steps: diagnose which queries move the most data, analyse the code behind them, fix the patterns, then verify that nothing broke and the transfer dropped.

## Step 1: Diagnose

The main tool is the `pg_stat_statements` extension.

Check whether it is already available (read-only):

```sql
select 1 from pg_stat_statements limit 1;
```

If this errors, the extension is not set up. Creating it modifies the database (`create extension pg_stat_statements;`, and it needs `shared_preload_libraries` and a restart). Ask before you do either. If you cannot, skip to step 2 and read the code: the patterns below are often visible there.

If the statistics are empty, or were reset recently, they hold nothing to learn from. A reset (`select pg_stat_statements_reset();`) destroys history, so ask first, then let the application run under realistic traffic for at least an hour before you read the numbers.

### Diagnostic queries (read-only)

Most total rows returned:

```sql
select query, calls, rows as total_rows, rows / calls as avg_rows_per_call
from pg_stat_statements where calls > 0
order by rows desc limit 10;
```

Most rows per call (poorly scoped selects, missing pagination):

```sql
select query, calls, rows as total_rows, rows / calls as avg_rows_per_call
from pg_stat_statements where calls > 0
order by avg_rows_per_call desc limit 10;
```

Most frequent (candidates for caching):

```sql
select query, calls, rows as total_rows, rows / calls as avg_rows_per_call
from pg_stat_statements where calls > 0
order by calls desc limit 10;
```

Longest running (not a direct measure of transfer, but it finds problem queries during a spike; `total_exec_time` is the column name from PG13, older versions call it `total_time`):

```sql
select query, calls, rows as total_rows,
       round(total_exec_time::numeric, 2) as total_exec_time_ms
from pg_stat_statements where calls > 0
order by total_exec_time desc limit 10;
```

The `query` text can contain literal values in some setups. Do not paste it into a report without checking it for personal data.

### Reading the results

Rank by likely transfer:

- Many rows and wide rows are the worst. A query returning 1,000 rows that each carry a 50 KB `jsonb` column moves about 50 MB per call.
- A small query called 50,000 times a day returning 10 rows still means 500,000 rows a day.
- Check the schema for wide columns: `jsonb`, `text`, `bytea`, long `varchar`.

## Step 2: Analyse the code

For each query from step 1, or for each query in the code if there are no statistics, ask:

- Does it select only the columns the response needs?
- Is the number of rows bounded (limit or pagination)?
- Is it called often enough to be worth caching?
- Does it fetch raw rows that the code then aggregates?
- Does a join repeat parent data across every child row?

## Step 3: Fix

### Unused columns

The query fetches all columns, but the code uses a few. Large values are sent and thrown away.

```sql
-- Before
select * from product;
-- After
select id, name, price, image_urls from product;
```

### Missing pagination

A list endpoint returns every row. This is an unbounded transfer: each new row adds to every request. Flag it regardless of the current table size, because it works fine on small data and fails later.

```sql
-- Before
select id, name, price from product;
-- After: keyset page (see query-patterns.md)
select id, name, price from product
where id > $1 order by id limit 50;
```

Check whether the client already handles paged responses. If not, choose sensible defaults and document the parameters.

### Frequent queries on static data

A query is called thousands of times a day on data that rarely changes: configuration tables, category lists, feature flags, role definitions. Only `pg_stat_statements` shows this, since the code looks normal. Add a cache between the application and the database. Reuse a cache the application already has before adding a new component.

### Aggregating in the application

The code fetches all rows and computes averages, counts or sums in a loop. Push it into SQL:

```sql
select p.category_id,
       avg(r.rating) as avg_rating,
       count(r.id)   as review_count
from review r
join product p on r.product_id = p.id
group by p.category_id;
```

### Join duplication

A join between a wide parent and a child repeats the parent's columns on every child row. A product with a 50 KB `jsonb` column and 200 reviews sends 50 KB times 200, about 10 MB, for one request. Selecting fewer columns does not fix this, because the parent columns you do need are still repeated. The fix is structural: fetch each side once.

```sql
select id, name, price, description, image_urls from product where id = 1;
select id, user_name, rating, body from review where product_id = 1;
```

Two queries, no duplication. An alternative is to aggregate the children into one `jsonb` array in SQL (`json_agg`), which also sends the parent once.

## Step 4: Verify

1. Run the existing tests.
2. Check the response shape. Column selection and pagination can break clients that rely on specific fields or on getting everything.
3. Measure. If you have statistics, ask before resetting them, let traffic run, and run the diagnostic queries again to compare. If you cannot reset them, compare against a copy you saved before the change.

## Checks

- [ ] The diagnosis used real counts, or you said that you worked from code only.
- [ ] No reset or extension creation happened without a yes.
- [ ] Each fix names the query it fixes and the expected reduction.
- [ ] Response shapes were checked after the change.
