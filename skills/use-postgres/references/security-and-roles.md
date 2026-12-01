# Security: roles, privileges, row-level security

Merged from `security-privileges`, `security-rls-basics` and `security-rls-performance` of `supabase-postgres-best-practices` (MIT) and the general Postgres items in the security checklist of the `supabase` skill (supabase/agent-skills, MIT). Everything specific to one hosted platform was left out, and policies are written against a plain session setting. The role design, the test method and the notes on `force` are ours. See `../SOURCES.md`.

Security of application code (injection, secrets, dependencies) is in `secure-code`. This file covers what the database itself should enforce.

## Least privilege

The application connects as a role that can do only what it must. Not the owner of the tables, and never a superuser. A flaw in the application then cannot drop tables or read what the role cannot see.

```sql
-- Ask the person first before running any statement of this block: roles, grants and revokes change who can
-- read and write what, and a revoke from public can break an application that is running. Undo a grant with the
-- matching revoke, and a revoke with the matching grant: write both down before you run either.
-- Roles that cannot log in, holding sets of privileges
create role app_readonly nologin;
grant usage on schema public to app_readonly;
grant select on public.product, public.category to app_readonly;

create role app_writer nologin;
grant usage on schema public to app_writer;
grant select, insert, update on public.customer_order to app_writer;
grant usage on sequence customer_order_order_id_seq to app_writer;   -- no delete

-- The login role gets the privileges by membership
create role app_user login;                -- set the password through the secret store, not in a script
grant app_writer to app_user;

-- Remove the default open access
revoke all on schema public from public;
revoke all on all tables in schema public from public;
```

Notes:

- Do not type or print a password in a statement you show. Create the login role with a password that comes from the secret store, and set it in a way that does not echo (the client's `\password`, or an environment variable that the tool reads).
- On PG15 and later, `public` no longer grants `create` on the `public` schema to everyone. On older versions revoke it yourself: `revoke create on schema public from public;`.
- Grant on specific tables. Do not `grant all privileges on all tables`. Use `alter default privileges` so that new tables get the grants you want and nothing more.
- Separate roles by purpose: the application, migrations (owner of objects), read-only reporting, backups (read access, plus replication where needed).
- Review: `select grantee, privilege_type, table_name from information_schema.role_table_grants where table_schema = 'public';` (read-only).

## Row-level security (RLS)

RLS enforces row access in the database, so a missing filter in the application does not expose everyone's data.

```sql
-- ask first: enabling row-level security changes what every non-owner role sees, at once
alter table customer_order enable row level security;
alter table customer_order force row level security;   -- apply it to the table owner as well

create policy customer_order_owner on customer_order
  for all
  using (customer_id = nullif(current_setting('app.customer_id', true), '')::bigint)
  with check (customer_id = nullif(current_setting('app.customer_id', true), '')::bigint);
```

The application sets who the caller is at the start of each transaction, so it works with a pooler:

```sql
begin;
select set_config('app.customer_id', '123', true);   -- true = local to this transaction
select * from customer_order;                        -- only this customer's rows
commit;
```

Use `set local` or `set_config(..., true)`, not a session-level `set`: with a transaction-mode pool the next client could inherit it (see `connections.md`). If the setting is missing, `current_setting('app.customer_id')` raises an error. With the second argument `true` it returns null instead. After a transaction-local setting ends on a connection that used it before, it can return an empty string, which fails the cast to a number. `nullif(..., '')` handles both, and the policy then matches no rows: that is the safe failure.

### Who bypasses RLS

- Superusers and roles with `bypassrls`.
- The table owner, unless you `force row level security`.
- Views, unless declared `with (security_invoker = true)` (PG15 and later). A plain view runs with the view owner's rights, so it can expose rows the caller could not read directly. On older versions revoke access to the view from the application role, or place it in a schema the role cannot use.
- `security definer` functions run as their owner, so they bypass RLS when that owner is a superuser, has `bypassrls`, or owns the table without `force row level security`.

### Policy rules

- A policy that only checks the role, such as `to app_user using (true)`, is authentication without authorisation: any signed-in user can read every row. Add an ownership or tenant predicate in `using`.
- For `update`, supply both `using` (which rows may be touched) and `with check` (what the row may become). Without `with check`, a caller can change a row's owner to someone else.
- An `update` first reads the row, so it also needs a `select` policy that lets the caller see it. Without one, updates silently change zero rows: no error, no change.
- Keep one policy per command and role where you can, and name them for what they allow.
- Index every column the policies filter on, for example `customer_order (customer_id)`.

### Performance of policies

A function in a policy can run once per row. Wrapping it in a scalar subquery makes the planner evaluate it once and reuse the result:

```sql
-- called per row
create policy p on customer_order using (customer_id = app_current_customer());
-- evaluated once
create policy p on customer_order using (customer_id = (select app_current_customer()));
```

Use the same form for `current_setting(...)`: `(select nullif(current_setting('app.customer_id', true), '')::bigint)`.

### Security definer functions

A function declared `security definer` runs with its owner's privileges, and so bypasses RLS on the tables where the owner bypasses it (see "Who bypasses RLS"). That makes it useful for an internal lookup and dangerous if misused.

- Never add `security definer` just to clear a permission error. It removes access control and does not fix the cause. Prefer `security invoker` (the default).
- Postgres grants `execute` on new functions to `public`, so a `security definer` function is callable by every role unless you revoke it. Put such functions in a schema of their own, revoke `execute` from `public`, and grant it only to the roles that need it. If a policy calls the function, the querying role also needs `usage` on that schema, or every query on the table fails with "permission denied for schema": grant that `usage` and nothing more on the schema. A schema that application roles cannot use at all is possible only for functions that are called from other `security definer` functions, not from policies.
- Always `set search_path = ''` (or a fixed, schema-qualified path) in the function definition, and schema-qualify every object in the body. Otherwise a caller can plant an object with the same name earlier in the search path.
- Check the caller's identity inside the body when the result depends on it.
- A function used in a policy runs with the privileges of the querying role, which needs `execute` on it. After you revoke and grant, test a `select` as the application role on a table whose policy calls the function. A "permission denied for function" means a grant is missing.

```sql
-- ask first: this creates a function that runs with its owner's rights, and changes who can call it
create function private.is_team_member(p_team_id bigint)
returns boolean
language sql
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.team_member
    where team_id = p_team_id
      and user_id = (select nullif(current_setting('app.user_id', true), '')::bigint)
  );
$$;
revoke execute on function private.is_team_member(bigint) from public;
grant  execute on function private.is_team_member(bigint) to app_user;
grant  usage   on schema private to app_user;   -- needed because a policy calls the function
```

## Test the policies as the application role

A policy you tested as the owner or a superuser tests nothing, since they bypass it. Test as the role the application uses, in a transaction you roll back:

```sql
begin;
set local role app_user;
select set_config('app.customer_id', '1', true);
select count(*) from customer_order;                       -- expect only customer 1's rows
select set_config('app.customer_id', '2', true);
select count(*) from customer_order where customer_id = 1; -- expect 0
rollback;
```

Include the cases: no setting at all, a wrong tenant, an update that tries to change the owner column, and an insert for another tenant.

## Other points

- Encrypt connections (`sslmode=verify-full` from the client). Limit who can connect in `pg_hba.conf`, and do not listen on all interfaces unless you must. Changing server settings needs a yes.
- Keep credentials in the secret store. Rotate them, and revoke a role when its user leaves.
- Hash passwords in the application with a memory-hard algorithm (argon2id), not in SQL.
- Audit logging with `pgaudit` is an extension: ask first.

## Checks

- [ ] The application role is not an owner or superuser; `public` access is revoked.
- [ ] Grants are specific. Default privileges are set.
- [ ] Every RLS table has `enable` and (if the owner connects) `force`.
- [ ] Policies include an ownership predicate and, for updates, `with check`.
- [ ] Views over RLS tables use `security_invoker`, or are not exposed.
- [ ] Every `security definer` function sets `search_path`, is revoked from `public`, and has a reason.
- [ ] Policies were tested as the application role, including the "no setting" case.
- [ ] No password appears in a statement, log or message.
