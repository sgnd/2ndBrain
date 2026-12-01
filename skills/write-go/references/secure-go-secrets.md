# Secure Go: secrets in code and configuration, worked examples

Adapted from `references/secrets.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

`secure-go.md` says no secret in source, flags, fixtures or errors. This file shows the code that follows from it. The agent that writes this code never reads, prints or pastes a secret value: it writes code that reads the value at run time and reports the missing name only.

## Secrets in source

Wrong, in a constant, a struct literal or a connection string:

```go
const jwtSecret = "my-super-secret-jwt-key"

var cfg = Config{APIKey: "abc123-xyz789", DatabaseURL: "postgres://app:Password123!@localhost:5432/db"}
```

A secret in source lives in version history, in every clone, in build logs and in backups, long after the line is deleted. Treat a secret that was committed as leaked: it must be rotated, not only removed.

Right, load at start-up, fail with the name of what is missing, never with the value:

```go
type Config struct {
    JWTSecret   []byte
    DatabaseURL string
}

func loadConfig() (*Config, error) {
    var missing []string
    get := func(name string) string {
        v := os.Getenv(name)
        if v == "" {
            missing = append(missing, name)
        }
        return v
    }
    cfg := &Config{
        JWTSecret:   []byte(get("JWT_SECRET")),
        DatabaseURL: get("DATABASE_URL"),
    }
    if len(missing) > 0 {
        return nil, fmt.Errorf("missing environment variables: %s", strings.Join(missing, ", "))
    }
    return cfg, nil
}
```

## Parts of a connection string

Wrong, the password written into the text:

```go
dsn := "user=postgres password=P@ssw0rd! dbname=mydb host=localhost"
```

Right, build the address from parts that you read, or read the whole string from the environment. A password with special characters breaks a URL unless it is escaped:

```go
u := url.URL{
    Scheme: "postgres",
    User:   url.UserPassword(os.Getenv("DB_USER"), os.Getenv("DB_PASSWORD")), // escapes special characters
    Host:   net.JoinHostPort(os.Getenv("DB_HOST"), "5432"),
    Path:   "/mydb",
    RawQuery: "sslmode=verify-full",
}
db, err := sql.Open("pgx", u.String()) // the driver name depends on the driver the repository uses
```

Do not log `u.String()` or the error of a failed connect without checking that the driver left the password out. `u.Redacted()` gives a form with the password replaced.

## Where the value comes from

| Source | Good for | Watch for |
|---|---|---|
| Environment variable | Simple services, containers | Child processes inherit it, a crash dump or a debug page can print the whole environment, and on Linux the same user (and root) can read it from `/proc/<pid>/environ` |
| A file whose path is in a variable (`DB_PASSWORD_FILE`) | Container secrets and mounted secret stores | File mode `0o400` for the service's user; read it once at start |
| A secret manager or key service | Many services, rotation, audit trail | Its credentials are now the secret to protect; use the platform identity of the workload where it has one |

Put the source behind a small interface so the code and its tests do not care which one it is:

```go
type SecretSource interface {
    Get(ctx context.Context, name string) (string, error)
}

type envSource struct{}

func (envSource) Get(_ context.Context, name string) (string, error) {
    v := os.Getenv(name)
    if v == "" {
        return "", fmt.Errorf("secret %q not set", name)
    }
    return v, nil
}
```

A secret-manager client implements the same method, takes the request context (not `context.TODO()`), and returns the value or an error that names the secret, not its content. The client's own credentials follow the same rules.

## Keeping secrets out of the repository

A `.gitignore` is the last net, not the plan. It keeps local files out:

```text
.env
.env.*
*.key
*.pem
*.p12
*.pfx
secrets/
credentials/
```

Commit an example file with the names and no values (`.env.example`). In tests use values that are obviously fake (`test-token-not-real`), never a real key with the last digits changed.

## Finding secrets already in the code

Patterns worth searching for in a review (report the file and line, never the matched value):

| Pattern | Example shape |
|---|---|
| Key-like assignments | `apiKey = "..."`, `secret = "..."`, `token = "..."`, `password = "..."` |
| Private keys | a line that starts `-----BEGIN` and contains `PRIVATE KEY` |
| Cloud keys | a long upper-case id that starts with a provider prefix |
| Connection strings | `scheme://user:password@host` |
| Signing secrets | `jwtSecret`, `signingKey`, `hmacKey` set to a string literal |

A secret scanner in the project's checks catches more than a search does. If one is not installed, name the tool and show the exact pinned command (`SKILL.md`, rule 5) before it is added.

## Separate environments

Wrong: one database password or signing key for staging and production, so a breach of the weaker environment opens the stronger one. Right: each environment has its own secrets in its own store, and the code reads the same names in every place.

## Checks

- [ ] No secret in source, in a test fixture, in a flag, in an example file or in an error message.
- [ ] Missing configuration is reported by name only, at start-up.
- [ ] A committed secret is treated as leaked and rotated.
- [ ] Each environment has its own secrets.
- [ ] No value was printed, logged or pasted while writing or testing this code.
