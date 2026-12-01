# Secure Go: cookies and sessions, worked examples

Adapted from `references/cookies.md` of the `golang-security` skill in samber/cc-skills-golang (MIT). See `../SOURCES.md`.

`secure-go.md` names the flags (`Secure`, `HttpOnly`, `SameSite`). This file shows the cookie as code, what each flag stops, and the cases around it: prefixes, a session library, logout.

## What each flag does

| Flag | Stops | Notes |
|---|---|---|
| `HttpOnly` | A script in the page reading the cookie, so a cross-site scripting hole cannot steal the session | Set for every session and login cookie. A cookie that a script must read (rare) is not a session cookie. |
| `Secure` | The cookie going out over plain HTTP | Needed in production. On a local development server without HTTPS, most browsers still accept it for `localhost`; test in the browser you use. |
| `SameSite` | The browser sending the cookie on a request started from another site, which is how cross-site request forgery works | `Lax` for most applications, `Strict` for the most sensitive ones, `None` only when another site must use the cookie, and then `Secure` is required. |
| `Path` | The paths that get the cookie | `/` for a session. |
| `Domain` | Other subdomains getting the cookie | Leave empty: the cookie then goes to the exact host only. A set domain widens it to every subdomain. |
| `MaxAge` | How long it lives | Short for a login, and the server also expires the session on its side. |

## A session cookie

Wrong, no flags:

```go
http.SetCookie(w, &http.Cookie{Name: "session", Value: sessionID})
```

Right:

```go
http.SetCookie(w, &http.Cookie{
    Name:     "__Host-session",
    Value:    sessionID, // random, from crypto/rand: see secure-go-crypto.md
    Path:     "/",
    MaxAge:   3600,
    Secure:   true,
    HttpOnly: true,
    SameSite: http.SameSiteLaxMode,
})
```

A cookie is only as safe as the rest of the response: the cookie flags do not help if a page has a cross-site scripting hole that acts as the person without reading the cookie. Headers that limit that are in `secure-go-architecture.md`.

`SameSite` is a second layer, not the only one. A state-changing request that relies on a cookie still needs a CSRF check (a token in the form or a header that the page sends and another site cannot). `Lax` still sends the cookie on a top-level link click, so a change must never happen on `GET`.

## Cookie prefixes

The browser itself enforces a prefix, which protects against an attacker who can set cookies from a sibling subdomain or from plain HTTP.

| Prefix | The browser requires |
|---|---|
| `__Secure-` | `Secure` |
| `__Host-` | `Secure`, `Path=/`, and no `Domain` |

```go
http.SetCookie(w, &http.Cookie{
    Name: "__Host-csrf", Value: csrfToken, Path: "/", Secure: true, HttpOnly: true,
    SameSite: http.SameSiteStrictMode,
})
```

A cookie whose name starts with the prefix but breaks the rule is dropped by the browser, which shows up as a login that never sticks: check the flags first.

## Signed or encrypted cookie sessions

A library that keeps the session data in the cookie signs it, and may encrypt it, with keys you give it. The keys are secrets.

Wrong:

```go
store := sessions.NewCookieStore([]byte("secret-key")) // key in source, in version history, same on every machine
```

Right (this example is for `gorilla/sessions`; if the repository uses another store, apply the same idea):

```go
authKey, err := hex.DecodeString(os.Getenv("SESSION_AUTH_KEY")) // 32 or 64 random bytes, from the secret store
if err != nil || len(authKey) < 32 {
    return errors.New("SESSION_AUTH_KEY missing or too short")
}
encKey, err := hex.DecodeString(os.Getenv("SESSION_ENC_KEY")) // 16, 24 or 32 bytes: separate from the signing key
if err != nil {
    return errors.New("SESSION_ENC_KEY invalid")
}
store := sessions.NewCookieStore(authKey, encKey)
store.Options = &sessions.Options{
    Path: "/", MaxAge: 3600, HttpOnly: true, Secure: true, SameSite: http.SameSiteLaxMode,
}
```

Do not put more than the session needs into a cookie: browsers cap it at about 4 KB, and the data travels on every request. Keep a random id in the cookie and the data on the server. Rotate keys on a schedule: give the store the new pair first and the old pair after it, so that existing sessions still verify.

## Logout

Clearing the cookie in the browser is not logout. End the session on the server, so a copied cookie stops working:

```go
sessionStore.Delete(sessionID) // server side: the id no longer maps to a session
http.SetCookie(w, &http.Cookie{
    Name: "__Host-session", Value: "", Path: "/", MaxAge: -1, Secure: true, HttpOnly: true,
})
```

Make a new session id when a person logs in, so that an id planted before login does not carry over (session fixation).

## Checks

- [ ] Every session or login cookie has `HttpOnly`, `Secure` and a `SameSite` value; the domain is empty.
- [ ] Session ids come from `crypto/rand`; a new id is made at login.
- [ ] A cookie value is input: it is checked on every request (a session id is looked up, a signature is verified) and never trusted because it "came from us".
- [ ] Keys for signed cookies come from the secret store and are rotated.
- [ ] A change of state needs a CSRF check and is never a `GET`.
- [ ] Logout ends the session on the server.
