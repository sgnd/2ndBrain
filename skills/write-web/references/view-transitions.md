# View transitions in the browser and in React

Adapted from vercel-labs/agent-skills `react-view-transitions` (MIT; changed by us). See `SOURCES.md` for the pin and where the license is declared. The order, the CSS, the names and the tables here are ours.

Read this when the person asks for page transitions, shared-element animation, animated enter and exit, list reordering or directional navigation animation. The browser has a native view transition mechanism, and React offers a component that drives it. Taste and timing values belong to `design-interface`; this file is the implementation method.

Check the React version and the target browsers before you start. The React component and the function that tags transition types may be experimental, behind an unstable export, or missing in the installed version. Read the installed package and the React documentation for that version before you write code, and say what you could not verify.

## Contents

- Before you start
- Decide what to animate
- The browser mechanism
- The React component
- Method for an existing app
- CSS recipes
- Patterns
- Timing
- Reduced motion
- Troubleshooting
- Checklist

## Before you start

1. **Version and support.** Find the React version and whether it exports the view transition component and the type-tagging function (they may be named differently or be experimental). If not, use the browser API directly or do not animate. Installing a pre-release React follows rule 4 of `SKILL.md`: the exact command with the pinned version is shown first, and runs when the person gave it with a pinned version or says yes to it.
2. **Browser support.** Browsers added the native API at different dates. Unsupported browsers must skip the animation: nothing may break or hide content. Check a compatibility table for the browsers the project supports.
3. **Framework.** If the app has a router or framework with its own transition support, read that framework's documentation for the integration. Do not assume one.
4. **Is it wanted?** See the next section.

## Decide what to animate

Add only the transitions the person asked for, or that the design names. When nothing is specified, propose one or two from the table and wait for a yes; do not add every row. Every transition must say something about space or continuity. If you cannot say what it means, leave it out.

| Situation | What the motion says | Use |
|---|---|---|
| Something appears or leaves (a panel, a toast) | "This is new" or "this is gone" | Enter and exit on that part |
| Content arrives after loading | "The data is here" | A short fade, or a small slide up |
| A list reorders or filters | "Same items, new order" | Move transitions keyed by item id |
| A thumbnail opens into its detail view | "Same thing, closer" | A shared element with one name on both sides |
| Going deeper or back in a hierarchy | "You moved in this direction" | A directional slide, typed by direction |
| Moving sideways (tab to tab) | There is no depth to show | A cross-fade or nothing |
| Background refresh, revalidation | Nothing: it must be silent | No transition |
| A sequence (previous and next photo) | Order | A slide whose direction follows the order |

## The browser mechanism

`document.startViewTransition(update)` captures the old state, runs `update` to change the DOM, captures the new state, and animates between the two with pseudo-elements you style:

- `::view-transition-old(name)`: the outgoing capture.
- `::view-transition-new(name)`: the incoming capture.
- `::view-transition-group(name)`: the box that moves and resizes.
- `::view-transition-image-pair(name)`: old and new together.

An element is captured as its own group when it has a `view-transition-name` (a string that is unique on the page at capture time). Everything else belongs to the root capture. `view-transition-name: none` is the default and isolates nothing.

Without a framework, call `startViewTransition` yourself after a feature check: `if (!document.startViewTransition) { update(); return; }`.

## The React component

Where React provides it, you wrap the parts that take part in a transition component. The animation starts when an update happens inside `startTransition`, with `useDeferredValue`, or at a Suspense boundary. React calls the browser API for you: do not call `startViewTransition` yourself. A plain state update outside a transition does not animate. Verify the exact names and triggers in the documentation for the installed version.

| Trigger | When it fires |
|---|---|
| enter | The component is first inserted during a transition |
| exit | The component is first removed during a transition |
| update | The DOM inside it changes, or its size or position changes because a sibling changed |
| share | A named component unmounts and another with the same name mounts in the same transition |

Each trigger prop accepts `"auto"` (the browser cross-fade), `"none"`, a class name for your CSS, or an object keyed by transition type with a required `default` key.

Rules that decide whether anything animates:

- **Placement.** The component must come before any DOM node in its subtree. A wrapper `div` placed between it and the changing content stops enter and exit.
- **`default="none"` is a choice.** Without it, every boundary cross-fades on every transition, including Suspense reveals and background updates. With it, a boundary animates only for the triggers you list, and it also turns off `update` and `share` unless you set them. A shared pair with no explicit `share` never morphs. Keyed list items that should move need `update` left on.
- **Transition types** tag a navigation so different parts animate differently:

```jsx
startTransition(() => {
  addTransitionType("go-deeper");
  router.push(`/recipes/${recipe.id}`);
});

<ViewTransition
  enter={{ "go-deeper": "to-left-in", "go-back": "to-right-in", default: "none" }}
  exit={{ "go-deeper": "to-left-out", "go-back": "to-right-out", default: "none" }}
  default="none"
>
  <RecipePage />
</ViewTransition>
```

Put the map in one small wrapper component so pages do not repeat it. Place the wrapper in each page, not in a layout: a layout stays mounted across navigations and never fires enter or exit.

- **Back and forward.** Whether browser back and forward carry transition types depends on the router and the React version. Where they do not, type-keyed animations fall back to `default`, and untyped shared-element morphs still apply. Check how the project's router handles it, and for typed animations prefer an explicit navigation call.
- **Suspense reveals** run in a transition with no type. Use plain string props for them, not a type map.

## Method for an existing app

1. **Audit.** List every link and programmatic navigation, every Suspense boundary and what its fallback shows, every page component, every element that stays across navigation (header, sidebar, player, sticky bar), every visual that appears on both a source and a target view (a thumbnail and its large version), and every control that exists in both a skeleton and the real content. Write a navigation map: route, destination, direction (deeper, back, sideways) and the pattern.
2. **Cut the map** to what the person asked for or the design names (see "Decide what to animate").
3. **Add the CSS recipes** you need, including the reduced-motion variants.
4. **Isolate persistent elements.** Give each a unique `view-transition-name` and stop it animating with the page. If it uses `backdrop-filter`, hide the old capture to avoid a flash. If a skeleton shows a control that also exists in the real content, give both the same name so it stays in place.
5. **Add directional page transitions** for hierarchical navigation, with types. Pair every enter with an exit.
6. **Add Suspense reveals:** a boundary-level fade or slide for content, and optionally a short exit on the fallback.
7. **Add shared elements:** the same unique name on source and target (`cover-${id}`), the same class on both sides, and `default="none"` on the list side so filtering does not cross-fade every item.
   - The target must be in the DOM when the transition runs. Behind a loading fallback, no pair forms.
   - Decide what the enter and exit look like on every path where no pair forms.
   - Do not use a fade-out exit on pages that have a shared element: the fade dissolves the source while it moves. Use a directional slide.
   - When list items contain a shared element, use two nested boundaries: the outer one keyed by item id for list identity, the inner one named for the cross-route pair. Missing a layer means that animation silently does not run.
8. **Walk every row of the map.** Does the boundary mount or stay mounted? Does a pair form, and if not, what happens? Does `default="none"` block something you wanted? Do persistent elements stay still? Do reveals and directional slides stay independent?

## CSS recipes

The numbers below are placeholders. Take durations and distances from the project's tokens or from `design-interface` (see "Timing"). Keep them as variables so the app has one set.

```css
:root {
  --vt-out: 120ms;
  --vt-in: 180ms;
  --vt-move: 250ms;
}

@keyframes vt-fade  { from { opacity: 0; } to { opacity: 1; } }
@keyframes vt-shift { from { translate: var(--vt-shift) 0; } to { translate: 0 0; } }

/* plain fade (the class names are whatever the ViewTransition props reference) */
::view-transition-old(.fade-away) { animation: var(--vt-out) ease-in both vt-fade reverse; }
::view-transition-new(.fade-up)   { animation: var(--vt-in) ease-out var(--vt-out) both vt-fade; }

/* going deeper: the old page leaves to the left, the new one arrives from the right */
::view-transition-old(.to-left-out) {
  --vt-shift: -8px;
  animation: var(--vt-out) ease-in both vt-fade reverse,
             var(--vt-move) ease-in-out both vt-shift reverse;
}
::view-transition-new(.to-left-in) {
  --vt-shift: 8px;
  animation: var(--vt-in) ease-out var(--vt-out) both vt-fade,
             var(--vt-move) ease-in-out both vt-shift;
}
/* going back: copy both rules and flip the sign of --vt-shift (classes to-right-out, to-right-in) */

/* shared element */
::view-transition-group(.same-thing) { animation-duration: var(--vt-move); }
```

Keep ordinary cross-fades to opacity. Add blur only to one specific morph where softness helps.

Other recipes you may need:

- **Persistent element:** `::view-transition-group(site-nav) { animation: none; z-index: 100; }`. For an element with `backdrop-filter`, also hide its old capture and keep the new one from animating.
- **Floating elements** (popovers, menus, tooltips): give each a unique name and the same "no animation, high stacking" rule, or the root capture holds them and they flicker when a background transition ends. Name a portal wrapper you own, because libraries often unmount their own containers.
- **Live root:** the root cross-fade freezes unnamed content behind a stale capture, so hover and active styles stop updating. You can hide the old root capture and stop the new one animating so unnamed content stays live. The cost: unnamed content then swaps instantly, so regions that must fade need their own boundary.
- **Pointer events:** the transition overlay can catch clicks while it animates. Setting `pointer-events: none` on the overlay lets clicks reach live content, but named participants are skipped by hit testing during the transition, so avoid naming interactive elements unless you must.
- **Moving indicator** (a tab underline, a segmented control pill): one shared name that moves between positions. Slide the group and disable the old and new captures so a solid bar slides instead of cross-fading.

## Patterns

- **A panel entering and leaving:** `<ViewTransition enter="fade-up" exit="fade-away">` around the conditionally rendered part. Render the boundary itself conditionally.
- **List reorder:** one boundary per item with a stable `key`, the update inside a transition, and no wrapper element between the list and the boundary.
- **Content below a changing list:** wrap it in a bare boundary so it glides instead of jumping.
- **Cross-fade without remount:** leave out `key`, so the change counts as an update. Use `key` only when identity changes and state should reset. A `key` on a Suspense boundary remounts it and refetches.
- **Loading to content:** a bare boundary around the Suspense gives a cross-fade. For a directional reveal, put an exit on the fallback and an enter on the content.
- **A control in both the fallback and the content** flickers on reveal. Render it outside the boundary.
- **Search that filters a grid:** use the deferred-value hook so typing stays fast, with the boundary on the items.
- **Expand and collapse:** run the state change inside a transition.
- **Callbacks:** the component offers events for enter, exit, update and share if you drive your own animation. Return a cleanup function.
- **Exclude an element** from the animated capture by giving it its own name and `default="none"` or the CSS above.

## Timing

Take values from `design-interface` (`references/motion.md`): UI animations stay under about 300 ms apart from modals, drawers, sheets and toasts, and exits are shorter than enters. Route changes and shared-element morphs are not on that list of exceptions, so the placeholders above stay under it. If the design asks for a longer morph, treat that as a decision to record with the person, not a default.

| Interaction | Start from |
|---|---|
| Direct toggle (expand, collapse) | Short: the shortest value in the project's tokens |
| Route slide | A short exit, a slightly longer enter |
| Content reveal after loading | Short, one fade |
| Shared element morph | The longest of the set, still under about 300 ms unless the design says otherwise |

Shorter is better for things people do often. Updates that arrive during an animation are batched, so A to B to C to D can animate as B to D.

## Reduced motion

Provide a gentler variant for each transition, with the same timing and opacity only, and keep the global rule below only as a last resort (see `design-interface` motion and `check-accessibility` motion-and-zoom: a global kill removes feedback that helps people).

```css
@media (prefers-reduced-motion: reduce) {
  ::view-transition-old(.to-left-out),
  ::view-transition-old(.to-right-out) { animation: var(--vt-out) ease-in both vt-fade reverse; }
  ::view-transition-new(.to-left-in),
  ::view-transition-new(.to-right-in)  { animation: var(--vt-in) ease-out var(--vt-out) both vt-fade; }
  ::view-transition-group(.same-thing) { animation-duration: 1ms; }  /* the element appears in place */
}
```

Last resort, only if no per-transition variant is possible:

```css
@media (prefers-reduced-motion: reduce) {
  ::view-transition-group(*), ::view-transition-old(*), ::view-transition-new(*) {
    animation-duration: 1ms;
    animation-delay: 0s;
  }
}
```

Motion never carries meaning that is not also available without it. Focus management and screen-reader announcements do not wait for the animation.

## Troubleshooting

Most common first.

| Symptom | Likely cause and fix |
|---|---|
| Nothing animates | The component is not before any DOM node, or the update is not inside a transition. A `view-transition-name` alone only isolates an element; it does not start a React transition |
| Unrelated content cross-fades | A bare boundary fades on every trigger. Set `default="none"` and list the triggers |
| Error about two elements with the same name | Names must be unique when the capture is taken. Put ids in names. If one component appears twice at once, move the name to its consumer or make it conditional |
| A shared element does not morph | `share` resolved to none: `default="none"` with no `share` prop, or a type-keyed `share` where the navigation never added the type, or the target was not in the DOM yet |
| The page fade fights the morph | Remove the fade exit and use a directional slide |
| Only updates animate, never enter or exit | Without a Suspense boundary a swap counts as an update. Render the boundary conditionally or wrap the content in Suspense |
| Enter plays though the fallback never showed | The content boundary became the outermost entering part. Add a host element directly outside the Suspense boundary |
| The section below a list jumps | It sits outside an active boundary, has `default="none"` (which disables update), or is not an immediate sibling |
| Back button skips the slide | Traversals may carry no types in this router. Use an explicit navigation call for typed animations |
| Forced synchronous update skips animation | Use `startTransition` instead of flushing synchronously |
| A layout boundary stops page boundaries animating | A nested boundary skips its own enter and exit when it mounts or unmounts with a parent. Keep route boundaries in pages |
| Reorder does not animate with optimistic state | Optimistic values resolve before the capture. Use committed state for the order |
| A popover closes when clicked during a transition | Named participants are skipped by hit testing. Portal the popover |
| An open popover flickers when a background transition ends | It is in the root capture. Give it a real name and isolation |
| Scrolling stalls during a long transition | The overlay does not scroll. Keep durations short |
| Border radius is lost | Put the radius on the captured element itself |
| Hash links jump | Navigate without the hash, then scroll in code |

## Checklist

- [ ] React version and browser support were checked. Unsupported browsers skip the animation cleanly.
- [ ] Only the transitions the person asked for or the design names were added. Each has a reason.
- [ ] `default="none"` is set where background updates must stay silent.
- [ ] Directional boundaries are in pages, not layouts. Each enter has an exit.
- [ ] Names are unique. Persistent and floating elements are isolated.
- [ ] Each transition has a gentler reduced-motion variant.
- [ ] Every row of the navigation map was tried, in a browser if you could run one.
