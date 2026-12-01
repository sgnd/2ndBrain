# Secure Go: network and web, worked examples

Adapted from `references/network.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

`secure-go.md` already has the server timeouts, the constant-time compare and the body limit; they are not repeated here. This file adds the cases that are not there: outbound requests (SSRF), redirects, the listen address, debug endpoints, XML and input patterns. Cookies are in `secure-go-cookies.md`, headers and rate limits in `secure-go-architecture.md`.

## Fetching a URL that someone else chose (SSRF)

Wrong, the server fetches whatever it is told:

```go
target := r.URL.Query().Get("url")
resp, err := http.Get(target) // can reach 127.0.0.1, an internal admin page, the cloud metadata address
```

A check on the URL text is not enough. A name such as `internal.example.com` can resolve to a private address, a public name can be changed to a private address between your check and the connection (DNS rebinding), and a redirect can lead inside. Check the address the connection really uses, in the dialer:

```go
func newOutboundClient() *http.Client {
    dialer := &net.Dialer{
        Timeout: 5 * time.Second,
        // Control runs after name resolution, with the real address, for every connection and every redirect
        Control: func(network, address string, _ syscall.RawConn) error {
            host, _, err := net.SplitHostPort(address)
            if err != nil {
                return err
            }
            ip, err := netip.ParseAddr(host)
            if err != nil {
                return err
            }
            ip = ip.Unmap()
            if ip.IsLoopback() || ip.IsPrivate() || ip.IsLinkLocalUnicast() || // link-local holds 169.254.169.254
                ip.IsMulticast() || ip.IsUnspecified() {
                return fmt.Errorf("blocked address %s", ip)
            }
            return nil
        },
    }
    return &http.Client{
        Timeout:   10 * time.Second,
        Transport: &http.Transport{DialContext: dialer.DialContext},
        CheckRedirect: func(req *http.Request, via []*http.Request) error {
            if len(via) >= 3 {
                return errors.New("too many redirects")
            }
            return checkURL(req.URL)
        },
    }
}

func checkURL(u *url.URL) error {
    if u.Scheme != "https" && u.Scheme != "http" {
        return errors.New("scheme not allowed")
    }
    if !allowedHosts[u.Hostname()] { // the strongest rule: a list of hosts you chose
        return errors.New("host not allowed")
    }
    return nil
}
```

- A list of allowed hosts is stronger than a list of blocked addresses. Use the dialer check as the second layer, and when the list cannot be made (the feature is "fetch any URL"), as the first.
- Add the carrier-grade range `100.64.0.0/10`, which `IsPrivate` does not cover, if your network uses it.
- A client that goes through a proxy dials the proxy, not the target: do the check at the proxy then.
- Cap the size of what comes back (`io.LimitReader`, reading one byte more than the limit so that you can tell a cut body from one that fits) and close the body.
- Do not let a request choose the credentials the outbound call carries. A fetched URL gets no `Authorization` header or cookie of yours.

## Redirecting to an address from the request

Wrong:

```go
http.Redirect(w, r, r.URL.Query().Get("next"), http.StatusFound) // phishing through your domain
```

Right, accept only a path on your own site:

```go
func safeNext(next string) string {
    u, err := url.Parse(next)
    if err != nil || u.Scheme != "" || u.Host != "" || !strings.HasPrefix(u.Path, "/") ||
        strings.HasPrefix(next, "//") || strings.HasPrefix(next, `/\`) {
        return "/"
    }
    return u.RequestURI()
}
```

```go
http.Redirect(w, r, safeNext(r.URL.Query().Get("next")), http.StatusFound)
```

`//evil.example` and `/\evil.example` look like paths and are read by browsers as another host, which is why they are rejected. If an absolute address is needed (a return to another product of yours), look the host up in a fixed list.

## The listen address

Wrong where the service is meant for the same machine or the internal network only:

```go
ln, _ := net.Listen("tcp", "0.0.0.0:8080") // every interface, including the public one
```

Right:

```go
ln, err := net.Listen("tcp", "127.0.0.1:8080") // this machine only
// or the one internal address: "10.0.1.5:8080"
```

A service that must be reachable from outside listens on all interfaces on purpose, behind a firewall or proxy, and the choice is written down.

## Debug endpoints

Wrong, importing `net/http/pprof` for its side effect registers `/debug/pprof` on the default mux, which a public server may serve:

```go
import _ "net/http/pprof"
```

```go
http.ListenAndServe(":8080", nil) // serves DefaultServeMux, now with /debug/pprof
```

Right, a separate mux on a private address, and the public server uses its own mux:

```go
func startDebugServer() *http.Server {
    mux := http.NewServeMux()
    mux.HandleFunc("/debug/pprof/", pprof.Index)
    mux.HandleFunc("/debug/pprof/cmdline", pprof.Cmdline)
    mux.HandleFunc("/debug/pprof/profile", pprof.Profile)
    mux.HandleFunc("/debug/pprof/symbol", pprof.Symbol)
    mux.HandleFunc("/debug/pprof/trace", pprof.Trace)
    srv := &http.Server{Addr: "127.0.0.1:6060", Handler: mux, ReadHeaderTimeout: 5 * time.Second}
    go func() {
        if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
            slog.Error("debug server stopped", "error", err)
        }
    }()
    return srv
}
```

Here `pprof` is the package `net/http/pprof`, imported by name (`import "net/http/pprof"`). The import also registers the routes on `http.DefaultServeMux`, so the public server must never use the default mux: give it its own `http.NewServeMux()`. A build tag that leaves the import out of production builds is the other option. Profiles show memory contents, command-line arguments and code paths.

## XML

`encoding/xml` in the standard library does not fetch external entities, so the classic XXE attack does not work on it. The risk is in a binding to a C parser, or a library that does resolve entities, and in size: a deeply nested or huge document costs memory.

```go
dec := xml.NewDecoder(io.LimitReader(r.Body, 1<<20))
dec.Strict = true
var p Person
if err := dec.Decode(&p); err != nil {
    return fmt.Errorf("parsing xml: %w", err)
}
```

If a third-party XML or XSLT library is used, read its documentation for entity and external-resource settings, and turn them off. A string search for `<!DOCTYPE` is a weak substitute.

## Validating an email, a name, a code

Wrong, a pattern that accepts almost anything, or one that is long and still wrong:

```go
ok, _ := regexp.MatchString(`.+@.+\..+`, email)
```

Right, use the parser for the format, then add your own rule:

```go
addr, err := mail.ParseAddress(email) // net/mail
if err != nil || addr.Address != email || len(email) > 254 {
    return errors.New("invalid email")
}
```

The only real proof that an address works is a message that arrives. For codes and names, an allow-list pattern compiled once is right:

```go
var codeRe = regexp.MustCompile(`^[A-Z0-9]{6,12}$`)
```

Go's `regexp` runs in linear time, so a pattern cannot be used for a denial of service by backtracking.

## Checks

- [ ] Outbound requests that use an address from outside go through a client with the dialer check, a redirect limit and a host list.
- [ ] A redirect target from input is a path on your own site, or a host from a fixed list.
- [ ] The listen address is the narrowest one that works.
- [ ] Debug endpoints are on a private address or not built into production.
- [ ] Input formats are parsed with a parser, then bounded.
