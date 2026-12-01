# Sources of write-go

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| affaan-m/ECC | `skills/golang-patterns/SKILL.md` | 4adeee6732a1 | MIT (Affaan Mustafa, 2026) | The shape of the idiom table, small-interface and consumer-side interface examples, functional options example, worker-pool example, allocation habits (preallocate, builder), the pooled-buffer aliasing warning | Rewritten in our own order and words. Dropped the loop-variable copies (`tt := tt`, `i, url := i, url`) because the `go` line decides; replaced `interface{}` with `any`; replaced the graceful-shutdown example (it used `signal.Notify` and `log.Fatalf`) with `signal.NotifyContext` and a returned error; dropped the `gosimple` lint config (the linter was merged into `staticcheck` in newer golangci-lint) and the generic `.golangci.yml` block; dropped ECC-specific wording |
| affaan-m/ECC | `skills/golang-testing/SKILL.md` | 4adeee6732a1 | MIT (Affaan Mustafa, 2026) | Table-driven test with error cases, golden-file test shape with an `-update` flag, fuzz test with a stated property, sub-benchmarks by size, `httptest` table, the list of `go test` commands, the flaky-test habit of `-count=N` | Rewritten. Dropped the "write tests FIRST" rule (process belongs to `test-code`), the fixed coverage-target table (100 / 90 / 80 percent) and the `-tags=!generate` coverage tip (it does not do what it says), and the GitHub Actions YAML (belongs to `ship-releases`). Fixed the fuzz example so the property is a real round trip. Added the warning to review regenerated golden files |
| samber/cc-skills-golang | `skills/golang-error-handling` (SKILL.md and three reference files) | d68d80aec298 | MIT (Samuel Berthe, 2026; `LICENSES/samber__cc-skills-golang.txt`) | The log-or-return rule, `%w` versus `%v` at boundaries, `errors.Is`/`As`/`Join`, low-cardinality log messages, panic and recover at goroutine edges | Reworded and reordered into `references/errors.md`. Library advice (an external errors package) left out; standard library first |
| samber/cc-skills-golang | `skills/golang-safety` (SKILL.md, `nil-safety.md`, `slice-map-safety.md`) | d68d80aec298 | MIT (same) | The typed-nil trap, the nil behaviour table, append aliasing and the full slice expression, subslice retention, defensive copies, numeric truncation, `defer` in loops, zero-value design | Reworded into `references/safety.md`. Nil receivers: treated as a bug by default (see "Where sources disagreed"). The numeric truncation example corrected to a variable |
| samber/cc-skills-golang | `skills/golang-concurrency` (SKILL.md and three reference files) | d68d80aec298 | MIT (same) | The goroutine lifecycle questions, channel ownership and direction, buffer sizing, `time.After` in loops, the sync primitive table, WaitGroup versus errgroup, pipeline shapes | Reworded into `references/concurrency.md`. The worker pool now selects on `ctx.Done()` for every receive; errgroup only where the module already has it |
| samber/cc-skills-golang | `skills/golang-cli` (SKILL.md) | d68d80aec298 | MIT (same) | The Cobra root command settings (`SilenceUsage`, `SilenceErrors`, `PersistentPreRunE`), config precedence, the exit code table, stdout versus stderr, testing commands with `OutOrStdout` | Reworded into `references/cli.md`. Cobra and Viper are named as common choices, not requirements |
| samber/cc-skills-golang | `skills/golang-testing` (SKILL.md and reference files) | d68d80aec298 | MIT (same) | Test file naming after the source file, assertion-object scope leaking into subtests, `testing/synctest`, integration build tags, the list of `go test` commands | Reworded into `references/testing.md`. Coverage treated as a ratchet set by the project |
| samber/cc-skills-golang | `skills/golang-security` (SKILL.md, and the writing part of `checklist.md`) | d68d80aec298 | MIT (same) | The trust-boundary questions, the trace-the-data rule, the quick defence table, HTTP server timeouts, the checklists | Reworded into `references/secure-go.md` (the writing-time half only) |

The copyright lines of the MIT sources above are kept in `LICENSES/` of this library (`affaan-m__ECC.txt`, `samber__cc-skills-golang.txt`).

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| go.dev documentation (general knowledge) | n/a | n/a | n/a | Standard library behaviour the rules rest on |

## Written by us

- The whole method (the eight numbered steps), the "follow the repository first" block and the rule not to raise the `go` line.
- The worked example (one function, five findings) and the "where to start" table.
- The "what this skill does not cover" table and the tie-break with `test-code`.
- The `sync.Once` example that keeps the error (the samber example discarded the error from `sql.Open`).
- The rule that a request naming a module or tool is the yes to adding it: the agent shows the exact command with a pinned version and the changes to `go.mod` and `go.sum`, and runs it when the person gave that exact command themselves, with a pinned version, or says yes to the one shown, without asking again. A command without a pinned version is shown again with the version pinned and waits for a yes.
- The flaky-test checklist and the review notes on regenerated golden files.
- The error and panic path in the worker-pool example, the `--out` rules (exclusive with stdout, no partial file) and the usage-error exit code 2 example.
- The `secure-go.md` reference as a whole (compact writing-time version; the audit half stays with `audit-security`).

## Where sources disagreed

| Question | Sources | Choice and reason |
|---|---|---|
| Which CLI and config libraries | samber says Cobra plus Viper by default; our rule says library choices are optional | Follow the repository first; standard library `flag` for small tools; Cobra named as a common choice, not a requirement |
| Error library | samber recommends an external errors package for stack traces | Standard library first. Named only as an option when the repository already uses one |
| Test-first | ECC says write tests first without exception; our `test-code` skill owns the process | This skill covers Go details only. Process is `test-code` |
| Coverage | ECC gives fixed targets; samber says coverage only locates untested paths | Follow samber's view. A number is a ratchet set by the project, not invented here |
| Nil receivers | samber says never call a method on a nil pointer and also shows nil-safe receivers | Treat nil as a bug by default. Guard only where nil is a documented valid state |
| Buffered channels | samber says unbuffered by default; ECC uses a buffer of 1 to avoid a leak | Compatible: unbuffered by default, a small buffer when you can state the reason |

## Left out on purpose

- Go release-specific claims (new APIs said to exist in future Go versions, such as a generally available goroutine-leak profile, extra `synctest` helpers, a new `httptest` server constructor): we cannot verify them, and a skill should not state them as fact. The text says "where the `go` line has it" instead.
- Fixed statements about which Go version is current.
- Cross-references in ECC and samber to their own other skills and tools (`ecc` CLI, `ultracode`, `ultrathink`, orchestration modes, sub-agent fan-out recipes): not portable, and they steer an agent to a specific harness.
- Persona and mode headers of the samber skills ("You are a Go reliability engineer", audit fan-out with five sub-agents): style, not content. Audit work belongs to `audit-security`.
- Install lines for `gotests`, `govulncheck`, `gosec` with `@latest`: our rules say never tell the agent to run an unpinned install. The text shows the exact command with a pinned version and runs it when the person gave that command with a pinned version or says yes to it.
- The detailed cryptography, network, cookies, third-party leak and threat-modeling reference files of `golang-security`: audit-side material, which belongs to `audit-security`.
- The third-party testing libraries' own API guides (assertion libraries, mock generators, leak checkers): choices belong to the repository.
