# Text search and semi-structured data

Merged from `advanced-full-text-search` and `advanced-jsonb-indexing` of `supabase-postgres-best-practices` (MIT) and the JSONB guidance of `postgresql-table-design` (wshobson/agents, MIT). See `../SOURCES.md`.

## Full-text search

`like '%word%'` cannot use a b-tree index and scans every row. Full-text search uses a `tsvector` and a GIN index.

```sql
-- ask first: adding a stored generated column rewrites the table under access exclusive, and the index build blocks writes
-- (use create index concurrently in a real migration)
alter table article add column search_vector tsvector
  generated always as (
    to_tsvector('english', coalesce(title, '') || ' ' || coalesce(body, ''))
  ) stored;

create index article_search_idx on article using gin (search_vector);

select id, title
from article
where search_vector @@ websearch_to_tsquery('english', 'postgres performance')
limit 20;
```

Rules:

- Always give the language: `to_tsvector('english', col)`. The one-argument form depends on a server setting, and it cannot be used in an index expression.
- The query's language must match the vector's.
- `websearch_to_tsquery` accepts plain user text safely. `to_tsquery` expects operators (`&`, `|`, `:*` for a prefix) and fails on free text.
- Rank with `ts_rank(search_vector, query)` and sort by it, but rank only the top matches, as ranking reads each row.
- For fuzzy matching and `like '%x%'`, use the `pg_trgm` extension (ask before creating it) with a GIN index on `col gin_trgm_ops`.
- Adding a stored generated column rewrites the table (ask the person first): plan it as a migration (`migrations.md`).

## JSONB

Use `jsonb` for optional or variable attributes. Keep core relations in real columns. Constrain the shape you rely on: `check (jsonb_typeof(attrs) = 'object')`.

Without an index, every query on a `jsonb` column scans the table.

```sql
-- ask first: each create index here blocks writes while it builds; use concurrently in a real migration
-- Containment and key existence: GIN on the whole column
create index product_attrs_gin on product using gin (attrs);
select * from product where attrs @> '{"color": "red"}';

-- Equality on one key: an expression index
create index product_brand_idx on product ((attrs ->> 'brand'));
select * from product where attrs ->> 'brand' = 'Acme';
```

Choose the operator class:

| Class | Supports | Size |
|---|---|---|
| `jsonb_ops` (default) | `@>`, `?`, `?|`, `?&` | Larger |
| `jsonb_path_ops` | `@>`, and the jsonpath operators `@?` and `@@` (PG12 and later) | Smaller, often faster for containment |

If you only ever use containment, `jsonb_path_ops` is the better choice. It cannot answer key-existence queries.

For equality or range on one scalar field, extract it and use a b-tree:

```sql
-- ask first: a stored generated column rewrites the table under access exclusive
alter table product add column price integer
  generated always as ((attrs ->> 'price')::integer) stored;
create index product_price_idx on product (price);
-- then: where price between 100 and 500
```

Arrays inside `jsonb`: GIN with `@>` for containment.

A B-tree on a whole `jsonb` column helps equality on the entire document only. It does not help `@>`.

## Checks

- [ ] Text queries use `tsvector` with an explicit language, or `pg_trgm`.
- [ ] Any `jsonb` column that is filtered has an index that matches the operator used.
- [ ] A field filtered by range or equality in many queries was promoted to a column.
- [ ] Extension creation was asked about.
