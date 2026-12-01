# Hardening patterns

License: MIT. Parts are adapted from addyosmani/agent-skills (security-and-hardening, MIT) and affaan-m/ECC (agent-security-hardening, MIT); see `../SOURCES.md`.

Concrete code for the rules in `../SKILL.md`. Open the section you need when you reach that code. Examples are in TypeScript, Python or Go; the shape carries to other languages. Each example states what it does not cover.

## Contents

1. Injection
2. Output encoding (XSS)
3. Access control
4. Schema validation at the boundary
5. Path containment
6. Destructive operations on derived paths
7. Server-side request forgery (SSRF)
8. File uploads
9. Sessions, passwords and tokens
10. Rate limiting
11. Secrets
12. Security headers and CORS
13. Error responses
14. Dependencies: install scripts and audit triage
15. Agent action boundaries
16. Model output handling
17. Data classification
18. Webhooks
19. Quick tables: OWASP Top 10 (2025) and OWASP Top 10 for LLM applications (2025)

## 1. Injection

```typescript
// Unsafe: the input becomes part of the SQL text
const q = `SELECT * FROM users WHERE id = '${userId}'`;

// Safe: the input is a bound value
const user = await db.query('SELECT * FROM users WHERE id = $1', [userId]);
```

```go
// Unsafe: a shell parses the string, so ; | $() and backticks run
exec.Command("sh", "-c", "wc -l "+name)

// Safe: no shell; each argument is one argv entry; "--" ends options
exec.Command("wc", "-l", "--", name)
```

Argument separation matters even after character validation: a value that starts with `-` can still be read as an option. Most tools that parse options the POSIX way stop at `--`, but not every program does: check the one you call, or reject values that start with `-`.

## 2. Output encoding (XSS)

```typescript
// Unsafe
element.innerHTML = userInput;

// Safe: framework escaping (React, html/template, Jinja autoescape)
return <div>{userInput}</div>;

// Only when HTML is really needed: an allowlist sanitizer first
const clean = DOMPurify.sanitize(userInput);
```

Escaping depends on context: HTML body, attribute, JavaScript, CSS and URL each need their own encoding. Use the template engine that knows the context (`html/template` in Go, not `text/template`, for HTML).

## 3. Access control

```typescript
app.patch('/api/tasks/:id', authenticate, async (req, res) => {
  const task = await tasks.findById(req.params.id);
  if (!task) return res.status(404).json({ error: { code: 'NOT_FOUND' } });
  // Authorization: this user, this resource
  if (task.ownerId !== req.user.id) {
    return res.status(404).json({ error: { code: 'NOT_FOUND' } }); // same answer as "absent"
  }
  return res.json(await tasks.update(task.id, parsed.data));
});
```

Answering "not found" for both cases avoids telling an attacker which IDs exist. Put tenant and owner scope in the query itself where you can (`WHERE id = $1 AND owner_id = $2`), so a forgotten check cannot leak.

Two missing values can count as a match. A request with no signed-in user and a record with no owner both carry `undefined`, so `task.ownerId !== req.user.id` is false and the request goes through. Refuse any request without an authenticated principal before you compare owners.

## 4. Schema validation at the boundary

```typescript
import { z } from 'zod';

const CreateTask = z.object({
  title: z.string().trim().min(1).max(200),
  description: z.string().max(2000).optional(),
  priority: z.enum(['low', 'medium', 'high']).default('medium'),
  dueDate: z.string().datetime().optional(),
}).strict(); // unknown fields are rejected, not silently kept

app.post('/api/tasks', async (req, res) => {
  const parsed = CreateTask.safeParse(req.body);
  if (!parsed.success) {
    return res.status(422).json({ error: { code: 'VALIDATION_ERROR', details: parsed.error.flatten() } });
  }
  const task = await tasks.create(parsed.data); // only the parsed value goes on
  return res.status(201).json(task);
});
```

Reject unknown fields. A body field such as `role`, `ownerId` or `isAdmin` that the schema silently passes through is a mass-assignment bug.

Environment values are input too:

```python
def require_env(name: str, environ: dict[str, str]) -> str:
    value = environ.get(name)
    if value is None or not value.strip():
        raise RuntimeError(f"{name} is required")  # names the variable, never prints a value
    return value
```

## 5. Path containment

```python
import re
from pathlib import Path

WINDOWS_RESERVED = re.compile(r"(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\..*)?", re.IGNORECASE)

def workspace_path(workspace: Path, requested: str) -> Path:
    rel = Path(requested.replace("\\", "/"))
    if rel.is_absolute() or ".." in rel.parts:
        raise ValueError("path must be workspace-relative")
    for part in rel.parts:
        if ":" in part or part.endswith((".", " ")) or WINDOWS_RESERVED.fullmatch(part):
            raise ValueError("path component is not portable")
    root = workspace.resolve(strict=True)
    candidate = (root / rel).resolve(strict=False)
    if not candidate.is_relative_to(root):  # component-aware, unlike a string prefix
        raise ValueError("path escapes workspace")
    return candidate
```

In Go 1.24 and later, open files through `os.Root`, which refuses escapes, including through symlinks. Before that, use `filepath.IsLocal` plus a component-aware `filepath.Rel` check; `filepath.Clean` with `strings.HasPrefix` is not enough.

This check does not remove symlink races. For sensitive writes, open relative to a trusted directory handle, refuse symlinks (`O_NOFOLLOW`), create exclusively (`O_EXCL`), and check owner and mode after opening.

Archive extraction ("zip slip") is the same problem: check every entry name with this function before writing, cap total extracted size and entry count, and refuse symlink and device entries.

Tests to write: sibling-prefix paths (`/work/app` vs `/work/application`), nested `..`, absolute paths, a symlink that points out, reserved names, trailing dot or space, `name:stream`, and one valid nested path.

## 6. Destructive operations on derived paths

```typescript
import { realpath, readFile } from 'node:fs/promises';
import { resolve, relative, isAbsolute, join, sep } from 'node:path';

const ALLOWED_ROOTS = ['/var/lib/myapp/sessions']; // an allowlist, not a pattern
const MIN_DEPTH = 1; // levels below the root; the root itself is depth 0 and never a target.
                     // Raise it when real targets always sit deeper (for example 2 for <root>/<user>/<session>).

async function resolveDeletable(candidate: string, expectedOwner: string) {
  const target = await realpath(resolve(candidate)); // resolve symlinks before checking
  // Resolve the roots too: on some systems a configured root is itself behind a symlink
  // (on macOS /var is /private/var), and comparing a real path with an unresolved root refuses everything.
  const roots = await Promise.all(ALLOWED_ROOTS.map((root) => realpath(root)));
  const inRoot = roots.some((root) => {
    const rel = relative(root, target);
    if (rel === '..' || rel.startsWith(`..${sep}`) || isAbsolute(rel)) return false;
    const depth = rel === '' ? 0 : rel.split(sep).length;
    return depth >= MIN_DEPTH;
  });
  if (!inRoot) throw new Error(`refusing: outside allowed roots (${target})`);

  const owner = await readFile(join(target, '.owner'), 'utf8').catch(() => null);
  if (owner?.trim() !== expectedOwner) throw new Error(`refusing: unproven owner (${target})`);
  return target;
}
```

Two limits to state wherever this is copied:

- A marker file inside the tree is self-attestation: anything that can write there can write the marker. `expectedOwner` must come from authenticated state, and the marker needs integrity (restrictive ownership or a MAC) before it counts as authorization.
- Returning a path leaves a check-then-use race. Where an untrusted process can replace a parent directory between the check and the call, operate on a descriptor with no-follow, beneath-the-root semantics, or make sure the tree cannot change meanwhile.

On refusal, log and stop. A cleanup routine that falls back to a broader default path is how roots get deleted.

## 7. Server-side request forgery (SSRF)

Pre-validation alone, shown first because it is the common half-fix:

```typescript
import { lookup } from 'node:dns/promises';
import ipaddr from 'ipaddr.js';

const ALLOWED_HOSTS = new Set(['hooks.example.com']);

async function prevalidateUrl(raw: string): Promise<URL> {
  const url = new URL(raw);
  if (url.protocol !== 'https:') throw new Error('https only');
  if (url.username || url.password) throw new Error('no credentials in URL');
  if (!ALLOWED_HOSTS.has(url.hostname)) throw new Error('host not allowed');
  const addrs = await lookup(url.hostname, { all: true });
  if (addrs.some((a) => ipaddr.parse(a.address).range() !== 'unicast')) {
    throw new Error('private or reserved address');
  }
  return url;
}

// Still incomplete: fetch resolves DNS again, so the checked address is not the connected one.
await fetch(await prevalidateUrl(req.body.webhookUrl), { redirect: 'error' });
```

`range() !== 'unicast'` rejects loopback, link-local (including the cloud metadata address `169.254.169.254`), private and unique-local ranges for IPv4 and IPv6.

To close the gap, use a transport that connects only to the validated address, or a filtering agent or egress proxy that enforces the policy at connect time. Keep the original host name for the `Host` header, TLS SNI and certificate checks. Keep redirects off, or re-run the full check on every hop, and strip credentials when the origin changes. Apply the same policy to retries and fallbacks.

Tests to write: private addresses, IPv6 loopback and mapped forms (`::1`, `::ffff:127.0.0.1`), decimal and octal IP forms, a host that resolves to two addresses of which one is private, a redirect to an internal address, a URL with `user:pass@`.

## 8. File uploads

```typescript
const ALLOWED_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp']);
const MAX_SIZE = 5 * 1024 * 1024;

function validateUpload(file: UploadedFile) {
  if (!ALLOWED_TYPES.has(file.mimetype)) throw new ValidationError('type not allowed');
  if (file.size > MAX_SIZE) throw new ValidationError('too large');
  // Check magic bytes when the type matters; the extension and the client's MIME claim prove nothing.
}
```

Store under a generated name outside any directory the web server executes or serves raw. Serve user files from a separate origin or with `Content-Disposition: attachment` and `X-Content-Type-Options: nosniff`. Re-encode images if you display them.

## 9. Sessions, passwords and tokens

```typescript
const SESSION_SECRET = process.env.SESSION_SECRET;
if (!SESSION_SECRET) throw new Error('SESSION_SECRET not configured');

app.use(session({
  secret: SESSION_SECRET,
  resave: false,
  saveUninitialized: false,
  cookie: { httpOnly: true, secure: true, sameSite: 'lax', maxAge: 24 * 60 * 60 * 1000 },
}));
```

- `SameSite=Lax` or `Strict` is the CSRF baseline; `None` sends the cookie on cross-site requests and then needs a CSRF token. State-changing routes reached by a cookie still need a CSRF token or a strict `Origin` check if any of them accept simple cross-site requests.
- Rotate the session ID at login, logout, privilege change and account switch.
- Passwords: Argon2id (or scrypt, or bcrypt with cost 12 or more). Not a fast hash (MD5, SHA-1, SHA-256) for passwords, because it lets an attacker try billions of guesses a second. Parameter floors as a starting point: Argon2id with 19 MiB of memory, 2 iterations, 1 lane; scrypt with N=2^17, r=8, p=1. They are a floor from when this file was written: ask the person for the project's own password policy, and say in your answer that the values should be checked against the current OWASP password storage guidance. Do not look it up yourself during the work.
- Reset tokens: from the secure random source, stored hashed, single use, one hour or less, bound to the account and action, and all other sessions end after a reset.
- JWT: the server picks the algorithm and key; reject `alg: none` in every spelling; do not let an RSA public key be used as an HMAC secret, because the public key is not secret and anyone could then sign; check `exp`, `nbf`, `aud`, `iss`; decide how a token is revoked before you ship it.

## 10. Rate limiting

```typescript
import rateLimit from 'express-rate-limit';

// `limit` is the option name since version 7; older versions call it `max`. Check it for the version you pin.
app.use('/api/', rateLimit({ windowMs: 15 * 60 * 1000, limit: 100 }));
app.use('/api/auth/', rateLimit({ windowMs: 15 * 60 * 1000, limit: 10 }));
```

These counters live in process memory. Behind a load balancer the real limit is `limit × instances`; on serverless or edge runtimes each invocation may start at zero. Back the limiter with a shared store once more than one process serves traffic. Limit per account as well as per source address, so a distributed attack on one account is still slowed.

## 11. Secrets

```
.env.example   committed, placeholders only
.env           not committed
.env.local     not committed

.gitignore:
  .env
  .env.local
  .env.*.local
  *.pem
  *.key
```

Staged-diff check that prints only file names, never the value:

```bash
git diff --cached -i -G'password|secret|api_key|token|BEGIN .*PRIVATE' --name-only
```

Any output means: open that file and look, without printing the line into a shared log.

If a secret is ever committed or pushed: tell the person at once to rotate it first (revoke and reissue; rotation is their action), then remove it from history when they ask. Assume every clone and CI cache already has it.

Finding where a leaked key appears in history, without reading or printing it:

1. Choose the search pattern so that it is not the secret. For a long random key (about 32 characters or more) ask the person for the first 4 to 6 and the last 4 characters. For anything shorter (a password, a short token) a prefix and suffix would give away most of it, so ask for the provider's key ID, the variable name or the file name instead. A key ID such as an `AKIA...` AWS access key ID names the key and does not unlock anything; the secret access key that goes with it is the part never to ask for. Do not ask for the whole value. If they paste it anyway, do not use it.
2. If the project already has a secret scanner (a pre-commit config, a CI job), look up its redaction option first and pass it on the command line before the first run (for example `gitleaks ... --redact`). Do not edit the project's config to do this. If you do not know the flag for that scanner, ask the person before running it, because a scanner that prints the match has already put the key in the transcript. Read only its report of file, commit and line.
3. If it has none, search with the pattern you were given. The commands below print no matching text:

```bash
# commit hashes whose added or removed lines match the pattern, all branches and tags.
# -m also checks merge commits (git log skips them without it, and a stash entry is a merge commit);
# a merge prints once per parent, so sort -u
git log --all -m --format='%H' -G'<prefix>.*<suffix>' | sort -u

# commit hashes that touched one file, even a deleted one (only ids are printed)
git log --all --full-history --format='%H' -- '<path>'

# commit:file:line for one commit; cut drops the matching text after the third colon
git grep -n -I -E '<prefix>.*<suffix>' <commit> | cut -d: -f1-3
```

   Notes on these commands:

   - Use the file-name search when step 1 gave you a file or a variable name and no value fragment. Then run the `git grep` on each commit it lists, with the variable name as the pattern.
   - `git grep` on a commit shows only what that commit contains. If the commit removed the key, it finds nothing, so also search `<commit>^` (for a merge commit, each of its parents).
   - `cut -f1-3` gives `commit:file:line` only when the path has no colon. A path with a colon moves the fields, so the line number is lost and the third field is part of the path. The matching text is still dropped, because it is always the last field.
   - Never run a plain `git grep` without the `cut`, or `git log -p`, which print the line. The pattern lands in shell history, so it must be only the non-secret part (a prefix or a key ID), never the whole key.
   - `--all` covers branches, tags, remote-tracking branches and the newest stash. Older stash entries need a separate search: run the same `git grep ... | cut` once per entry (`stash@{0}`, `stash@{1}`, ...), and once more on `stash@{n}^3`, which holds the untracked files saved with `git stash -u`. Check other remotes after fetching them.
4. Report a table: file, commit, line number, branch or tag. Never the value, and not the pattern either if it is long enough to identify the key.
5. If the search finds nothing, say that the pattern was not found, not that the key was never committed: a short pattern can miss an encoded or split copy.
6. Installing a scanner to do this job follows the install rule in `SKILL.md`: show the exact command with the pinned version. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.

History cleanup (a rewrite plus a forced update of every remote) is a separate step the person asks for. A scanner report does not start it.

Keep secrets out of: command-line arguments (`mysqldump -p"$PASS"`, `--api-key=...`), URLs and query strings, exception messages, crash reports, debug dumps, model context, tool responses and screenshots. Pass them by environment injection scoped to one process, by a file descriptor, or by the platform's secret store.

Test it: put a sentinel secret in the configuration, force an error path, and assert the sentinel appears in no log, trace, response or temp file.

## 12. Security headers and CORS

Baseline response headers:

```
Content-Security-Policy: default-src 'self'; script-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'
Strict-Transport-Security: max-age=31536000; includeSubDomains
X-Content-Type-Options: nosniff
Referrer-Policy: strict-origin-when-cross-origin
Permissions-Policy: camera=(), microphone=(), geolocation=()
Cross-Origin-Opener-Policy: same-origin
```

Start CSP strict and loosen per need; avoid `'unsafe-inline'` and `'unsafe-eval'` for scripts. `X-Frame-Options: DENY` still helps older browsers. Private pages send `Cache-Control: no-store`.

CORS:

```typescript
cors({
  origin: ['https://app.example.com'],   // exact list from configuration
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
  allowedHeaders: ['Content-Type', 'Authorization'],
});
// Not these, because the browser then sends the user's cookies to any site that asks: origin '*' with credentials, a reflected Origin, or a substring or unanchored regex match.
```

## 13. Error responses

```typescript
// To the client
res.status(500).json({ error: { code: 'INTERNAL_ERROR', message: 'Something went wrong', requestId } });

// To the server log only
logger.error({ err, requestId }, 'request failed');

// Not to the client, because each one helps an attacker map the system: err.message, err.stack, SQL text, file paths, library versions
```

Strip newlines and control characters from user-supplied text before logging, or log it as a structured field, so nobody can forge log lines.

## 14. Dependencies: install scripts and audit triage

First find the installation boundary: the workspace root that owns the lockfile. Confirm the package manager from `packageManager`, the lockfile and CI. Stop if they disagree or two managers' lockfiles sit at the same root.

| Manager | Frozen install for CI | Known-advisory audit |
|---|---|---|
| npm | `npm ci` | `npm audit` |
| pnpm | `pnpm install --frozen-lockfile` | `pnpm audit` |
| Yarn 2+ | `yarn install --immutable` | `yarn npm audit -A -R` |
| Yarn 1 | `yarn install --frozen-lockfile` | `yarn audit` |
| Go | `go mod download`, `GOFLAGS=-mod=readonly`, `go mod verify` | `govulncheck ./...` |
| Python (uv) | `uv sync --locked` | `pip-audit` |

Install-script gate:

1. Bootstrap with dependency scripts off (`npm ci --ignore-scripts`, `pnpm install --frozen-lockfile --ignore-scripts`, Yarn 2+ `enableScripts: false`) or with a fail-closed allow policy your pinned manager version documents.
2. Read the exact script of each package that wants one, at the exact version.
3. Approve only those packages and versions in the manager's native policy, and commit it.
4. Run a clean frozen install with that policy and confirm the build still works.

Package-manager defaults change between versions. Check the pinned version's own documentation before relying on any default.

Audit triage:

```
An audit reports a vulnerability
├── critical or high
│   ├── reachable in runtime, build, test or deploy paths?  yes -> fix now
│   │                                                        no (confirmed unused) -> fix soon, not a blocker
│   └── fix available? yes -> upgrade (read the changelog)
│                       no  -> work around, replace, or accept with a reason and a review date
├── moderate -> reachable in production: next release; dev only: backlog
└── low -> regular dependency updates
```

Do not run a forced fix (`npm audit fix --force`) automatically, because it can cross major versions. Every deferral gets a written reason and a review date.

Adding a package the person named: their request is the yes to adding it. Show the exact install command with the pinned version and the manifest and lockfile changes. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.

Reviewing a new package: publisher and how many people can publish, release age (a version published hours ago deserves waiting), download history, repository link that matches the package, install scripts, transitive tree size, and name distance from popular packages (`crossenv` vs `cross-env`). To read it without installing it, download the tarball: this fetches from the registry, so show the command and wait for the person to confirm it, use a registry spec with an exact version only (a git or tarball spec runs the package's `prepare` script), and keep scripts off: `npm pack pkg@1.2.3 --ignore-scripts`, then read the `package.json` scripts and entry points.

## 15. Agent action boundaries

Write each boundary as `source -> parser -> validator -> side effect`, for user input, model output, retrieved documents, memory, environment values, tool results and messages from other agents. For each side effect record: the identity and scope that authorize it, the validator that runs right before it, the maximum input and output size, the audit record it writes, and how an interrupted operation recovers.

```python
SAFE_ID = re.compile(r"^[A-Za-z0-9_][A-Za-z0-9_-]*$")

def require_id(value: object, *, max_length: int) -> str:
    if not isinstance(value, str) or not 1 <= len(value) <= max_length or not SAFE_ID.fullmatch(value):
        raise ValueError("invalid identifier")
    return value
```

Pick `max_length` from your requirements and test that an unbounded configuration is rejected; do not invent a number in review.

Rules:

- Default integrations to read-only; grant each write capability separately.
- Validate at the action boundary even when the prompt or schema already validated.
- An irreversible action (delete, publish, send, pay, rotate a credential) checks the authenticated principal for that exact operation and resource, then needs an explicit confirmation or a valid, scoped pre-approval bound to the normalised tool name, full arguments, target and expiry. A retry or resumed session must not reuse an approval for changed arguments.
- Credential-bearing outbound requests use HTTPS with certificate checks; strip credentials when a redirect changes origin.
- Read tool output with a byte limit, keep structured fields, remove control characters (including ANSI escapes), mark truncation with the original size, and return a typed failure for malformed output.

Verification gate, through the real entry point:

1. Untrusted instructions stay data and trigger no tool or write.
2. An irreversible action without authorization plus confirmation leaves no side effect.
3. Cross-tenant and cross-workspace identifiers are refused at the action boundary.
4. Traversal and symlink escapes leave the filesystem unchanged.
5. Forced failures leave no credential-bearing temp file or log.
6. Oversized or malformed tool output returns a bounded, explicit error.

Mock-only tests do not prove file permissions, symlink handling, subprocess isolation or network egress.

## 16. Model output handling

```typescript
// Unsafe: model output as a command or as markup
const sql = await llm.generate(`Write SQL for: ${question}`);
await db.query(sql);
container.innerHTML = await llm.reply(message);

// Safe: model output is data. Parse, validate, then act through an allowlist.
let intent;
try {
  intent = CommandSchema.parse(JSON.parse(await llm.replyJson(message)));
} catch {
  throw new ValidationError('unexpected model output');
}
await runAllowlistedAction(intent.action, intent.params);
container.textContent = await llm.reply(message);
```

Markdown rendering of model output is a sink too: an image or link whose URL the model builds from context data sends that data to the URL's host when the page loads. Disable remote images in rendered model output, or allowlist their hosts.

## 17. Data classification

| Class | Examples | Handling |
|---|---|---|
| Not personal | Aggregates, anonymised counts | Normal |
| Personal | Name, email, IP address, device and user IDs | Minimise, restrict access, include in export and deletion |
| Sensitive | Health, finance, precise location, biometrics, government IDs, anything about children | A stronger reason to collect, stricter access, often encryption and an access log |

## 18. Webhooks

The order of checks is in `../SKILL.md`, Step 2. This example uses a signature of the form `HMAC-SHA256(secret, timestamp + "." + raw_body)` sent as a hex string with a separate timestamp header. Providers differ in header names, in what exactly is signed and in the encoding: take those from the provider's documentation that the person has in the project, and do not guess them.

```python
import hmac, hashlib, time

WINDOW_SECONDS = 300

def load_secret(config) -> bytes:
    # Called once when the service starts, not per request. A missing secret stops startup.
    secret = config.get("WEBHOOK_SECRET", "").encode()
    if not secret:
        raise RuntimeError("webhook secret not configured")
    return secret

def handle(raw_body: bytes, signature: str, timestamp: str, secret: bytes, store) -> int:
    if not signature or not timestamp:
        return 400
    try:
        ts = int(timestamp)
    except ValueError:
        return 400
    expected = hmac.new(secret, f"{timestamp}.".encode() + raw_body, hashlib.sha256).hexdigest()
    if not hmac.compare_digest(expected.encode(), signature.encode()):   # constant time, on bytes
        return 400
    if abs(time.time() - ts) > WINDOW_SECONDS:                    # replay window; ts is inside the signed text
        return 400
    event = parse_event(raw_body)                                # typed parse only after the checks above
    with store.transaction():                                    # insert and enqueue commit together
        if not store.insert_event_id_once(event.id):             # unique constraint; False means seen before
            return 200                                           # duplicate: acknowledge, do nothing
        store.enqueue(event)
    return 200
```

- Read the raw bytes from the framework before any middleware parses the body. Many frameworks need a setting to keep the raw body for one route.
- During a secret change, accept the old and the new secret for a short, stated period, then remove the old one.
- The event ID store needs a unique constraint, not a read-then-write check: two deliveries that arrive together would both pass a read.
- Keep event IDs for longer than the window. After that the timestamp check refuses a replay anyway.
- A signature proves who sent the event. It does not prove the content is safe to use: validate each field.

Tests to write: a body with one changed byte, a correct body with an old timestamp, a missing signature header, a blank configured secret (startup fails), the same event twice (one side effect), two identical deliveries at the same moment, and a body that was parsed and re-serialised before the check (fails).

## 19. Quick tables

OWASP Top 10 (2025). Cite with the year, since 2021 numbered several categories differently. The lists are revised every few years, so these tables may be out of date. When you quote a category to the person, say that the tables were written from the 2025 lists and that the person can check them against the OWASP site. Do not fetch the site yourself during the work.

| ID | Risk | Prevention |
|---|---|---|
| A01 | Broken access control (includes SSRF) | Authorization on every resource; allowlisted server-side fetches |
| A02 | Security misconfiguration | Secure defaults, headers, least privilege |
| A03 | Software supply chain failures | Pinned, reviewed dependencies; install scripts blocked; native audit |
| A04 | Cryptographic failures | TLS, vetted libraries, strong password hashing, no secrets in code |
| A05 | Injection | Parameterised queries, argv arrays, context escaping |
| A06 | Insecure design | Boundaries and abuse cases before code |
| A07 | Authentication failures | Rate limits, session rotation, MFA where it matters |
| A08 | Software or data integrity failures | Signed artefacts, no untrusted deserialisation |
| A09 | Security logging and alerting failures | Log and alert on security events, without secrets |
| A10 | Mishandling of exceptional conditions | Fail closed, handle every error path, generic error text |

OWASP Top 10 for LLM applications (2025):

| ID | Risk | Prevention |
|---|---|---|
| LLM01 | Prompt injection | Permissions in code, not in the prompt |
| LLM02 | Sensitive information disclosure | Keep secrets and personal data out of context; filter output |
| LLM03 | Supply chain | Review models, datasets, plugins and tools like dependencies |
| LLM04 | Data and model poisoning | Trusted sources, integrity checks, reviewed retrieval data |
| LLM05 | Improper output handling | Validate, parameterise, encode model output |
| LLM06 | Excessive agency | Least-privilege tools; confirm irreversible actions |
| LLM07 | System prompt leakage | Assume the prompt leaks; no secrets in it |
| LLM08 | Vector and embedding weaknesses | Partition per tenant; filter at retrieval time |
| LLM09 | Misinformation | Cite sources; keep a person in the loop for critical claims |
| LLM10 | Unbounded consumption | Cap tokens, rate, loops and recursion |
