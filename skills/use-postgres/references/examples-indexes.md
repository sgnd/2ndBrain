# Worked examples: indexes

Adapted from the `query-missing-indexes`, `schema-foreign-key-indexes` and `query-index-types` rules of `supabase-postgres-best-practices` (MIT). See `../SOURCES.md`.

Each entry has the rule, the reason, a wrong example, a right example and the impact. The rules and how to audit indexes are in `indexes.md`. Impact levels are the source's own, with its size estimates shortened: measure on your data.

Every `create index` and `create table` below is a pattern. On a database in use it is a change: ask the person first, build indexes with `concurrently` in a migration (`migrations.md`), and show the plan before you propose one to speed up a query (`explain.md`).

## An index on the columns of `where` and `join`

Rule: index the columns that large tables are filtered or joined on.

Why: without an index Postgres reads the whole table for every lookup, so the time grows with the size of the table.

Wrong:

```sql
-- no index on customer_id
select * from customer_order where customer_id = 123;
-- Seq Scan on customer_order  (cost=0.00..25000.00 rows=100 width=85)
```

Right:

```sql
create index customer_order_customer_id_idx on customer_order (customer_id);

select * from customer_order where customer_id = 123;
-- Index Scan using customer_order_customer_id_idx  (cost=0.42..8.44 rows=100 width=85)

-- for a join, index the referencing side
select c.name, o.total
from customer c
join customer_order o on o.customer_id = c.customer_id;
```

Impact: critical on large tables (the source estimates 100 to 1000 times faster). A scan of a small table is fine: the planner is right to prefer it.

## An index on every foreign key column

Rule: when a table references another, index the referencing column yourself. Postgres builds an index for a primary key or a unique constraint, but not for a foreign key.

Why: a join on the column, and every delete or update of a parent row, must find the child rows. Without the index that is a scan of the child table for each parent change.

Wrong:

```sql
create table customer_order (
  order_id    bigint generated always as identity primary key,
  customer_id bigint references customer (customer_id) on delete cascade,
  total       numeric(10,2)
);
-- no index on customer_id:
select * from customer_order where customer_id = 123;  -- Seq Scan
delete from customer where customer_id = 123;           -- scans customer_order to find the children
```

Right:

```sql
create table customer_order (
  order_id    bigint generated always as identity primary key,
  customer_id bigint not null references customer (customer_id) on delete cascade,
  total       numeric(10,2)
);
create index customer_order_customer_id_idx on customer_order (customer_id);

select * from customer_order where customer_id = 123;  -- Index Scan
delete from customer where customer_id = 123;           -- finds the children through the index
```

The read-only query that lists foreign keys without an index is in `schema-design.md`, section "Constraints". This index needs no plan: it follows from the schema (`SKILL.md`, rule 4).

Impact: high (the source estimates 10 to 100 times faster joins and cascades).

## The right index type for the data

Rule: a b-tree is the default and is wrong for some operators. Match the type to the operator the query uses.

Why: an index that does not support the operator is ignored, so the query scans the table and the index only costs writes.

Wrong:

```sql
create index product_attrs_idx on product (attrs);                 -- b-tree on jsonb
select * from product where attrs @> '{"color": "red"}';          -- full scan: b-tree has no @>
```

Right:

```sql
create index product_attrs_idx on product using gin (attrs);       -- supports @>, ?, ?&, ?|
select * from product where attrs @> '{"color": "red"}';
```

One example per type (the table of types and their notes is in `indexes.md`):

```sql
create index app_user_created_idx on app_user (created_at);                -- b-tree: =, <, >, between, in, is null
create index post_tags_idx on post using gin (tags);                       -- gin: arrays, jsonb, full-text
create index booking_period_idx on booking using gist (booked_during);     -- gist: ranges, geometry, nearest neighbour
create index event_created_brin on event using brin (created_at);          -- brin: huge tables stored in column order
create index session_token_idx on session using hash (token);              -- hash: equality only
```

A BRIN index is tiny but useful only when the physical order of the rows follows the column, as in an append-only time series. A hash index is rarely better than a b-tree.

Impact: high (the source estimates 10 to 100 times for the right type on the right query).
