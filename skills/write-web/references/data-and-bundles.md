# Data loading, waterfalls and bundle size

Adapted from vercel-labs/agent-skills `react-best-practices` (MIT; changed by us). See `SOURCES.md` for the pin and where the license is declared. The order, wording and examples here are ours, and the framework-specific parts are generalised.

Read this when a page loads slowly, when you add data fetching, when you add a dependency, or when you review a bundle. These are the highest-impact rules for web UI. They are mostly framework-neutral. Parts that depend on a server-rendering framework are marked and apply only if the repository uses one. Library names are examples.

## Contents

- Where to look first
- Images and fonts at load time
- Waterfalls
- Loading boundaries
- Bundle size
- Third-party code
- Client data fetching
- Server-side work (if the project renders on a server)
- Checklist

## Where to look first

| Symptom | Likely cause | Section |
|---|---|---|
| Blank or shifting page for a long time | Hero image or font loaded late, no dimensions | Images and fonts |
| Content appears in steps, each after a delay | Requests waiting for each other | Waterfalls |
| Whole page waits for one slow widget | No boundary around the slow part | Loading boundaries |
| Large first download, slow to become interactive | Heavy features loaded eagerly, big dependency | Bundle size |
| Page is fine until a script loads, then stutters | Third-party script | Third-party code |
| The same request appears several times | No shared cache | Client data fetching |
| Slow response from the server before any HTML | Duplicate or uncached server work | Server-side work |

## Images and fonts at load time

These are the cheapest wins and the easiest to verify.

- Every image has width and height (or an aspect ratio), so the page does not shift.
- The largest above-the-fold image (the LCP image) is not lazy: give it `fetchpriority="high"`. Images below the fold get `loading="lazy"` and `decoding="async"`.
- Serve modern formats (AVIF, WebP) with a fallback, and use `srcset` and `sizes` so each screen downloads the right size.
- Preload the one or two fonts the first screen needs. Use `font-display` so text shows while fonts load. Limit weights and subsets.
- Thresholds and the measuring loop: `performance-loop.md`.

## Waterfalls

A waterfall is a chain of requests where each waits for the previous one, so the page pays the network latency of each in turn. Removing them usually gives the largest gain.

- **Run independent work together.** `await a(); await b(); await c();` is three round trips. `await Promise.all([a(), b(), c()])` is one.
- **Start early, await late.** Start every promise at the top of the handler and await each where its value is first needed. Work that depends on one result starts the moment that result exists:

```ts
// the viewer is needed for the orders call; the preferences are not
const viewerP = getViewer();
const prefsP = loadPrefs();
const viewer = await viewerP;
const [prefs, orders] = await Promise.all([prefsP, loadOrders(viewer.accountId)]);
```

- **Await only on the branch that uses the value.** Do not fetch before an early return that does not need the data. Check cheap synchronous conditions before you await a flag or a remote value.
- **Partly dependent work** (A and B are independent, C needs A): start A and B, start `A.then(C)`, then `Promise.all` the three.
- **Fetches per item:** chain the second step inside each item's own promise, so one slow item does not delay the second step of the others.
- **Do not fetch in a child what the parent could have fetched.** Requests nested through components are the classic waterfall.
- **Prefetch** the next route or its data on hover and focus when navigation is likely.

## Loading boundaries

If the framework can stream, put a loading boundary around the part that waits for data, so the rest of the page shows at once.

```tsx
function Dashboard() {
  return (
    <>
      <TopNav />
      <Suspense fallback={<ChartPlaceholder />}>
        <RevenueChart />   {/* loads its own data */}
      </Suspense>
      <LegalFooter />
    </>
  );
}
```

Without a boundary, a component that waits holds back everything around it. Choose boundaries so the layout does not shift when content arrives: the fallback has the same size as the content.

## Bundle size

Initial JavaScript decides when the page becomes interactive. Measure before you change import styles.

- **Split by route and by feature.** Load a heavy editor, chart library or map only when it is shown, with dynamic `import()` inside the framework's lazy loading and a loading boundary.
- **Preload on intent.** Start the dynamic import on hover or focus of the control that opens the feature.
- **Barrel files.** A package or local `index` file that re-exports many modules can force the build, the dev server and cold starts to load all of them, especially for icon sets and large UI libraries. Whether the production bundle also grows depends on the bundler and on whether the package declares `sideEffects: false` (that flag lets a bundler skip whole modules it does not use). Measure the bundle. If it grows, import from the specific path or use the bundler's option that rewrites barrel imports, and check that deep imports keep their types.
- **Statically analysable paths.** `import(pathVariable)` or a file read with a computed path makes the bundler include everything that could match. Use a map of allowed modules (`{ settings: () => import("./settings") }`) or literal paths.
- **New dependencies.** Check the cost (a bundle analyser, the package's published size) first. Prefer a small module or a platform API. Ask before you add one.
- **Targets and polyfills.** Broad browser targets and wholesale polyfill imports add weight. Set the target to what the project supports.
- **Delivery.** Serve compressed assets. Do not ship inline source maps to production.
- **Duplicates.** The same library at two versions is shipped twice. Deduplicate.

## Third-party code

- Analytics, error tracking, chat widgets and tag managers should not block interaction. Load them after the page is interactive (after hydration or on idle), with `async` or `defer`.
- Each third-party script costs bytes, makes a privacy decision and adds a security risk. Ask before you add one, and prefer the project's own host or integrity checks.
- Do not copy an analytics endpoint from a snippet without telling the person.

## Client data fetching

- Do not hand-write a fetch in an effect for data that several components use. Use the data layer the repository already has: it deduplicates requests, caches, revalidates and handles errors.
- If there is none and the app is small, one shared hook with a cache is fine. Do not add a library without asking.
- Data that never changes (configuration, enumerations) does not need revalidation on focus.
- A mutation invalidates or updates the cached reads it affects.
- Keep `localStorage` small and versioned (see `ui-structure-and-states.md`).

## Server-side work (if the project renders on a server)

Applies to server rendering and server components in any framework. Skip it for a pure client app.

- **Authenticate and authorise every server action and API route** as a public endpoint. Being called from your own page proves nothing.
- **Deduplicate inside one request** with the framework's per-request memoisation, so a layout and a page do not fetch the same thing twice.
- **Cache across requests on purpose.** Pick the layer (in-process, shared, CDN). Put every input that changes the response into the key (tenant, locale, permissions). State how stale the data may be and choose one way to invalidate it. A key that leaves out the viewer can show one person's data to another. Do not cache what must be fresh.
- **Split components so independent fetches start together.**
- **Send fewer fields across the boundary.** Serialised props cost bytes and hydration time. Send fields, not whole records, and not the same data in two props.
- **Read static files once.** Fonts or logos read from disk go at module level, not per request.
- **No mutable module state tied to a request.** It leaks between requests.
- **Do slow side work after the response** (logging, analytics, cache warming) with the framework's after-response hook.

## Checklist

- [ ] Images have dimensions. The LCP image has high priority and is not lazy.
- [ ] No awaited calls in a row that could run together.
- [ ] Data needed in two places is fetched once, as high as it can be.
- [ ] Slow parts sit behind a boundary whose fallback matches their size.
- [ ] Heavy, rarely used features load on demand, with a loading state.
- [ ] No new barrel-file or large dependency import without a size check.
- [ ] Third-party scripts load after interaction and were approved.
- [ ] Server actions and routes authenticate. Cache keys include every input.
