# Secure Go: service layers, headers, limits and sign-in, worked examples

Adapted from `references/architecture.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

`secure-go.md` says to set timeouts, bound bodies, check authorisation in every handler and rate-limit logins. This file shows the middleware and the checks for a Go service that answers browsers or other services: response headers, per-client limits, token checks, service-to-service identity and the habits that fail. Cookies are in `secure-go-cookies.md`, hashing and keys in `secure-go-crypto.md`, outbound requests in `secure-go-network.md`.

## Layers

One control fails sometimes. Put each risk behind more than one layer, and write down which layer is meant to stop it.

| Layer | Controls | Where in Go |
|---|---|---|
| Edge | Rate limits, a proxy or firewall in front | Middleware, plus the proxy's own limits |
| Network | TLS, mutual TLS between services, no public listeners that need none | `crypto/tls`, the listen address |
| Application | Input checks, authentication, authorisation, safe output | Handlers and middleware |
| Data | Encryption of what is stored, narrow database rights, backups | `secure-go-crypto.md`, the database role |

## Response headers

Set them in one middleware that every route passes, so no handler forgets.

```go
func securityHeaders(next http.Handler) http.Handler {
    return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
        h := w.Header()
        h.Set("Content-Security-Policy", "default-src 'self'; frame-ancestors 'none'")
        h.Set("X-Content-Type-Options", "nosniff")
        h.Set("Referrer-Policy", "strict-origin-when-cross-origin")
        h.Set("Permissions-Policy", "geolocation=(), microphone=(), camera=()")
        h.Set("Strict-Transport-Security", "max-age=31536000; includeSubDomains") // only where the site is served over HTTPS
        next.ServeHTTP(w, r)
    })
}
```

| Header | What it stops | Notes |
|---|---|---|
| `Content-Security-Policy` | Script from places you did not list, so a cross-site scripting hole does less | Start strict (`default-src 'self'`) and open only what a page needs. `frame-ancestors 'none'` stops framing (clickjacking) and replaces `X-Frame-Options`. |
| `X-Content-Type-Options: nosniff` | The browser guessing a type and running an upload as a script | Set a correct `Content-Type` as well. |
| `Strict-Transport-Security` | A downgrade to plain HTTP after the first visit | Only on HTTPS responses. `includeSubDomains` binds every subdomain: check that all of them serve HTTPS first. A proxy may set it for you: set it in one place. |
| `Referrer-Policy` | Full addresses (with ids or tokens in the path) going to other sites | |
| `Permissions-Policy` | Browser features the page does not use | Name the features you do not need. |
| `X-Frame-Options: DENY` | Framing in old browsers | Optional beside `frame-ancestors`. |

A JSON API that no browser renders still gains from `nosniff`, and from `Cache-Control: no-store` on responses with private data. Do not allow `Access-Control-Allow-Origin: *` together with credentials, and do not decide an origin by a substring match: compare against a fixed list.

## Limits per client

`rate.NewLimiter` from `golang.org/x/time/rate` is a token bucket. One limiter for the whole service lets a single abuser use up everyone's share, so key it by client. A map keyed by address grows with every new address, so it needs eviction.

```go
type clientLimit struct {
    limiter  *rate.Limiter
    lastSeen time.Time
}

type ClientLimits struct {
    mu      sync.Mutex
    clients map[string]*clientLimit
    rps     rate.Limit
    burst   int
}

func NewClientLimits(rps rate.Limit, burst int) *ClientLimits {
    return &ClientLimits{clients: make(map[string]*clientLimit), rps: rps, burst: burst}
}

func (c *ClientLimits) allow(key string) bool {
    c.mu.Lock()
    defer c.mu.Unlock()
    cl, ok := c.clients[key]
    if !ok {
        cl = &clientLimit{limiter: rate.NewLimiter(c.rps, c.burst)}
        c.clients[key] = cl
    }
    cl.lastSeen = time.Now()
    return cl.limiter.Allow()
}

// Evict drops clients that have been quiet for idle. It returns when ctx ends.
func (c *ClientLimits) Evict(ctx context.Context, every, idle time.Duration) {
    t := time.NewTicker(every)
    defer t.Stop()
    for {
        select {
        case <-ctx.Done():
            return
        case <-t.C:
            c.mu.Lock()
            for k, cl := range c.clients {
                if time.Since(cl.lastSeen) > idle {
                    delete(c.clients, k)
                }
            }
            c.mu.Unlock()
        }
    }
}

func (c *ClientLimits) Middleware(next http.Handler) http.Handler {
    return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
        host, _, err := net.SplitHostPort(r.RemoteAddr)
        if err != nil {
            host = r.RemoteAddr
        }
        if !c.allow(host) {
            w.Header().Set("Retry-After", "1")
            http.Error(w, "too many requests", http.StatusTooManyRequests)
            return
        }
        next.ServeHTTP(w, r)
    })
}
```

- Behind a proxy, `r.RemoteAddr` is the proxy. Read a forwarded address only from a proxy you run, and only the entry your proxy added. A client can send any `X-Forwarded-For` itself.
- Use a stricter limiter on sign-in, password reset and other costly endpoints, and key it by account as well as by address.
- Counters in memory are per process. With several instances the real limit is the limit times the instances: use a shared store when the limit must be exact.
- Cap bodies in the same way, once for all routes:

```go
func maxBody(n int64, next http.Handler) http.Handler {
    return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
        r.Body = http.MaxBytesReader(w, r.Body, n)
        next.ServeHTTP(w, r)
    })
}
```

## Who is calling: checking a token

Take the person from a verified token, never from a header the client can write. If the repository uses a JWT library, pin everything the library lets you pin. This example uses `golang-jwt/jwt` v5 (use the repository's own library and version; item 4 of "Follow the repository first" in `SKILL.md` governs adding one):

```go
func newVerifier(key *rsa.PublicKey, issuer, audience string) func(authHeader string) (*jwt.RegisteredClaims, error) {
    return func(authHeader string) (*jwt.RegisteredClaims, error) {
        raw, ok := strings.CutPrefix(authHeader, "Bearer ")
        if !ok || raw == "" {
            return nil, errors.New("missing bearer token")
        }
        claims := &jwt.RegisteredClaims{}
        _, err := jwt.ParseWithClaims(raw, claims,
            func(*jwt.Token) (any, error) { return key, nil }, // the key is fixed by the server, not chosen by the token
            jwt.WithValidMethods([]string{"RS256"}),           // one algorithm, named by you
            jwt.WithIssuer(issuer),
            jwt.WithAudience(audience),
            jwt.WithExpirationRequired(),
        )
        if err != nil {
            return nil, fmt.Errorf("invalid token: %w", err)
        }
        return claims, nil
    }
}
```

Why each part is there:

- The algorithm is named by the server. If the token chooses it, an attacker can switch an RSA token to an HMAC one and sign it with your public key, which anyone has (algorithm confusion), or use `none`.
- The key comes from the server. A header such as `kid` may select among keys that you hold, but must not name a file or an address (`jku`, `x5u`).
- Issuer, audience and expiry are required. A valid token that was made for another service is not valid here.
- Keep access tokens short-lived (minutes), and renew with a refresh token that you can revoke. A signature alone cannot be taken back.
- The caller gets a plain 401. The reason goes to the log.

## Who may do this: checking permission

Check it on every request, on the resource, on the server. A route that checks the login but not the owner lets any signed-in person read anyone's data (object-level authorisation, the "IDOR" bug).

```go
type claimsKey struct{} // an unexported key type, so no other package can collide

func requireAuth(verify func(string) (*jwt.RegisteredClaims, error), next http.Handler) http.Handler {
    return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
        claims, err := verify(r.Header.Get("Authorization"))
        if err != nil {
            slog.Info("auth refused", "path", r.URL.Path, "error", err)
            http.Error(w, "unauthorized", http.StatusUnauthorized)
            return
        }
        ctx := context.WithValue(r.Context(), claimsKey{}, claims)
        next.ServeHTTP(w, r.WithContext(ctx))
    })
}

func (s *Server) getInvoice(w http.ResponseWriter, r *http.Request) {
    claims, ok := r.Context().Value(claimsKey{}).(*jwt.RegisteredClaims)
    if !ok {
        http.Error(w, "unauthorized", http.StatusUnauthorized)
        return
    }
    inv, err := s.store.Invoice(r.Context(), r.PathValue("id")) // PathValue: Go 1.22
    if err != nil || inv.OwnerID != claims.Subject {
        http.NotFound(w, r) // the same answer for "missing" and "not yours", so ids cannot be probed
        return
    }
    writeJSON(w, inv)
}
```

- Make "no rule" mean "no access": a route is public only because the code says so.
- Log who did what to which resource, with ids and never with tokens or personal data. The log is how an action is traced later.
- A role check on a header (`X-Is-Admin: true`), or a check that exists only in the browser's script, protects nothing. Any client can send the header or skip the script.

## Service to service: mutual TLS

When two services of yours call each other, each side proves who it is with a certificate from a certificate authority that you run, so being on the same network gives no access.

```go
func clientTLS(caFile, certFile, keyFile string) (*tls.Config, error) {
    caPEM, err := os.ReadFile(caFile)
    if err != nil {
        return nil, err
    }
    pool := x509.NewCertPool()
    if !pool.AppendCertsFromPEM(caPEM) {
        return nil, fmt.Errorf("no certificate found in %s", caFile)
    }
    cert, err := tls.LoadX509KeyPair(certFile, keyFile)
    if err != nil {
        return nil, err
    }
    return &tls.Config{
        Certificates: []tls.Certificate{cert},
        RootCAs:      pool, // the servers this client trusts
        MinVersion:   tls.VersionTLS12,
    }, nil
}

func serverTLS(caFile, certFile, keyFile string) (*tls.Config, error) {
    cfg, err := clientTLS(caFile, certFile, keyFile)
    if err != nil {
        return nil, err
    }
    cfg.ClientCAs = cfg.RootCAs // the clients this server accepts
    cfg.ClientAuth = tls.RequireAndVerifyClientCert
    return cfg, nil
}
```

A valid certificate says the caller belongs to your authority, not that it may call this endpoint. After the handshake, read the verified name (`r.TLS.PeerCertificates[0]`, its DNS or URI names) and check it against what this route allows. Issue short-lived certificates and reload them without a restart (`GetCertificate` and `GetClientCertificate` on the config).

## Other ways to sign in

| Use | Pattern | Notes |
|---|---|---|
| Browser application | Authorisation-code flow with PKCE through OpenID Connect | `golang.org/x/oauth2` is the usual client; use the identity service the products already share |
| API for other programs | Short-lived signed tokens with refresh | As above |
| Service to service | Mutual TLS | As above |
| Scripts and automation | A long random API key, stored only as a hash and compared in constant time | A limit by address is an extra layer, not the check. The key shows once at creation. |
| High-risk actions | A second factor, ideally hardware keys (WebAuthn) | Ask for it again at the action, not only at login |

## Habits that fail

| Habit | Why it fails | Instead |
|---|---|---|
| A hidden admin address | Found by guessing, logs or the source | Authenticate and authorise every endpoint |
| Trusting `X-Forwarded-For`, `X-User` or any client header | The client writes them | Identity from the verified token; proxy headers only from your own proxy |
| A permission check in the browser | Any HTTP client skips it | The check in the handler |
| The same secret in staging and production | A breach of staging opens production | One set per environment (`secure-go-secrets.md`) |
| `ct, _ := encrypt(data)` | The code carries on unencrypted | Check the error and stop |
| Home-made encryption | Nobody has analysed it | `secure-go-crypto.md` |
| The error text of the database in a response | It maps your system for an attacker | A fixed message and a reference; detail in the log (`secure-go-logging.md`) |

## Checks

- [ ] Every response goes through the headers middleware; HSTS only where HTTPS is served.
- [ ] Requests are limited per client, with stricter limits on sign-in; the limiter map has eviction; a forwarded address is read only from your own proxy.
- [ ] Tokens are verified with a pinned algorithm, a server-held key, issuer, audience and expiry; the client gets a plain 401.
- [ ] Every handler that returns or changes a resource checks that this caller may touch that resource; a missing and a forbidden resource look the same.
- [ ] Service-to-service calls use mutual TLS or another proof of identity, and the route checks the name it proved.
- [ ] No role or identity comes from a header the client can set.
