Adapted from cloudflare/skills (Apache-2.0); changed by us.

# Code that runs on an edge or isolate runtime

Read this when the code runs in a short-lived, request-driven runtime with small memory and CPU limits: an edge function, a serverless handler, a worker in an isolate. These runtimes share a set of traps. The examples use the common module-handler shape (`fetch(request, env, ctx)`). Names of platform features differ: where a term is specific to one platform, the text says so and gives Cloudflare Workers only as an example. Read the platform's own documentation and generated types, and follow the repository's configuration first.

Three parts (the baseline list, the keep-alive and request-state rules, and the serialisation table) are adapted from the cloudflare/skills `workers-best-practices` skill (Apache-2.0, pin in `SOURCES.md`); we changed them to be vendor-neutral and rewrote the code. Limits and flags change: check the project's installed versions and the platform's documentation for current numbers, and say when you could not.

## Contents

- Know your baseline
- What is not allowed or not safe
- Request and response bodies
- Promise lifetime and background work
- Request state
- Calling other services
- Databases
- Secrets, randomness and comparison
- Errors
- Types and configuration
- Serialisation boundaries
- Limits and CPU time
- Observability
- Testing
- Checklist

## Know your baseline

Before you write or review a handler, read:

1. The runtime configuration file: the runtime version or compatibility setting (on Cloudflare Workers, the compatibility date and flags), bindings, observability settings.
2. The generated type definitions for the environment, and the platform types the project installs. A newer type package does not override the configured runtime target.
3. The project's existing checks (type-check, tests inside the runtime, floating-promise lint).

For a new service, use the setting the platform's own scaffolding tool writes, or ask the person: do not guess the date. For an existing service, treat changing the setting as maintenance: read what changed and run the relevant tests. Judge old behaviour by the configured setting.

## What is not allowed or not safe

These are common limits of edge and isolate runtimes. They differ between platforms, and a platform may offer a limited form of some of them (a Node compatibility layer, a restricted socket API). Read the platform's documentation and the installed version before you rely on one of these or rule it out. If you cannot tell, say so and ask.

| Do not | Why | Use instead |
|---|---|---|
| Read or write local files, or expect a file to stay between requests | There is often no writable disk, and no disk is shared between instances | A storage binding, a key-value store, object storage or a database |
| Start a child process, run a shell command or load a native addon | The runtime has no process model and cannot load native code | A queue or another service, or WebAssembly for a hot part |
| Open raw TCP or UDP sockets, or keep your own connection pool | Connections do not outlive the request, and many platforms block direct sockets | The platform's pooling or proxy for databases (see "Databases") |
| Use `eval`, `new Function` or code built from strings | Commonly blocked for security | Ship the code at build time and keep variable parts as data |
| Import Node built-ins, or a package that needs them, without the compatibility flag | The module is missing at run time. A test runner may hide this | Enable the flag in the configuration, or use the web-standard API |
| Keep request or person state in a module-level variable | Isolates are reused, so it leaks between requests | Pass state through function arguments (see "Request state") |
| Rely on a timer, a loop or a background task that outlives the response | The runtime may end the isolate after the response | Await it, hand it to the keep-alive hook, or send it to a queue |
| Load a large data set into memory (a whole table, a big file, a large JSON body) | Memory is small and the limit is hard | Stream it, page it, or let the database filter it |
| Run long synchronous work (a big parse, heavy crypto, a tight loop) | It hits the CPU limit and the request fails | Split it, queue it, or move the hot part to WebAssembly |
| Read one request or response body twice | A body stream can be read once. A second read fails | Read it once, or clone it before the first read when two readers are needed, and keep the size bound |
| Call the platform's public management API from a handler | It adds latency and credentials where a binding does the same | A binding (see "Calling other services") |

## Request and response bodies

Memory is small. Read the platform's documented limit before you design around a number. Buffering an unbounded body (`await response.text()`, `await request.arrayBuffer()`) can crash the handler.

- Pass bodies through as streams: `return new Response(upstream.body, upstream)`.
- Transform with a stream transform, not by reading the whole body.
- Buffer only bounded data you know is small (a short JSON body, a config file). Enforce the bound (check the length header, cap the stream).
- If you assemble several streams into one response, run the pipeline as tracked background work so it is not left floating.

## Promise lifetime and background work

A promise that is not awaited, returned or attached to the runtime's background-work hook is floating. The runtime may end the request before it finishes, and its error is lost.

- Await work you need before responding.
- For work after the response (analytics, cache writes, webhooks), hand the promise to the platform's "keep alive until done" hook on the execution context (on Cloudflare Workers, `ctx.waitUntil`). Background time is limited.
- Call the hook as a method on its object. On some platforms, destructuring it loses the receiver and throws "illegal invocation".

```ts
export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const result = await handle(request, env);
    ctx.waitUntil(logUsage(env, result)); // not awaited, but tracked
    return Response.json(result);
  },
};
```

Turn on the project's floating-promise lint rule if it has one.

## Request state

Isolates are reused across requests. A mutable variable at module scope that a handler assigns leaks data between requests. On some platforms it also causes errors such as "cannot perform I/O on behalf of a different request".

- Pass request state down through function arguments.
- Module scope is for constants and for caches that are safe to share (and keyed correctly).

## Calling other services

- Use the platform's bindings or internal service calls for storage, queues, other services and similar. They avoid a network hop, authentication and extra latency. Do not call the platform's public management API from inside a handler for something a binding does.
- Use an internal service call for service-to-service traffic, not the other service's public URL.
- Long or retriable work (email, webhooks, multi-step jobs) goes to a queue or a durable workflow, and the handler answers with an accepted status. Queues give at-least-once delivery: make the consumer idempotent. A workflow persists the result of each step and retries only the failed step.

## Databases

- Use the platform's connection pooling or proxy for external databases. Do not open a fresh TCP and TLS connection to a regional database on every request.
- Create the client per request and let the pool underneath manage connections, if that is the platform's model.
- A service that runs several sequential queries against one regional database may do better running near that database than near the user, if the platform offers placement control. Ask for the database's region if it is not in the config, read the platform's documentation for which handlers can be placed, and compare request latency before and after.
- Schema and query advice: `use-postgres`.

## Secrets, randomness and comparison

- Keep secrets in the platform's secret store, not in source or the config file.
- Use the platform's crypto API for random values: `crypto.randomUUID()` for ids, `crypto.getRandomValues()` for bytes. `Math.random()` is predictable.
- Compare secrets (tokens, signatures) in constant time. Hash both values to a fixed size first so a length difference does not leak, then compare the digests with the platform's constant-time function. That function is not part of the Web Crypto standard: Cloudflare Workers adds `crypto.subtle.timingSafeEqual`, Node has `crypto.timingSafeEqual`. Read the platform's documentation for the name:

```ts
async function sameSecret(given: string, stored: string): Promise<boolean> {
  const bytes = new TextEncoder();
  const [x, y] = await Promise.all([
    crypto.subtle.digest("SHA-256", bytes.encode(given)),
    crypto.subtle.digest("SHA-256", bytes.encode(stored)),
  ]);
  return constantTimeEqual(x, y); // the platform's own constant-time comparison
}
```

- Plain `===` on a secret leaks timing information.

## Errors

- Handle errors explicitly: try and catch, a structured error response, a structured log line. Return a generic message to the client.
- Do not use a "pass through to the origin on exception" feature as error handling. It fails open and hides bugs.

```ts
try {
  return Response.json(await handle(request, env));
} catch (err) {
  console.error(JSON.stringify({
    event: "request_failed",
    path: new URL(request.url).pathname,
    reason: err instanceof Error ? err.message : String(err),
  }));
  return Response.json({ error: "Something went wrong" }, { status: 500 });
}
```

## Types and configuration

The bullets below use Cloudflare Workers terms (entrypoints, durable objects, `this.env`) as the example. On another runtime, find the equivalent in its documentation.

- Generate the environment type from the configuration with the platform's type generator. Do not hand-write an `Env` interface that can drift. Re-run the generator when a binding is added or renamed.
- Every binding has a specific type. No `any`, `unknown` or `Record<string, unknown>` on bindings. Types that take generic parameters (queues, durable object namespaces, RPC service bindings) include them.
- No `as unknown as T` to force a platform type to fit. Fix the contract.
- Check handler signatures against the installed types: the context is the third parameter, and a `fetch` handler returns `Promise<Response>`.
- In platform base classes (entrypoints, durable objects, workflows), bindings come from `this.env`. In plain module handlers they come from the `env` parameter. Mixing these is the most common error.
- Extend platform base classes. `implements` does not inherit `this.ctx` or `this.env`.
- Keep stale patterns out: renamed properties, old import paths, changed constructor signatures. Read the installed types, not memory.
- Enable the Node compatibility flag if the code or a dependency imports Node built-ins, and make the config say so. A test runner may enable it for you and hide a missing flag.

## Serialisation boundaries

One rule does not fit every boundary. Check each API. The rows name Cloudflare Workers features as examples; other platforms have their own boundaries and contracts.

| Boundary | Check |
|---|---|
| Queue messages | The body must match the configured content type: JSON-compatible, text, bytes, or a structured-clone type |
| Workflow step results | The documented serialisation contract and the project's types |
| Durable object key-value storage | Structured-clone values (maps, sets, dates) are allowed |
| Durable object SQL parameters | Only the types the SQL API supports. Encode objects yourself |
| WebSocket messages | String, binary buffer or view. Encode objects, for example as JSON |

Structured-clone support does not imply JSON support.

## Limits and CPU time

Runtimes limit CPU time per request, memory, subrequest count, and body size. Heavy synchronous work (tight loops, a huge JSON parse, compute-heavy crypto) can hit the CPU limit. Break work into chunks, push it to a queue or workflow, or use WebAssembly for the hot part. Read the platform's current limits before you design around a number.

## Observability

Turn on logs and traces when you prepare a service for production. Read the platform's documentation for the exact setting names, and confirm by sending a test request and finding its trace. Log structured JSON with a fixed message and changing parts as fields. Set sampling for the traffic. Flag missing logs in a review.

## Testing

Run tests inside the runtime with real bindings where the platform offers a test pool or plugin, since a plain Node test misses runtime differences. Type-check binding and handler contract changes. Run the tests that cover the behaviour you changed. A narrow edit does not need a full audit, and the project's required checks still apply.

## Checklist

- [ ] No unbounded body is buffered. Streams are passed through.
- [ ] No floating promises. Background work uses the platform's keep-alive hook, called as a method.
- [ ] No request state at module scope.
- [ ] Platform bindings are used instead of public APIs. Long work goes to a queue or workflow.
- [ ] Secrets are in the secret store and compared in constant time. Randomness comes from the crypto API.
- [ ] Errors are handled explicitly and logged as structured lines.
- [ ] The environment type is generated. No `any` on bindings or handlers.
- [ ] Each serialisation boundary was checked on its own.
- [ ] Nothing from "What is not allowed or not safe" is used without a check against the platform's documentation.
- [ ] Limits and the compatibility setting were checked against the installed versions.
