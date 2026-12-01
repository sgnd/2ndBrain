# The performance loop: measure, find, fix, verify, guard

Read this when someone says a page is slow, a score dropped, or you are asked to improve loading or interaction speed. The rule: no optimisation without a measurement before and after. Guessing adds complexity and does not move the number.

## Contents

- The loop
- Metrics and thresholds
- Where to start
- Measuring
- Finding the cause
- Fixing
- Keep or revert
- The ledger
- Guarding against regression
- Budgets
- Backend notes
- Checklist

## The loop

1. **Measure** a baseline with real data.
2. **Find** the actual bottleneck, not an assumed one.
3. **Fix** that one thing.
4. **Verify** with the same measurement. Keep or revert.
5. **Guard** the metric so it cannot quietly get worse.

When a guard fires, go back to step 1 with a fresh baseline.

## Metrics and thresholds

These are the commonly published thresholds. They change rarely, but if the person gives you a way to read the current official definitions, check them and say so.

| Metric | Good | Needs improvement | Poor |
|---|---|---|---|
| LCP (largest contentful paint) | 2.5 s or less | up to 4.0 s | over 4.0 s |
| INP (interaction to next paint) | 200 ms or less | up to 500 ms | over 500 ms |
| CLS (cumulative layout shift) | 0.1 or less | up to 0.25 | over 0.25 |
| TTFB (time to first byte) | under 800 ms | up to 1.8 s | over 1.8 s |
| FCP (first contentful paint) | under 1.8 s | up to 3.0 s | over 3.0 s |
| TBT (total blocking time, lab only) | under 200 ms | up to 600 ms | over 600 ms |

Core Web Vitals are LCP, INP and CLS, judged on the 75th percentile of real users.

## Where to start

Let the symptom decide what to measure first.

```
What is slow?
- First page load
  - Large bundle?            -> measure bundle size; code split
  - Slow server response?    -> measure TTFB in the network waterfall
      - DNS long?            -> preconnect to known origins
      - TCP or TLS long?     -> HTTP/2 or 3, keep-alive, check edge deployment
      - Waiting on server?   -> profile the backend, queries, caching
  - Render-blocking files?   -> CSS and JS in head without defer, async, media
- Interaction feels sluggish
  - UI freezes on click?     -> main thread profile; tasks over 50 ms
  - Input lag?               -> re-renders; controlled input cost
  - Animation jank?          -> layout thrash, forced reflow
- Page after navigation
  - Data loading?            -> API timings; waterfalls
  - Client rendering?        -> component render time; per-item fetches
- Backend or API
  - One endpoint slow?       -> queries, indexes
  - All endpoints slow?      -> connection pool, memory, CPU
  - Intermittent?            -> lock contention, GC pauses, external dependencies
```

## Measuring

Use both kinds of measurement:

- **Lab (synthetic):** a browser performance trace or Lighthouse, in controlled conditions. Reproducible and good for finding causes and for CI. Throttle CPU and network to represent real devices. Your laptop is not your user's phone.
- **Field (real users):** real-user monitoring of the vitals, with attribution that says which element or interaction was the cause. Needed to prove a fix helped real people.

Use the browser tools the person already has (a DevTools performance panel, a trace, a Lighthouse run). If a tool is missing, installing it follows rule 4 of `SKILL.md`. Ask before you launch a browser against a site you do not own. If you cannot take a measurement, say which one is missing: do not invent a number.

A typical lab pass:

1. Load the page with a cold cache and record a trace with a reload.
2. Read LCP and its parts (server time, resource load, render delay), CLS and the elements that shifted, and the longest tasks.
3. List network requests: scripts, styles, document, fonts, images.
4. Take an accessibility snapshot for obvious gaps (names, contrast, focus).
5. If you have the code, detect the bundler and framework (a config file such as `vite.config.*`, `webpack.config.*`, `next.config.*`, `astro.config.*`, `svelte.config.*`, and the `package.json`).

## Finding the cause

| Symptom | Likely cause | Look at |
|---|---|---|
| Slow LCP | Large or late image, render-blocking CSS or JS, slow server | Network waterfall, image sizes, TTFB |
| High CLS | Images without dimensions, late-injected content, font swap | Layout shift attribution |
| Poor INP | Heavy JavaScript on the main thread, large DOM updates | Long tasks in the trace |
| Slow initial load | Large bundle, many requests, chains of requests | Bundle size, code splitting, request chains |
| Slow API | N+1 queries, missing indexes | Query log, query plan |
| Memory growth | Leaked references, unbounded caches | Heap snapshots |

In the network list, look for:

1. Render-blocking resources (JS and CSS in the head without `async`, `defer` or `media`).
2. Chains: resources found late because they depend on another file (CSS `@import`, fonts loaded by JS).
3. Missing preloads for critical fonts, hero image and key scripts.
4. Weak or missing caching headers (`Cache-Control`, `ETag`). Hashed asset names can be cached for a year.
5. Large uncompressed payloads.
6. An unused preconnect. If no request goes to that origin, remove the hint. If requests exist but start late, the hint may still help.

In the code, look for:

- Barrel files and big libraries imported whole (utility, date and icon libraries).
- Dead code that tree shaking cannot remove (modules with side effects).
- CSS shipped but unused (a CSS-in-JS runtime versus static extraction, a purge setting).
- Polyfills for browsers you do not support. A too broad `browserslist`.
- Minification and compression on, and no production source maps in the public bundle.

## Fixing

Fix the one thing you found. Common fixes:

**Frontend**

- Images: dimensions, `fetchpriority="high"` on the LCP image, modern formats, `srcset`/`sizes`, lazy loading below the fold (see `data-and-bundles.md`).
- Re-renders: hoist constants, stable references, memoise only what the profile shows (see `react-rendering.md`).
- Bundle: route-level code splitting, lazy load heavy features, trim dependencies (see `data-and-bundles.md`).
- Long tasks: break work into chunks, move it to a worker, or defer it.
- Layout shifts: reserve space, avoid injecting content above existing content.
- Fonts: preload the first-screen fonts, `font-display`, fewer weights.

**Backend (short; use `use-postgres` for databases)**

- N+1: fetch relations in the same query, not per row.
- Unbounded lists: paginate with a limit and a stable order.
- Slow query: read the plan (`EXPLAIN ANALYZE`) before adding an index, and re-read it after. An index that did not change the plan is a revert, and every index costs on every write.
- Pool exhaustion: when every endpoint slows at once and the database shows idle sessions, find what holds connections. Do not raise the pool size. One pool per process, sized so instances times max stays under the database limit.
- Caching: cache what is expensive and read much more often than written. Put every varying input in the key. State the staleness. One invalidation strategy. Protect hot keys from stampedes (serve stale while one request refreshes).

## Keep or revert

A fix is a hypothesis until you measure it again. Measure the same way as the baseline: same command, same conditions, same budget of time or samples. A cold-cache baseline against a warm-cache result measures the cache.

- Change one thing at a time. Three changes give one number and no attribution.
- Compare the difference with the run-to-run spread. A 3 percent gain inside plus or minus 5 percent noise is not a gain.

| Result against baseline | Action |
|---|---|
| Past the target, tests pass | Keep. Put the before and after numbers in the commit or PR text |
| Within noise | Revert |
| Worse | Revert |
| Better, but a test fails | Revert: a regression dressed as a win |

A neutral change is a revert. You will maintain the code forever and got nothing for it. Correctness gates the metric: an "optimisation" that wins by skipping work the product needs (a validation, a fresh read) is a regression.

## The ledger

Reverted work leaves no trace in version control, so the same dead idea gets tried again. Keep a short list in the PR text. Add a file such as `PERF.md` only if the person agrees:

| Idea | Baseline to result | Verdict | Why |
|---|---|---|---|
| Memoise the row component | INP 240 ms to 235 ms | reverted | Inside noise (plus or minus 15 ms). Rows were not the bottleneck |
| Virtualise the list | INP 240 ms to 90 ms | kept | Long tasks gone from the trace |
| Preconnect to the API origin | LCP 2.8 s to 2.8 s | reverted | Already same-origin |

Read it before you propose an experiment.

## Guarding against regression

Guard the metric users feel, with the same number that justified the fix.

- **Lab gate in CI:** a budget on a synthetic run. Repeat noisy runs or compare a median so normal variance does not make the gate flaky.
- **Field alert:** alert on a meaningful movement of the 75th percentile in real-user data. Use attribution data to find the cause. Treat any public rolling dataset as confirmation, not as an alert.

Wiring this into CI is a pipeline change: use `ship-releases`. Adding a tool follows rule 4 of `SKILL.md`.

## Budgets

Set budgets with the person. Numbers such as these are examples that most sites can meet, not rules:

```
JavaScript, initial load      under about 200 KB gzipped
CSS                           under about 50 KB gzipped
Image above the fold          under about 200 KB each
Fonts                         under about 100 KB total
API response, 95th percentile under about 200 ms
LCP on a mid-range phone on 4G         under about 2.5 s (an example; set it with the person)
```

Write the number and the reason together. A budget with no reason gets deleted by the next person who hits it. If the site fails a budget today, start from today's value and do not let it get worse (a ratchet), then lower it as you improve.

## Backend notes

Do not duplicate database advice here: `use-postgres` owns schema, queries, indexes and pools. Come back here for the measurement discipline.

## Checklist

- [ ] A baseline exists, with real numbers and how they were taken.
- [ ] The bottleneck was identified from data, and only that was changed.
- [ ] The result was re-measured the same way, and the gain exceeds the noise.
- [ ] Changes that did not beat the baseline were reverted, and the attempt is in the ledger.
- [ ] Tests still pass. No test was changed or skipped to get the win.
- [ ] The metric has a lab budget or a field alert (or the person was told it does not).
- [ ] Anything you could not measure is named.
