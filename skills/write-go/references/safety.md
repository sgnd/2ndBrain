# Go safety: nil, slices, maps, numbers, defer, zero values

Safety here means mistakes in normal code: panics, silent corruption, leaks. Attackers are a different topic (see `secure-go.md`).

## Contents

- Nil: pointers, interfaces, maps, slices, channels, functions
- Slices and maps: aliasing, retention, copies, iteration
- Numbers: conversion, division, floats, money
- Resources: defer, close, loops
- Zero values and construction
- Loop variables
- Generics and `any`
- Linters that catch these

## Nil

### The typed nil in an interface

An interface value holds a (type, value) pair. It equals `nil` only when both are empty. A nil pointer stored in an interface has a type, so the interface is not nil.

```go
// Bad: returns a non-nil error even when nothing went wrong
func validate(s string) error {
    var err *ValidationError
    if s == "" {
        err = &ValidationError{Field: "name"}
    }
    return err
}

// Good
func validate(s string) error {
    if s == "" {
        return &ValidationError{Field: "name"}
    }
    return nil
}
```

The same trap applies to any function that returns an interface. Return a literal `nil` on the empty path.

### What nil does for each type

| Type | Read or index | Write | `len` | `range` |
|---|---|---|---|---|
| map | zero value | panic | 0 | no iterations |
| slice | index panics | index panics; `append` works | 0 | no iterations |
| channel | blocks forever | blocks forever | 0 | blocks forever |
| func | call panics | n/a | n/a | n/a |
| pointer | field access panics | panics | n/a | n/a |

### Nil receivers and function fields

A method on a nil pointer runs, and panics only when it dereferences. Do not rely on that. If a nil receiver is a valid state (an optional logger), guard at the top of the method and document it. Otherwise treat nil as a bug.

A struct field of function type that may be unset needs a check at the call site, or a no-op default set in the constructor. The default is easier to read:

```go
func NewWorker() *Worker {
    return &Worker{onDone: func(string) {}}
}
```

### Nil in generic code

You cannot compare an unconstrained type parameter to `nil`. Constrain to pointer types, use `*T` as the parameter, or compare against the zero value (`var zero T`) and say what "empty" means.

## Slices and maps

### The append trap

A slice is a header (pointer, length, capacity). Two slices can share one array. `append` writes in place when capacity allows.

```go
a := make([]int, 3, 5)
b := append(a, 4)  // b shares a's array
b[0] = 99          // a[0] is now 99 too

b = append(a[:len(a):len(a)], 4) // full slice expression: forces a new array
```

### Retention

`data[:64]` keeps all of `data` alive. When you keep a small part of a large buffer, copy it:

```go
header := slices.Clone(data[:64])
```

### Defensive copies

Exported methods that return a slice or map hand out your internals. Keep the field unexported and return a copy.

```go
func (c *Config) Hosts() []string { return slices.Clone(c.hosts) }
```

Do the same on the way in: if you store a slice a caller gave you, copy it, or document that you take ownership.

### Iteration and deletion

- Map order is random on purpose. If order matters, sort the keys (`slices.Sorted(maps.Keys(m))` where available).
- Deleting from a map during `range` is allowed.
- Deleting from a slice while ranging skips elements. Use `slices.DeleteFunc`, or iterate backwards.
- Slices and maps cannot be compared with `==`. Use `slices.Equal`, `maps.Equal`, or the `Func` variants.

## Numbers

- Converting a wider integer to a narrower one wraps silently (with `n := int64(3_000_000_000)`, `int32(n)` is negative; the same conversion of a constant does not compile). Check the range first when the value comes from outside.
- Integer division and modulo by zero panic. Float division by zero gives `Inf` or `NaN`.
- Floats are not exact: `0.1+0.2 != 0.3`. Compare with a tolerance, or avoid floats for money (use integer minor units or a decimal type).
- `len` returns `int`. Converting to a smaller type for a size field needs the same range check.
- Sizes from outside (a length prefix in a file, a count in JSON) are untrusted. Bound them before you allocate (`make([]byte, n)`).

## Resources: defer, close, loops

- `defer` runs when the function returns, not at the end of the loop body. A loop that opens files and defers `Close` keeps them all open until the function ends. Move the body into a function.
- Close what you open: files, response bodies (`defer resp.Body.Close()`), rows, listeners. Check the error of `Close` on files you wrote to (data may only fail on close).
- `defer cancel()` right after every `context.WithCancel` or `WithTimeout`.
- `defer mu.Unlock()` right after `mu.Lock()`, unless the critical section is a one-liner.

## Zero values and construction

Design types so that `var x T` is usable: `sync.Mutex`, `bytes.Buffer` and `strings.Builder` are the model. When a field needs initialisation (a map), either create it lazily in the method that writes, or require a constructor and document that the zero value is not usable.

```go
func (c *Cache) Set(k string, v any) {
    c.mu.Lock()
    defer c.mu.Unlock()
    if c.data == nil {
        c.data = make(map[string]any)
    }
    c.data[k] = v
}
```

Constructors (`NewX`) return ready values and validate their arguments. Prefer them over `init()` for anything that can fail or has dependencies: `init` order across files is not something to rely on, and an `init` cannot return an error.

## Loop variables

From Go 1.22 each iteration has its own copy of the loop variable, if the module's `go` line is 1.22 or higher. Below that, closures and `&v` see the shared variable: copy it (`v := v`) or take `&items[i]`. Check `go.mod` before you write either form.

## Generics and `any`

- Prefer a generic function or a small interface over `any` when the set of types is known. The compiler then catches mismatches that `any` would turn into runtime panics.
- Use `any`, not `interface{}`, in new code.
- A type switch or `v, ok := x.(T)` is the safe way to use an `any` value.
- With reflection, check `Kind` before calling methods that panic on the wrong kind.

## Linters that catch these

`errcheck`, `forcetypeassert`, `nilerr`, `govet`, `staticcheck`, `bodyclose`, `sqlclosecheck`. If the repository runs golangci-lint, use its config. Linter names change between versions (for example `gosimple` merged into `staticcheck` in newer major versions). Read the config, do not paste a list from memory.
