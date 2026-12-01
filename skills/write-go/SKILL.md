---
name: write-go
description: Use when writing, changing or reviewing Go code: error handling, goroutines and channels, nil and slice safety, command-line tools, and Go-specific testing details. Pair it with the test, security and design skills for process, audits and architecture.
---

# Write Go

Go rewards boring, explicit code. Most Go bugs come from a small set of traps: a dropped error, a goroutine nobody can stop, a nil that is not nil, a slice that shares memory. This skill is the method for avoiding them while you write, plus the Go-specific details that general skills do not cover.

## When to read this

- You write or change `.go` files, a `go.mod`, or a Go command-line tool.
- You review a Go change and want a checklist of Go-specific traps.
- You add tests to Go code and need the Go details (subtests, parallel, fuzz, golden files, `httptest`).

## Follow the repository first

Library names in this skill are examples, never requirements. Before you apply any rule:

1. Read `go.mod`. The `go` line is the oldest Go the module promises to build with. Do not use a language feature or an API newer than that line, and do not raise the line to make your code compile. APIs named in this skill may be newer than the module's `go` line: check before you use one.
2. Read the linter config if there is one (`.golangci.yml`, `staticcheck.conf`) and the CI file. Your code has to pass what CI runs.
3. Read two or three neighbouring files in the package. Match their naming, error style, logging and test layout.
4. Use the standard library first. A new third-party module needs a reason. A request that names a module is the yes to adding it. Show the exact `go get` command with the pinned version and what changes in `go.mod` and `go.sum`. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again, unless it raises the `go` line or moves a module the shown changes did not list: then say so and ask. A command the person gave without a pinned version (`go get example.com/mod` takes the latest) is shown again with the version pinned and waits for a yes. If the module needs a newer `go` line than the project has, let the person choose an older version of the module or the change to the `go` line.
5. A tool that is missing follows the same rule: say so, show the exact `go install` command with a pinned version (not `@latest`). If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.

## Method

1. **Shape the types.** Make the zero value useful. Accept interfaces where the caller needs flexibility, return concrete types. Define an interface in the package that uses it, and keep it small. See `references/idioms.md`.
2. **Write the failure path first.** For every call that returns an error, decide now: handle it here, or wrap it and return it. Never drop it silently. See `references/errors.md`.
3. **Decide if you need concurrency at all.** If the work is not slow and not independent, keep it synchronous. If you do start a goroutine, answer the three questions in the concurrency checklist below before you write `go`. See `references/concurrency.md`.
4. **Make bad states hard to reach.** Check for nil, bounds and overflow at the edges where data enters. Copy slices and maps that you hand out or keep. See `references/safety.md`.
5. **Treat outside input as hostile.** Validate at the boundary, pass arguments to commands separately, use parameterised queries, bound sizes and time. See `references/secure-go.md`.
6. **If it is a command-line tool**, keep `main` tiny, return errors from commands, write data to stdout and diagnostics to stderr, and test the commands as functions. See `references/cli.md`.
7. **Test the behaviour, not the wiring.** Table-driven subtests with names, `t.Helper`, `t.Cleanup`, `t.TempDir`, the race detector. The process (test first, mutation checks) belongs to the test skill. The Go details are in `references/testing.md`.
8. **Run the project's own checks** (format, vet, linters, tests with `-race`) and read the output. Do not claim "done" from reading the code.

## Errors in short

| Situation | Do this |
|---|---|
| Any call returns an error | Check it before you use the other results |
| Passing an error up | Wrap with context: `fmt.Errorf("loading config: %w", err)` |
| Message text | Lowercase, no trailing full stop, no repeat of what the wrapper already says |
| Caller must tell cases apart | Sentinel error (`var ErrNotFound = errors.New("not found")`) or a typed error with `Unwrap` |
| Testing for a case | `errors.Is` and `errors.As`, never `==` or a bare type assertion on a wrapped error |
| Several independent failures | `errors.Join` |
| Crossing a public API or trust boundary | `%v` instead of `%w` when you do not want callers to depend on the inner error |
| Logging | Log or return, not both. Log once, at the place that finally handles it (handler, `main`, worker loop) |
| `panic` | Only for programmer errors and broken invariants, and recover at goroutine boundaries you own |
| Showing errors to people | Plain message for the user, full detail in the log |

Keep the text of a log message fixed and put the changing parts (ids, paths, counts) in structured attributes. A message that embeds an id turns every event into its own group in a log tool.

## Concurrency in short

Before you write `go`, answer:

- How does it stop? (context, closed channel, a signal you can send)
- Who waits for it? (`WaitGroup`, `errgroup`, a result channel)
- Who owns each channel? (the sender creates and closes)

| Need | Use |
|---|---|
| Wait for goroutines, errors not needed | `sync.WaitGroup` |
| Wait, collect the first error, cancel siblings | `errgroup.WithContext` (from `golang.org/x/sync`, if the repo already has it) |
| Bound the number of goroutines | `g.SetLimit(n)` on an `errgroup.Group`, or a semaphore channel |
| Hand data between goroutines | Channel; send values, not shared pointers |
| Protect a struct's fields | `sync.Mutex`; keep the lock short; never hold it across I/O |
| Counter or flag | Typed atomics (`atomic.Int64`, `atomic.Bool`) |
| Run once | `sync.Once`, `sync.OnceValue` |
| Deduplicate concurrent identical calls | `singleflight` |

Rules that prevent most leaks: every blocking send or receive sits in a `select` with `ctx.Done()`; only the sender closes a channel; call `wg.Add` before `go`, not inside; use unbuffered channels unless you can say why a buffer of N is right; do not call `time.After` in a hot loop (use a reusable `time.Timer`). Run tests with `-race`. A race report is a bug, not noise.

## Safety traps in short

| Trap | Fix |
|---|---|
| Typed nil pointer returned as an interface is not `== nil` | Return a plain `nil` on the empty path |
| Write to a nil map panics | `make` it, or create it lazily inside the method that writes |
| `append` may share the backing array of the slice you passed | Full slice expression `s[:len(s):len(s)]`, or `slices.Clone` |
| Small subslice keeps a huge array alive | Copy the part you keep |
| Returning an internal slice or map lets callers change your state | Return a copy |
| `defer` inside a loop runs at function end | Move the loop body into its own function |
| Narrowing an integer wraps silently | Range-check before converting |
| Integer division by zero panics | Guard the divisor |
| `==` on floats | Compare with a tolerance, or use integer or decimal types for money |
| Bare type assertion `x.(T)` panics | Use `v, ok := x.(T)` |
| Map iteration order is random | Sort the keys when order matters |
| Loop variable captured by a closure | Fixed per iteration from Go 1.22; on older `go` lines copy it first |

## Security while writing (short)

Use `exec.Command(name, arg1, arg2)`, never a shell string. Use `?` or `$1` placeholders, never string-built SQL. Use `html/template` for HTML. Use `crypto/rand` for tokens, never `math/rand`. Compare secrets with `crypto/subtle.ConstantTimeCompare`. Set `ReadHeaderTimeout`, `ReadTimeout`, `WriteTimeout` and `IdleTimeout` on every `http.Server`, and wrap request bodies in `http.MaxBytesReader`. Keep file access inside a root (`os.Root` where the `go` line allows, otherwise explicit checks). Never log secrets or whole request bodies. Details and the longer checklist: `references/secure-go.md`. Whole-codebase reviews belong to the audit skill.

## Worked example: one function, five findings

A reviewer reads this and should find every problem in the first pass.

```go
func FetchAll(urls []string) map[string][]byte {
    out := map[string][]byte{}
    for _, u := range urls {
        go func() {
            resp, _ := http.Get(u)
            body, _ := io.ReadAll(resp.Body)
            out[u] = body
        }()
    }
    time.Sleep(2 * time.Second)
    return out
}
```

| # | Finding | Rule |
|---|---|---|
| 1 | Both errors dropped; `resp` can be nil, so the next line panics | Check every error before use (`errors.md`) |
| 2 | `resp.Body` never closed | Close what you open (`safety.md`) |
| 3 | Many goroutines write to one map | Data race and possible crash; one owner or a lock (`concurrency.md`) |
| 4 | `time.Sleep` stands in for waiting | Use `errgroup` or `WaitGroup`; no sleeps as synchronisation |
| 5 | No context, no timeout, no bound on goroutines | `http.NewRequestWithContext`, a client timeout, `SetLimit` |

A repaired version takes a context, returns `(map[string][]byte, error)`, uses `errgroup.WithContext` with `g.SetLimit` if the module already requires `golang.org/x/sync` (otherwise `sync.WaitGroup` plus a buffered channel for results and errors, and a semaphore channel for the bound), has each goroutine write to its own slot (or sends results over a channel), closes the body, and caps the body size with `io.LimitReader`. The full pattern is in `references/concurrency.md` under "WaitGroup and errgroup".

## Where to start for common tasks

| Task | Read first |
|---|---|
| Add an error path or change an error message | `references/errors.md` |
| Add a goroutine, channel or lock | `references/concurrency.md` |
| Fix a panic (nil map, nil pointer, bounds) | `references/safety.md`, then the `fix-bugs` skill for the method |
| New subcommand or flag | `references/cli.md` |
| New test, or a flaky one | `references/testing.md` |
| New HTTP handler or file upload | `references/secure-go.md` |
| New type, interface or package | `references/idioms.md` |

## Checks before saying done

- [ ] `gofmt` (or the repo's formatter) is clean, `go vet` is clean, the repo's linters pass.
- [ ] `go build ./...` and `go test -race ./...` pass for the packages you touched. You read the output.
- [ ] Every returned error is checked or deliberately ignored with a comment saying why.
- [ ] Every goroutine has a stop path and a waiter. No `time.Sleep` used to "wait for" something.
- [ ] No exported function returns an internal slice, map or pointer that callers could use to break an invariant.
- [ ] Every new test has a name, runs alone, does not depend on order, and fails when the behaviour breaks (you saw it fail once, or you can say why not).
- [ ] No new dependency unless the person named it and the exact command with the pinned version was shown or given, no raised `go` line unless the person said yes to it, and no new global state unless the person asked.
- [ ] Untrusted input is validated at the edge and bounded in size and time.
- [ ] Anything you could not run (tool missing, tests too slow here) is named in your report.

## What this skill does not cover

| Topic | Where it lives |
|---|---|
| Test-first process, property tests, mutation testing, what a test is worth | `test-code` |
| Finding the root cause of a failing test or a panic | `fix-bugs` |
| Package boundaries, domain model, API design across services | `design-system-of-code` |
| Reviewing a whole change or codebase for security, severity, supply chain | `audit-security` |
| Security habits that apply to every language (secrets, dependency policy) | `secure-code` |
| SQL schema, queries and migrations | `use-postgres` |
| Reading a diff and reporting on it | `review-code` |
| CI pipelines and release versioning | `ship-releases` |

When this skill and `test-code` disagree about process, `test-code` wins. On Go details (how to write the test), this skill wins. The library `README.md` ("Which skill wins when two overlap") holds the full rules.

## Reference files

| File | Read it when |
|---|---|
| `references/errors.md` | Creating, wrapping, inspecting or logging errors; panic and recover |
| `references/concurrency.md` | Goroutines, channels, `select`, sync primitives, pipelines, worker pools, leaks |
| `references/safety.md` | Nil, slices, maps, numbers, `defer`, zero values, lazy init |
| `references/cli.md` | Building or changing a command-line tool |
| `references/testing.md` | Writing Go tests, benchmarks, fuzz tests, golden files, HTTP tests |
| `references/secure-go.md` | Writing code that touches input, files, processes, crypto, HTTP servers |
| `references/idioms.md` | Interfaces, struct design, options, package layout, allocation habits, tooling |
| `SOURCES.md` | Where each part came from, under which license |
