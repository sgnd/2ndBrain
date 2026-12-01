# Data loading, waterfalls and bundle size

Read this when a page loads slowly, when you add data fetching, when you add a dependency, or when you review a bundle. These are the highest-impact rules for web UI. They are mostly framework-neutral. Parts that depend on a server-rendering or server-component framework are marked, and apply only if the repository uses one. Library names are examples.

## Contents

- Waterfalls
- Streaming and boundaries
- Bundle size
- Third-party code
- Server-side work (if the project renders on a server)
- Client data fetching
- Images and fonts at load time
- Checklist

## Waterfalls

A waterfall is a chain of requests where each waits for the previous one, so the page pays the full network latency of each. Removing them gives the largest gains.

- **Run independent work together.** `await a(); await b(); await c();` is three round trips. `await Promise.all([a(), b(), c()])` is one.
- **Start early, await late.** Start every promise you can at the top of a handler, then await them where you need the values. Work that depends on an earlier result starts as soon as that result exists, not before everything else has finished:

```ts
const sessionP = auth();
const configP = fetchConfig();
const session = await sessionP;
const [config, data] = await Promise.all([configP, fetchData(session.user.id)]);
```

- **Await only on the branch that uses the value.** Do not fetch before an early return that does not need the data. Check cheap synchronous conditions before you await a flag or a remote value.
- **Partial dependencies** (A and B are independent, C needs A): start A, B, and `A.then(C)` together, then `Promise.all`. A small helper is fine but not required.
- **Nested fetches per item:** chain the second fetch inside each item's own promise so the list does not wait for the slowest item before starting any second step.
- **Do not fetch in a child after the parent rendered when the parent could have fetched both.** Request waterfalls through nested components are the classic cause.
- **Prefetch** the next route or data on hover and focus when navigation is likely.

## Streaming and boundaries

If the framework can stream, put a loading boundary around the part that waits for data, so the rest of the page shows at once.

```tsx
function Page() {
  return (
    <>
      <Header />
      <Suspense fallback={<Skeleton />}>
        <Details />   {/* loads its own data */}
      </Suspense>
      <Footer />
    </>
  );
}
```

Without a boundary, an awaiting component holds back the whole page. Choose boundaries so the layout does not shift when content arrives, and so the fallback has the same size as the content.

## Bundle size

Initial JavaScript decides when the page becomes interactive.

- **Measure before you change import styles.** Bundlers tree-shake ES modules that declare `sideEffects: false` on their own. The real gains are route-level splitting and lazy loading of heavy, rarely used features.
- **Split by route and by feature.** Load a heavy editor, chart library or map only when it is shown. Use dynamic `import()`, wrapped in the framework's lazy loading and a loading boundary.
- **Preload on intent.** Start the dynamic import on hover or focus of the button that opens the feature, or when a flag turns the feature on.
- **Barrel files:** a package or a local `index` file that re-exports hundreds of modules can pull all of them into dev builds and cold starts, especially for icon sets and large UI libraries. Import from the specific path, or use the bundler's option that rewrites barrel imports. Check that deep imports keep their types.
- **Statically analysable paths:** `import(pathVariable)` or a `readFile` with a computed path makes the bundler include everything that could match. Use an explicit map of allowed modules (`{ home: () => import("./home"), ... }`) or literal paths.
- **Large dependencies:** check the cost (a bundle analyser, or the package's size) before you add one. Prefer a small module or a platform API. Ask before you add a dependency.
- **Polyfills and targets:** broad browser targets and wholesale polyfill imports add weight. Set the target to what you support.
- **Compression and source maps:** serve compressed assets. Do not ship inline source maps to production.
- **Duplicates:** the same library at two versions is shipped twice. Dedupe.

## Third-party code

- Analytics, error tracking, chat widgets and tag managers do not block interaction. Load them after the page is interactive (after hydration or on idle), with `async` or `defer`.
- Each third-party script is a cost in bytes, a privacy decision and a security risk. Ask before you add one, and load it from the project's own host or with integrity checks when possible.
- Do not hard-code analytics endpoints you saw in a snippet without telling the person.

## Server-side work (if the project renders on a server)

Applies to server rendering and server components, in any framework. Skip if the project is a pure client app.

- **Authenticate and authorise every server action and API route** as if it were a public endpoint. Being called from your own page proves nothing.
- **Deduplicate within a request:** wrap a repeated data call in the framework's per-request memoisation so a layout and a page do not fetch the same thing twice.
- **Cache across requests deliberately:** pick the layer (in-process, shared, CDN), put every input that changes the response into the key (tenant, locale, permissions), state how stale it may be, and choose one way to invalidate it. A cache key that leaves out the viewer can serve one user's data to another. Do not cache what must be fresh.
- **Parallelise fetches** by splitting components so that independent fetches start together.
- **Minimise what crosses to the client.** Serialised props are paid for in bytes and in hydration. Send fields, not whole records. Do not send the same data twice in two props.
- **Hoist static I/O** (fonts, logos read from disk) to module level so it runs once, not per request.
- **No mutable module state tied to a request.** It leaks between requests.
- **Do slow side work after the response** (logging, analytics, cache warm) with the framework's after-response hook, so it does not delay the user.

## Client data fetching

- Do not hand-roll a fetch in an effect for data that several components use. Use the data layer the repository already has: it deduplicates requests, caches, revalidates and handles errors.
- If the project has none and the app is small, one shared hook with a cache is fine. Do not add a library without asking.
- Immutable data (config, enumerations) does not need revalidation on focus.
- Mutations invalidate or update the cached reads they affect.
- Version and minimise what you keep in `localStorage` (see `ui-structure-and-states.md`).

## Images and fonts at load time

- Every image has width and height (or an aspect ratio) so the page does not shift.
- The largest above-the-fold image (the LCP image) is not lazy: give it `fetchpriority="high"`. Below the fold: `loading="lazy"` and `decoding="async"`.
- Serve modern formats (AVIF, WebP) with a fallback, and use `srcset` and `sizes` so each screen downloads the right size.
- Preload the one or two fonts the first screen needs. Use `font-display` so text shows while fonts load. Limit weights and subsets.
- Details and thresholds: `performance-loop.md`.

## Checklist

- [ ] No awaited calls in a row that could run together.
- [ ] Data needed in two places is fetched once, as high as it can be.
- [ ] Heavy, rarely used features are lazy loaded, with a loading state.
- [ ] No new barrel-file or large dependency import without a size check.
- [ ] Third-party scripts load after interaction and were approved.
- [ ] Server actions and routes authenticate. Cache keys include every input.
- [ ] Images have dimensions. The LCP image has high priority and is not lazy.
