# API and interface design

Adapted from the `api-and-interface-design` skill of addyosmani/agent-skills (MIT), including its section on idempotency keys. Examples were rewritten to be language-neutral and the idempotency claim uses SQL. See `../SOURCES.md`.

Design interfaces that are stable, documented and hard to misuse. Make the right thing easy and the wrong thing hard. This applies to HTTP and RPC APIs, library surfaces, events, component props and any place where one piece of code talks to another.

## Principles

### Hyrum's law

With enough users of an interface, every observable behaviour will be depended on by somebody, whatever the contract says. Error message text, field order, timing and undocumented quirks all become de facto contract.

- Be intentional about what you expose. Each observable behaviour is a possible commitment.
- Do not leak implementation details. If callers can see it, they will rely on it.
- Plan for change at design time. See `safe-change-over-time.md`.
- Contract tests are not enough. A change they pass can still break a caller who relied on something undocumented.

### The one-version rule

Avoid forcing consumers to choose between several versions of the same interface. Diamond dependencies appear when different consumers need different versions of one thing. Design for a world where one version exists at a time: extend, do not fork. Where a break cannot be avoided, run two versions side by side only for a bounded, owned, dated window (see `safe-change-over-time.md`).

### 1. Contract first

Write the interface before the implementation. The contract is the spec. For each operation, one sentence on what it does, what it returns, and what it does when it fails:

```
create_task(input)        -> Task              creates; returns the stored task with server-set fields
list_tasks(filter, page)  -> Page<Task>        returns one page of matching tasks, stable order
get_task(id)              -> Task | NotFound
update_task(id, patch)    -> Task              partial: only the fields present in patch change
delete_task(id)           -> ok                idempotent: succeeds if already deleted
```

### 2. One error strategy

Pick one and use it everywhere. For an HTTP API, one error body:

```
{ "error": { "code": "VALIDATION_ERROR", "message": "Email is required", "details": {...} } }
```

`code` is stable and machine-readable. `message` is for humans and may change. `details` is optional context. Map status codes the same way each time:

| Status | Meaning |
|---|---|
| 400 | The request is malformed |
| 401 | Not authenticated |
| 403 | Authenticated but not allowed |
| 404 | The resource does not exist (or you may not know that it does) |
| 409 | Conflict: duplicate, version mismatch, in-flight duplicate |
| 422 | Well formed but semantically invalid |
| 5xx | Server fault. Never expose internal details. |

Do not mix styles. If some operations raise, others return null and others return `{ error }`, callers cannot predict anything.

### 3. Validate at the edges

Trust internal code. Validate where outside data enters:

- request handlers (user input);
- form and command-line handlers;
- parsing of responses from third-party services, which you always treat as untrusted: validate shape and content before using them for any decision, rendering or logic, because a faulty or hostile service can return the wrong types or instruction-like text;
- loading of configuration and environment.

Do not validate between your own functions that share a type contract, in helpers called by already-validated code, or on data that just came from your own database when no other writer exists. Where older versions of the code, other services or manual edits also write those rows, validate what you read.

### 4. Prefer addition to modification

Extend an interface without breaking existing callers.

- Good: add an optional field, a new operation, a new enum value that old callers can ignore.
- Bad: change a field's type, remove a field, change what an existing value means, tighten validation on an old field.

Consumers of an enum must be told to tolerate unknown values before you add one.

### 5. Predictable naming

Follow the style the surface already uses. If it has none, choose once and write it down. Do not mix `camelCase` and `snake_case` in one surface.

| Pattern | Rule |
|---|---|
| Resource paths | Plural nouns, no verbs: `/tasks`, not `/createTask` |
| Query parameters | One case style |
| Response fields | The same case style as query parameters |
| Booleans | Read as a question: `is_complete`, `has_attachments`, `can_edit` |
| Enum values | One style, stable spelling |
| Time | One format, with zone (RFC 3339), stored in UTC |
| Money | Integer minor units plus currency code, or a decimal string. Never a float. |

## Interfaces over HTTP

### Resources

```
GET    /tasks              list (filters and paging in the query)
POST   /tasks              create
GET    /tasks/{id}         read one
PATCH  /tasks/{id}         partial update
DELETE /tasks/{id}         delete

GET    /tasks/{id}/comments   sub-resource list
POST   /tasks/{id}/comments   add a comment
```

PUT replaces the whole object and so needs the whole object each time. PATCH is what clients usually want.

### Pagination

Paginate every list from the start. A list without a limit is a bug that appears when someone has 10,000 items.

- Small bounded lists that people page through by number: page and page size are acceptable.
- Large or fast-changing lists: cursor (keyset) pagination. Return an opaque cursor. It stays correct when rows are inserted and does not slow down on deep pages. For the SQL, see the `use-postgres` skill.

```
GET /tasks?page_size=20&cursor=eyJ...
{ "data": [...], "next_cursor": "eyJ..." }
```

### Filtering and sorting

Filters are query parameters (`?status=in_progress&assignee=u123&created_after=2025-01-01`). Sorting has a documented default and a stable tiebreaker (usually the id), otherwise pages overlap or skip rows.

### Partial updates

Accept partial objects. Only the fields present change. Define how to clear a field (an explicit null) so "absent" and "set to nothing" differ.

## Type patterns (any typed language)

- **Variants as tagged unions.** Make each state explicit and carry only the data that state has: `pending`; `in_progress(assignee, started_at)`; `completed(completed_at, completed_by)`; `cancelled(reason, cancelled_at)`. Consumers then handle each case, and the compiler can check it.
- **Separate input from output.** Input is what the caller provides. Output includes server-set fields (id, timestamps, creator). Do not reuse one type for both.
- **Distinct id types.** Use separate types for `TaskId` and `UserId` so one cannot be passed for the other.

## Honouring an idempotency key

Accepting an idempotency key is the contract. Honouring it is the implementation, and the implementation is where money is lost. A key the server accepts but handles carelessly is worse than none, because the client now believes a retry is safe.

Retries happen: clients time out, proxies repeat requests, queues redeliver. Any operation with an effect that must not run twice needs this.

### Derive the key from the intent, not the attempt

The key must be the same across retries of one intent and different across different intents.

```
new random id per attempt          wrong: every retry is a new charge
user_id + amount                   wrong: two legitimate charges of the same amount collapse into one
order_id + current timestamp       wrong: a timestamp is a random id in disguise

key sent by the client, reused on retry          right
"charge:v1:" + order_id                          right: derived from an immutable id
```

The key comes from the client or from the event that started the work. It never comes from the layer that does the retrying.

### Claim it atomically

A check followed by an act is a race. Two concurrent retries both read "not seen" and both charge.

```
wrong:   if not exists(key): charge(); insert(key)
right:   let the unique constraint pick the winner
```

In SQL, the unique constraint is the mechanism:

```sql
create table idempotency_key (
  key          text primary key,
  request_hash text not null,
  state        text not null check (state in ('in_progress', 'succeeded', 'failed')),
  response     jsonb,
  created_at   timestamptz not null default now(),
  expires_at   timestamptz not null
);

-- Claim. One row returned: you own the claim. No row returned: someone else has it.
insert into idempotency_key (key, request_hash, state, expires_at)
values ($1, $2, 'in_progress', now() + interval '14 days')
on conflict (key) do nothing
returning key;
```

If no row came back, read the existing row and decide (see below). A row can be stuck in `in_progress` because the first attempt crashed: give the claim an expiry (`expires_at` above, or a short lease for the in-progress state), and when a claim is past its lease, ask the remote side with the key before any retry (see "Three outcomes, not two"); never simply overwrite it. After the effect, update the row to `succeeded` with the stored response. A store that cannot enforce uniqueness in one operation cannot back this.

### Guard the payload

The same key with a different body is a client bug. It must fail loudly, not return the first response to a different request.

```
if existing.request_hash != hash(request.body):
    respond 422 { code: "IDEMPOTENCY_KEY_REUSED",
                  message: "Idempotency key reused with a different payload" }
```

### Decide what an in-flight duplicate gets

The first request is still running when the second arrives. That is the usual case in a retry storm. Choose on purpose:

| Strategy | Response | Use when |
|---|---|---|
| Reject | 409 Conflict | The client can retry later. Simplest and safest. |
| Wait | Block for the result, with a bound | The caller needs the result synchronously |
| Return pending | 202 with a status URL | The effect is long-running |

Never let the second caller through because the first "seems stuck". A stalled attempt whose fate is unknown is exactly when a duplicate costs most.

### Three outcomes, not two

Every call to a remote effect has three outcomes: success, failure and unknown. A timeout tells you nothing about whether the effect happened. Record the intent before you call out, so a crash between the call and the reply leaves evidence that something must be resolved later, rather than a silent retry of a charge. Resolve unknown outcomes by asking the remote side (a lookup by your key), not by repeating the call.

### Set retention from the longest retry path

Keys must outlive every path that can redeliver the same intent: a dead-letter queue replayed a week later, a provider dispute window, a manual replay. A 24-hour key lifetime behind a 7-day dead-letter queue is a duplicate waiting to happen. Set the lifetime from the longest chain, not from disk cost.

### Queues do not give you exactly-once

No queue does across a consumer crash: the broker's acknowledgement and your side effect are not in one transaction. Design for at-least-once delivery and make processing idempotent. A common pattern is to record the message id in the same transaction as the effect, with a unique constraint.

## Common rationalisations

| Rationalisation | Reality |
|---|---|
| "We will document the API later" | The types are the documentation. Write them first. |
| "We do not need pagination yet" | You will when someone has 100 items. Add it now. |
| "PATCH is complicated, use PUT" | PUT needs the whole object every time. Clients want PATCH. |
| "We will version when we need to" | Breaking changes with no plan break consumers. Design for extension now. |
| "Nobody uses that undocumented behaviour" | If it is observable, somebody does. |
| "We can maintain two versions" | Two versions double the cost and create diamond dependencies. Bound the window. |
| "Internal APIs need no contract" | Internal consumers are still consumers. A contract allows parallel work. |
| "Accepting the header is enough" | The header is the contract. Storing the key against the result is the implementation. |
| "Our queue is exactly-once" | It is not, across a consumer crash. |
| "Duplicates are rare" | They are correlated. Retries spike exactly when a dependency is degraded. |

## Red flags

- Endpoints that return different shapes depending on conditions.
- Different error formats across endpoints.
- Validation scattered through internal code instead of at the edge.
- A breaking change to an existing field (type change, removal).
- A list endpoint without pagination.
- Verbs in resource paths.
- Third-party responses used without validation.
- A `select` for an idempotency key followed by an `insert`. That is a race, not a guard.
- A key derived from a random id, a timestamp or anything regenerated per attempt.
- The same key accepted with a different body and the first response silently replayed.
- A key lifetime shorter than the longest path that can redeliver.

## Checks after designing an API

- [ ] Every operation has typed input and output and a one-sentence contract.
- [ ] All errors use one shape.
- [ ] Validation happens at the edges only.
- [ ] Every list is paginated, with a stable order.
- [ ] New fields are additive and optional.
- [ ] Naming is consistent across the whole surface.
- [ ] The types or API description are committed with the implementation.
- [ ] Every state-changing operation honours an idempotency key or is documented as unsafe to retry.
- [ ] The key is claimed in one atomic step guarded by a unique constraint.
- [ ] A reused key with a different payload fails loudly.
- [ ] The in-flight duplicate response (409, wait or 202) is a deliberate choice.
- [ ] Key lifetime outlives the longest retry path, including dead-letter replay.
