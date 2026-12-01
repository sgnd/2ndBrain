License of this file: CC BY-SA 4.0

Author of the source text: Trail of Bits. Source: https://github.com/trailofbits/skills, file `workflows/configuration.md` in `plugins/mutation-testing/skills/mutation-testing/`, commit 149d7b21f406. License: https://creativecommons.org/licenses/by-sa/4.0/

This file is adapted from that text and stays under CC BY-SA 4.0. Changes we made: the five phases were kept but reworded and shortened; the smart-contract examples (a Solidity target list, the Foundry timeout example) were replaced with a general compiled-language example; the shell-glob digression was reduced to one rule; the notes about running only on a copy, about approval before a purge and about the tool being external were added by us. The commands are those of mewt 4.x and may be out of date. Nothing here implies that Trail of Bits endorses this text. The rest of the `test-code` skill is MIT; this file is not mixed into it, and anyone who reuses this file must keep this notice and the CC BY-SA 4.0 license.

# Configuring a mutation campaign (mewt or muton)

Read this when you set up, scope or time a campaign with mewt or muton, before the campaign runs. mewt and muton have the same interface; the examples use mewt, and for muton you use its command name and its file names. The tool-neutral plan (targets, timing, trimming) is in `mutation-testing-cc-by-sa.md`; this file is the same plan in the commands and the settings file of these tools. How to make a long campaign shorter is in `mutation-optimization-cc-by-sa.md`.

The tool's own help (`mewt --help`, `mewt <subcommand> --help`) is the source of truth for flags. Check it when a flag looks unfamiliar or a command fails.

## Rules that come first

- mewt and muton are external tools. A request that names one is the yes to adding it. Before the install runs, show the exact command with the pinned version and what changes in the project files. If the person gave that exact command with a pinned version, or says yes to the one shown, run it without asking again. A command without a pin is shown again with the pin and waits for a yes.
- A campaign changes source files in turn. Run it on a copy of the code in a scratch folder, not on the live checkout, so that a stopped run cannot leave a changed file behind.
- Purge deletes saved mutants and their outcomes. Ask the person before `mewt purge` unless they asked for it, and name what is lost. Keep the results they need first.

## The goal

The person can run the campaign with settings that balance depth and time. The settings live in the config file (`mewt.toml`), which is committed with comments that explain each choice, rather than in command-line flags.

## Phase 1: Create the config and check the targets

1. Create the config and the database: `mewt init`. If the config is in an unusual place, pass `--config path/to/mewt.toml`; its folder becomes the working folder and relative paths resolve from there.
2. Read the generated config: `mewt print config`.
3. Check the target patterns:
   - `include` matches only source code (`src/`, `lib/`);
   - `ignore` removes tests, dependencies and generated code. It matches by substring, so `"test"` also matches `test_utils.rs`.
4. Fix the patterns if needed:

   ```toml
   [targets]
   include = ["src/**/*.rs"]
   ignore = ["test", "mock"]
   ```

Exit: the config names only the files you mean to mutate.

## Phase 2: Generate mutants and size the campaign

1. Generate without running tests: `mewt mutate src/`. The output gives a summary per target with the severity split. `--verbose` lists each mutant.
2. See the count and spread: `mewt status`, and `mewt print targets` for the list of files.
3. Time the test command alone (`time <test command>`) and note it.
4. Worst-case time is mutants times test time (500 mutants at 10 seconds is about 1.4 hours). Real time is usually less, because most mutants die fast and some are skipped.

Exit: you know the count, the test time and the estimate.

## Phase 3: Decide whether to trim

| Estimate | Action |
|---|---|
| Under 1 hour | Go to phase 4. No trimming |
| 1 to 16 hours | Ask the person whether that is acceptable (for example overnight). If not, trim |
| Over 16 hours | Trim first, using `mutation-optimization-cc-by-sa.md` |

After you trim:

1. Fix the target list first, then narrow the scope or the mutation types.
2. If `[targets]` or `[run].mutations` changed, bring the database in line (ask the person before any purge, as in the rules above; name what is lost):
   - target scope narrowed: `mewt purge` removes the targets that no longer match; then `mewt mutate src/` adds mutants for newly included files;
   - mutation types restricted: existing mutants may no longer fit, so `mewt purge --all`, then `mewt mutate src/`.
3. Run `mewt status` and recompute the estimate.

Exit: the estimate is acceptable, or the config is trimmed, the database matches it and the new estimate is known.

## Phase 4: Check the test command and the timeout

1. If you changed the test settings, run the test command once by hand. It must pass without errors. Skip this if phase 2 already ran the unchanged command.
2. The timeout: by default the tool measures the baseline test time and doubles it. That already covers the incremental rebuild in most cases.
3. The exception is a compiled language where rebuilding the files that depend on the mutated file takes far longer than the tests. Measure it: time the tests with a warm cache; touch one source file; time them again. If the second time is far larger, set the timeout by hand to about twice the slower time:

   ```toml
   [test]
   cmd = "<test command>"
   timeout = 11   # the slower time was 5.2 seconds, doubled and rounded up
   ```

   Otherwise leave `timeout` out.

Exit: the test command is known to work and the timeout is set.

## Phase 5: Check before you run

- [ ] `mewt print config` shows no syntax error.
- [ ] `mewt status` shows the expected count (the phase 2 count, or the lower count after trimming).
- [ ] `mewt print targets` lists only the files you intend. No tests, mocks, dependencies or generated code.
- [ ] The test command works unmodified.
- [ ] The timeout is automatic or set on purpose.
- [ ] The time estimate is acceptable to the person.

Then `mewt run` is ready.

## The settings file

```toml
db = "mewt.sqlite"

[log]
level = "info"        # trace, debug, info, warn, error

[targets]
include = ["src/**/*.js", "lib/**/*.js"]   # source only, never tests or dependencies
ignore = ["test", "mock"]                  # substring matches, not globs

[run]
# mutations = ["ER", "CR", "IF", "IT"]     # restrict the types; leave out to test all

[test]
cmd = "npm test"
# timeout = 30                             # automatic (twice the baseline) if left out

# Rules per target: the first match wins
[[per_target]]
glob = "src/core/*.js"
test.cmd = "npm test -- core"
test.timeout = 20
```

Restrictive `include` patterns already exclude most unwanted files. Add `ignore` only for things inside the included paths. After you edit, run `mewt print config` to catch invalid settings.

Typical targets by language:

| Language | include | ignore |
|---|---|---|
| Rust | `src/**/*.rs` | `test`, `mock`, `generated` |
| Go | `**/*.go` | `test`, `mock`, `generated` |
| TypeScript | `src/**/*.ts`, `lib/**/*.ts` | `test`, `spec`, `mock` |

## When something is wrong

| Symptom | Check |
|---|---|
| No mutants generated | `mewt print mutations --language <lang>` shows whether the language is supported. `mewt print config` shows the patterns. Use `find src -name '*.rs'` to see whether files exist where `include` points. The `ignore` pattern may be too broad (`"test"` matches `test_utils.rs`) |
| The test command fails | Run it by hand from the project folder. Look for the right command in the Makefile, the task runner file, the package manifest or the README. In a monorepo, run it from the workspace folder |

Use `find` for this check, not a shell glob such as `ls src/**/*.rs`: whether `**` recurses depends on the shell, so the same line can under-report on one machine and be right on another, and the files it drops look like a wrong pattern. Keep the `**` in the config, where the tool expands it.

## When to run it

| Estimate | Start |
|---|---|
| Under 1 hour | Any time |
| 1 to 16 hours | End of the day; results by morning |
| 16 to 48 hours | Friday evening; results on Monday |
| Two-phase run | Phase 1 overnight, phase 2 the next day |

## Principles

- Settings go in the config, not in flags, so they can be reviewed.
- Aim at source code only: no tests, dependencies or generated code.
- Prefer fewer files over fewer mutation types. It is better to test critical code thoroughly.
- Run the test command by hand before the campaign.
- Trust the automatic timeout unless you measured a rebuild problem.
- Measure before you optimize: profile the real test times before you set rules per target.
- Write down each decision in a comment next to the setting.
