# Migrations: schema changes and backfills on a live Postgres

Adapted from `database-migrations` (affaan-m/ECC, MIT) and the schema-migration section of `deprecation-and-migration` (addyosmani/agent-skills, MIT), with lock facts, the not-null and constraint recipes and the batch driver written by us. The ORM and framework sections of the first source were left out. See `../SOURCES.md`.

The design view (order of steps, gates, interface changes) is in the `design-system-of-code` skill, `references/safe-change-over-time.md`. This file is the Postgres view: which statement takes which lock, and how to do each change without stopping the application.

## Principles

1. **Every change is a migration file** in the project's tool. Do not alter a shared database by hand: nothing records it and the next environment will differ.
2. **Migrations are immutable once applied anywhere shared.** Fix a mistake with a new migration.
3. **Schema and data are separate migrations.** A schema change is short and takes locks. A data change is long and must be repeatable. Mixing them makes both riskier.
4. **Test on production-sized data.** A change that takes a second on 100 rows may hold a lock for minutes on 10 million. Use a restored copy.
5. **Expand, migrate, contract** for anything that renames, retypes or drops. Old and new code must both work at every step.
6. **Write the way back and run it** on a copy. In production, if the reverse would destroy data written since the change (dropping a new column that now holds data), move forward with a new migration instead of reversing.

## Safety rules for the agent

- Write migration files. Do not apply them to a shared or production database unless the person asked, and then tell them exactly what you ran.
- Rehearse on a throwaway database restored from a backup.
- Show the person the lock each statement takes (table below) and the `lock_timeout` you set.
- Do not print a connection string: it holds a password.
- The ask-first list is the one in `SKILL.md`, "Rules for running SQL against a database", rule 3. It is the only list; this file does not repeat it. Every statement below that falls under it carries the words "ask first". For migrations it covers in particular any statement that changes data, drops anything, creates an extension, runs `analyze` or `vacuum`, or takes a strong lock on a table that is in use.

## Locks: what each statement takes

| Statement | Lock | Notes |
|---|---|---|
| `add column` without default, or with a constant default | `access exclusive`, held briefly | No table rewrite without a default. With a constant default, PG11 and later do not rewrite either (older versions do). Still waits for open transactions on the table. |
| `add column` with a volatile default (`clock_timestamp()`, `gen_random_uuid()`) | `access exclusive` for the whole rewrite | Add the column without a default, then backfill, then set the default |
| `add column ... not null` with no default on a populated table | Fails with `not_null_violation` (23502) | See the recipe "Set not null on an existing column" |
| `alter column type` | `access exclusive`, usually a full rewrite | Some changes need no rewrite (for example widening `varchar(n)`, or `varchar` to `text`). Otherwise use expand and contract. |
| `alter column set not null` | `access exclusive`, scans the table | Avoid the scan with the recipe "Set not null on an existing column" |
| `add constraint ... check` | `access exclusive` (blocks reads too), and a full scan to validate unless `not valid` | Use `not valid` (the lock is then brief), then `validate constraint` |
| `add constraint ... foreign key` | `share row exclusive` on both tables (blocks writes on both), and a scan to validate unless `not valid` | Use `not valid`, then `validate constraint` |
| `validate constraint` | `share update exclusive` | Reads and writes continue |
| `create index` | `share`: blocks writes for the whole build | Use `concurrently` |
| `create index concurrently` | `share update exclusive` | Cannot run in a transaction block. Takes about twice as long. Leaves an invalid index if it fails. |
| `drop index` | `access exclusive` | Use `drop index concurrently` |
| `alter table ... rename ...` | `access exclusive`, brief | Breaks old code. Use expand and contract. |
| `drop column` | `access exclusive`, brief (metadata only) | The space is reclaimed later. Remove all code references first. |
| `vacuum full`, `cluster` | `access exclusive` on the table for a long time | Avoid on live tables |
| `reindex` (plain) | `share` on the table (blocks writes) and `access exclusive` on the index, for the whole rebuild | Use `reindex ... concurrently` |

Ask the person first before running any statement of this table on a database that is in use. That includes the `concurrently` and `validate` forms: they take weaker locks, but they still change the database.

Avoiding a rewrite does not avoid the lock. `access exclusive` conflicts with everything, including plain `select`. Worse, while your statement waits for the lock, every later query on that table queues behind it. A migration that waits behind one long-running transaction can freeze the application.

### Always bound the wait

```sql
set lock_timeout = '3s';        -- give up if the lock is not available quickly
set statement_timeout = '60s';  -- cap run time of one statement (raise for known long steps)
```

Put these at the top of each migration (inside the transaction use `set local`). If the statement times out, retry later or at a quieter time. A migration that fails fast is better than one that stalls production.

## Recipes

### Add a column

```sql
-- ask first: access exclusive, brief
alter table app_user add column avatar_url text;
-- ask first: access exclusive, brief; a constant default does not rewrite the table on PG11 and later
alter table app_user add column is_active boolean not null default true;
```

If the column needs a volatile default, add it plain, backfill in batches, then `alter column ... set default`.

### Set not null on an existing column, without a long lock

This is the one recipe for a required column on a table that already has rows, whether the column is new or old. In order: add it nullable (new columns only), backfill in batches ("Backfill in batches" below), add a `not valid` check, validate it, set `not null`, drop the check.

```sql
-- ask first (every statement in this recipe): steps 0, 1, 3 and 4 take access exclusive, brief; step 2 takes share update exclusive
-- 0. New column only: add it nullable, then backfill every row in batches (a separate data migration)
--    alter table app_user add column email text;
-- 1. A check that Postgres can validate without blocking writes
alter table app_user add constraint app_user_email_not_null
  check (email is not null) not valid;
-- 2. Validate (scans the table, but reads and writes continue)
alter table app_user validate constraint app_user_email_not_null;
-- 3. PG12 and later use the validated check to skip the scan
alter table app_user alter column email set not null;
-- 4. The check is now redundant
alter table app_user drop constraint app_user_email_not_null;
```

### Add a foreign key or check on a big table

```sql
-- ask first: share row exclusive on both tables, brief with not valid
alter table customer_order
  add constraint customer_order_customer_fk
  foreign key (customer_id) references customer (customer_id) not valid;
alter table customer_order validate constraint customer_order_customer_fk;
```

Index the referencing column (`concurrently`).

### Add an index without blocking writes

```sql
-- ask first: share update exclusive, long build; in its own migration, outside a transaction
create index concurrently if not exists customer_order_customer_id_idx
  on customer_order (customer_id);
```

After it finishes check `indisvalid` (`indexes.md`). If a failed attempt left an invalid index, drop it before retrying (ask the person first; use `drop index concurrently`): `if not exists` silently skips when an invalid index of that name exists.

Many tools wrap each file in a transaction, and `create index concurrently` fails inside one ("cannot run inside a transaction block"). Put it in a file by itself and use the tool's option for "no transaction" (or an equivalent). Do not put it in the same file as an `alter table`. Check how your tool batches statements before you rely on it.

For a unique constraint or primary key on a big table, build the unique index concurrently first, then attach it:

```sql
-- ask first: both statements change the table; the second takes access exclusive, brief
create unique index concurrently customer_email_key on customer (email);
alter table customer add constraint customer_email_unique unique using index customer_email_key;
```

### Add a constraint repeatably

`add constraint if not exists` is not valid syntax. If a script must be rerunnable, check the catalogue first:

```sql
-- ask first: the statement inside takes access exclusive, brief
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'profile_customer_id_key'
      and conrelid = 'public.profile'::regclass
  ) then
    alter table public.profile add constraint profile_customer_id_key unique (customer_id);
  end if;
end $$;
```

Prefer a migration that runs exactly once, and keep this for scripts that must be safe to run twice. List constraints with `select conname, contype, pg_get_constraintdef(oid) from pg_constraint where conrelid = 'public.profile'::regclass;` (`p` primary key, `f` foreign key, `u` unique, `c` check).

### Rename a column, zero downtime

Use expand, migrate, contract. Keep the old column authoritative until readers move.

```sql
-- 1. Expand (migration 1; ask first: access exclusive, brief)
alter table app_user add column display_name text;

-- 2. Deploy application v2: reads username, writes BOTH columns in the same statement.
--    Cover every insert and update path: jobs, imports, admin tools, scripts.
--    Wait until old-only writers and their open transactions are gone.

-- 3. Backfill (separate data migration, committed batches; see below)

-- 4. Verify parity, with dual writes still running. The count must be zero.
select count(*) as mismatched_rows from app_user
where display_name is distinct from username;

-- 5. Deploy v3: reads display_name, still writes both. Keep this for the rollback window.

-- 6. After the window: stop backfill workers; move constraints and indexes to the new
--    column; deploy v4 using only display_name; wait for old-column users to drain.

-- 7. Contract (its own later migration; ask first: it drops data and cannot be undone without a backup)
alter table app_user drop column username;
```

Why the order matters: if the backfill finishes while an old-only writer still runs, that writer leaves values the backfill never sees. A retry that only fills rows where the new column is null cannot repair a stale non-null value. Use `is distinct from`, which repairs stale values and treats a pair of nulls as equal. Copy the value in the same `update` (`set display_name = username`). Never read the old value into the application and write it back later: that writes a stale snapshot.

Once only new-column writes exist, the old column may be stale. Do not restart the backfill, or send readers back to the old column, without a reconciliation plan. The timeline describes deployment gates, not elapsed time or lock-free DDL.

### Change a column's type

Treat it as a rename: add a new column of the new type, dual write, backfill in batches (with a cast), verify, move readers, drop the old one. A direct `alter column type` rewrites the table under `access exclusive` unless the change needs no rewrite.

### Drop a column or a table

1. Remove every reference in code, queries, views, reports and jobs. Deploy.
2. Measure that nothing reads it (statement statistics, logs).
3. Drop in its own, later migration, and ask the person first. A drop cannot be undone without a backup.

Check for views, multi-column constraints and indexes that depend on the column before you drop it: the drop fails, or with `cascade` silently removes them. Do not add `cascade` without reading what it will remove, because it drops dependent objects silently.

### Add a value to an enum type

`alter type ... add value` can run in a transaction on PG12 and later, but the new value cannot be used until that transaction commits. Prefer `text` with a `check` for values that change (see `schema-design.md`).

### Changing a function

`create or replace function` with a different argument list creates a second function (an overload) and does not replace the old one. Drop the old signature if you do not want both (ask the person first: callers of the old signature break).

## Backfill in batches

One `update` across millions of rows holds locks for its whole run, writes a huge amount of WAL, and bloats the table. Instead, drive batches by key range from a script or the application, each in its own short transaction:

```sql
-- One batch (ask first: it changes data). The bounds come from the driver: min and max ids of the table, stepped.
begin;
set local lock_timeout = '2s';
update app_user
set display_name = username
where id > $1 and id <= $2
  and display_name is distinct from username;
commit;
```

Driver rules:

- Step the key range (for example 5,000 to 10,000 rows) and sleep between batches. Watch replication lag and dead tuples, and slow down when they rise.
- Commit each batch. Record the last committed bound so a failure resumes there.
- Make each batch repeatable: a rerun changes zero rows.
- Choose bounds for the real key space, including zero or negative ids if they exist.
- Keep the isolation level at read committed. Concurrent updates serialise on the row and Postgres rechecks the predicate afterwards.
- Do not drive batches with `where new_col is null limit n` when null is a valid result: rows that stay null are picked again forever. A `do` block that calls `commit` in a loop works (PG11 and later, outside an outer transaction) but hides progress.
- Run a large backfill off peak, and not during a deploy.

## Self-checking rehearsal on a temporary table

The behaviours above can be checked on any server with a temporary table, with no risk to real data. This short script (adapted from a longer one in the first source) checks that a constant default does not rewrite the table and that a volatile one does:

```sql
-- psql -X -v ON_ERROR_STOP=1 -f check.sql   (do not use --single-transaction)
create temp table demo (id integer);
insert into demo values (1), (2);
begin;
do $$
declare original oid := pg_relation_filenode('demo');
begin
  alter table demo add column is_active boolean not null default true;
  if pg_relation_filenode('demo') <> original then
    raise exception 'constant default unexpectedly rewrote the table';
  end if;
  alter table demo add column sampled_at timestamptz default clock_timestamp();
  if pg_relation_filenode('demo') = original then
    raise exception 'volatile default was expected to rewrite the table';
  end if;
  raise notice 'PASS';
end $$;
rollback;
drop table demo;
```

Running it is a write to the database session only, and it creates and drops a temporary table. Do it on a rehearsal database, and ask the person first before running it on any server that is in use.

## Anti-patterns

| Anti-pattern | Why it fails | Instead |
|---|---|---|
| Manual SQL on production | No audit trail, cannot repeat | A migration file |
| Editing a migration that already ran | Environments drift | A new migration |
| `not null` column with no default on a populated table | Fails on existing rows | The recipe "Set not null on an existing column" |
| Plain `create index` on a big table | Blocks writes | `create index concurrently` |
| Schema and data in one migration | Long transactions, hard to reverse | Two migrations |
| Dropping a column before removing the code | The application errors | Remove the code, deploy, then drop |
| No `lock_timeout` | The migration queues and freezes the table | Set it, retry |
| A migration with no tested way back | A deploy you cannot reverse | Write and run the reverse on a copy |

## Checks

- [ ] The change is in a migration file and ran on a restored copy of realistic size.
- [ ] `lock_timeout` is set; each statement's lock was looked up.
- [ ] Indexes are `concurrently` in their own file; constraints use `not valid` then `validate`.
- [ ] Schema and data are separate migrations; backfills are batched and repeatable.
- [ ] Renames, retypes and drops follow expand, migrate, contract, with the drop in a later release.
- [ ] A way back was written and run, or the reason it cannot be reversed is stated.
- [ ] After the change, no invalid index remains.
