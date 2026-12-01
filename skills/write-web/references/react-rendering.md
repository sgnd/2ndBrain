# React rendering and re-render rules

Read this when a React screen feels slow to type into, re-renders too much, flickers on load, or when you review hooks and effects. Measure first (see `performance-loop.md`). These rules are habits that are safe to apply while you write, and fixes to try when a profile shows render cost.

This file is written from several public sources (see `SOURCES.md`). Check the project's React version before you use the notes marked "newer React".

## Contents

- Impact order
- Re-render rules
- State and effect rules
- Rendering rules
- Hydration and server rendering
- Small JavaScript habits
- Advanced hooks patterns
- Do not over-memoise

## Impact order

Spend effort in this order. Higher items usually move the numbers more.

1. Waterfalls: requests that wait for each other (see `data-and-bundles.md`).
2. Bundle size (see `data-and-bundles.md`).
3. Server work (see `data-and-bundles.md`).
4. Client data fetching and duplication.
5. Re-renders (this file).
6. Browser rendering cost (this file).
7. Hot-path JavaScript.
8. Advanced patterns.

## Re-render rules

- **Do not define a component inside another component.** A new function on every render is a new component type, so React unmounts and remounts it and loses its state and DOM. Pass props instead of closing over parent variables. This one has a high impact.
- **Do not subscribe to state you only read in a callback.** Reading `searchParams` or a store value in the body subscribes the component to every change. Read it inside the handler instead.
- **Subscribe to derived values.** A hook that returns a window width updates on every pixel. A hook that returns `isMobile` updates when the answer changes.
- **Derive during render, not in an effect.** If you can compute it from props or state, compute it. See `ui-structure-and-states.md`.
- **Use a function in `useState` for expensive initial values.** `useState(buildIndex(items))` runs `buildIndex` on every render. `useState(() => buildIndex(items))` runs it once.
- **Use functional updates** (`setItems(curr => [...curr, x])`) when the new value depends on the old one. They avoid stale closures and keep callbacks stable without listing state as a dependency.
- **Use primitive dependencies in effects and memos.** `[user.id]` re-runs less often than `[user]`.
- **Narrow memo dependencies.** Split a combined `useMemo` whose parts have different inputs.
- **Hoist constants and default objects.** An object or function created in render is a new reference each time, so a memoised child re-renders. A default parameter such as `onClick = () => {}` on a memoised component breaks the memo for the same reason. Use a module-level constant.
- **Do not memoise simple primitive results.** `useMemo(() => a && b, [a, b])` costs more than `a && b`.
- **Use `memo` to cut off work early.** Extract an expensive part into a memoised component so a parent can return before computing it (a loading state, an early return).
- **Put refs to use for fast, non-visual values** (mouse position, interval ids, last pointer). Updating a ref does not re-render.
- **Mark non-urgent updates as transitions** (`startTransition`) and defer heavy derived renders (`useDeferredValue`) so typing stays responsive. For loading flags prefer the transition's pending state to a hand-written one.
- **Keep event logic in handlers.** Do not model "submitted" as state and then react to it in an effect.

## State and effect rules

- Clean up every subscription and timer in the effect's return.
- Share a global listener (keydown, resize) across components through one subscription, not one listener per component.
- Make scroll, touch and wheel listeners passive when they do not call `preventDefault`. It removes scroll delay.
- Do not put a function created by an effect-event helper in a dependency array (newer React): its identity changes on purpose.
- To read the latest callback inside an effect without re-subscribing, store it in a ref (or use the effect-event helper where React provides one).
- Initialise app-wide, once-per-load work at module level or in the entry file. A component effect with `[]` runs again on every mount and twice in development strict mode.

## Rendering rules

- **Conditional rendering:** use a ternary (`count > 0 ? <Badge /> : null`) when the condition can be `0` or `NaN`. `count && <Badge />` renders the `0`.
- **Hoist static elements** that never change out of the component body.
- **Long lists:** apply `content-visibility: auto` with a `contain-intrinsic-size` to off-screen items, or virtualise the list. Always give list items stable keys, not the index.
- **Show and hide expensive components:** if toggling visibility should keep state and DOM, hide it instead of unmounting it (the framework's offscreen or activity component, if it has one in your version).
- **Animate transform and opacity,** not layout properties. Some browsers do not accelerate animations on SVG elements themselves: animate a wrapper element.
- **Resource hints:** `preconnect` to origins you will use, `preload` critical fonts and the LCP image. Do not preconnect to an origin you never request.
- **Scripts:** `defer` for scripts that need the DOM or each other, `async` for independent ones such as analytics. A script without either blocks parsing.
- **SVG:** reduce coordinate precision to one decimal for icons unless the viewbox is large.

## Hydration and server rendering

- Reading `localStorage` or cookies during the first render breaks server rendering and causes a mismatch. For a value such as a theme, use a tiny synchronous inline script that sets the attribute before hydration, so there is no flash and no mismatch.
- For values that legitimately differ on server and client (a locale-formatted date, a random id), mark the specific element so React does not warn. Do not suppress warnings broadly.
- Pass the client only the fields it needs. Large serialised props slow hydration.
- Do not keep request-specific mutable state in module scope on the server: it leaks between requests (see `edge-runtimes.md`).

## Small JavaScript habits

Only worth doing on hot paths (large lists, per-frame work, big inputs), and after measuring.

- Build a `Map` or `Set` for repeated lookups instead of `find` and `includes` in a loop.
- Combine several `filter` and `map` passes into one loop, or use `flatMap`.
- Return early. Check lengths before expensive comparisons.
- Use a loop for min and max instead of sorting.
- Use `toSorted()` and `toSpliced()` when you must not mutate the input.
- Hoist `RegExp` creation out of loops. Cache the result of a pure function in a module-level `Map` when the same inputs repeat.
- Read `localStorage` and cookies once and cache the value. Reading storage is synchronous.
- Batch DOM style changes through a class or one `cssText` write instead of many single writes interleaved with reads.
- Defer non-critical work to idle time (`requestIdleCallback` where available).

## Advanced hooks patterns

- The latest-value ref pattern keeps a stable subscription while the callback changes.
- Do not silence the dependency lint by deleting dependencies. If the effect needs the latest value without re-running, use the ref or effect-event pattern above.

## Do not over-memoise

`memo`, `useMemo` and `useCallback` everywhere is its own cost: more code, dependency bugs, and comparisons that cost as much as the render they skip. Use them where a profile shows the work is expensive, or where a stable reference is needed by a memoised child. If the project uses a compiler that memoises automatically, check its documentation before adding manual memoisation.
