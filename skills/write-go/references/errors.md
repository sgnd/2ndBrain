# Go errors: create, wrap, inspect, handle once

Read this when you add or change error paths. Library names are examples. Follow the repository's own choices first.

## Contents

- Errors are values
- Messages
- Create: sentinel, typed, plain
- Wrap and inspect
- Join several errors
- Handle once: log or return
- Panic and recover
- Showing errors to people
- Logging errors
- Worked example

## Errors are values

A function that can fail returns `error` as its last result. The caller checks it before it touches the other results.

```go
data, err := os.ReadFile(path)
if err != nil {
    return fmt.Errorf("reading config %q: %w", path, err)
}
```

Dropping an error with `_` needs a reason in a comment. Two honest cases: best-effort cleanup (`_ = f.Close()` after the real error is already being returned) and writes to a `strings.Builder` or `bytes.Buffer`, which never fail. Everything else is handled.

## Messages

- Lowercase, no trailing full stop. They are joined into chains: `creating order: charging card: connection refused`.
- Name the operation, not the layer. Write `fetching user`, not `UserService: failed to fetch user`.
- Do not repeat what the wrapped error already says. `open x: no such file or directory` already names the file.
- Say what happened, not what the caller should do.

## Create: sentinel, typed, plain

| Situation | Strategy |
|---|---|
| Caller must recognise one condition | Sentinel: `var ErrNotFound = errors.New("not found")` |
| Caller needs data out of the error (field, code, retry-after) | Typed error with the fields |
| The error is only for a human or a log | `fmt.Errorf` or `errors.New`, no sentinel |
| You need stack traces, tenant or user context on every error | A library for it, only if the repository already uses one |

A typed error that wraps another one needs `Unwrap`, so `errors.Is` and `errors.As` can see through it:

```go
type QueryError struct {
    Query string
    Err   error
}

func (e *QueryError) Error() string { return fmt.Sprintf("query %q: %v", e.Query, e.Err) }
func (e *QueryError) Unwrap() error { return e.Err }
```

Sentinel errors are part of your package's API. Export one only when callers will need it, and keep the set small.

## Wrap and inspect

- `%w` keeps the chain. Use it inside your own module.
- `%v` cuts the chain. Use it at a public boundary when you do not want callers to depend on an inner error type (for example a library that wraps a database driver error).
- Test with `errors.Is(err, target)` for values and `errors.As(err, &target)` for types. A direct `==` or type assertion fails as soon as someone wraps the error. If the module's Go version offers `errors.AsType[T]`, it is the shorter form of `As`.
- `errors.Is(err, nil)` does not help with the typed-nil trap. That trap happens before the value reaches you (see `safety.md`).

```go
if errors.Is(err, sql.ErrNoRows) {
    return nil, ErrNotFound // translate at the layer that owns the meaning
}
var ve *ValidationError
if errors.As(err, &ve) {
    return badRequest(ve.Field, ve.Message)
}
```

## Join several errors

`errors.Join` combines independent failures into one value. It returns nil when the list is empty. `Is` and `As` see every member.

```go
func validate(u User) error {
    var errs []error
    if u.Name == "" {
        errs = append(errs, errors.New("name is required"))
    }
    if u.Email == "" {
        errs = append(errs, errors.New("email is required"))
    }
    return errors.Join(errs...)
}
```

Use it for validation of several fields and for closing several resources. Do not use it to hide the first failure of a sequence that should stop.

## Handle once: log or return

An error is handled once. Either return it (with context) or log it and stop. Doing both prints the same failure at every layer.

```go
// Bad: logs and returns, so the caller logs it again
if err := charge(id); err != nil {
    log.Printf("charge failed: %v", err)
    return fmt.Errorf("charging: %w", err)
}

// Good: add context and return; the top of the call chain logs once
if err := charge(id); err != nil {
    return fmt.Errorf("charging order %s: %w", id, err)
}
```

The places that finally handle an error: an HTTP handler, a CLI command's caller in `main`, a worker loop, a background goroutine. Those log (and map to a status or exit code).

## Panic and recover

- Panic for programmer errors and broken invariants, such as a `Must...` constructor that compiles a constant regular expression at start-up.
- Never panic for expected failures: timeouts, missing files, bad input.
- Recover at the edge of goroutines you own (HTTP middleware, worker loops), log the stack with `runtime/debug.Stack`, and turn it into an error response or a failed job. One bad request must not take the process down.
- A goroutine that you start with `go` and that can panic needs its own `defer recover`; a panic in it ignores the caller's recover.

## Showing errors to people

Translate internal errors into a short message for the user and keep the detail in the log. Never put stack traces, SQL text, file paths or hostnames in a response. In a command-line tool, show the one-line chain and mention the log or `--verbose` for more.

An error caused by a user action must not vanish into `log.Println`. Show it.

## Logging errors

- Use the repository's logger. If there is none, `log/slog` is in the standard library.
- Fixed message, changing parts as key-value attributes: `slog.Error("order failed", "error", err, "order_id", id)`.
- Do not put passwords, tokens, personal data or whole request bodies in error text or attributes.
- Levels: error for failures someone must look at, warn for recoverable oddities, info for lifecycle events, debug for noise.

## Worked example

Before:

```go
func Load(path string) *Config {
    data, _ := os.ReadFile(path)
    var c Config
    json.Unmarshal(data, &c)
    return &c
}
```

Problems: both errors dropped; a missing file gives an empty config; the caller cannot tell.

After:

```go
func Load(path string) (*Config, error) {
    data, err := os.ReadFile(path)
    if err != nil {
        return nil, fmt.Errorf("reading config %q: %w", path, err)
    }
    var c Config
    if err := json.Unmarshal(data, &c); err != nil {
        return nil, fmt.Errorf("parsing config %q: %w", path, err)
    }
    return &c, nil
}
```
