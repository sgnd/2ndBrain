# Secure Go: logs and data that leaves the process, worked examples

Adapted from `references/logging.md` and `references/third-party.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

`secure-go.md` says not to log secrets and to return a generic error to the client. This file shows how, and covers the other places data leaves your process: error trackers, analytics and any service you send events to. A log is a copy of your data with weaker protection than the database: more people can read it, and it is kept in more places.

## A struct in a log line

Wrong, `%+v` prints every field, including the password and the token:

```go
log.Printf("user logged in: %+v", user)
```

Right, name the fields you want, and log ids rather than people:

```go
logger.Info("user logged in", "user_id", user.ID)
```

Better, make the type safe wherever it is logged. A type that implements `slog.LogValuer` decides what the logger sees:

```go
type User struct {
    ID       string
    Email    string
    Password string
    Token    string
}

// LogValue limits what any slog call prints for a User
func (u User) LogValue() slog.Value {
    return slog.GroupValue(slog.String("id", u.ID))
}
```

```go
logger.Info("user logged in", "user", user) // prints the id only
```

This protects the call sites you forgot. It does not catch `fmt.Sprintf("%+v", user)` or a log line built by hand.

## A value from the client in a log line

A line break in a value lets a client write a fake line into a text log (log injection).

Wrong:

```go
log.Printf("login failed for %s", username) // username "bob\n2026-12-01 INFO admin login ok"
```

Right, use a structured handler, which quotes or escapes values, and cut the length:

```go
logger := slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{Level: slog.LevelInfo}))
logger.Warn("login failed", "username", truncate(username, 64)) // truncate: your own helper that cuts to n runes
```

With the standard `log` package, print the value with `%q`, which escapes control characters: `log.Printf("login failed for %q", username)`. If you must keep a value in plain text, remove all control characters, including the line break. (A sanitizer that keeps `\n` and `\t`, as some examples do, still lets a line break through.)

## An error in the response

Wrong, the client sees the database error, the table and the query:

```go
http.Error(w, "Error: "+err.Error(), http.StatusInternalServerError)
```

Right, detail in the log, a fixed message and a correlation id for the client:

```go
id := newRequestID()
logger.Error("create order failed", "error", err, "request_id", id)
http.Error(w, "Internal error, reference "+id, http.StatusInternalServerError)
```

The person can quote the reference to support, and you find the line. A wrapped error (`%w`) that is returned to a caller inside the process is fine: the rule is about what crosses to the client.

## Settings of the logger

| Setting | Why |
|---|---|
| Structured output (JSON or key-value) | Values are quoted, so injection is harder, and fields can be filtered |
| A level policy: errors always, debug off in production | Debug lines hold the most data |
| `AddSource: false` unless needed | File paths and line numbers of your code help an attacker a little and fill the log |
| Log files at mode `0o600` or `0o640`, rotated | Private data, and a full disk stops the service |
| Access logs apart from error logs | Different readers, different retention |

Request bodies, authorization headers, cookies, card numbers and full personal records stay out of logs, at every level.

## Error trackers

An error tracker collects the error, the request, the headers and what the code attached. Left at its defaults it can send `Authorization` headers, cookies and form fields to another company.

Wrong, the default capture:

```go
sentry.CaptureException(err) // with the HTTP integration, the request (headers, cookies, body) goes with it
```

Right, scrub before sending. The names below are the Sentry client's; other clients have an equal hook (a before-send or a filter):

```go
err := sentry.Init(sentry.ClientOptions{
    Dsn:            os.Getenv("SENTRY_DSN"), // from the environment or the secret store
    SendDefaultPII: false,
    BeforeSend: func(event *sentry.Event, _ *sentry.EventHint) *sentry.Event {
        if event.Request != nil {
            delete(event.Request.Headers, "Authorization")
            delete(event.Request.Headers, "Cookie")
            event.Request.Cookies = ""
            event.Request.Data = "" // the body
        }
        return event
    },
})
```

## Analytics and events

Wrong, the person is the event:

```go
analytics.Track("signed_up", map[string]any{"email": u.Email, "phone": u.Phone, "address": u.Address})
```

Right, an internal id and facts about the plan:

```go
analytics.Track("signed_up", map[string]any{"user_id": u.ID, "plan": u.Plan, "country": u.CountryCode})
```

- A hash of an email is still personal data: addresses can be guessed and hashed again. When a service needs to match people across systems, use a keyed hash (`HMAC` with a key that stays with you), or a random id you assign.
- Filter on a list of allowed fields, not a list of forbidden names. A filter that redacts keys containing `password` or `email` misses the field called `contact` or `data`:

```go
var allowedFields = map[string]bool{"user_id": true, "plan": true, "country": true}

func filterEvent(in map[string]any) map[string]any {
    out := make(map[string]any, len(in))
    for k, v := range in {
        if allowedFields[k] {
            out[k] = v
        }
    }
    return out
}
```

## Before you connect a service

Each new service that receives data is a decision, not a library call:

- [ ] What data is sent, field by field? Remove personal data that the purpose does not need.
- [ ] Where is it stored (country), and for how long? Does that match what you promised users and what the law asks?
- [ ] Can a person's data be deleted from it on request?
- [ ] Does the service's own terms allow it to use your data for itself?
- [ ] Is consent needed, and where is it recorded?
- [ ] Is the key or token for the service in the secret store?

Telemetry libraries (traces, metrics, search and analytics services) send what the code gives them: span attributes, query text and URLs can hold personal data, so apply the same field list.

## Checks

- [ ] No call logs a whole struct, a request body, a header set or a secret.
- [ ] Values from clients reach the log through a structured handler or `%q`.
- [ ] A client sees a fixed message and a reference, never the internal error.
- [ ] Error trackers and analytics have a scrub hook or a field allow-list, and the keys come from the environment.
