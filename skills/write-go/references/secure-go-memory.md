# Secure Go: numbers, memory and races, worked examples

Adapted from `references/memory-safety.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

Go checks array bounds and has no manual memory, so classic buffer overflows are rare. What remains is arithmetic that wraps, sizes that come from outside, unbounded growth, the `unsafe` package, and data races. `safety.md` covers these as bugs; this file covers the cases where an attacker chooses the input.

## A size computed from input

Wrong, the product can wrap to a small or negative number, and `make` then panics or allocates the wrong amount:

```go
func allocateBuffer(rows, cols int) []byte {
    return make([]byte, rows*cols)
}
```

Right, bound the inputs so the product cannot pass the limit, and reject negatives:

```go
const maxBuffer = 100 << 20 // 100 MiB

func allocateBuffer(rows, cols int) ([]byte, error) {
    if rows < 0 || cols < 0 {
        return nil, errors.New("negative size")
    }
    if rows != 0 && cols > maxBuffer/rows { // the same as rows*cols > maxBuffer, without the multiplication
        return nil, errors.New("buffer too large")
    }
    return make([]byte, rows*cols), nil
}
```

Dividing the limit is the check that cannot wrap. Checking `result/b != a` after the multiplication, as some examples do, is more fragile. For a sum of sizes, compare `a > max-b`. In general, a limit on every size that comes from outside (a length prefix, a count in JSON, a `Content-Length`) is the rule, and the overflow check is part of applying it. For 64-bit arithmetic with a carry, `math/bits.Mul64` and `bits.Add64` report overflow.

## Numbers that grow without bound

`math/big` values have no fixed size. A loop that multiplies fractions, or an exponent that comes from outside, can grow a number until memory runs out.

Wrong:

```go
func product(n int) *big.Rat {
    r := big.NewRat(1, 1)
    for i := 0; i < n; i++ { // n from the client
        r.Mul(r, big.NewRat(int64(i+1), int64(i+2)))
    }
    return r
}
```

Right, limit the work and the size of the result:

```go
const maxSteps, maxBits = 10_000, 4096

func product(n int) (*big.Rat, error) {
    if n < 0 || n > maxSteps {
        return nil, errors.New("too many steps")
    }
    r := big.NewRat(1, 1)
    for i := 0; i < n; i++ {
        r.Mul(r, big.NewRat(int64(i+1), int64(i+2)))
        if r.Num().BitLen() > maxBits || r.Denom().BitLen() > maxBits {
            return nil, errors.New("number too large")
        }
    }
    return r, nil
}
```

The same applies to `Int.Exp` with an exponent from outside, to repeated string doubling, and to a map or slice that grows from each request: put a cap on the count, and drop old entries.

## Overlapping slices

Some guides warn that `copy` between overlapping slices corrupts data and show an overlap check built on `unsafe`. In Go the built-in `copy` handles overlap correctly, like `memmove`, so the check is not needed:

```go
copy(buf[2:], buf[:len(buf)-2]) // fine: copy handles the overlap
```

The real aliasing trouble is two owners of one backing array, where a change through one slice shows up in the other: see "Slices and maps" in `safety.md`. Copy with `slices.Clone` when you hand a slice to code that may keep or change it.

## The `unsafe` package

`unsafe` removes the checks the language gives you. Keep it out of application code. If a library needs it, it is reviewed, tested with the race detector, and wrapped so that callers cannot misuse it.

Wrong, copying the header of a string by hand:

```go
func stringToBytes(s string) []byte {
    return (*[0x7fffffff]byte)(unsafe.Pointer((*reflect.StringHeader)(unsafe.Pointer(&s)).Data))[:len(s):len(s)]
}

func bitsToFloat(v uint64) float64 {
    return *(*float64)(unsafe.Pointer(&v))
}
```

Right:

```go
b := []byte(s)                      // a copy; the cost is small until a profile says otherwise
f := math.Float64frombits(v)        // the standard function for exactly this
```

If a profile shows the copy matters, `unsafe.String` and `unsafe.StringData` (Go 1.20 and later) are the supported forms, and the result must never be changed, because strings are read-only.

## Data races

A data race (two goroutines, one write, no synchronisation) can corrupt memory in a way that changes behaviour, including an authorization check read halfway through an update.

Wrong:

```go
type Counter struct{ value int }

func (c *Counter) Increment() { c.value++ } // two goroutines can lose updates or tear a value
```

Right:

```go
type Counter struct{ value atomic.Int64 } // Go 1.19 and later

func (c *Counter) Increment() { c.value.Add(1) }
```

Use a `sync.Mutex` when several fields change together. Run the tests with the race detector (`go test -race ./...`), and treat a report as a defect to fix, not noise. A check followed by an action on shared state (does the file exist, then create it) is a race of the same family; do both in one step (`os.OpenFile` with `O_EXCL`), or hold a lock across both.

## Checks

- [ ] Every size from outside is bounded before it is multiplied, added or allocated.
- [ ] Loops and `math/big` operations that depend on input have a step limit and a size limit.
- [ ] No `unsafe` in application code.
- [ ] Shared state has a lock or an atomic, and the tests run with `-race`.
