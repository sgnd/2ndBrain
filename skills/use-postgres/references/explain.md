# Reading a query plan

Built on the `monitor-explain-analyze` rule of `supabase-postgres-best-practices` (MIT), extended by us. See `../SOURCES.md`.

A plan shows how Postgres will run, or did run, a statement. Show the plan before you propose an index to speed up a query, or a rewrite. Without it you are guessing. (An index on a foreign key column or behind a unique constraint follows from the schema and needs no plan; see `SKILL.md`, rule 4.)

## Safety first

| Form | What it does | Rule |
|---|---|---|
| `explain <statement>` | Plans only. Does not run the statement. | Safe on any statement. Start here. |
| `explain (analyze, buffers) <select>` | Runs the statement and reports real timings and buffer use. | On a busy production database ask first: the query really runs. Add `set statement_timeout` for the session. |
| `explain (analyze) <insert, update, delete>` | Runs the write. | Only inside `begin; ... rollback;`, only with the person's yes, never on production without a plan for locks and triggers. A rollback does not undo side effects outside the database. |

For a parameterised statement, use realistic values. A plan for `where status = 'cancelled'` (rare) differs from one for `'paid'` (common). To see the generic plan of a prepared statement, use `explain (generic_plan) <statement with $1>` on PG16 and later.

## Reading it

```text
Seq Scan on orders  (cost=0.00..25000.00 rows=50 width=100)
                    (actual time=0.015..450.123 rows=50 loops=1)
  Filter: ((customer_id = 123) AND (status = 'pending'::text))
  Rows Removed by Filter: 999950
  Buffers: shared hit=5000 read=15000
Planning Time: 0.150 ms
Execution Time: 450.500 ms
```

- `cost=a..b` is the planner's estimate: `a` is the cost to the first row, `b` the total. The unit is arbitrary. Compare plans of one query, not different queries.
- `rows=` before `actual` is the estimate. `rows=` in the `actual` part is real. A large gap (ten times or more) means bad statistics or correlated columns. Run `analyze` (ask first) or create extended statistics.
- `loops=` multiplies. In a nested loop, the inner node's time and rows are per loop.
- `Rows Removed by Filter` high means the scan reads many rows it throws away. An index on the filtered columns may help.
- `Buffers: shared hit` came from memory, `read` from disk or the operating system cache. A large `read` means a cold cache or a table larger than memory.
- `Planning Time` large on a simple query suggests many partitions, many indexes or complex views.

## What to look for

| Symptom in the plan | Likely cause | Next step |
|---|---|---|
| `Seq Scan` on a large table with a selective filter | No usable index | Check `indexes.md`; propose an index from the filter and sort columns |
| `Seq Scan` on a small table | Fine. The planner is right: a scan beats an index for a few pages. | Leave it |
| `Index Scan` but many heap fetches, slow | Index not selective, or not covering | Composite or covering index; check the visibility map (a `vacuum` fixes it: ask the person first) |
| `Rows Removed by Filter` very large with an index scan | The index covers only part of the predicate | Composite index with the equality columns first |
| `Sort Method: external merge  Disk` | `work_mem` too small for this sort | Raise `work_mem` for this session only, or add an index that gives the order |
| `Nested Loop` with a high `loops` count and slow inner scan | Missing index on the join column, or a bad row estimate | Index the join column; check estimates |
| `Hash Join` spilling (`Batches: >1`) | `work_mem` too small for the hash | Same as the sort case |
| Estimated rows far from actual | Stale or too coarse statistics, correlated columns | `analyze`; `create statistics`; raise the statistics target on skewed columns (each is a change to the database: ask the person first) |
| `Bitmap Heap Scan` with `Recheck Cond` and lossy blocks | `work_mem` small | Same |
| `Filter` using a function on the column | Non-searchable predicate | Rewrite the predicate or add an expression index |
| Parallel nodes with little gain | Small table, or contended workers | Usually leave alone |

## Method

1. Plain `explain` the statement. Read the top node and the most expensive child.
2. If the plan is a plausible candidate for a change, ask before `analyze`, then compare estimated and actual rows.
3. Form one hypothesis: for example, "the filter on `customer_id` has no index".
4. Make one change (in a copy or a rehearsal database where you can), run `explain` again, and show both plans side by side.
5. Check that the index is used (`Index Scan using ...`), that the time fell, and that other queries did not get worse (write cost, other plans).
6. Record the before and after in the change description.

## Planner settings worth knowing

- `random_page_cost`: the default of 4.0 assumes spinning disks. On solid-state storage 1.1 is common, which makes index scans more attractive.
- `effective_cache_size`: a hint, not an allocation. About 50 to 75% of memory.
- Statistics (ask the person first; each statement changes the table's settings or its stored statistics and takes a lock): `alter table t alter column c set statistics 500;` (the maximum is 10000) for skewed columns, then `analyze`. `create statistics s (dependencies, ndistinct, mcv) on a, b from t;` then `analyze` for correlated columns.
- Change these per session or per table first, globally last, and ask before changing server settings.

## Checks

- [ ] The plan was shown, from the right statement with realistic parameters.
- [ ] No `analyze` ran on a write outside a rolled-back transaction.
- [ ] Estimates were compared with actuals when `analyze` ran.
- [ ] The proposal names the node it fixes.
- [ ] A before and after plan is attached for any index or rewrite.
