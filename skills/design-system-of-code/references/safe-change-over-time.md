# Changing a schema or an interface safely over time

The expand, migrate, contract pattern comes from the database section of `deprecation-and-migration` in addyosmani/agent-skills (MIT) and from the zero-downtime rename in `database-migrations` of affaan-m/ECC (MIT). The interface-level rules and the gates are our own. See `../SOURCES.md`.

Postgres lock behaviour, exact statements and batch backfill code are in the `use-postgres` skill, `references/migrations.md`. This file is the design level: what order to do things in, and when you may move on.

## Why not change in place

Stored data is the one thing you cannot roll back by reverting a deploy. And during any rollout there is a window where old and new code run at once. If you rename a column in the same release that starts using the new name, one of the two versions is asking for a column that does not exist.

The same holds for any interface with consumers that do not upgrade at the same instant: a function in a library other teams use, an HTTP field, an event, a file format, a configuration key. Code that only your own team consumes and can change in one commit is the exception (see "The same pattern for interfaces").

The rule: do not change a shape in place where stored data or outside consumers exist, because one side of the rollout will ask for the old shape. Add the new one beside the old, move users over in steps, and remove the old one last, alone, later.

```
EXPAND ---------------> MIGRATE ---------------> CONTRACT
add the new shape,      write both, backfill     when nothing reads the old
beside the old one      old data, move readers   shape, remove it in a later,
                                                 separate release
```

## Worked example: rename `name` to `full_name`

| Step | Change | Deploy | Safe because |
|---|---|---|---|
| 1. Expand | Add `full_name`, nullable | Yes | Old code ignores it |
| 2. Dual write | The application writes `name` and `full_name` on every insert and update, including jobs, imports and admin tools | Yes | Both columns stay in step |
| 3. Drain | Old-only writers and their open transactions are gone | Check | Otherwise they leave stale values behind the backfill |
| 4. Backfill | Copy `name` into `full_name` for existing rows, in committed batches, each batch repeatable | Run | A repeat changes nothing |
| 5. Verify | Count rows where the two differ. The count must be zero. Dual writes continue meanwhile. | Check | Proves parity before readers move |
| 6. Switch reads | Readers use `full_name`. Writers still write both. Keep this for a rollback window. | Yes | If it misbehaves, roll the code back and `name` is still current |
| 7. Stop old writes | After the window ends, stop writing `name` | Yes | Nothing reads it |
| 8. Contract | Drop `name`, in its own later release | Yes | Last and alone |

Order matters in steps 2 to 4: dual writes must be live before you backfill, and old-only writers must be gone before you backfill. A backfill that finishes while an old writer still runs leaves stale values that a retry cannot repair, because the retry sees non-empty values. Compare with "is distinct from" (so that nulls compare properly) rather than "is null".

Once new-only writes begin, the old column may be stale. Do not restart the backfill or send readers back to the old column without a reconciliation plan.

## Rules

1. **Additive first, destructive last and alone.** Adding a nullable column or a table is safe in any release when the migration takes its lock with a short `lock_timeout` so it cannot queue every later query behind a long transaction, and an index is built `concurrently`; a plain index build blocks writes for the whole build (mechanics and exact lock levels: `use-postgres`, `references/migrations.md`; ask the person first before any change that takes such a lock). Dropping and renaming get their own release after nothing refers to the old shape.
2. **Old and new code are both valid at every step.** Check this by asking, for each step, "what if the previous version of the code is still running?" and "what if the next one is?".
3. **Schema change and the code that needs it never ship in one deploy.**
4. **A way back for every step, tested.** Write the reverse of each migration and run both directions on a copy of realistic data before merging. Where a reverse would destroy data written since (a rollback that drops the new column), the way back in production is a new forward change, not the reverse. Say which applies.
5. **Schema changes and data changes are separate migrations.** A data change is long and retryable. A schema change is short and takes locks. Mixing them makes both riskier.
6. **Backfill in batches, off the hot path.** One update across millions of rows holds locks and bloats the table. Chunk by key range, commit each chunk, throttle, and make each chunk safe to run again.
7. **Test against production-sized data.** A migration that takes a second on 100 rows may lock for minutes on 10 million.
8. **Decouple from the code with a flag** when the cut-over is risky: the flag chooses old or new, one group of users at a time.
9. **A migration that has run anywhere shared is never edited.** Fix it with a new one.
10. **Measure before you remove.** Contract only after logs or metrics show no reads of the old shape.

## The same pattern for interfaces

| Change | Expand | Migrate | Contract |
|---|---|---|---|
| Rename an HTTP field | Return both names | Tell clients, watch usage of the old name by count | Remove the old name |
| Change a field's type | Add a new field with the new type | Clients move | Remove the old field |
| Remove an operation | Mark it deprecated in the contract; log each call | Move callers, count remaining | Remove when the count is zero |
| Change a function signature in a library other teams consume | Add the new function; keep the old one calling it | Move callers in the repository | Remove the old one in the next release |
| Change an event payload | Publish old and new fields, consumers read new | Consumers move | Stop publishing the old fields |
| Change a configuration key | Accept both, prefer the new | Update deployments | Reject the old key |

For code that only your own team consumes and can change in one commit, do not keep a compatibility layer: change the interface and all its callers in one change and let the compiler or the tests find the misses. Keep the steps above for stored data, for published surfaces and for anything several teams or deployments consume at their own pace.

## A bounded window for a hard break

Sometimes a break cannot be made additive. Then:

1. Name an owner and an end date before you start.
2. Run old and new side by side. Do not add features to the old one.
3. Measure remaining use of the old one (logs, a counter by caller).
4. Give each remaining caller a migration path, or move them yourself.
5. Remove the old one when the count is zero, including its tests, docs, configuration and any notices about it. A notice that is never removed is clutter.

## Gates: when may I move to the next step?

| Gate | Evidence |
|---|---|
| Expand is done | The new shape exists in every environment. Old code runs unchanged against it. |
| Dual write is done | Every write path is listed and checked, including background jobs, imports, scripts and admin tools. |
| Backfill is done | Every batch committed. The mismatch count is zero. |
| Readers may move | Parity has held under live writes for a stated period. |
| Writers may stop writing old | The rollback window has ended and the owner agreed. |
| Contract may run | Measurement shows no reads or writes of the old shape for a stated period. |

## Common rationalisations

| Rationalisation | Reality |
|---|---|
| "Just rename the column, it is one line" | During rollout old and new code run together. One will ask for a column that is gone. |
| "I will add the new column and drop the old one in the same migration" | That couples a safe addition to a destructive drop. |
| "We will write the rollback if we need it" | A change with no tested way back is a deploy you cannot reverse. |
| "It works on my 100 rows" | It may lock the table on 10 million. |
| "Nobody uses the old field" | Measure. Do not guess. |

## Red flags

- A schema change and the code that depends on it in one release.
- A column renamed, retyped or dropped in place.
- A migration with no tested way back, or a backfill that locks the table.
- A backfill started before dual writes were live.
- A contract step with no measurement behind it.
- A compatibility layer for an interface only one team uses and can change in one commit.
- A deprecation with no owner and no end date.

## Checks before saying done

- [ ] Each step is separately deployable and has a stated way back.
- [ ] Old and new code work against the schema at every step.
- [ ] The destructive step is in its own later release.
- [ ] Parity was measured, not assumed.
- [ ] The migration ran in both directions on production-sized data.
- [ ] Remaining users of the old shape were counted before removal.
