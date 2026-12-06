---
name: write-web
description: "Use when writing, changing or reviewing web UI code: components and their composition, state placement, rendering and data loading, bundle size, performance work, view transitions, and code that runs on an edge runtime."
---

# Write web UI

Web UI code goes wrong in a small number of ways: a component whose API grew a flag for every case, state kept in the wrong place, requests that wait for each other, a bundle nobody measured, a screen with only a happy path, and "performance work" that never measured anything. This skill is the method for avoiding them. It is framework-aware but not framework-bound: general rules first, then React, then a short section for code that runs on an edge runtime.

## When to read this

- You build or change a component, page, layout or form.
- A page loads slowly, interactions lag, or a score dropped.
- You review a UI change, or a refactor of component APIs.
- You add data fetching, a dependency, or a third-party script.
- You add page or element transitions.
- The code runs in an edge or isolate runtime.

## Follow the repository first

Library and tool names in this skill are examples, never requirements. Before you apply any rule:

1. **Detect the stack and versions** from the dependency file and lockfile, and say what you found. The version decides which patterns are right (see `references/ground-and-guard.md`).
2. **Read two or three neighbouring components.** Match their file layout, naming, styling method (CSS modules, utility classes, a design-system package), state approach and test layout. Do not add a second pattern next to an existing one.
3. **Use the project's design system and tokens.** Do not invent spacing, colour or radius values.
4. **Add a dependency, a store or a data library only with a reason.** Say why it is needed and what it costs in bytes. A request that names a package is the yes to adding it. Show the exact command with the pinned version (an exact version, not a range) and what changes in the manifest and the lockfile. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command the person gave without a pinned version is shown again with the version pinned and waits for a yes. An install can run the package's own scripts on the person's machine, so the command is shown before it runs; say in the one line which version range the manifest will get (or use the exact-version flag) and whether the install scripts will run. A third-party script on the page needs the person's yes as well, for what it costs in bytes, privacy and security.
5. **Use the project's own commands** (type-check, lint, unit and browser tests) and read their output. A toolchain that is missing follows rule 4: show the exact install command with a pinned version. If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.
6. **Check version-specific APIs** against the installed package and its documentation. Mark anything you could not verify as unverified.

## Method

1. **Understand the screen's job.** Who uses it, what is the main action, what states exist (loading, empty, error, partial, success, no access). Write them down before you code. See `references/ui-structure-and-states.md`.
2. **Place state.** Local first, then the nearest parent, then context, the URL, the data layer, and a store last. See the table in `references/ui-structure-and-states.md`.
3. **Design the component API.** Prefer composition (parts and children) to configuration (flags and render props). Name variants. See `references/react-composition.md`.
4. **Plan the data.** What does the first render need? Start independent requests together, at the highest point that needs them, with a loading boundary around the slow part. See `references/data-and-bundles.md`.
5. **Write it with the system.** Use the project's components and tokens, semantic elements (button, link, label, heading), and keyboard-reachable controls. Visual choices belong to `design-interface`; accessibility checks to `check-accessibility`.
6. **Keep rendering cheap.** Derive instead of syncing, handlers instead of state-plus-effect, stable keys, no components defined inside components. See `references/react-rendering.md`.
7. **Measure before you optimise.** If the task is performance, follow `references/performance-loop.md`: baseline, one fix, the same measurement, keep or revert, guard.
8. **Add motion only if it says something.** See `references/view-transitions.md`.
9. **Verify.** Run what the project has. Look at the result at a narrow and a wide width. Tab through it. Say what you could not run.

## Impact order for performance work

Spend effort where it pays. Higher is usually bigger.

| Order | Area | Typical cause | Where |
|---|---|---|---|
| 1 | Request waterfalls | `await` in a row, child fetches after parent render | `data-and-bundles.md` |
| 2 | Bundle size | Heavy features loaded eagerly, barrel imports, big dependencies | `data-and-bundles.md` |
| 3 | Server work | Duplicate fetches, large serialised props, uncached work | `data-and-bundles.md` |
| 4 | Client fetching | Many copies of the same request, no cache | `data-and-bundles.md` |
| 5 | Re-renders | Components defined in components, unstable references, effects that sync state | `react-rendering.md` |
| 6 | Browser rendering | Layout shift, long lists, render-blocking scripts | `react-rendering.md`, `performance-loop.md` |
| 7 | Hot-path JavaScript | Repeated lookups, repeated passes | `react-rendering.md` |

Core Web Vitals "good" thresholds: LCP 2.5 s or less, INP 200 ms or less, CLS 0.1 or less (at the 75th percentile of real users). All measured numbers and the full loop are in `references/performance-loop.md`.

## General rules (any framework)

| Area | Rule |
|---|---|
| Structure | One concern per component. Over about 200 lines, split. Colocate the component, its test and its styles |
| Props | Few and typed. Pass what the component reads |
| API shape | A flag that changes structure becomes a separate component or a child part |
| State | Derive what you can compute. Do not copy server data into local state to read it |
| Effects | For syncing with the outside world only. Clean up what you start. List real dependencies |
| Events | User action logic runs in the handler for that action |
| Lists | Stable keys from the data, never the index for lists that change. Thousands of rows: filter and page on the server (`references/data-and-bundles.md`), then `content-visibility`, then a virtualisation library (`references/react-rendering.md`, "Long lists") |
| Forms | Visible label for every input, server validation, errors in text next to the field, input kept after an error |
| Elements | Button for actions, link for navigation, label for inputs. No click handler on a `div` |
| Images | Width and height set, LCP image high priority and not lazy, others lazy, right size and format |
| Fonts | Preload the one or two the first screen needs, `font-display`, few weights |
| Scripts | `defer` or `async`. Third-party scripts after interaction, and only if approved |
| Layout | Mobile first. Relative units. No fixed pixel heights on text. Reflow, do not hide features |
| Storage | `localStorage` only for per-person conveniences, in try and catch, with a versioned key and no tokens |
| Errors | Each fetch has an error state and a retry. Nothing swallows an error |
| Motion | Respect reduced motion. Animate transform and opacity |

## React

| Topic | Rule | Detail |
|---|---|---|
| Component APIs | Compound parts and children over boolean flags and render props; explicit variants | `references/react-composition.md` |
| Shared state | Lift into a provider; UI reads a context interface (state, actions, meta); only the provider knows the store | `references/react-composition.md` |
| Re-renders | Never define a component inside a component; derive during render; functional updates; primitive dependencies; hoist constants | `references/react-rendering.md` |
| Memoisation | Only where a profile shows cost. Not everywhere | `references/react-rendering.md` |
| Conditional output | Ternary when the condition can be `0` or `NaN` | `references/react-rendering.md` |
| Hydration | No storage reads in the first render; inline script for values like theme | `references/react-rendering.md` |
| Newer features | Check the React version first: `ref` as a prop, `use`, the view transition component, effect-event helpers | `references/react-composition.md`, `references/view-transitions.md` |

If the project uses another framework, the same ideas apply: separate data from markup, put state in the narrowest place, keep identity stable in lists, load heavy code on demand. Use that framework's own documentation for its API names.

## Edge and isolate runtimes

Short list. The full list and examples are in `references/edge-runtimes.md`.

- Stream large bodies. Do not buffer unbounded data.
- No request data in module-level variables.
- No floating promises. Background work goes through the platform's keep-alive hook, called as a method.
- Use platform bindings and internal service calls, not public APIs or public URLs.
- Long work goes to a queue or workflow. Make consumers idempotent.
- Secrets come from the secret store. Random values come from the crypto API. Compare secrets in constant time.
- Generate environment types from the configuration. No `any` on bindings.
- No local files, child processes, raw sockets, `eval`, or large data sets held in memory. The table "What is not allowed or not safe" in the reference has the full list and the alternatives.
- Check limits and flags against the installed versions, not memory.

## Worked example: one component, six findings

```tsx
function Results({ query }) {
  const [items, setItems] = useState([]);
  const [count, setCount] = useState(0);

  useEffect(() => {
    fetch(`/api/search?q=${query}`).then(r => r.json()).then(setItems);
  }, []);
  useEffect(() => { setCount(items.length); }, [items]);

  const Row = ({ item }) => <li onClick={() => open(item.id)}>{item.name}</li>;

  return (
    <div>
      {count && <p>{count} results</p>}
      <ul>{items.map((item, i) => <Row key={i} item={item} />)}</ul>
    </div>
  );
}
```

| # | Finding | Rule |
|---|---|---|
| 1 | The effect depends on `query` but lists `[]`: results go stale. No error, loading or empty state. No cancellation of old requests | Real dependencies; the five states; use the project's data layer |
| 2 | `count` is stored and synced with an effect | Derive it: `items.length` |
| 3 | `Row` is defined inside `Results`: it remounts on every render | Never define components inside components |
| 4 | `key={i}` on a list that changes | Stable key from the data |
| 5 | `count && <p>` renders `0` when there are no results | Ternary |
| 6 | `li` with a click handler: not focusable, no keyboard | A button or link inside the `li` |

## Checks before saying done

- [ ] Stack and versions were read, not assumed. No new dependency unless the person named it and the exact install command was shown first.
- [ ] Loading, empty, error, partial and no-access states exist where they apply.
- [ ] State lives in the narrowest place. Nothing is derived by an effect.
- [ ] Component APIs use parts and variants, not stacked flags.
- [ ] No component is defined inside another. List keys are stable.
- [ ] Requests that can run together do. Heavy features load on demand.
- [ ] Every interactive thing is a real button, link or input, reachable by keyboard, with a name.
- [ ] Works at a narrow width and a wide width and with text zoomed. No fixed pixel values off the design system.
- [ ] Any performance claim has a before and an after, taken the same way, with a gain bigger than the noise. Changes that did not help were reverted.
- [ ] No test, threshold or lint rule was weakened to get a pass.
- [ ] Motion has a reason and respects reduced motion.
- [ ] Anything you could not run or could not verify is named in your report.

## What this skill does not cover

| Topic | Where it lives |
|---|---|
| Visual design: colour, type scale, spacing values, motion taste, layout composition | `design-interface` |
| Accessibility audit and the full checklist (screen readers, contrast, keyboard, WCAG) | `check-accessibility` |
| Module boundaries, state architecture across a whole product, API design | `design-system-of-code` |
| Test-first process, what a test is worth, mutation checks | `test-code` |
| Finding the root cause of a bug | `fix-bugs` |
| Security while writing (input, auth, cookies, headers, dependencies) | `secure-code` |
| Database schema, queries, indexes, connection pools | `use-postgres` |
| Writing a CI performance gate, release steps | `ship-releases` |
| Page copy, conversion, search optimisation | `grow-product` |
| Reviewing a diff | `review-code` |

When this skill and `check-accessibility` disagree on accessibility, the stricter rule stands. When it disagrees with `design-interface` about a visual value, the project's design system decides. The library `README.md` ("Which skill wins when two overlap") holds the full rules.

## Reference files

| File | Read it when |
|---|---|
| `references/ui-structure-and-states.md` | You add a component or page, place state, or check for missing states and responsive behaviour |
| `references/react-composition.md` | You design a component API or refactor flags and render props |
| `references/react-rendering.md` | You review hooks and effects, fix re-renders, or touch hydration |
| `references/data-and-bundles.md` | You add fetching, a dependency, a heavy feature, a third-party script, or a large table |
| `references/performance-loop.md` | Someone reports slowness, or you are asked to improve a score |
| `references/view-transitions.md` | You add page or element transitions |
| `references/edge-runtimes.md` | The code runs on an edge or isolate runtime |
| `references/ground-and-guard.md` | You write against a versioned API, or a change touches a quality check |
| `SOURCES.md` | Where each part came from, and under which license |
