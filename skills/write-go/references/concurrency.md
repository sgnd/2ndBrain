# Go concurrency: goroutines, channels, sync, pipelines

Read this before you start a goroutine, add a channel, or touch shared state. Goroutines are cheap, not free: each one is a resource you own until it exits.

## Contents

- Principles
- Lifecycle: stop, wait, own
- Channels
- Select and timers
- Mutex, RWMutex, atomics, sync.Map
- sync.Once, sync.Pool, singleflight
- WaitGroup and errgroup
- Bounded work: worker pool and semaphore
- Pipelines and fan-out
- Graceful shutdown
- Leaks: how to find them
- Review checklist

## Principles

1. Every goroutine has a clear way to stop, and someone waits for it.
2. Do not add concurrency without a measured or obvious need. A synchronous function is easier to test and cannot leak.
3. Share by communicating when ownership moves (channels); protect with a mutex when many goroutines touch the same state.
4. Send values or immutable data on channels. A pointer on a channel is shared memory again.
5. The sender closes a channel. A receiver never closes.
6. Give channel parameters a direction (`chan<- T`, `<-chan T`). The compiler then catches misuse.
7. Unbuffered by default. Use a buffer when you can say why N is right and what happens when it fills. A buffer of 1 is normal for a "done" signal or a result that must not block the sender after the receiver has gone.
8. Select on `ctx.Done()` in every loop that blocks.

## Lifecycle: stop, wait, own

```go
// Bad: runs forever, cannot be stopped, cannot be waited for
func start() {
    go func() {
        for {
            doWork()
        }
    }()
}

// Good: stops with the context, the caller can wait
func start(ctx context.Context) *sync.WaitGroup {
    var wg sync.WaitGroup
    wg.Add(1) // before go, never inside the goroutine
    go func() {
        defer wg.Done()
        for {
            select {
            case <-ctx.Done():
                return
            default:
                doWork()
            }
        }
    }()
    return &wg
}
```

A goroutine that can panic needs its own `defer` with `recover` (see `errors.md`). A panic in a goroutine is not caught by the caller.

## Channels

| Rule | Why |
|---|---|
| Producer creates the channel, closes it with `defer close(ch)` | One owner, one close |
| Sending on a closed channel panics; receiving from a closed one returns the zero value | Use `v, ok := <-ch` or `range` |
| A nil channel blocks forever on send and receive | Initialise before use; a nil channel inside `select` is a deliberate way to turn a case off |
| Blocking send without `select` leaks when the receiver leaves | `select { case ch <- v: case <-ctx.Done(): return }` |

```go
func generate(ctx context.Context) <-chan int {
    ch := make(chan int)
    go func() {
        defer close(ch)
        for i := 0; ; i++ {
            select {
            case ch <- i:
            case <-ctx.Done():
                return
            }
        }
    }()
    return ch
}
```

## Select and timers

`time.After` in a loop creates a timer on every pass. Reuse one timer in long-running loops.

```go
timer := time.NewTimer(idle)
defer timer.Stop()
for {
    select {
    case msg := <-ch:
        handle(msg)
        if !timer.Stop() {
            select { case <-timer.C: default: }
        }
        timer.Reset(idle)
    case <-timer.C:
        handleIdle()
        timer.Reset(idle)
    case <-ctx.Done():
        return
    }
}
```

Newer Go versions changed timer semantics so `Reset` is simpler. Check the `go` line before you drop the drain.

For a one-off timeout, `context.WithTimeout` and `defer cancel()` is clearer than a timer.

## Mutex, RWMutex, atomics, sync.Map

| Tool | Use for | Traps |
|---|---|---|
| `sync.Mutex` | Protect struct fields | Keep the critical section short. Do not hold it across I/O, a channel operation, or a call into unknown code. Put it above the fields it guards and say so in a comment |
| `sync.RWMutex` | Many readers, rare writers | Never upgrade `RLock` to `Lock` while holding it (deadlock). Do not copy a struct that contains a mutex |
| `sync/atomic` typed values | Counters, flags, a pointer swapped as a whole | Only for single values. Two atomics do not make a consistent pair |
| `sync.Map` | Keys written once and read many times, or disjoint keys per goroutine | Otherwise a plain map with a mutex is clearer and often faster |

A plain map used from several goroutines without protection is a crash waiting to happen, not just a race.

## sync.Once, sync.Pool, singleflight

- `sync.Once` (or `OnceValue`, `OnceValues` where available) gives exactly-once initialisation under concurrency. Keep the error: a one-time init that discards its error hides failures.

```go
func (db *DB) conn() (*sql.DB, error) {
    db.once.Do(func() {
        db.c, db.err = sql.Open("postgres", db.dsn)
    })
    return db.c, db.err
}
```

- `sync.Pool` reuses temporary objects on hot paths. Always `Reset` before `Put`. Never return or keep `buf.Bytes()` of a pooled buffer after `Put`: the next `Get` reuses that memory. Copy first (`bytes.Clone`, `slices.Clone`).
- `singleflight` (from `golang.org/x/sync`) merges concurrent identical calls, which prevents a cache stampede.

## WaitGroup and errgroup

- `WaitGroup`: wait only. Newer Go versions add `wg.Go(func(){...})`, which does `Add` and `Done` for you. Check the `go` line.
- `errgroup.WithContext`: wait, return the first error, cancel the other goroutines through the derived context. `g.SetLimit(n)` bounds the number running. Use it only if the module already requires `golang.org/x/sync`: adding a module needs the person's yes. Otherwise use `sync.WaitGroup`, an error channel with room for every goroutine's error, and a semaphore channel.

```go
g, ctx := errgroup.WithContext(ctx)
g.SetLimit(8)
results := make([][]byte, len(urls))
for i, u := range urls {
    g.Go(func() error {
        b, err := fetch(ctx, u)
        if err != nil {
            return fmt.Errorf("fetching %s: %w", u, err)
        }
        results[i] = b // each goroutine writes its own index
        return nil
    })
}
if err := g.Wait(); err != nil {
    return nil, err
}
```

On a `go` line older than 1.22, copy `i, u := i, u` inside the loop first.

## Bounded work: worker pool and semaphore

Never start one goroutine per item of unbounded input. Bound it. A job can fail or panic, so each worker reports a result that carries an error, and a panic in one job is turned into that error instead of ending the program.

```go
type Result struct {
    Job Job
    Val Value
    Err error
}

// safeProcess runs one job. A panic becomes an error on that job's result:
// a panic in a worker goroutine is not caught by the caller.
func safeProcess(j Job) (r Result) {
    defer func() {
        if p := recover(); p != nil {
            r = Result{Job: j, Err: fmt.Errorf("job %v panicked: %v", j, p)}
        }
    }()
    val, err := process(j) // process returns (Value, error)
    return Result{Job: j, Val: val, Err: err}
}

func pool(ctx context.Context, jobs <-chan Job, n int) <-chan Result {
    out := make(chan Result)
    var wg sync.WaitGroup
    wg.Add(n)
    for i := 0; i < n; i++ {
        go func() {
            defer wg.Done()
            for {
                select {
                case j, ok := <-jobs:
                    if !ok {
                        return // jobs closed: no more work
                    }
                    select {
                    case out <- safeProcess(j):
                    case <-ctx.Done():
                        return
                    }
                case <-ctx.Done():
                    return
                }
            }
        }()
    }
    go func() { wg.Wait(); close(out) }() // closed by the one place that knows all senders are done
    return out
}
```

The caller ranges over the returned channel and decides what a failed result means: stop at the first error (cancel the context), or collect every error with `errors.Join` and report them together. Do not drop `Err` silently. The caller must also read `out` until it is closed, or cancel the context, or the workers block on their send.

A semaphore is a buffered channel of `struct{}` of size N: send to acquire, receive to release.

## Pipelines and fan-out

A pipeline is stages connected by channels. Each stage: receives from `in`, sends to `out`, closes `out` when `in` is closed or the context ends, and selects on `ctx.Done()` for every send. Fan-out is several goroutines reading one channel; fan-in is a merge that closes its output after all inputs end (use a `WaitGroup`). If the Go version supports range-over-func iterators, an iterator is often simpler than a channel for a sequential pipeline.

## Graceful shutdown

```go
ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
defer stop()

srv := &http.Server{Addr: addr, Handler: h /* plus the timeouts from secure-go.md */}
errCh := make(chan error, 1)
go func() { errCh <- srv.ListenAndServe() }()

select {
case err := <-errCh:
    return err
case <-ctx.Done():
}
shutdownCtx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
defer cancel()
return srv.Shutdown(shutdownCtx)
```

Return the error to `main`. Do not call `log.Fatal` or `os.Exit` deep inside a library function: deferred cleanup does not run.

## Leaks: how to find them

- Tests: the race detector (`go test -race`), and a leak checker such as `goleak` if the repository uses it. If it is not in `go.mod` yet, adding it follows rule 4 of `SKILL.md`.
- Running process: `runtime.NumGoroutine()` over time, and a goroutine dump (`/debug/pprof/goroutine?debug=2`, only on a port that is not public).
- Deterministic time in tests: `testing/synctest` where the `go` line has it (see `testing.md`).

## Review checklist

- [ ] Each `go` statement: how does it stop, who waits, who owns its channels.
- [ ] Each channel send and receive that can block is inside a `select` with `ctx.Done()`, or provably cannot block forever.
- [ ] `wg.Add` runs before `go`.
- [ ] No unbounded goroutine creation from external input.
- [ ] Shared maps, slices and struct fields have one owner or a lock. The lock does not span I/O.
- [ ] No `time.After` in a hot loop. No `time.Sleep` as synchronisation.
- [ ] Panics in goroutines are recovered where the goroutine is started.
- [ ] `-race` passes.
