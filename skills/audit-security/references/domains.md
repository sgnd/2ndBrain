# Domain packs

License: MIT. Condensed from cloudflare/security-audit-skill (the ten companion files `AI-AND-LLM.md`, `WEB-PROTOCOL-AND-AUTH.md`, `CLIENT-SIDE.md`, `SUPPLY-CHAIN-AND-RELEASE.md`, `CLOUD-AND-DEPLOYMENT.md`, `PROTOCOLS-RPC-AND-MESSAGING.md`, `RESOURCE-EXHAUSTION-AND-AVAILABILITY.md`, `DATA-ISOLATION-AND-LIFECYCLE.md`, `DESKTOP-MOBILE-AND-LOCAL-IPC.md`, `MEMORY-SAFETY-AND-BINARY.md`; MIT, Copyright (c) 2025-2026 Cloudflare, Inc.); see `../SOURCES.md`.

Use a pack alongside `attack-classes.md`, never instead of it. Select a pack because the system map found its kind of boundary, not because a library name appears. When one path crosses several domains, apply each pack's discipline together.

Every pack ends the same way: a candidate is `confirmed` only with a complete source trace and bounded local evidence of a meaningful result; it is `needs validation` when one named fact outside the source decides it (state the fact and a safe owner-observed check).

## Contents

1. AI, LLM and agents
2. HTTP and identity
3. Browser and client side
4. Supply chain and release
5. Cloud and deployment
6. Protocols, RPC and messaging
7. Resource exhaustion and availability
8. Data isolation and lifecycle
9. Desktop, mobile and local IPC
10. Memory safety and binaries

## 1. AI, LLM and agents

**When:** a model takes part in a trust-sensitive decision: assistants, retrieval (RAG), persistent memory, tool-calling loops, MCP servers and clients, prompt assembly from untrusted input, code that acts on model output. The flow to follow: untrusted content, then model or memory, then capability, authority or sink.

**Discipline:**

- Prompt injection alone is not a finding. Require a code-level failure: content reaches another principal's context, invokes authority the requester lacks, discloses data they cannot read, or drives a sink they cannot reach directly.
- Model output, memory, tool descriptions and MCP responses are untrusted input.
- A guardrail prompt is not a security boundary. Count only deterministic checks, resource-scoped authorization, isolation, binding and constrained credentials.
- Authorization and action binding are separate. Attacker content that causes an action under a victim's valid authority, which the victim did not request or approve, is a binding failure even though generic authorization allows it.
- A user directly asking the agent to use their own authority is not a delegation defect.

**Classes:**

| Class | What to check |
|---|---|
| Indirect injection through ingested content | Who can write each retrieved document, page, email, issue or tool result; whose session consumes it; what capability that session has |
| Cross-session or cross-tenant context bleed | Tenant and ACL filters in the retrieval query and in every cache key, including alternate and batch paths |
| Persistent memory poisoning | Who can create, update and merge memory; provenance and tenant scope; whether low-trust observations become durable instructions |
| Role and provenance confusion | String-concatenated prompts, untyped history, caller-set role fields that let text pose as system, tool or memory |
| Tool-argument injection | Each model-produced argument followed from the decoded call to SQL, shell, file, URL fetch or a privileged API; a schema narrows shape, not authority |
| Excessive agency, confused deputy | A broad service credential while the tool does not re-check the requesting user's permission on the named resource |
| Approval binding | Whether an approval binds the normalised tool name, all arguments, requester, target, amount, expiry and batch; whether retries or resumed sessions reuse it |
| Schema and dispatcher disagreement | Aliases, extra fields, duplicate keys, coercions, defaults that the validator and the handler read differently |
| Unbounded delegated loops | Repeated spend, send or mutation from one request without a per-request budget, cancellation or idempotency |
| Sub-agent and MCP trust inheritance | Delegated tasks given the full session, credentials or memory; delegated results not treated as untrusted |
| MCP server and tool identity confusion | Routing by names or IDs a peer can claim; two servers claiming one tool; a reply from one server satisfying another's call |
| MCP metadata as policy | Tool descriptions, schemas or hints treated as authorization rather than advice |
| Insecure output rendering | Model output into HTML, Markdown, templates, URLs or commands without the sink's encoding; auto-loaded images built from context |
| Sensitive context extraction | Credentials, other users' data or private source assembled into context that user-influenced output can reveal |

**Moves:** draw four maps first (execution identities, capabilities, writable context and memory sources, output destinations). Start at side-effecting tools and walk backwards through dispatcher, schema, confirmation, context, retrieval and ingestion. Compare direct, queued, retry, resume, batch and delegated paths: the strongest gate must run after arguments are final and before every side effect.

**Validation:** name attacker, affected principal, execution identity, target and the unrequested action or disclosure. For memory or retrieval claims, cite both the attacker's write and the later cross-principal read. For MCP identity claims, check the authenticated connection, request correlation and effective credential.

## 2. HTTP and identity

**When:** the target parses HTTP, caches responses, uses browser authentication, or implements sessions, JWT, OAuth/OIDC, SAML, password recovery, MFA, passkeys, API keys or mTLS.

**Discipline:**

- Framing and cache findings need two components that interpret the same bytes or key differently. Name both and the exact value on each side.
- For every credential, find the signature or secret check and every binding its role needs: issuer, audience, origin, relying party, client, session, principal, resource, assurance level, expiry, one-time state.
- `Host`, `Forwarded`, `X-Forwarded-*`, `Origin`, `Referer`, redirect targets and callback state are trust decisions. Trace each to the identity or response it affects.
- A missing header, cookie flag, MFA prompt or rate limit is not a finding alone. Require an accepted invalid request, cross-principal impact, an assurance downgrade or a credential disclosure.

**Classes:** request smuggling (Content-Length versus Transfer-Encoding, HTTP/2 downgrade, header normalisation); cache poisoning through unkeyed input; cache deception (private dynamic path cached as static); host and forwarded-header trust in absolute URLs, reset links, tenant routing; response-header injection; CSRF on every cookie-authenticated mutation including method-override and legacy routes; session fixation and missing invalidation on logout, password change, disable; cookie scope (`Domain`, `Path`) and sibling-cookie conflicts; JWT verification (server-pinned algorithm and key, `exp`, `nbf`, `aud`, `iss`, `kid`/`jku`/`x5u` as untrusted selectors, decode-without-verify paths); OAuth/OIDC binding (exact `redirect_uri`, session-bound `state`, PKCE, nonce, selected identity provider); SAML (the signed element is the element used, safe XML parser, replay); MFA enrollment and replacement without fresh authentication; step-up bound to the wrong session or action; WebAuthn registration and authentication bindings; account linking and identifier collisions; password reset and recovery as the weakest path; API-key scope and publishable-versus-secret confusion; mTLS identity headers trusted from any peer; certificate failure that falls back to weaker auth.

**Moves:** walk issue, store, transmit, consume, refresh and revoke for every credential and challenge. List every door to the same identity and the same sensitive operation. Diff parser, proxy, router, cache and application normalisation with identical local fixtures. For recovery and linking, draw the account graph before and after.

**Validation:** proxy chains, edge cache keys, identity-provider policy, certificate trust and deployed auth modes are often outside the repository: use `needs validation` rather than asserting them. For CSRF, name the ambient credential, the state-changing route, the accepted cross-site request shape and the missing check; read-only routes and bearer-token routes do not qualify. Check framework and library defaults for the pinned version; never turn an unverified critical claim into a lower-severity confirmed one.

## 3. Browser and client side

**When:** trust decisions or untrusted rendering happen in the browser: single-page apps, extensions, embedded webviews, service workers, offline apps, `postMessage`, browser storage. Sources include values the server never sees (URL fragments, `window.name`, messages, cached content).

**Discipline:** a candidate needs a controllable source and an executing or disclosing sink, with impact on a victim's session, another origin or shared persistence. Self-injection is not a finding. Framework escaping, same-origin policy, CSP, COOP/CORP, service-worker scope and modern `noopener` defaults are real controls; check them before assigning impact.

**Classes:** DOM XSS into `innerHTML`, `document.write`, string-evaluating APIs, executable URLs and framework escape hatches; DOM clobbering of globals and config by injected `id`/`name`; prototype pollution with a reachable gadget (pollution without a gadget is not enough); `postMessage` without an exact origin allowlist and expected source (substring or unanchored regex checks are not checks), and sensitive data sent to `*`; cross-site WebSocket upgrades on ambient cookies; credentialed CORS with reflected or weakly matched origins; service-worker script or scope takeover; service-worker caches that serve another account's responses after logout; tokens or private data in storage readable by a less trusted same-origin component or after logout; cross-tab storage and broadcast confusion; XS-Leaks that reveal a concrete secret predicate; window and opener state disclosure; clickjacking of a real state-changing action; client-side navigation to `javascript:` or `data:` URLs.

**Validation:** for prototype pollution prove the recursive write and a security-relevant gadget; for storage and service workers prove an attacker write reaches another account or later authorization state; for messaging, CORS, WebSockets and XS-Leaks show the exact origin check and the protected state exposed. Deployed headers, extension permissions and browser versions that decide the result make it `needs validation`.

## 4. Supply chain and release

The full method is in `supply-chain.md` and `ci-workflows.md`. Discipline in short:

- A mutable or known-vulnerable dependency is not a finding by itself. Show who can influence resolution, which build consumes it, and what execution or release boundary follows.
- Follow integrity across every handoff: source identity, resolved inputs, build worker, artefact identity, test result, signature or attestation, promotion, update consumer.
- CI configuration is authorization code: which event triggered the workflow, whose code runs, which secrets and tokens exist, what it may publish or change.
- A checksum fetched from the same place as the artefact is not independent integrity. Name the trusted root and what happens when verification fails.

## 5. Cloud and deployment

**When:** the repository defines cloud identity, infrastructure as code, containers, Kubernetes, service mesh, serverless or edge functions, ingress, object storage or environment-specific configuration.

**Discipline:** do not infer a live exposure from a manifest alone; establish which environment uses it and what overlays change it. Map each workload identity to specific operations and resources; broad policy is a finding only when lower-trust input can reach an unauthorized action. A secret reference is not a secret disclosure. Count ingress, proxies, mesh, metadata services and admission policy as controls only when their configuration and attachment are visible.

**Classes:** workload identity overreach selected by request input; cross-account role or token-exchange trust not bound to source account, audience, repository or namespace; application authorization based on caller-supplied cloud metadata or headers; admin, debug, metrics or control-plane endpoints reachable from a lower-trust network; backends that accept forwarded identity from peers outside the intended proxy; untrusted URLs reaching metadata services or internal APIs with workload credentials; workloads that can select privileged mode, host namespaces, host paths, runtime sockets or service-account tokens; admission policy enforced on one deploy path but not on jobs, upgrades or restores; policy keyed on labels a lower-trust principal can set; development values or flags that disable controls in a deployed overlay; secrets in logs, process arguments, broad volumes or build outputs; stale credentials kept after a failed rotation; signed URLs not bound to operation, object, audience and expiry; event handlers trusting body fields as source identity; edge-versus-origin differences in secrets, isolation or cache behaviour.

**Moves:** render every maintained environment and compare external ports, workload identities, network peers, mounted secrets and cloud resources. Diff normal deploy, migration, restore, failover and local-emulator paths, and behaviour when mesh, admission, identity or secret services are down.

**Validation:** render templates and evaluate policy locally with dummy identities; never probe live endpoints or change shared cloud resources. Account policy, network attachment, runtime admission and drift need owner observation.

## 6. Protocols, RPC and messaging

**When:** gRPC, GraphQL transports, Protobuf and similar formats, custom protocols, queues, brokers, pub/sub, webhooks, streaming RPC.

**Discipline:** "internal" is not authentication; name the peer identity at every hop and how it becomes the application principal. Schema validation proves shape, not provenance, authority, ordering or safe values. Broker guarantees and application guarantees differ: write down retry, ordering, acknowledgement, deduplication and transaction behaviour before judging state changes. A parser disagreement needs two concrete consumers and one security-relevant divergent value.

**Classes:** message boundary and canonicalisation disagreement; unknown enum variants and zero-value defaults reaching code that assumes a validated case; envelope identity differing from body identity; interceptors that cover unary calls but not streams, reflection, health or gateway-transcoded paths; channel identity versus caller-chosen user or tenant; streams and subscriptions authorised once then continued after scope changes or revocation; reply and callback correlation IDs that let one caller satisfy another's pending operation; topic, routing-key and consumer-group scope (tenant text inside a payload is not isolation); secrets or cross-tenant payloads in dead-letter queues and traces; message bodies that declare themselves admin or provider events without an authenticated producer; duplicate delivery repeating a non-idempotent side effect; stale or out-of-order messages overwriting newer state; acknowledgement before durable commit (lost work) or commit before acknowledgement (duplicates); multi-consumer transitions left half done.

**Validation:** for disagreement cite both parsers and the divergent decoded value; safe rejection by either side prevents confirmation. For replay and ordering, establish the real delivery guarantee and reproduce with an in-memory or local transport.

## 7. Resource exhaustion and availability

**When:** untrusted work can consume shared CPU, memory, disk, connections, workers, queues, quotas or the operator's spend.

**Discipline:** require an input-to-cost path, a missing effective bound, and impact on another user, a shared service, a safety function or the operator's money. Self-limiting work in the requester's own process is not a service vulnerability. A missing rate limit is not enough: check body and file caps, concurrency, queues, deadlines, database constraints, upstream gateways and per-tenant quotas first. Never run stress or saturation tests; use complexity analysis, small boundary fixtures, mocked paid calls and strict local limits.

**Classes:** superlinear parsing, regex backtracking, recursion, graph traversal or template expansion; decompression and nested-representation bombs (check limits after every expansion); query amplification through unbounded depth, filters, pagination or expansion fields; unbounded buffering and cardinality (bodies, sessions, unique cache keys, metric labels, pending jobs); leaked descriptors, cursors, timers, subprocesses and temp files on error or cancel; work that keeps running after the client gives up; expensive work before authentication; quotas keyed on dimensions the attacker controls; starvation of shared locks, pools or event loops; reachable panics, fatal assertions, deadlocks or infinite loops in a shared process; retry storms without jitter, ceilings or circuit breakers; poison records blocking a shared queue; recovery paths that rebuild unbounded state or replay the failing input.

**Validation:** name the input, the requester's cost, the service amplification or retained resource, the shared blast radius and recovery. Prioritise low attacker cost, unauthenticated reach, cross-tenant scope, persistence and poor recovery.

## 8. Data isolation and lifecycle

**When:** multi-tenant or access-controlled storage, derived copies (search, cache, analytics, previews, embeddings), object links, export, backup, restore, migration, deletion, retention.

**Discipline:** a tenant or owner field on a record is not isolation; find the query, key, path, policy or row-level control that enforces it on each read and write path. Trace derived copies: data safe in primary storage can leak from search, cache, analytics, exports, logs, replicas and backups with different rules. Deletion and revocation are contracts across current, historical, cached, indexed, exported, restored and queued copies. A privacy preference is not automatically a security bug; require an explicit boundary or guarantee and an unauthorized reader or later operation.

**Classes:** reads, updates, deletes, counts or bulk queries that do not bind the authenticated tenant; cache keys, object paths, uniqueness constraints or temp names that omit tenant or environment; row-level policy, ORM scopes and raw service clients applying different predicates; signed or shared links that outlive an ACL change or cover more than one object or operation; search and index copies not re-filtered after ACL change; private content in logs, traces and analytics with broader readers; counts, ordering, errors and timings as existence oracles; exports and backups that include other tenants, hidden fields, deleted data or secrets; import and restore that bypass ownership and validation; migrations that leave old records without tenant fields or apply different defaults during rollout; replicas and restore environments with broader access; soft-deleted records still reachable by direct lookup, search or background jobs; membership removal that does not invalidate sessions, caches or subscriptions; queued work that recreates deleted data; restores that bring back permissions current policy forbids.

**Moves:** pick one protected record and draw its write, query, cache, index, event, export, backup, delete and restore paths, marking principal and tenant on every edge. Compare two dummy tenants through the same local methods, then repeat after ACL change, delete, account switch and restore.

## 9. Desktop, mobile and local IPC

**When:** native apps, deep links, webview bridges, exported mobile components, privileged helpers, local daemons, Unix sockets, named pipes, XPC, Binder, D-Bus, native messaging.

**Discipline:** name the realistic local or remote attacker: another app, another OS user, a sandboxed child, an untrusted document, a remote origin. Self-harm within the same account and authority is not a boundary violation. Paths, process names, bundle IDs and claimed sender fields are not peer authentication; use OS peer credentials, code identity, capability handles or protected channel state. A native bridge or helper must authorize each operation and final resource after parsing. OS sandbox, signing, entitlements, permissions, keychain ACLs and consent prompts are real controls when visible.

**Classes:** deep links and custom schemes that mutate state, import data, complete authentication or select an account without a one-time callback bound to the current session; OAuth, magic-link, pairing or payment callbacks returning to the wrong app, profile or pending transaction; file-open, share, drag-and-drop, clipboard or notification actions triggering privileged operations without confirming content, sender and intent; remote frames reaching a bridge meant for packaged content (check origin at call time and after every navigation); generic bridges that let web content pick files, commands or credentials; webview file or universal access joining origins; IPC that accepts any local peer; channel identity versus a caller-declared user or tenant; exported components performing operations meant for the app itself; predictable request IDs, reused handles, world-writable socket paths; privileged helpers as confused deputies; installers and updaters reading content a lower-trust actor can write after authorization; check-then-use on files during privileged reads or writes; credentials in keychain items, token files, backups, logs, clipboard or notification previews readable by a less trusted reader; data surviving logout, account switch or device restore; notifications, widgets or biometric prompts that approve a different action than shown.

**Validation:** for webview bridges cite both the origin control and the native sink; for IPC cite peer authentication and per-resource authorization; for helpers verify the final normalised destination. Packaging, signing, manifest merge, OS version and device policy that decide the result make it `needs validation`.

## 10. Memory safety and binaries

**When:** C, C++, unsafe Rust, cgo and other FFI, kernel modules, parsers and decoders, binary loaders, JITs, firmware, concurrent runtimes.

**Classes:** out-of-bounds read or write (recompute headroom after prefixes, alignment, padding and terminators; is a short input read before its declared length is trusted?); integer overflow, underflow, truncation and signedness before allocation, copy, loop or index (`a - b` with `b > a`, `count * size`, 64-bit lengths narrowed to 32-bit, `-1` sentinels becoming huge unsigned values); unit confusion (bytes versus elements versus code units); uninitialised data that crosses a trust boundary; use after free, stale views and double free on error, cancel, close and realloc paths; type confusion and invalid downcasts; reference-count and ownership races; shared-state races and TOCTOU; lock-order deadlocks reachable from outside; caller and callee disagreeing on who allocates, frees or how long a pointer lives across FFI; struct layout, packing, enum and calling-convention mismatches across architectures; unwinding across ABIs that forbid it; libraries or plugins loaded from paths a less trusted principal can write; a loader verifying one file but mapping another; malformed binary metadata trusted before range checks; JIT and interpreter disagreements; unload and teardown leaving live callbacks; kernel code reading user memory twice; under-authorized device nodes and admin sockets.

**Validation:** name the untrusted entry and the exact invariant broken. Classify the observed effect honestly: invalid read, invalid write, stale alias, wrong object, uninitialised output, unauthorized load, deadlock, or a safe abort. Reproduce with the narrowest harness, existing test, sanitizer or fuzzer inside the sandbox, and record architecture and build flags. For concurrency use a deterministic schedule or a sanitizer trace. Before judging a memory claim in a memory-safe language, see the language check in `verify-findings.md`.
