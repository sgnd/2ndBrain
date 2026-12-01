# Go idioms: types, interfaces, packages, allocation, tooling

Read this when you design a type or a package, or when a review comment says "not idiomatic". Clear beats clever. Go code should be boring in the best way.

## Contents

- Principles
- Interfaces
- Structs and constructors
- Functional options
- Embedding
- Packages and layout
- Context
- Allocation and performance habits
- Receivers and style
- Tooling

## Principles

| Idiom | Meaning |
|---|---|
| Make the zero value useful | `var x T` works, or a constructor says it does not |
| Accept interfaces, return structs | Parameters describe what you need; results are concrete so callers see everything |
| Errors are values | Handle them like any other value (see `errors.md`) |
| A little copying beats a little dependency | Do not import a module for ten lines |
| Return early | Handle the error first, keep the happy path unindented |
| Clear over clever | A nested closure that does what a plain `if` does is a bug waiting |
| Do not communicate by sharing memory when ownership moves | See `concurrency.md` |

## Interfaces

- Keep them small: one to three methods. Compose when you need more.
- Define an interface where it is used (the consumer), not where it is implemented. The implementation package then does not need to know it exists, and tests can fake it easily.
- Do not define an interface "for testing" when there is one implementation and no second user. Add it when the second user or the test shows up.
- Optional behaviour: check for a smaller interface with a type assertion (`if f, ok := w.(interface{ Flush() error }); ok { ... }`).

```go
// in package service, which consumes a store
type UserStore interface {
    Get(ctx context.Context, id string) (*User, error)
    Save(ctx context.Context, u *User) error
}

type Service struct{ store UserStore }
```

## Structs and constructors

- Unexported fields, exported methods. Callers use the methods.
- `NewX(deps) *X` for anything with dependencies or invariants. It validates and returns ready values.
- Pass dependencies in (database, clock, logger). Avoid package-level mutable state and `init()` side effects: they make tests depend on order and hide wiring.

```go
type Server struct{ db *sql.DB }

func NewServer(db *sql.DB) *Server { return &Server{db: db} }
```

## Functional options

When a constructor has several optional settings, options keep the call readable and the API stable:

```go
type Option func(*Server)

func WithTimeout(d time.Duration) Option { return func(s *Server) { s.timeout = d } }

func NewServer(addr string, opts ...Option) *Server {
    s := &Server{addr: addr, timeout: 30 * time.Second}
    for _, o := range opts {
        o(s)
    }
    return s
}
```

Do not use it for two optional arguments; a plain config struct is simpler.

## Embedding

Embedding promotes the inner type's methods. Use it to reuse behaviour (`sync.Mutex` in a struct is common; keep it unexported and named in a comment). Do not embed just to save typing: the inner type's methods become part of your public API.

## Packages and layout

- Package names: short, lowercase, no underscores, no `util` or `common`. The name is part of every call (`user.Get`), so avoid repeating it (`user.UserService`).
- `cmd/<name>/main.go` for binaries, `internal/` for code that must not be imported from outside, a package at the root or `pkg/` for the public library, `testdata/` for fixtures.
- Avoid import cycles by pointing dependencies one way: handlers depend on services depend on stores. Cross-cutting types live in the lowest package that needs them.
- One concern per file. Names follow the neighbours.
- Where module boundaries and layering are the question, use `design-system-of-code`.

## Context

- `ctx context.Context` is the first parameter of anything that does I/O or can block. Name it `ctx`.
- Do not store a context in a struct. Pass it down.
- `defer cancel()` after every derived context.
- Put only request-scoped values in a context, with an unexported key type. Not optional parameters.

## Allocation and performance habits

Measure before you tune (see the benchmark notes in `testing.md`). These habits are cheap and safe:

- Preallocate when the size is known: `make([]T, 0, len(in))`.
- `strings.Builder` or `strings.Join` instead of `+=` in a loop.
- Hoist `regexp.MustCompile` to a package variable.
- Do repeated work (parsing a template, building a lookup map) once, outside the hot loop.
- Pass large structs by pointer only when you need mutation or the copy is measured to cost; small structs by value.
- Do not add `sync.Pool` or manual caching without a benchmark that shows the gain.
- `sync.Pool` buffers must be copied out before `Put` (see `concurrency.md`).

## Receivers and style

- One receiver kind per type. If any method needs a pointer receiver, use pointer receivers for all.
- No naked returns in functions longer than a few lines.
- Do not panic for control flow.
- `gofmt` (or `goimports`) formatting is not negotiable. Do not hand-format.
- Comments explain why, and every exported name has a doc comment that starts with its name.
- Use `any`, not `interface{}`, and the `slices` and `maps` packages instead of hand-written helpers, where the `go` line has them.

## Tooling

Run what the repository runs. Typical commands:

```
gofmt -l .                  list files that need formatting
go vet ./...                standard static checks
staticcheck ./...           more checks, if installed
golangci-lint run           the repository's configured linters
go mod verify               checks downloaded modules against go.sum
go mod tidy -diff           shows what tidy would change, if the Go toolchain has -diff
go build ./... && go test -race ./...
```

`go mod tidy` itself rewrites `go.mod` and `go.sum` and may download modules: it is a change to the module files, not a check, so run it only when the task is to change dependencies and say so. If a tool is not installed, say so and follow rule 5 of `SKILL.md`: show the exact command with a pinned version; it runs when the person gave it with a pinned version or says yes to it. Linter names and settings change between major versions: read the repository's config file, and do not paste a config from memory.
