# Worked examples: types, keys and names

Adapted from the `schema-data-types`, `schema-primary-keys` and `schema-lowercase-identifiers` rules of `supabase-postgres-best-practices` (MIT). See `../SOURCES.md`.

Each entry has the rule, the reason, a wrong example, a right example and the impact. The tables of defaults and exceptions are in `schema-design.md`. Creating a table is a change: ask the person first on a database in use.

## Data types

Rule: pick the type that matches the meaning of the value.

Why: the right type stores less, compares faster and stops a class of bugs. A wrong one overflows, loses the time zone or rounds money.

Wrong:

```sql
create table app_user (
  id         int,            -- overflows at about 2.1 billion
  email      varchar(255),   -- a length limit nobody chose
  created_at timestamp,      -- no time zone: off-by-hours bugs
  is_active  varchar(5),     -- a string for a yes or no
  price      varchar(20)     -- a string for a number
);
```

Right:

```sql
create table app_user (
  id         bigint generated always as identity primary key,
  email      text not null,
  created_at timestamptz not null default now(),
  is_active  boolean not null default true,
  price      numeric(10,2)   -- exact; float would round binary fractions
);
```

Add `check (length(email) <= 254)` when a limit is real. For a set of fixed values, use `text` with a `check`, or a lookup table. Impact: high (the source estimates up to half the storage, and fewer bugs).

## Primary keys

Rule: use an identity column for ids that the database creates, and a time-ordered UUID when ids come from many places or must not be guessable.

Why: `serial` works but identity is the standard form. A random version 4 UUID inserts into random places of the index, which fragments it and spoils the cache. A UUID is 16 bytes against 8 for `bigint`, so the key width doubles with either kind of UUID.

Wrong:

```sql
create table app_user (
  id serial primary key                       -- works; identity is the standard way
);

create table customer_order (
  id uuid default gen_random_uuid() primary key   -- random: scattered inserts on a large table
);
```

Right:

```sql
create table app_user (
  id bigint generated always as identity primary key
);

-- ids created by many clients: a time-ordered UUID
create table customer_order (
  id uuid default uuidv7() primary key          -- PG18 and later
);
```

Before PG18, `uuidv7()` comes from an extension or from the application library that creates the id. An extension runs code inside the server: ask the person first and show the exact statement with the version (`SKILL.md`, rule 3). A ULID, which is also time ordered, serves the same purpose. Impact: high (index locality and less fragmentation).

## Lowercase names

Rule: use lowercase `snake_case`, unquoted, for every table, column and index.

Why: Postgres folds unquoted names to lower case. A name created in quotes with capitals must then be quoted in every query, tool and ORM, and any tool that forgets fails.

Wrong:

```sql
create table "Users" (
  "userId"    bigint primary key,
  "firstName" text
);

select "firstName" from "Users" where "userId" = 1;   -- works only with the quotes
select firstName from Users;
-- ERROR: relation "users" does not exist
```

Right:

```sql
create table app_user (
  user_id    bigint primary key,
  first_name text
);

select first_name from app_user where user_id = 1;
```

Mixed-case names usually come from an ORM that quotes camel case, from a migration from another database, or from a tool that quotes by default. Configure the tool for snake case. If you are stuck with the old names, a view can present the new ones while you move:

```sql
create view app_user as
select "userId" as user_id, "firstName" as first_name from "Users";
```

The reserved-word rule (`user`, `order`) and the pattern for index and constraint names are in `schema-design.md`, "Names". Impact: medium (fewer tool and ORM bugs).
