# Go testing details

This file covers how to write Go tests. The process (test first, what a test is worth, mutation checks, coverage ratchets) belongs to `test-code`. When the two differ on process, `test-code` wins. On Go details, this file wins.

## Contents

- Files, names, packages
- Table-driven tests with subtests
- Helpers, cleanup, temp files
- Parallel tests
- Assertions and libraries
- Mocks and fakes
- HTTP handlers and clients
- Golden files
- Time, timers and goroutines
- Fuzzing
- Integration tests and build tags
- Benchmarks
- Examples
- Coverage
- Commands
- Flaky test checklist

## Files, names, packages

- `foo.go` is tested in `foo_test.go`. Name the file after the source file, not after a function. A very large source file may have `foo_edge_test.go`, still derived from `foo`.
- Order the test functions in the order of the code under test, so a reader can scroll both side by side.
- `package foo` (white box) for tests that need unexported names. `package foo_test` (black box) for tests of the public API. Use the black-box form by default: it tests what callers see.
- Names: `TestAdd`, `TestServer_Start`, `BenchmarkAdd`, `ExampleAdd`, `FuzzParse`.

## Table-driven tests with subtests

Every case has a `name`. The loop calls `t.Run(tt.name, ...)`.

```go
func TestParsePort(t *testing.T) {
    tests := []struct {
        name    string
        in      string
        want    int
        wantErr bool
    }{
        {name: "plain", in: "8080", want: 8080},
        {name: "zero", in: "0", want: 0},
        {name: "too large", in: "70000", wantErr: true},
        {name: "not a number", in: "abc", wantErr: true},
        {name: "empty", in: "", wantErr: true},
    }
    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            got, err := ParsePort(tt.in)
            if (err != nil) != tt.wantErr {
                t.Fatalf("ParsePort(%q) error = %v, wantErr %v", tt.in, err, tt.wantErr)
            }
            if got != tt.want {
                t.Errorf("ParsePort(%q) = %d, want %d", tt.in, got, tt.want)
            }
        })
    }
}
```

- Cover the error paths and the edges (empty, zero, one, max, max plus one), not only the happy path.
- Failure messages say what was passed, what came back and what was wanted.
- Use `t.Fatalf` when later lines would panic or make no sense after the failure, `t.Errorf` otherwise.
- If a `go` line is below 1.22, copy `tt := tt` before `t.Parallel()` in a loop.
- Run one case: `go test -run 'TestParsePort/too_large' ./...`.

## Helpers, cleanup, temp files

- Mark helpers with `t.Helper()` so failures point at the caller.
- `t.Cleanup(func(){...})` for teardown. It runs in reverse order, also when the test fails.
- `t.TempDir()` for files. It is removed for you.
- `t.Setenv("KEY", "v")` for environment. It restores the old value. It cannot be used in parallel tests.
- `t.Context()` (where the `go` line has it) gives a context cancelled when the test ends.
- Put fixtures in `testdata/`. The `go` tool ignores that folder.

## Parallel tests

`t.Parallel()` makes independent tests run together and exposes hidden shared state. Use it for tests that touch no global state, environment variable or shared file. Do not call it where tests share a database row or a port.

If you build an assertion object from a library (for example `assert.New(t)`), build it inside each subtest from that subtest's `t`. An object built from the parent `t` reports failures on the parent, and every subtest still looks green. Check by breaking one case on purpose: the failing subtest line must say FAIL.

## Assertions and libraries

The standard library is enough: `if got != want { t.Errorf(...) }`, plus `reflect.DeepEqual` or `slices.Equal`. `go-cmp` gives better diffs for structs. An assertion library is a convenience: use the one the repository already has, and never both styles in the same file. Adding one follows rule 4 of `SKILL.md`: the exact `go get` command is shown first, and runs when the person gave it with a pinned version or says yes to it.

Test behaviour that callers see. A test that pins internals turns every refactor into a rewrite and proves nothing about the contract.

## Mocks and fakes

- Define the interface in the package that consumes it, keep it small, then pass a fake in the test.
- A hand-written fake with function fields is often clearer than a generated mock:

```go
type fakeStore struct {
    getFunc func(id string) (*User, error)
}
func (f fakeStore) Get(id string) (*User, error) { return f.getFunc(id) }
```

- Prefer a real in-memory or temp implementation (a SQLite file in `t.TempDir()`, an `httptest.Server`) over a mock when it is cheap: the test then covers more real behaviour.
- Mock time and randomness with a small interface or a function field, not with real sleeps.
- Do not mock the thing you are testing. Do not mock what you do not own without a contract test somewhere.

## HTTP handlers and clients

```go
func TestHealth(t *testing.T) {
    req := httptest.NewRequest(http.MethodGet, "/health", nil)
    rec := httptest.NewRecorder()

    Health(rec, req)

    res := rec.Result()
    defer res.Body.Close()
    if res.StatusCode != http.StatusOK {
        t.Fatalf("status = %d, want %d", res.StatusCode, http.StatusOK)
    }
}
```

- Table-driven cases for method, path, body, headers, expected status and body.
- Test the middleware chain through the handler you serve, not each wrapper alone.
- For a client, start `httptest.NewServer` with a handler that returns what you want, and point the client at `srv.URL`. Close the server with `t.Cleanup(srv.Close)`.
- Check headers and status, not only the body. Check what happens on 4xx, 5xx, a slow server (context timeout) and a closed connection.

## Golden files

For large or structured output (rendered templates, CLI help, JSON), compare with a file in `testdata/` and add an `-update` flag to rewrite it:

```go
var update = flag.Bool("update", false, "rewrite golden files")

func TestRender(t *testing.T) {
    got := Render(input)
    golden := filepath.Join("testdata", "render.golden")
    if *update {
        if err := os.WriteFile(golden, got, 0o644); err != nil {
            t.Fatal(err)
        }
    }
    want, err := os.ReadFile(golden)
    if err != nil {
        t.Fatal(err)
    }
    if !bytes.Equal(got, want) {
        t.Errorf("output differs from %s\ngot:\n%s\nwant:\n%s", golden, got, want)
    }
}
```

Review a regenerated golden file like code. A golden file updated to make the test pass, without anyone reading the diff, is a test that checks nothing.

## Time, timers and goroutines

- Never use `time.Sleep` to wait for another goroutine. Wait on a channel, a `WaitGroup` or a condition.
- Where the `go` line has `testing/synctest`, it runs a test in a bubble with a fake clock: sleeps and timers advance instantly, and `synctest.Wait()` waits until all goroutines in the bubble are blocked. It makes time-based concurrent code deterministic. Use the form that matches your Go version.
- Inject a clock (`func() time.Time`) for code that reads the time.
- Leak checks: `go test -race`, and a leak checker library if the repository has one.

## Fuzzing

Fuzz parsers and anything that takes bytes or strings from outside. State a property that must hold for every input:

```go
func FuzzParse(f *testing.F) {
    f.Add("a=1")
    f.Add("")
    f.Fuzz(func(t *testing.T, in string) {
        v, err := Parse(in)
        if err != nil {
            return // rejecting input is fine
        }
        again, err := Parse(Format(v)) // round trip: format then parse gives the same value
        if err != nil || again != v {
            t.Errorf("round trip failed for %q: got %v, err %v", in, again, err)
        }
    })
}
```

Run `go test -fuzz=FuzzParse -fuzztime=30s`. Keep the failing inputs the fuzzer writes in the `testdata/fuzz/` folder so they can be committed with the fix as regression tests. Commit them only when the person asked for a commit, and say in one line which files go in.

## Integration tests and build tags

Keep slow or external tests apart from unit tests:

```go
//go:build integration

package store_test
```

Run with `go test -tags=integration ./...`. They read connection details from the environment and skip (`t.Skip`) with a clear message when it is not set. Each test creates and removes its own data, so tests can run in any order. Use a throwaway database or container the test starts and stops. Do not point a test at a shared or production database.

## Benchmarks

- One sub-benchmark per variant (`b.Run("size=1000", ...)`) so each variant has its own name in the output.
- Where the `go` line has `b.Loop()`, use `for b.Loop() { ... }`. Otherwise loop to `b.N` and call `b.ResetTimer()` after setup.
- `b.ReportAllocs()` or `-benchmem` for allocation counts.
- Compare runs with `benchstat` (a separate tool from `golang.org/x/perf`, not part of the Go distribution: use it if it is installed; if not, installing it follows rule 5 of `SKILL.md`), with enough repetitions (`-count=10`) to see the noise. A difference inside the noise is not a result.

## Examples

`func ExampleAdd() { ...; // Output: 5 }` is run by `go test` and compared with the comment. It is documentation that fails when it drifts. Use `// Unordered output:` for map-like output.

## Coverage

`go test -coverprofile=cover.out ./...` then `go tool cover -func=cover.out` or `-html=cover.out`. Coverage shows what no test ran. It does not show whether the assertions are good. Use it to find untested paths, not as a target to hit. If the project holds a minimum, it is a ratchet written in its test or constraints file. Do not invent a number, and do not exclude code from coverage to reach one.

## Commands

```
go test ./...                      all tests
go test -run 'TestX/case' ./pkg    one test or subtest
go test -race ./...                race detector
go test -count=1 ./...             skip the test cache
go test -short ./...               skip tests that check testing.Short()
go test -v -run TestX ./pkg        verbose, one test
go test -bench=. -benchmem ./...   benchmarks
go test -fuzz=FuzzX -fuzztime=30s  fuzz
go test -tags=integration ./...    integration tests
```

## Flaky test checklist

1. Run it many times: `go test -run TestX -count=50 -race`.
2. Look for shared state: package variables, a shared temp path, a fixed port, the environment.
3. Look for time: sleeps, `time.Now`, timeouts that are too tight for a busy machine.
4. Look for map iteration order and goroutine scheduling assumptions.
5. Fix the cause. Do not add retries, longer sleeps or `t.Skip`. A skipped test that was not yours to delete stays and gets reported.
