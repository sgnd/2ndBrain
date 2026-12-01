# Code that runs on an edge or isolate runtime

Read this when the code runs in a short-lived, request-driven runtime with small memory and CPU limits: an edge function, a serverless handler, a worker in an isolate. These runtimes share a set of traps. The examples use the common module-handler shape (`fetch(request, env, ctx)`). Names of platform features differ: read the platform's own documentation and generated types, and follow the repository's configuration first.

This file is written in our own words and informed by public platform guidance (see `SOURCES.md`). Limits and flags change: check the project's installed versions and the platform's documentation for current numbers, and say when you could not.

## Contents

- Know your baseline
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

1. The runtime configuration file: compatibility date or flags, bindings, observability settings.
2. The generated type definitions for the environment, and the platform types the project installs. A newer type package does not override the configured runtime target.
3. The project's existing checks (type-check, tests inside the runtime, floating-promise lint).

Use today's compatibility date for a new service. For an existing one, treat updating the date as maintenance: read what changed and run the relevant tests. Judge old behaviour by its configured date and flags.

## Request and response bodies

Memory is small (tens of megabytes to a few hundred, depending on platform). Buffering an unbounded body (`await response.text()`, `await request.arrayBuffer()`) can crash the handler.

- Pass bodies through as streams: `return new Response(upstream.body, upstream)`.
- Transform with a stream transform, not by reading the whole body.
- Buffer only bounded data you know is small (a short JSON body, a config file). Enforce the bound (check the length header, cap the stream).
- If you assemble several streams into one response, run the pipeline as tracked background work so it is not left floating.

## Promise lifetime and background work

A promise that is not awaited, returned or attached to the runtime's background-work hook is floating. The runtime may end the request before it finishes, and its error is lost.

- Await work you need before responding.
- For work after the response (analytics, cache writes, webhooks), hand the promise to the platform's "keep alive until done" hook on the execution context. Background time is limited.
- Call the hook as a method on its object. Destructuring it loses the receiver and throws "illegal invocation".

```ts
export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const data = await handle(request, env);
    ctx.waitUntil(recordAnalytics(env, data)); // not awaited, but tracked
    return Response.json(data);
  },
};
```

Turn on the project's floating-promise lint rule if it has one.

## Request state

Isolates are reused across requests. A mutable variable at module scope that a handler assigns leaks data between requests and can trigger "cannot perform I/O on behalf of a different request" errors.

- Pass request state down through function arguments.
- Module scope is for constants and for caches that are safe to share (and keyed correctly).

## Calling other services

- Use the platform's bindings or internal service calls for storage, queues, other services and similar. They avoid a network hop, authentication and extra latency. Do not call the platform's public management API from inside a handler for something a binding does.
- Use an internal service call for service-to-service traffic, not the other service's public URL.
- Long or retriable work (email, webhooks, multi-step jobs) goes to a queue or a durable workflow, and the handler answers with an accepted status. Queues give at-least-once delivery: make the consumer idempotent. A workflow persists the result of each step and retries only the failed step.

## Databases

- Use the platform's connection pooling or proxy for external databases. Do not open a fresh TCP and TLS connection to a regional database on every request.
- Create the client per request and let the pool underneath manage connections, if that is the platform's model.
- A service that runs several sequential queries against one regional database should run near that database (explicit placement) instead of near the user. Ask for the database's region if it is not in the config, and check handler eligibility and deployed latency.
- Schema and query advice: `use-postgres`.

## Secrets, randomness and comparison

- Keep secrets in the platform's secret store, not in source or the config file.
- Use the platform's crypto API for random values: `crypto.randomUUID()` for ids, `crypto.getRandomValues()` for bytes. `Math.random()` is predictable.
- Compare secrets (tokens, signatures) in constant time. Hash both values to a fixed size first so a length difference does not leak:

```ts
async function verify(provided: string, expected: string): Promise<boolean> {
  const enc = new TextEncoder();
  const [a, b] = await Promise.all([
    crypto.subtle.digest("SHA-256", enc.encode(provided)),
    crypto.subtle.digest("SHA-256", enc.encode(expected)),
  ]);
  return crypto.subtle.timingSafeEqual(a, b); // use the platform's equivalent if the name differs
}
```

- Plain `===` on a secret leaks timing information.

## Errors

- Handle errors explicitly: try and catch, a structured error response, a structured log line. Return a generic message to the client.
- Do not use a "pass through to the origin on exception" feature as error handling. It fails open and hides bugs.

```ts
try {
  return Response.json(await handle(request, env));
} catch (error) {
  console.error(JSON.stringify({ message: "unhandled error", path: new URL(request.url).pathname,
    error: error instanceof Error ? error.message : String(error) }));
  return Response.json({ error: "Internal server error" }, { status: 500 });
}
```

## Types and configuration

- Generate the environment type from the configuration with the platform's type generator. Do not hand-write an `Env` interface that can drift. Re-run the generator when a binding is added or renamed.
- Every binding has a specific type. No `any`, `unknown` or `Record<string, unknown>` on bindings. Types that take generic parameters (queues, durable object namespaces, RPC service bindings) include them.
- No `as unknown as T` to force a platform type to fit. Fix the contract.
- Check handler signatures against the installed types: the context is the third parameter, and a `fetch` handler returns `Promise<Response>`.
- In platform base classes (entrypoints, durable objects, workflows), bindings come from `this.env`. In plain module handlers they come from the `env` parameter. Mixing these is the most common error.
- Extend platform base classes. `implements` does not inherit `this.ctx` or `this.env`.
- Keep stale patterns out: renamed properties, old import paths, changed constructor signatures. Read the installed types, not memory.
- Enable the Node compatibility flag if the code or a dependency imports Node built-ins, and make the config say so. A test runner may enable it for you and hide a missing flag.

## Serialisation boundaries

One rule does not fit every boundary. Check each API.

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

Turn on logs and traces when you prepare a service for production, and check that the setting you flip actually enables traces (sometimes a nested setting). Log structured JSON with a fixed message and changing parts as fields. Set sampling for the traffic. Flag missing logs in a review.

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
- [ ] Limits and the compatibility date were checked against the installed versions.
