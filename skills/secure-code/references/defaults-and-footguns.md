License of this file: CC BY-SA 4.0
Author: Trail of Bits. Source: https://github.com/trailofbits/skills (commit 149d7b21f406). License: https://creativecommons.org/licenses/by-sa/4.0/

# Defaults and footguns

This file is adapted from the Trail of Bits "skills" repository at the commit above: the `sharp-edges` skill and its `config-patterns.md` and `auth-patterns.md` references, the six `insecure-defaults` reference files, and the triage section of the `constant-time-analysis` skill. Changes: rewritten as one guide for people writing code rather than reviewing it, shortened, examples reduced to a few languages, the analyzer tool and its commands removed, our own notes added where marked. You may share and adapt this file under the same license, with credit to Trail of Bits and to this project. The rest of the `secure-code` skill is under MIT and is not covered by this license.

## The core idea

Secure use should be the path of least resistance. If a developer must read documentation carefully, understand cryptography or remember a special rule to stay safe, the API or the configuration has failed. When you write an API, a config schema or a constructor, design so the easy path is the safe one.

## Part 1: Fail-open defaults

For each category: what to avoid when writing, and what not to worry about. The test that decides most of them: does the program **run** with the insecure value, or does it stop? `env.get("X", "fallback")` runs; `env["X"]` stops. That difference is the whole issue.

### 1. Fallback secrets

- **Avoid:** a default value used when a variable is missing, where the value feeds signing, encryption, sessions, tokens or a database password.
- **Fine:** a default generated at random per start; values used only as cache keys or correlation IDs; secrets in clearly scoped test fixtures.

```python
SECRET_KEY = os.environ.get("SECRET_KEY", "dev-secret-key-123")  # runs with a known key: forgeable tokens
SECRET_KEY = os.environ["SECRET_KEY"]                             # stops if missing: fail secure
```

### 2. Default credentials

- **Avoid:** a credential a running deployment can log in with: a seeded admin with a known password, a fallback API key, a connection string with a password as default.
- **Fine:** accounts created disabled or with a forced reset; example credentials in prose documentation; test fixtures.

A credential in a README is a credential nobody can use. A credential in `bootstrap_admin()` is a login.

### 3. Fail-open security switches

- **Avoid:** a switch whose unconfigured value turns a control off: `REQUIRE_AUTH` defaulting to false, allowed origins defaulting to `*`, `DEBUG` defaulting to true.
- **Fine:** switches whose unconfigured value is the secure one; flags that are read but never consulted where the control is enforced.

Read the default, not the flag name.

### 4. Weak crypto standing in for strong crypto

- **Avoid:** a broken or non-cryptographic primitive used for passwords, tokens, encryption or signatures (MD5 or SHA-1 for passwords, DES or ECB, `Math.random` or `math/rand` for tokens, static IVs).
- **Fine:** the same primitives for checksums, ETags, cache keys, deduplication, test vectors, non-security sampling.

The algorithm alone is never the issue. Trace it to the use.

### 5. Permissive access

- **Avoid:** access granted to a party that should not have it, hardcoded or as the fallback: `public-read` storage, file mode `0666` or `0777` on anything private, `Access-Control-Allow-Origin: *` with credentials, a server bound to `0.0.0.0` that should be local.
- **Fine:** deliberate public endpoints with a stated reason; local-only development servers; permissiveness already gated by an authorization layer at the same boundary.

Ask who gains access, not how wide the value looks. `0644` on a public asset is right; on a key file it is not.

### 6. Debug and introspection

- **Avoid:** internal detail that reaches a response, a listening port or a log a less trusted party can read: stack traces in error responses, driver error text, GraphQL introspection and playgrounds in production, debug servers on all interfaces.
- **Fine:** verbosity that only reaches root-only logs; debug servers bound to loopback and off by default.

It needs both halves to matter: on by default and a path to someone who should not see it.

## Part 2: Footgun API patterns

### Algorithm and mode selection

Letting a caller or a message choose the algorithm invites the wrong choice. The canonical case is JWT: the token header names the algorithm, so an attacker can send `alg: none`, or switch RS256 to HS256 so the server uses its RSA public key as an HMAC secret. Root cause: untrusted input controls a security decision.

Write instead: one algorithm fixed in server configuration, or an allowlist checked at construction. Parameters named `algorithm`, `mode`, `cipher`, `hash_type` deserve a second look.

### Dangerous zero, empty, null and negative values

```python
def verify_otp(code, lifetime=300):
    if lifetime == 0:
        return True   # does 0 mean "never expires" or "already expired"? Here it means "accept anything".
```

Decide and enforce the meaning of each edge value:

- `timeout=0`, `lifetime=0`, `max_attempts=0`: reject, or give a safe meaning in writing.
- `key=""`, `password=""`, `secret=None`: reject; never treat as "skip verification".
- `-1`: no magic "infinite"; reject or define it.
- Empty allowlist: deny everything, never allow everything.

### Primitive types for distinct security concepts

Functions that take `bytes`, `string` or `[]byte` for keys, nonces, ciphertexts and signatures let callers swap them without an error. Wrap each in its own type, so a wrong argument fails to compile or fails loudly at construction.

The comparison footgun looks identical in both forms:

```go
if mac == expected { ... }               // leaks timing
if hmac.Equal(mac, expected) { ... }     // constant time
```

### Configuration cliffs

One wrong setting, no warning, total failure:

```yaml
verify_ssl: fasle          # a typo silently read as truthy, or as a string?
session_timeout: -1        # never expire?
auth_required: true
bypass_auth_for_health_checks: true
health_check_path: "/"     # now everything is a health check
```

A constructor with good defaults does not protect against callers who pass bad values:

```php
public function __construct(
    public string $hashAlgo = 'sha256',   // good default, but accepts 'md5'
    public int $otpLifetime = 120,        // good default, but accepts 0
) {}
```

Validate, do not only default.

### Silent failures

```python
def verify_signature(sig, data, key):
    if not key:
        return True      # no key, so "verified"?
```

Avoid: verification functions that return a boolean callers forget to check, empty catch blocks around security calls, default values substituted on parse errors, verifiers that succeed on malformed input. Prefer raising or returning an error type the caller must handle.

### Stringly-typed security

Permissions as comma-separated strings, roles as free-form strings, SQL or URLs built by joining strings: each invites injection or silent escalation (`perms += ",admin"`). Use enums and sets, query builders and URL builders.

### Truncation before hashing

```python
password = password[:72]       # bcrypt only reads 72 bytes
return bcrypt.hash(password)
```

Silent truncation means two different passwords can share a hash, and entropy past the limit is ignored. Reject over-long input, or pre-hash with a documented construction, rather than truncating silently. Our note: the same applies to any library with a hidden input limit; read its limit before you rely on it.

## Part 3: Probe every choice point

For each option, parameter and constructor argument you add, ask:

- What happens with `0`, `""`, `null`, `[]`?
- What does a negative value mean?
- Can two security concepts be swapped without a type error?
- Is the default the most secure option, and is that written down?
- What happens on invalid input: an error, or silent acceptance?

Then think of three people:

1. **The scoundrel**, who controls configuration or input on purpose. Can they turn security off, downgrade the algorithm or inject a value?
2. **The lazy developer**, who copies the first example. Is that example secure? Is the shortest call the safe one? Do error messages point to the safe use?
3. **The confused developer**, who misreads the API. Can they swap parameters, pick the wrong key type or mode by accident? Is the failure loud or silent?

How bad a footgun is:

| Level | Meaning | Example |
|---|---|---|
| Critical | The default or the obvious use is insecure | `verify: false` by default; empty password accepted |
| High | An easy misconfiguration breaks security | The algorithm parameter accepts `none` |
| Medium | An unusual but possible misconfiguration | A negative timeout with an unexpected meaning |
| Low | Needs deliberate misuse | An obscure combination of parameters |

## Part 4: Configuration checklist

- [ ] Numeric security parameters require positive values, with a minimum and a maximum.
- [ ] Empty passwords, keys and tokens are rejected.
- [ ] No boolean turns a control off without a separate, loud confirmation.
- [ ] No magic values: `-1` and wildcards have a defined, safe meaning or are rejected.
- [ ] Contradictory settings stop startup with an error.
- [ ] The precedence between sources (flags, environment, files, defaults) is written down.
- [ ] Paths from configuration are restricted to allowed directories.
- [ ] The string `"false"` is not silently read as true.
- [ ] Crypto choices are checked against an allowlist.
- [ ] Host names and URLs are validated when the object is built.
- [ ] Every security parameter is validated, not only defaulted.

Authentication API checklist:

- [ ] Password and token checks use a constant-time comparison.
- [ ] Empty passwords and tokens are rejected explicitly.
- [ ] Error messages are the same for unknown user and wrong password.
- [ ] The session ID changes on every change of authentication state.
- [ ] Tokens come from the secure random source, never from time or a plain PRNG.
- [ ] One-time codes and reset tokens are invalidated on use.
- [ ] Every authentication endpoint is rate limited.
- [ ] Authorization is enforced in one central place, not scattered per endpoint.
- [ ] MFA is enforced on the server and cannot be skipped by skipping a screen.

## Part 5: Timing and constant-time comparison

Timing leaks matter where an attacker can measure response time and the code handles a secret. Writing rules:

- Compare MACs, authentication tags, tokens, API keys and password hashes with the language's constant-time function:

| Language | Constant-time comparison |
|---|---|
| C, C++ | `CRYPTO_memcmp` (OpenSSL) or `sodium_memcmp` |
| Go | `crypto/subtle.ConstantTimeCompare` (or `hmac.Equal` for MACs) |
| Rust | the `subtle` crate's `ConstantTimeEq` |
| Swift | for MACs, CryptoKit `HMAC.isValidAuthenticationCode`; compare CryptoKit digest and MAC values, not raw `Data` or `[UInt8]` with `==` |
| Java, Kotlin | `MessageDigest.isEqual` |
| C# | `CryptographicOperations.FixedTimeEquals` |
| PHP | `hash_equals` |
| Python | `hmac.compare_digest` |
| Ruby | `OpenSSL.secure_compare` |
| JavaScript, TypeScript | `crypto.timingSafeEqual` (equal-length buffers) |

The Swift row is our addition; check it against the CryptoKit version you build with.

- Early-exit comparison of an authentication tag is the most common real timing bug.
- In code that handles key material, avoid division or modulo on secret values, branches on secret values, and table lookups indexed by a secret. The index is what leaks, not the table's contents. These have no drop-in fix; leave such code to a vetted library.

When a tool or a reviewer flags a variable-time operation, the flag is a work item, not a verdict. Ask one question per flag: does an operand depend on secret data?

| Question | If yes |
|---|---|
| Is the operand a compile-time constant? | Likely not a problem |
| Is it a public value: a length, a count, an index bound? | Likely not a problem |
| Is it derived from a key, a plaintext, a nonce or a token? | Real issue |
| Can an attacker influence its value? | Real issue |

For weak random numbers the question is different: what is the result used for? Seeding a key or nonce is a real issue; jittering a retry delay is not.

One clean compile proves one configuration. Compilers decide per architecture and optimisation level whether a division or a branch appears, so a "fixed" constant-time routine needs checking on every target you ship.
