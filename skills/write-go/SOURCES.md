# Sources of write-go

License of this skill: MIT

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| affaan-m/ECC | `skills/golang-patterns/SKILL.md` | 4adeee6732a12d1540f49a4d50a38ce8c97f9a53 | MIT (Affaan Mustafa, 2026) | The shape of the idiom table, small-interface and consumer-side interface examples, functional options example, worker-pool example, allocation habits (preallocate, builder), the pooled-buffer aliasing warning | Rewritten in our own order and words. Dropped the loop-variable copies (`tt := tt`, `i, url := i, url`) because the `go` line decides; replaced `interface{}` with `any`; replaced the graceful-shutdown example (it used `signal.Notify` and `log.Fatalf`) with `signal.NotifyContext` and a returned error; dropped the `gosimple` lint config (the linter was merged into `staticcheck` in newer golangci-lint) and the generic `.golangci.yml` block; dropped ECC-specific wording |
| affaan-m/ECC | `skills/golang-testing/SKILL.md` | 4adeee6732a12d1540f49a4d50a38ce8c97f9a53 | MIT (Affaan Mustafa, 2026) | Table-driven test with error cases, golden-file test shape with an `-update` flag, fuzz test with a stated property, sub-benchmarks by size, `httptest` table, the list of `go test` commands, the flaky-test habit of `-count=N` | Rewritten. Dropped the "write tests FIRST" rule (process belongs to `test-code`), the fixed coverage-target table (100 / 90 / 80 percent) and the `-tags=!generate` coverage tip (it does not do what it says), and the GitHub Actions YAML (belongs to `ship-releases`). Fixed the fuzz example so the property is a real round trip. Added the warning to review regenerated golden files |

The copyright line of ECC is kept in `LICENSES/` of this library.

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| samber/cc-skills-golang (our copy `golang-error-handling`) | SKILL.md and three reference files | d68d80aec298e1b74b37c2a472c002b5217248b3 (as vendored) | Header says MIT, repository not cloned here, license not checked | Log-or-return rule, `%w` versus `%v` at boundaries, `errors.Is`/`As`/`Join`, low-cardinality log messages, panic and recover at goroutine edges |
| samber/cc-skills-golang (our copy `golang-safety`) | SKILL.md, `nil-safety.md`, `slice-map-safety.md` | same | same | Typed-nil trap, nil behaviour table, append aliasing and the full slice expression, subslice retention, defensive copies, numeric truncation, `defer` in loops, zero-value design |
| samber/cc-skills-golang (our copy `golang-concurrency`) | SKILL.md and three reference files | same | same | Goroutine lifecycle questions, channel ownership and direction, buffer sizing, `time.After` in loops, sync primitive table, WaitGroup versus errgroup, pipeline shapes |
| samber/cc-skills-golang (our copy `golang-cli`) | SKILL.md | same | same | Cobra root command settings (`SilenceUsage`, `SilenceErrors`, `PersistentPreRunE`), config precedence, exit code table, stdout versus stderr, testing commands with `OutOrStdout` |
| samber/cc-skills-golang (our copy `golang-testing`) | SKILL.md and reference files | same | same | Test file naming after the source file, assert-object scope leaking into subtests, `testing/synctest`, integration build tags, listing of `go test` commands |
| samber/cc-skills-golang (our copy `golang-security`) | SKILL.md, `checklist.md` (the writing part only) | same | same | Trust-boundary questions, trace-the-data rule, the quick defence table, HTTP server timeouts, checklists |
| go.dev documentation (general knowledge) | n/a | n/a | n/a | Standard library behaviour the rules rest on |

All of the samber text was rewritten from scratch in our own words. No sentence is copied.

## Written by us

- The whole method (the eight numbered steps), the "follow the repository first" block and the rule not to raise the `go` line.
- The worked example (one function, five findings) and the "where to start" table.
- The "what this skill does not cover" table and the tie-break with `test-code`.
- The `sync.Once` example that keeps the error (the source example discarded the error from `sql.Open`).
- The advice to ask before installing any tool and to name a pinned version.
- The flaky-test checklist and the review notes on regenerated golden files.
- The `secure-go.md` reference as a whole (compact writing-time version; the audit half stays with `audit-security`).

## Resolved contradictions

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
- ECC and samber cross-references to their own other skills and tools (`ecc` CLI, `ultracode`, `ultrathink`, orchestration modes, sub-agent fan-out recipes): not portable, and they steer an agent to a specific harness.
- Persona and mode headers of the samber skills ("You are a Go reliability engineer", audit fan-out with five sub-agents): style, not content. Audit work belongs to `audit-security`.
- Install lines for `gotests`, `govulncheck`, `gosec` with `@latest`: our rules say never tell the agent to run an unpinned install. The text says ask first and name a pinned version.
- The detailed cryptography, network, cookies, third-party leak and threat-modeling reference files of `golang-security`: audit-side material, assigned to the audit writer.
- `wshobson/agents` (`go-concurrency-patterns`): the brief assigns nothing from that repository to this skill. We read nothing of it.
- The third-party testing libraries' own API guides (assertion libraries, mock generators, leak checkers): choices belong to the repository.
