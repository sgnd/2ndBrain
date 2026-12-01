License of this file: CC BY-SA 4.0

Author of the source text: Trail of Bits. Source: https://github.com/trailofbits/skills, file `references/optimization-strategies.md` in `plugins/mutation-testing/skills/mutation-testing/`, commit 149d7b21f406. License: https://creativecommons.org/licenses/by-sa/4.0/

This file is adapted from that text and stays under CC BY-SA 4.0. Changes we made: the options were rewritten as one table with the trade-offs; the commands are those of mewt 4.x and may be out of date (the tool's own help has the flags); the two-phase and per-target sections were merged; the example numbers are the source's illustration, not measurements; the note on approval before a purge was kept and made stricter. Nothing here implies that Trail of Bits endorses this text. The rest of the `test-code` skill is MIT; this file is not mixed into it, and anyone who reuses this file must keep this notice and the CC BY-SA 4.0 license.

# Making a mutation campaign shorter

Read this when the estimate from `mutation-configuration-cc-by-sa.md` (mutants times test time) is too long, or the person asks for a faster campaign. Do these steps before the campaign runs, in this order. Steps 1 and 2 cost nothing and often are enough.

Purge deletes saved results. Ask the person before `mewt purge` unless they asked for it, and name what is lost. Keep the results they need first.

## Step 1: Check the targets first

The most common problem is that files that are not source were mutated.

Look at the effective config and at the list of files actually mutated (`mewt print config`, `mewt print targets`). Look for:

- mocks (`src/mocks/`, `__mocks__/`);
- tests (`*_test.rs`, `*.test.js`, `tests/`);
- dependencies (`vendor/`, `node_modules/`);
- generated code (`proto/`, `generated/`).

Fix `[targets]` so it is specific, then mutate again and look at the new count:

```toml
# too broad
include = ["**/*.rs"]

# specific
include = ["src/**/*.rs", "lib/**/*.rs"]
ignore = ["test", "mock", "generated"]
```

## Step 2: Learn the shape of the project

1. **Count the mutants per component** and estimate the time for each. For example:

   ```
   src/auth/   200 mutants x 5 s  = about 17 minutes
   src/core/   800 mutants x 8 s  = about 1.8 hours
   src/utils/  150 mutants x 3 s  = about 8 minutes
   Total 1150 mutants, about 2.2 hours worst case
   ```

2. **Count the mutants by severity.** In the example source, 450 of 1200 mutants were high or medium (37.5 percent). That share varies widely between code bases (15 to over 50 percent are normal).

Show the breakdown to the person before you choose.

## Step 3: Choose an option

| Option | What it does | Suggest it when | Trade-off |
|---|---|---|---|
| A. Run it all | Full campaign; real time is usually below the worst case | The time is acceptable and full coverage is wanted. Suggest a start that fits (evening, weekend) | Longest |
| B. Critical components first | Include only the critical folders (for example `src/auth/`), then widen after review | Clear component borders; the person wants quick results | Misses the rest until you widen |
| C. High and medium types only | Restrict the mutation types (for example `["ER", "CR", "IF", "IT"]`) | Time is short and actionable findings are needed soon | Low-severity mutants (operator shuffles, edge cases) are about 60 to 70 percent of the total and still carry value; they are only lower priority |
| D. Two phases | Run narrow tests on every mutant, then the full suite only on the survivors | Integration tests dominate the time and unit tests do not map to files (see below) | The second phase has no firm estimate until the first ends |

How to apply B (the folder list changes; after the person agrees to the purge, which removes targets that no longer match, mutate adds newly included files; confirm the count):

```toml
[targets]
include = ["src/auth/**/*.rs"]
# widen after review:
# include = ["src/auth/**/*.rs", "src/core/**/*.rs"]
```

How to apply C: set `mutations` in the `[run]` section. Existing mutants may no longer fit, so a full regeneration is needed (`purge --all` after the person agrees and you have named what is lost, then `mutate`). A way that needs no database change: run everything but read the results filtered by severity (`mewt results --severity high,medium`).

Severity filters during analysis keep the choice open without running the campaign again.

## Two-phase campaigns

Use this only when integration tests dominate the time. It is not worth it for well-organized unit tests that map to files, or when the tests are already fast.

Phase 1 uses fast, targeted tests per file. Phase 2 runs only the survivors against the whole suite.

Settings for phase 1 (the first matching rule wins, so put the specific globs first and a catch-all last; the catch-all is needed unless `[targets]` lists exactly the globs above it):

```toml
# Phase 2 (turn on after phase 1 ends):
# [test]
# cmd = "cargo test"
# timeout = 60

[[per_target]]
glob = "src/auth/*.rs"
test.cmd = "cargo test auth::unit"
test.timeout = 10

[[per_target]]
glob = "src/core/*.rs"
test.cmd = "cargo test core::unit"
test.timeout = 15

[[per_target]]
glob = "**/*.rs"          # catch-all: the full suite
test.cmd = "cargo test"
test.timeout = 60
```

Steps:

1. Run phase 1 and wait for it to end.
2. Save the ids of the survivors to a file (`mewt results --status Uncaught --format ids`).
3. In the config, turn off every `[[per_target]]` rule (the catch-all too) and turn on the phase 2 `[test]` section.
4. Re-test only those ids with the full suite (`mewt test --ids-file <file>`).
5. Read the results. What still survives is a real gap in the tests.

Illustration (numbers are an example, not a measurement):

```
Naive:    2000 mutants x 45 s              = 25 hours
Two-phase: 2000 x 8 s = 4.4 hours, 450 survive
           450 x 45 s = 5.6 hours, 180 still survive
           total about 10 hours (2.5 times faster)
```

Phase 1 time can be estimated up front. Phase 2 time is survivors times the full-suite time, and is known only after phase 1. Say so when you give the estimate.

## Per-target test commands

Use this when tests are organized by module and a targeted command is much faster than the whole suite.

```toml
[test]
cmd = "go test ./..."       # the full suite for any mutant not matched below
timeout = 45

[[per_target]]
glob = "auth/*.go"
test.cmd = "go test ./auth"
test.timeout = 10

[[per_target]]
glob = "core/*.go"
test.cmd = "go test ./core"
test.timeout = 15

[[per_target]]
glob = "*.go"               # catch-all
test.cmd = "go test ./..."
test.timeout = 45
```

Order matters: the first match wins.

Check that it helps: time the full suite (say 45 seconds) and a targeted run (say 8 seconds). If the targeted run is not much faster, this option does not help.

| Benefit | Risk | Mitigation |
|---|---|---|
| Faster campaign; scales with the size of the code | A bug that shows only across modules can be missed; the glob-to-test mapping must be right | Use it for a first pass; use the two-phase run for a full check |
