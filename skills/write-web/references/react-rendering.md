# React rendering and re-render rules

Adapted from vercel-labs/agent-skills `react-best-practices` (MIT; changed by us). See `SOURCES.md` for the pin and where the license is declared. The order, wording and examples here are ours.

Read this when a React screen is slow to type into, re-renders too much, flickers on load, or when you review hooks and effects. Measure first (see `performance-loop.md`). The rules in the first two sections are safe habits while you write. The rest are fixes to try when a profile shows render cost. Check the project's React version before you use the notes marked "newer React".

## Contents

- Symptom to first thing to check
- Rules that prevent bugs
- Rules that cut re-render work
- Effects and subscriptions
- Browser rendering cost
- Long lists
- Hydration and server rendering
- Small JavaScript habits
- Do not over-memoise

## Symptom to first thing to check

| Symptom | Check first |
|---|---|
| A field loses focus or state when the parent updates | A component defined inside another component |
| Typing lags in a form or search box | Work done on every keystroke in a parent; slow derived lists; no transition |
| A child re-renders though its props look the same | A new object, array or function created in render and passed down |
| A `0` or `NaN` appears on screen | `value && <Thing />` with a number |
| Theme or locale flashes on load | A storage read during the first render |
| Long list scrolls badly | Missing stable keys, no virtualisation or `content-visibility` (see "Long lists" below) |
| Effect runs too often or too rarely | Dependencies that are objects, or silenced with a lint override |

## Rules that prevent bugs

- **Never define a component inside another component.** Each render creates a new function, so React sees a new component type, unmounts the old one and loses its state and DOM. Move it out and pass props.
- **Render `0` and `NaN` on purpose.** Use `items.length > 0 ? <Badge /> : null`, not `items.length && <Badge />`, which renders `0`.
- **Keys come from the data**, never from the index of a list that can change.
- **Compute from props and state during render** instead of copying them into more state with an effect. See `ui-structure-and-states.md`.
- **Keep action logic in the handler for that action.** Do not store "submitted" as state and react to it in an effect.
- **Do not silence the dependency lint by deleting dependencies.** If an effect needs the latest value without re-running, use a ref that holds the latest callback, or the effect-event helper where your React version provides one (newer React). Do not put that helper's function in a dependency array: its identity changes on purpose.

## Rules that cut re-render work

Order: stop work from starting, then make it cheaper, then make it lower priority.

1. **Do not subscribe to what you only read in a handler.** Reading a store value or the URL query in the body re-renders on every change. Read it inside the handler.
2. **Subscribe to the answer, not the input.** A hook that returns the window width updates on every pixel. A hook that returns `isNarrow` updates only when the answer flips.
3. **Pass stable references to memoised children.** An object, array or function written inline in render is new each time. A default parameter such as `onSelect = () => {}` on a memoised component breaks the memo for the same reason: use a module-level `noop`.
4. **Use primitive dependencies.** `[order.id]` re-runs less often than `[order]`. Split a combined `useMemo` whose parts depend on different inputs.
5. **Initialise expensive state lazily.** `useState(parseCatalog(raw))` parses on every render. `useState(() => parseCatalog(raw))` parses once.
6. **Use a functional update when the new value depends on the old one:** `setLines(prev => [...prev, line])`. It avoids stale closures and lets a callback stay stable.
7. **Hold fast, non-visual values in a ref** (pointer position, timer id). Updating a ref does not render.
8. **Cut off work early.** Move an expensive part into a memoised component so a parent that returns early (loading, error) never computes it.
9. **Mark non-urgent updates as transitions** (`startTransition`) and defer heavy derived renders (`useDeferredValue`) so typing stays responsive. For a loading flag prefer the transition's pending state to a hand-written one.
10. **Do not memoise cheap results.** `useMemo(() => paid && shipped, [paid, shipped])` costs more than the expression.

## Effects and subscriptions

- Clean up every subscription and timer in the effect's return.
- Share one global listener (keydown, resize) across components instead of one per component.
- Mark scroll, touch and wheel listeners passive when they never call `preventDefault`.
- Run once-per-load setup at module level or in the entry file. An effect with `[]` runs on every mount, and twice in development strict mode.

## Browser rendering cost

- **Long lists:** see the next section.
- **Hoist static elements** that never change out of the component body.
- **Keep state when hiding:** if toggling visibility should keep state and DOM, hide the component instead of unmounting it (the framework's offscreen or activity component, if your version has one).
- **Animate transform and opacity**, not layout properties. Some browsers do not accelerate animations on SVG elements themselves: animate a wrapper.
- **Resource hints:** `preconnect` to origins you will use, `preload` critical fonts and the LCP image. Never preconnect to an origin you do not request.
- **Scripts:** `defer` for scripts that need the DOM or each other, `async` for independent ones. A script with neither blocks parsing.
- **SVG:** round path coordinates to the fewest decimals that do not change the shape at the largest size you draw it.

## Long lists

Take these steps in order and stop when the list is fast enough. Measure after each step (see `performance-loop.md`).

1. **Show fewer rows.** Page the data, or filter on the server (`data-and-bundles.md`, "Large tables"). This is the cheapest and keeps the page accessible.
2. **Let the browser skip off-screen rows.** `content-visibility: auto` with `contain-intrinsic-size` on each row. No dependency, find-in-page and keyboard navigation still work. Try this before any virtualisation.
3. **Virtualise with the project's library.** If the repository already has a virtualisation library, use it. If it has none, say what it costs in bytes. Adding one follows rule 4 of `SKILL.md`.
4. **Hand-build the window only in the narrow case:** one column, every row the same fixed height, a vertical scroll, and no library allowed or worth its size. Compute the first and last visible index from the scroll position, add a few rows of overscan, render those rows inside a container whose height is rows times row height, and place them with a transform.

Do not hand-build when rows have variable heights, a grid, sticky groups, drag and drop, or a table with keyboard cell navigation. Those cases need a maintained library.

A virtualised list gives up things the browser did for free. Put them back: set the total count and each row's position for screen readers (`aria-rowcount` and `aria-rowindex` for a grid or table, `aria-setsize` and `aria-posinset` for a list), keep keyboard focus on a row that stays in the DOM while it is focused, restore the scroll position when the person returns, and say in the report that find-in-page only sees the rendered rows.

## Hydration and server rendering

- Reading `localStorage` or cookies during the first render breaks server rendering and causes a mismatch. For a value such as a theme, set the attribute with a tiny synchronous inline script before hydration.
- For values that legitimately differ on server and client (a locale-formatted date, a random id), mark that one element so React does not warn. Do not suppress warnings broadly.
- Send the client only the fields it uses. Large serialised props slow hydration.
- Keep request-specific mutable state out of module scope on the server: it leaks between requests (see `edge-runtimes.md`).

## Small JavaScript habits

Worth doing only on hot paths (large lists, per-frame work, big inputs), and after measuring.

- Build a `Map` or `Set` once for repeated lookups instead of `find` or `includes` in a loop.
- Merge several `filter` and `map` passes into one loop or a `flatMap`.
- Return early. Compare lengths before comparing contents.
- Use one loop for min and max instead of sorting.
- Use `toSorted()` and `toSpliced()` when the input must not change. They are recent (ES2023): check the project's browser targets.
- Create a `RegExp` once outside the loop. Cache a pure function's result in a module-level `Map` when inputs repeat.
- Read `localStorage` and cookies once and keep the value: reads are synchronous.
- Batch DOM style writes through a class or one `cssText` write, not many writes mixed with reads.
- Move non-critical work to idle time (`requestIdleCallback` where available).

## Do not over-memoise

`memo`, `useMemo` and `useCallback` everywhere is its own cost: more code, dependency bugs, and comparisons that cost as much as the render they skip. Use them where a profile shows the work is expensive, or where a memoised child needs a stable reference. If the project uses a compiler that memoises automatically, read its documentation before adding manual memoisation.
