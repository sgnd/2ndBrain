# Schema design

Merged from `postgresql-table-design` (wshobson/agents, MIT), the schema rules of `supabase-postgres-best-practices` (MIT) and the schema and partitioning notes of the PlanetScale `postgres` skill (MIT). See `../SOURCES.md`.

Design a schema for the questions it must answer and the writes it must take. Normalise first. Denormalise only for a read path you have measured.

## Names

- Postgres folds unquoted names to lower case. A quoted mixed-case name (`"UserId"`) must be quoted forever, in every tool and query. Use lowercase `snake_case` and do not quote, so every tool and query finds the name without care.
- Singular or plural table names (`user_account` or `user_accounts`): the sources differ, and both work. Pick one per database, and follow the existing database if there is one. Do not rename a working schema to change the style.
- Avoid reserved words as table or column names. `user` and `order` are reserved, so `create table order (...)` fails unless quoted. Use `app_user`, `customer_order`.
- Suggested pattern for generated names: index `{table}_{column}_idx`, constraint `{table}_{column}_{type}` (for example `orders_status_check`). Consistent names make migrations and error messages readable.
- If an ORM generated mixed-case names, configure it for snake case. If you are stuck with them, a view can present the lower-case names.

## Primary keys

| Situation | Choice |
|---|---|
| One database, ids created by it | `bigint generated always as identity` (the SQL standard way; use it instead of `serial`) |
| Ids created by many clients, or exposed and must not be guessable | A time-ordered UUID: `uuidv7()` on PG18, otherwise an extension or an application library |
| Time-series or event rows | A key is not always needed. A natural key such as `(device_id, recorded_at)` can serve. If you partition, the partition key must be in every primary key and unique constraint. |

Avoid random UUIDs (version 4) as primary keys on large tables. Inserts land all over the index, which fragments it and spoils cache use. They are also twice the size of a `bigint`. Use `bigint` for all ids and foreign keys, even on small tables, so you never have to widen them. A 32-bit `integer` key overflows at about 2.1 billion.

Sequences and identity columns have gaps after rollbacks and crashes. This is normal. Do not "repair" it.

## Data types

| Use | Avoid | Why |
|---|---|---|
| `text` (add `check (length(col) <= n)` when a limit is real) | `varchar(n)`, `char(n)` | No performance gain. A limit change then needs no table rewrite. |
| `timestamptz` | `timestamp`, `timetz`, `timestamptz(0)` | `timestamptz` stores an instant. Plain `timestamp` loses the zone and causes off-by-hours bugs. |
| `numeric(p,s)` | `money`, `float` | Exact arithmetic. |
| `bigint` | `int` for ids | See above. |
| `double precision` | `real` | Unless storage is the problem. |
| `boolean not null` | a string of "yes" and "no" | Unless you need three states. |
| `jsonb` | `json` | `jsonb` is indexable. Use `json` only if the original text order must be kept. |
| `bytea` for binary | | |
| `text` plus `check`, or a lookup table | a native `enum` for values that change | Changing a native enum is awkward. A native enum suits small, stable sets (days of the week). |

`now()` is the start time of the transaction. `clock_timestamp()` is the wall clock. Pick on purpose.

A volatile default such as `clock_timestamp()` or `gen_random_uuid()` added to an existing table rewrites the whole table. A constant default does not (PG11 and later). See `migrations.md`.

Other types worth knowing: arrays for short ordered lists you query by element (use a junction table for real relations); range types (`daterange`, `tstzrange`) for intervals, with a GiST index; `inet` and `cidr` for network addresses; `tsvector` for text search; domains for reusable checked types (`create domain email as text check (...)`); `citext` for case-insensitive text when a constraint must ignore case; pgvector for embeddings.

## Constraints

- **Primary key**: implies unique and not null, and builds a b-tree index.
- **Foreign key**: state the action on delete and update (`cascade`, `restrict`, `set null`). Avoid circular dependencies, or make them `deferrable initially deferred`. Index the referencing column yourself: Postgres does not. Without the index, joins on it and deletes or updates of the parent scan the child table.
- **Unique**: allows several nulls. Use `unique nulls not distinct (...)` (PG15 and later) when only one null should be allowed.
- **Check**: row-local. A check passes when its expression is null, so combine with `not null`: `price numeric not null check (price > 0)`.
- **Exclusion**: stops overlaps, for example double booking: `exclude using gist (room_id with =, booked_during with &&)`.
- Add `not null` to every column where a value is semantically required.
- `alter table ... add constraint if not exists` is not valid syntax. For repeatable scripts check `pg_constraint` first (a `do` block) or write the migration so it runs once.

Find single-column foreign keys with no index that starts with the key column (a foreign key is helped only by an index whose first column is the key column):

```sql
select c.conrelid::regclass as table_name, c.conname as foreign_key, c.conkey[1] as column_number
from pg_constraint c
where c.contype = 'f'
  and cardinality(c.conkey) = 1
  and not exists (
    select 1 from pg_index i
    where i.indrelid = c.conrelid
      and i.indkey[0] = c.conkey[1]   -- indkey counts from 0, conkey from 1
  );
```

This is a read-only check. It does not look at multi-column foreign keys: for those, compare the leading columns of each index of the table with the key's columns by hand (`pg_constraint.conkey`, `pg_index.indkey`). Read the result before you add anything, and creating the index is a change: ask the person first.

## Example tables

These statements create objects. Ask the person first before you run any of them on a database that is in use.

```sql
create table customer (
  customer_id bigint generated always as identity primary key,
  email       text not null,
  name        text not null,
  created_at  timestamptz not null default now()
);
create unique index customer_email_lower_idx on customer (lower(email));

create table customer_order (
  order_id    bigint generated always as identity primary key,
  customer_id bigint not null references customer (customer_id),
  status      text not null default 'pending'
              check (status in ('pending', 'paid', 'cancelled')),
  total       numeric(12,2) not null check (total >= 0),
  created_at  timestamptz not null default now()
);
create index customer_order_customer_id_idx on customer_order (customer_id);
create index customer_order_created_at_idx on customer_order (created_at);
```

Semi-structured data with one extracted, indexable field:

```sql
create table profile (
  customer_id bigint primary key references customer (customer_id),
  attrs       jsonb not null default '{}' check (jsonb_typeof(attrs) = 'object'),
  theme       text generated always as (attrs ->> 'theme') stored
);
create index profile_theme_idx on profile (theme);
```

## Workload shapes

**Update-heavy tables.** Each update writes a new row version. Keep frequently changed columns in a narrow separate table, set `fillfactor` to 70 to 90 so updates can stay on the same page (a heap-only tuple, HOT, which skips index maintenance), and do not index columns that change often (`status`, `updated_at`) unless a query needs them.

**Insert-heavy tables.** Keep indexes to the minimum, use `copy` or multi-row inserts, partition by time or key to spread the load and make retention cheap, and consider `unlogged` tables for staging data you can rebuild (they are fast and not crash safe). Dropping indexes before a very large initial load and recreating them after is faster, but it is a change that can only be undone by a rebuild: ask the person first.

**Upserts.** `on conflict (a, b)` needs a unique index on exactly those columns (a partial index only works if you repeat its predicate). `do nothing` is cheaper than `do update` when nothing needs to change. Reference `excluded.col` for the proposed value and update only columns that changed.

## Partitioning

Partition for maintenance and retention more than for query speed.

| Table | Consider partitioning at |
|---|---|
| General table | about 100 GB, or larger than memory, or about 20 million rows |
| Append-only time series, logs, events, audit trails | about 50 GB or 10 million rows, earlier if you keep a retention window |

The sources give different thresholds (100 million rows; 500 GB; 100 GB and 20 million rows). Rows depend on width, so size in gigabytes is the better guide. The reasons to partition are: queries that always filter on the key (pruning skips other partitions), dropping old data by dropping a partition (instant, no bloat) instead of a huge `delete`, and vacuum and index builds working on smaller pieces. If none applies, do not partition.

```sql
create table event (
  id         bigint generated always as identity,
  kind       text not null,
  payload    jsonb,
  created_at timestamptz not null default now(),
  primary key (id, created_at)        -- the partition key must be in the key
) partition by range (created_at);

create table event_2026_01 partition of event
  for values from ('2026-01-01') to ('2026-02-01');
```

- **Range** for time series. **List** for discrete values (tenant, region), with a `default` partition for unmatched values. **Hash** for even spread when there is no natural key.
- A unique constraint on a partitioned table must include the partition key. Global uniqueness on other columns is not available.
- Create future partitions ahead of time so inserts do not fail. An extension such as `pg_partman` can automate creation and cleanup. Installing it: a named request is the yes to adding it. Show the exact command with the pinned version and what changes on the host. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.
- Detach with `alter table ... detach partition ... concurrently` (PG14 and later) to avoid a strong lock on the parent; ask the person first. Dropping a partition deletes its data for good: ask first.
- Make sure queries filter on the partition key so pruning works.
- Use declarative partitioning, not table inheritance.
- Retrofitting partitioning later is a migration with a copy. Decide early for tables you expect to grow large.

## Multi-tenant tables

Several customers (tenants) in one database is a schema decision that is hard to add later. This is the shared-tables shape: one set of tables, a tenant column on every row.

- Put `tenant_id` (same type as the tenant table's key, `not null`, with a foreign key to it) on every table that holds tenant data. Child tables carry it too, even when a parent already implies it: a query on the child then needs no join to filter by tenant.
- Put `tenant_id` first in the keys and indexes that queries use. A unique rule is usually per tenant: `unique (tenant_id, email)`, not `unique (email)`.
- Make foreign keys between tenant tables include the tenant, so a row cannot point at another tenant's row: give the parent a `unique (tenant_id, id)` and reference `(tenant_id, parent_id)`.
- Every query filters by tenant. Do not rely on the application remembering it. Enforce it in the database with row-level security as the application role (`security-and-roles.md`), and test it with a wrong tenant, no tenant at all, and an insert for another tenant.
- A tenant ID comes from the authenticated session, not from a request field, because the client controls the field.
- Partition by tenant (list or hash) only when a few tenants are very large or must be dropped or moved on their own (`Partitioning` above). A schema or database per tenant gives stronger separation and easy per-tenant restore, and costs more in migrations (every one runs once per tenant) and in connections. Pick it when the contract or the law asks for separation. Say which you chose and why.
- Per-tenant backup and delete: write down how one tenant's data is exported and deleted. With shared tables this is a filtered job over every table, so keep the list of tenant tables in one place.

## Row-level security and table types

Row-level security: see `security-and-roles.md`. Table types: `temporary` (session scoped, dropped at the end), `unlogged` (persistent but emptied after a crash and not replicated).

## Extensions

Each extension adds code that runs inside the server. Ask before `create extension`. Common ones: `pg_stat_statements` (query statistics, needs `shared_preload_libraries` and a restart), `pg_trgm` (fuzzy text and `like '%x%'` support with a GIN index), `citext`, `btree_gist` and `btree_gin`, `pgvector`, `postgis`, `pgaudit`, `pg_partman`. Do not use `pgcrypto`'s `crypt()` to hash passwords in the database: hash in the application with a memory-hard algorithm such as argon2id.

## Checks

- [ ] Every table has a primary key (or a stated reason it does not).
- [ ] Every foreign key column has an index.
- [ ] Every required column is `not null`.
- [ ] Times are `timestamptz`; money is `numeric`; ids are `bigint` or time-ordered UUID.
- [ ] Names are lowercase and consistent with the rest of the database.
- [ ] A multi-tenant table has `tenant_id` not null, leading its keys and indexes, and its foreign keys include the tenant.
- [ ] Any partitioned table has the partition key in its keys and a plan for creating and dropping partitions.
- [ ] No mixed-case quoted names, no reserved words.
