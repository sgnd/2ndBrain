# Writing secure Go

This is the part of Go security that you apply while you write. It is not an audit. For reviewing a diff or a whole codebase, use `audit-security`. For habits that apply to every language (secrets, dependency policy), use `secure-code`. Where those skills and this one differ, the stricter rule stands (see "Which skill wins when two overlap" in the library `README.md`).

## Contents

- Three questions before you write
- Quick table
- Input and trust boundaries
- Commands, SQL, templates
- Files and paths
- Crypto and randomness
- HTTP servers and clients
- Secrets and logs
- Dependencies and tools
- Checklist
- Worked examples by area

## Three questions before you write

1. Where does untrusted data enter? (HTTP request, file, environment, a database row written by another service, a command-line argument)
2. What can the attacker control, and where does it end up? (a query, a command, a path, HTML, a URL you fetch)
3. If this check fails, what is the worst result? (data leak, code execution, takeover, outage)

Before you call something a vulnerability, trace the data to its origin. A SQL string built from a constant is not injection. A string built from a request field is. If upstream validation exists, the severity drops, but the code still should protect itself.

## Quick table

| Risk | Defence | Go tool |
|---|---|---|
| SQL injection | Placeholders keep data apart from code | `database/sql` with `?` or `$1` |
| Command injection | Pass arguments separately, no shell | `exec.Command(name, args...)` |
| Cross-site scripting | Context-aware escaping | `html/template` |
| Path traversal | Confine access to one root | `os.Root` (where the `go` line allows), or `filepath.IsLocal` plus checks |
| Timing leak on secrets | Constant-time compare | `crypto/subtle.ConstantTimeCompare` |
| Predictable tokens | Cryptographic randomness | `crypto/rand` |
| Weak password storage | Slow, salted hash | Argon2id or bcrypt from `golang.org/x/crypto` |
| Slow-client and big-body abuse | Timeouts and size limits | `http.Server` timeouts, `http.MaxBytesReader` |
| Server-side request forgery | Allow-list hosts, block internal ranges, limit redirects | Custom `http.Client` and dialer |
| Known-bad dependency | Vulnerability scan | `govulncheck` (installing it follows rule 5 of `SKILL.md`) |

## Input and trust boundaries

- Validate at the edge where data enters, with an allow-list of what is valid, not a block-list of what is bad. Inside the boundary, code can trust the validated type.
- Parse into types (`strconv`, `net/netip`, `time`, enums) and reject on failure. Do not pass raw strings deep into the system.
- Limit size and count everywhere: `http.MaxBytesReader` for bodies, `io.LimitReader` for streams, a maximum for list lengths and nesting depth.
- Decode JSON with `DisallowUnknownFields` when the contract is strict. Never deserialise untrusted data into types that run code.

## Commands, SQL, templates

```go
// SQL: data and code travel separately
row := db.QueryRowContext(ctx, "SELECT id FROM users WHERE email = $1", email)

// Command: no shell, arguments are not parsed
cmd := exec.CommandContext(ctx, "git", "log", "--", path)
```

- Never build SQL with `fmt.Sprintf` or `+` from input. If a table or column name must vary, map it from an allow-list in code.
- `exec.Command("sh", "-c", userInput)` is code execution. Do not. A leading `-` in a user-supplied argument can still be read as a flag: put `--` before it where the tool supports it.
- Use `html/template` for HTML, never `text/template`. Do not mark user data as `template.HTML`.
- Use the request context so work stops when the client leaves.

## Files and paths

- Joining a user-supplied name to a base with `filepath.Join` and checking `strings.HasPrefix` after `Clean` is not safe on its own (symlinks, `..`, prefix collisions such as `/data` and `/data-old`).
- Prefer `os.Root` (confines all access under one directory) where the `go` line has it. Otherwise: `filepath.IsLocal`, resolve symlinks, compare with `filepath.Rel`, and reject any result starting with `..`. This is a check followed by a use: it is not safe if other people can change the tree between the check and the open.
- Create files with the narrowest mode (`0o600` for private data, `0o644` for public). Create temp files with `os.CreateTemp`, not a fixed name in `/tmp`.
- Archives (zip, tar) from outside: check every entry name against the root, limit the total unpacked size and the file count.

## Crypto and randomness

- Never write your own cipher or protocol. Use `crypto/aes` with GCM (`cipher.NewGCM`) and a fresh random nonce per message (random nonces are safe only for a bounded number of messages per key: rotate the key well before that bound, or use a library that manages nonces), or `golang.org/x/crypto` primitives.
- `math/rand` is for simulations. Tokens, session ids, nonces and keys use `crypto/rand`.
- Password hashing: Argon2id or bcrypt with a cost chosen for the hardware. Not MD5, SHA-1 or a plain SHA-256.
- Compare MACs and secrets with `hmac.Equal` or `subtle.ConstantTimeCompare`.
- TLS: use the defaults of `crypto/tls`. Never set `InsecureSkipVerify: true` outside a throwaway local test.
- An ignored crypto error means the code may carry on unencrypted. Check them all and fail closed.

## HTTP servers and clients

Set every timeout. The zero value means no limit.

```go
srv := &http.Server{
    Addr:              addr,
    Handler:           mux,
    ReadHeaderTimeout: 5 * time.Second,
    ReadTimeout:       30 * time.Second,
    WriteTimeout:      30 * time.Second,
    IdleTimeout:       2 * time.Minute,
    MaxHeaderBytes:    1 << 20,
}
```

The numbers are examples. Pick values for the service, and use longer timeouts only on handlers that really stream.

- Clients: `http.Client{Timeout: ...}` or a per-request context. The default client has no timeout.
- Close response bodies. Read at most a bounded amount.
- Auth: check authorisation in every handler or in middleware that every route passes. Never trust headers such as `X-Forwarded-For` or a client-supplied role.
- Do not bind to all interfaces unless the service must be reachable that way.
- Browser-facing responses: set `Content-Type`, `X-Content-Type-Options: nosniff`, a `Content-Security-Policy`, and cookie flags `Secure`, `HttpOnly`, `SameSite`. Add CSRF protection for state-changing requests that rely on cookies.
- Redirect targets from input: allow-list them.
- Rate-limit logins and expensive endpoints.

## Secrets and logs

- No secret in source, in a flag, in a test fixture or in an error message. Read from the environment or a secrets store, and keep it out of logs.
- Do not log request bodies, tokens, passwords, full card numbers or personal data. Log ids.
- Strip or escape newlines in user data that goes into a log line (log injection).
- Return a generic error to the client, detailed error to the log.
- Secrets in memory: clear byte slices you control when you are done, if the threat model asks for it. Do not convert secrets to strings needlessly.

## Dependencies and tools

- Add a module only when you have to, and prefer the standard library. A request that names a module is the yes to adding it. Show the exact command with the pinned version and the changes to `go.mod` and `go.sum` (the `go` line must not change unless the person says yes to it). If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.
- Pin versions through `go.mod` and keep `go.sum` committed. Run `go mod verify`.
- `govulncheck ./...` finds known vulnerable calls. A static analyser such as `gosec` finds some patterns. If either is not installed, show the exact `go install` command with a pinned version (not `@latest`). If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.
- `go test -race` and fuzzing find a different class of bug than scanners do.

## Checklist

- [ ] Every input is validated at the edge, bounded in size, and parsed into a type.
- [ ] No SQL, command or HTML built by string concatenation from input.
- [ ] File access is confined to a root.
- [ ] Tokens and nonces come from `crypto/rand`. Secrets are compared in constant time.
- [ ] Every `http.Server` and `http.Client` has timeouts. Request bodies are size-limited.
- [ ] No secret or personal data in source, logs or error text.
- [ ] Errors from crypto, auth and parsing are checked and fail closed.
- [ ] No new dependency without a reason, and the exact `go get` command was shown to the person before it ran.

## Worked examples by area

This file holds the short rules. Each area below has a file with wrong and right code, the cases around the rule, and its own checks.

| Area | File |
|---|---|
| SQL lists and dynamic names, commands, templates, decoding | `secure-go-injection.md` |
| Files, archives, decompression, temporary files, modes | `secure-go-filesystem.md` |
| Primitives, AES-GCM, passwords, tokens, TLS, SSH | `secure-go-crypto.md` |
| Outbound requests (SSRF), redirects, listen address, debug endpoints, XML | `secure-go-network.md` |
| Headers, per-client limits, token and permission checks, mutual TLS | `secure-go-architecture.md` |
| Cookies and sessions | `secure-go-cookies.md` |
| Secrets in code and configuration | `secure-go-secrets.md` |
| Logs, client errors, error trackers, analytics | `secure-go-logging.md` |
| Sizes, numbers, `unsafe`, races | `secure-go-memory.md` |
