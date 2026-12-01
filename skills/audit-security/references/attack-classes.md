# Attack classes

License: MIT. Adapted from cloudflare/security-audit-skill (`ATTACK-CLASSES.md`, MIT, Copyright (c) 2025-2026 Cloudflare, Inc.); see `../SOURCES.md`.

Pick the classes the system map calls for. Not every class applies to every codebase. Split large codebases per subsystem and add classes specific to the application. Frame every class as finding, validating, fixing and prioritising: keep validation to source review and bounded local fixtures. Do not build payload chains, test availability on live services, or act in shared environments.

When the target has one of these kinds of boundary, also select its domain pack in `domains.md`: native code and binaries, AI and agents, HTTP and identity, browser and client side, supply chain and release, cloud and deployment, protocols and messaging, resource exhaustion, data isolation and lifecycle, desktop and mobile and local IPC.

## Injection

Trace untrusted input from its entry to a dangerous sink. What counts as a sink depends on the target:

- Web apps: SQL, HTML output, shell commands, template engines, file paths, redirects, deserialisation.
- Libraries: any function that processes caller data without validation: buffers, parsers, format strings.
- CLI tools: command construction, path handling, environment interpolation.
- Services: query construction, message serialisation, log injection, LDAP and XPath.
- Browser code: DOM XSS, prototype pollution, `postMessage` trust (client-side domain pack).

Do not stop at direct paths. Look for second-order injection: data stored safely, then read back and used in a dangerous context by other code. Look for injection through field names, keys, headers and metadata, not only values, and into secondary systems: logs, caches, search indexes, analytics.

## Access control

Check that a caller cannot act outside its authority. Go beyond "does a check exist" to "is it the right permission, for the right resource, by the right mechanism":

- Is there another path to the same state change that checks a weaker permission?
- Can a field in the request body override what the permission system restricts?
- Are there endpoints that check authentication but forget authorization?
- Does one resource have several access paths with inconsistent checks?
- Do bulk, batch, export and import operations enforce per-item permissions?

For complex models, review authentication bypass and authorization logic separately.

## Resource and file handling

- Path traversal, including through symlinks, encoded sequences and null bytes.
- SSRF, including through redirects, DNS rebinding and URL parser differences.
- Unsafe deserialisation, archive extraction (zip slip), temp file handling.
- Memory safety where it applies: overflows, use after free, integer overflow.
- Races on file operations: the gap between check and use.

## Cryptography and secrets

- Weak randomness for tokens, keys and nonces.
- Hardcoded secrets; secrets in logs, error messages, URLs or client-visible responses.
- Broken key derivation, missing MAC verification, nonce reuse.
- Timing side channels on secret comparison.
- Misused primitives: ECB, unauthenticated encryption, static IVs.
- The error path: when a crypto operation fails, does the code fall back to no crypto?

## Business logic

Scanners do not find these, and they often have the highest impact. For each major workflow:

- **State machine violations:** skip a step, go backwards, reach an invalid state, replay a completed flow. If step 2 of 3 fails, is step 1 rolled back?
- **Races with business impact:** double spend, double approve, lost updates. Focus on check-then-act that is not atomic.
- **Numbers and quantities:** negative, zero, overflow, precision loss, string-number coercion.
- **The right rule, not just a rule:** can input to one operation bypass a restriction enforced on another operation with the same effect?
- **Implicit trust:** data from storage, config, other components or plugins assumed safe because "we validated it on the way in". What if another path wrote it?
- **Time:** expiry checks, schedules, rate windows, clock skew, exact boundary moments, time zones between components.
- **Defaults and fallbacks:** what is the security posture when config is missing, a feature flag is off, a dependency is down, or a migration is half done?

## Feature abuse and data leakage

Legitimate features used for unintended purposes; look for flaws in the design, not only the code:

- **Export and backup as exfiltration:** can a low-privilege user export data above their access, other users' data, deleted or draft content, or history that should have been pruned?
- **Import and restore as injection:** can import overwrite existing data, skip validation, or write into collections the user cannot write to?
- **Search, filter and sort as an oracle:** can queries reveal that hidden content exists, or reveal hidden field values through ordering?
- **Enumeration through side effects:** do errors, timings, sizes or status codes differ between "does not exist" and "no access"? Can reset, invite or registration flows enumerate users?
- **Preview and draft leakage:** are preview tokens scoped to one item? Can drafts be found through search, feeds, sitemaps or listing endpoints? Can cache headers make a CDN serve private content publicly?
- **Notification and webhook URLs as SSRF:** is a user-set callback URL checked against internal networks, including after a redirect?

## Chained vulnerabilities and trust boundaries

Behaviour that is allowed or contained on its own can become a vulnerability when another component relies on a stronger guarantee:

- **Multi-step failures:** map what a low-privilege principal can read, write, invoke and keep, then connect only concrete outputs to later trust decisions. Confirm each step; do not assume a downstream effect.
- **Cross-component gaps:** component A validates and passes to B. Compare exactly what A guarantees with what B assumes: truncation, coercion, normalisation, tenant scope, plugin access.
- **Second-order use:** a field name becomes a JSON path, a slug becomes a file path, escaped text reaches raw rendering, a stored string becomes a URL, a regex, a template or a policy expression.
- **Scope growth:** tokens, API keys, plugins, OAuth grants, MCP tools or AI capabilities that become broader after delegation, refresh, caching, a role change or composition. Name the operation the resulting principal should not have.
- **Timing and ordering:** setup, migration, soft delete, revocation and cache expiry windows, check-then-use, validate-then-consume. Confirm stale state is actually accepted.
- **Rollback and recovery:** undelete, restore, revision rollback and cancel must re-apply current ownership, validation and authorization.

## Wildcard

No category. Find what the other classes miss. Read code that looks boring or unrelated to security. Follow experimental, compatibility and fallback features, with the same evidence bar as every other class. Starting points:

- What is the strangest code in the codebase, why does it exist, and what happens if it is abused?
- Which features feel half finished or bolted on? They had the least review.
- What can the API do that the UI never asks it to? The UI constrains users; the API does not.
- Which routes, parameters, headers or features are registered but undocumented?
- What happens when features that were never designed together are combined (localisation with preview with caching; import with plugins with webhooks; OAuth with impersonation with API keys)?
- What is in the git history: reverted security fixes, commented-out checks, secrets committed and later removed?
- Which actions of a valid account affect other users, shared integrity, availability or the operator's costs?
- Which operations are irreversible or need elevated confirmation, and is the approval bound to the final principal, action and resource?
- What does the code assume about its environment: a local database, an accurate clock, trustworthy DNS, a case-sensitive filesystem?
- What do the tests not test? Compare the edge cases with tests against those without.

If something looks strange, read it until you can say whether it is safe. If a comment explains why something is safe, verify the explanation. Read anything named `temp`, `hack` or `legacy` closely.

## Obvious things

Others hunt subtle bugs. This pass checks the basic exposures everyone assumes someone else checked. It does not need creativity; it needs to be literal and complete. Check every item and report each result.

- Hardcoded passwords, keys, tokens (search for `password`, `secret`, `apikey`, `token`, `Bearer`, `-----BEGIN`, common default passwords). Report location and the first few characters only.
- Security-related TODO, FIXME, HACK, XXX comments (`TODO: add auth`, `HACK: skip permission check`).
- Debug or dev mode that production can enable by environment variable, query parameter or header.
- Test, example or seed credentials that work in production.
- Unprotected `/debug`, `/admin`, `/test`, `/status`, `/health`, `/metrics`, `/env`, `/.env`, `/config` routes.
- `.env`, `.env.local`, `credentials.json`, `*.pem`, `*.key` files in the repository or its history.
- A `.gitignore` that does not cover secrets, uploads and local config.
- Unpinned dependencies; known advisories in the lockfile.
- `eval`, `exec`, `child_process`, `Function()`, `vm.runInContext`, dynamic `import()` on dynamic input.
- CORS `*`, or a reflected origin with credentials.
- Cookies without `HttpOnly`, `Secure` or `SameSite`.
- Open redirects: parameters named `redirect`, `return`, `next`, `url`, `goto`, `continue` feeding a redirect unchecked.
- HTTP-only endpoints; TLS not enforced.
- Production errors returning stack traces, internal paths or SQL text.

A flag is not a finding. Trace each to its impact before reporting: a cookie without `HttpOnly` matters if it carries a credential and scripts do not need it; a field name in an error matters if that field ever holds sensitive data.
