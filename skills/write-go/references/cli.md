# Go command-line tools

Read this when you build or change a command-line program in Go. A good tool works in a pipe, in a script and in a terminal, and fails in ways a script can read.

## Contents

- Pick the framework
- Layout
- The root command
- Flags and arguments
- Configuration layers
- Output: stdout, stderr, formats, colour
- Exit codes
- Signals and cancellation
- Version
- Completions
- Testing commands
- Common mistakes

## Pick the framework

| Tool shape | Use |
|---|---|
| One purpose, few flags, no subcommands | Standard library `flag` |
| Subcommands, many flags, help, completions | The framework the repository already uses. If none: Cobra is the common choice, `urfave/cli` is another |
| Layered config (flag, env, file) | The repository's config approach. If none: a small hand-written loader is often enough. Viper is common but heavy |

Follow the repository first. Adding a framework to a tool that does not have one follows rule 4 of `SKILL.md`.

## Layout

```
mytool/
  cmd/mytool/
    main.go       only calls Execute (defined in root.go, same package) and maps the error to an exit code with exitCode
    root.go       root command, global flags, config init
    serve.go      one file per subcommand
    version.go
  internal/...    the real logic, importable and testable without the CLI
```

Keep the logic out of the command files. A command parses flags, builds inputs, calls a function in `internal`, and prints the result. Then tests do not need a terminal.

## The root command

With Cobra the settings that matter:

- `SilenceUsage: true`, so an ordinary runtime error does not print the full help text. Help is for `--help` and for usage errors.
- `SilenceErrors: true`, so you print the error once, in your own format, in `main`.
- `PersistentPreRunE` for work every subcommand needs (load config, set up logging). Return errors from it.
- Commands use `RunE` and return errors. They do not call `os.Exit`: deferred cleanup would not run and tests could not see the failure.

```go
func main() {
    if err := Execute(); err != nil {
        fmt.Fprintln(os.Stderr, "error:", err)
        os.Exit(exitCode(err))
    }
}
```

## Flags and arguments

- Persistent flags apply to every subcommand (`--config`, `--verbose`). Local flags belong to one command.
- Mark required flags as required, and say which flags exclude each other, in the framework's own way, so the error is the framework's, not yours.
- Validate positional arguments with the framework's validators (`NoArgs`, `ExactArgs(n)`, `MinimumNArgs(n)`, `RangeArgs(min, max)`) rather than hand-counting.
- Provide completion for flag values and arguments that have a known set.
- Flag names: lowercase with hyphens. Short flags only for the common ones.
- Destructive commands take a `--dry-run` where it makes sense and ask for confirmation in a terminal, with a flag to skip the prompt for scripts. The person decides, so do not make the skipping flag the default.

## Configuration layers

Resolve each setting in this order, highest first:

1. Command-line flag
2. Environment variable with a tool prefix (`MYTOOL_PORT`, never a bare `PORT`)
3. Config file (optional: a missing file is not an error)
4. Default in code

Every configurable flag has an env name and a file key that follow one naming rule. Document the three spellings in one table in the README. Secrets do not go in flags (they show up in the process list and in shell history): read them from an environment variable or a file path.

## Output: stdout, stderr, formats, colour

- Stdout is the program's result: it may be piped. Stderr is for logs, progress, warnings and errors.
- Write through `cmd.OutOrStdout()` and `cmd.ErrOrStderr()` (or an `io.Writer` you pass in), never directly to `os.Stdout`, so tests can capture output.
- Offer `--output json|table|plain` (or `--json`) for anything a script might read. JSON output is a contract: keep field names stable.
- Turn colour and progress bars off when stdout is not a terminal (check `os.Stdout.Stat()` for `ModeCharDevice`) and when `NO_COLOR` is set.
- Do not mix log lines into stdout.
- When the tool takes `--out FILE`, the result goes to the file and not to stdout, so a script knows where it is. Say in the help text that the two are exclusive, and let `--out -` mean stdout. Print a short "wrote FILE" line to stderr, not to stdout.
- A failed run must not leave a half-written output file that looks complete. Check at the start that the destination folder can be written to, so a bad path fails at once with a clear error, without touching the old target. Write to a temporary file in the same directory (`os.CreateTemp`; it is created with mode 0600, so set the wanted mode with `Chmod`), close it, check the error from `Close`, and only then `os.Rename` it over the target. On any error remove the temporary file and keep the old target as it was. Exit with a non-zero code.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | Success |
| 1 | General failure at run time |
| 2 | Usage error: bad flags or arguments |
| 64 to 78 | BSD `sysexits` categories, if you want finer detail |
| 126 | Found but cannot execute |
| 127 | Command or dependency not found |
| 128 + N | Killed by signal N (130 for Ctrl-C) |

Map errors to codes in one function. A typed error can carry its code. Document the codes you use.

A bad flag or a wrong number of arguments is a usage error and must exit with 2, not 1. Mark those errors with a type and let `exitCode` read it:

```go
type usageError struct{ err error }

func (e usageError) Error() string { return e.err.Error() }
func (e usageError) Unwrap() error { return e.err }

func exitCode(err error) int {
    var ue usageError
    switch {
    case errors.As(err, &ue):
        return 2
    case errors.Is(err, context.Canceled):
        return 130
    default:
        return 1
    }
}
```

With Cobra, wrap flag-parsing errors in `cmd.SetFlagErrorFunc(func(c *cobra.Command, err error) error { return usageError{err} })`, and wrap the argument validators the same way (a small function that calls `cobra.ExactArgs(n)` and wraps what it returns). The framework may report some usage errors (an unknown subcommand, a missing required flag) by another route than the flag error function, so do not assume. Check each case with a test: a bad flag, a missing required flag, an unknown subcommand and an extra argument must all give 2, a failure in the work itself must give 1, and wrap in `main` whatever does not (see "Testing commands").

## Signals and cancellation

Use `signal.NotifyContext(ctx, os.Interrupt, syscall.SIGTERM)` at the top and pass the context down. Long operations check `ctx.Done()`. On cancel, clean up and exit with 130 (interrupt) or the code you documented.

## Version

Embed the version at build time with `-ldflags "-X main.version=..."` from the tag, not a hard-coded string. A `version` command (and `--version`) prints version, commit and build date. For library-style builds you can also read `debug.ReadBuildInfo()`. Never tag or publish unasked. An explicit request to tag or publish is the yes for exactly that release: run the checks first, say in one line what is about to go out, do it, and report. Ask only when the request is wider (another tag, another audience) or the step cannot be undone and was not named. A request to tag covers the local tag; pushing it follows `ship-releases`, step 12.

## Completions

Cobra generates bash, zsh, fish and PowerShell completions. Add the `completion` command if the framework does not add it, and register completion functions for flags with a closed set of values.

## Testing commands

- Build the root command in a function (`newRootCmd()`), so each test gets a fresh one with no shared flag state.
- Set `cmd.SetOut(&buf)`, `cmd.SetErr(&errBuf)`, `cmd.SetArgs([]string{"serve", "--port", "9"})`, call `Execute()`, and assert on output and on the returned error.
- Test exit-code mapping on its own as a plain function, including that a usage error gives 2 and a run-time failure gives 1.
- Test the logic in `internal` without the CLI at all. Most tests should live there.
- A golden file for help text and for JSON output catches accidental changes to the contract (see `testing.md`).

## Common mistakes

| Mistake | Fix |
|---|---|
| `os.Exit` inside `RunE` | Return the error; exit in `main` |
| Writing to `os.Stdout` directly | `cmd.OutOrStdout()` |
| Logs on stdout | stderr |
| Full usage on every error | `SilenceUsage` |
| Bare env names (`PORT`) | Tool prefix |
| Config file required | Missing file is fine |
| Hard-coded version | `-ldflags` |
| No machine-readable output | `--output json` |
| Secret as a flag value | Env var or file path |
| Package-level flag variables shared across tests | Build the command per test |
