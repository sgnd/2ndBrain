# View transitions in the browser and in React

Read this when the person asks for page transitions, shared-element animation, animated enter and exit, list reordering, or directional navigation animation. The browser has a native view transition mechanism, and React offers a component that drives it. Motion style and taste belong to `design-interface`. This file is the implementation method.

This file is written in our own words and informed by a public React view transitions guide (see `SOURCES.md`). Check the React version and the target browsers before you start: the React component is new, and in some versions it is experimental or missing.

## Contents

- Before you start
- When to animate
- How it works (browser)
- How it works (React)
- Method for an existing app
- CSS recipes
- Patterns
- Timing
- Accessibility
- Troubleshooting
- Checklist

## Before you start

1. **Version and support.** Check which React version the project has and whether it includes the view transition component and the function that tags transition types. If it does not, either use the browser API directly or do not animate. Do not install a pre-release build of React without asking.
2. **Browser support.** The native API is supported by current evergreen browsers at different dates. Unsupported browsers must simply skip the animation: nothing may break or hide content. Check a compatibility table for the browsers the project supports.
3. **Framework.** If the app uses a framework with its own router and its own transition support, read that framework's documentation for the integration (links with transition types, App Router behaviour). Do not assume a specific framework.
4. **Is it wanted?** Only add motion that explains something (see next section).

## When to animate

Every transition must say something about space or continuity. If you cannot say what it means, leave it out.

| Priority | Pattern | What it says |
|---|---|---|
| 1 | Shared element (same thing moves from one view to another) | "Same thing, going deeper" |
| 2 | Content reveal after loading | "The data has arrived" |
| 3 | List identity (items move when the list changes) | "Same items, new order" |
| 4 | Enter and exit of a part | "Something appeared or went away" |
| 5 | Route change at page level | "You are somewhere new" |

Implement all the patterns that fit the app, in this order. Skip a pattern only if the app has no use for it.

| Context | Animation |
|---|---|
| Moving deeper (list to detail) | Directional slide, forward on the way in, back on the way out |
| Moving sideways (tab to tab) | A cross-fade, or nothing. There is no depth to show |
| Content arrives after loading | A short fade or small upward slide |
| Background refresh or revalidation | Nothing. It must be silent |
| Ordered sequences (previous, next photo) | A slide whose direction matches the order |

## How it works (browser)

`document.startViewTransition(update)` takes a snapshot of the old state, runs `update` to change the DOM, takes a snapshot of the new state, and animates between them with pseudo-elements you style:

- `::view-transition-old(name)`: the outgoing snapshot.
- `::view-transition-new(name)`: the incoming snapshot.
- `::view-transition-group(name)`: the container that moves and resizes.
- `::view-transition-image-pair(name)`: old and new together.

An element takes part as its own group when it has a `view-transition-name` (a unique string). Everything else belongs to the root snapshot. Names must be unique on the page at the time of the snapshot. `view-transition-name: none` is the default: it does not isolate anything.

Without a framework you call `startViewTransition` yourself and feature-detect it first (`if (!document.startViewTransition) { update(); return; }`).

## How it works (React)

Where React provides it, you declare which parts take part with a `<ViewTransition>` component and trigger it by an update inside `startTransition`, `useDeferredValue`, or a Suspense boundary. React calls the browser API for you: do not call `startViewTransition` yourself. A plain state update outside a transition does not animate.

| Trigger | When it fires |
|---|---|
| enter | The component is first inserted during a transition |
| exit | The component is first removed during a transition |
| update | The DOM inside it changes, or its size or position changes because a sibling changed |
| share | One named component unmounts and another with the same name mounts in the same transition |

Props take `"auto"` (browser default cross-fade), `"none"` (off), a class name (your CSS), or an object keyed by transition type with a required `default` key.

**Placement rule:** the component must come before any DOM node in its subtree. A wrapper `div` outside it suppresses enter and exit.

**Use `default="none"` deliberately.** Without it every boundary cross-fades on every transition: on Suspense reveals, deferred updates and background refreshes. With it, each boundary animates only for the triggers you list. But it also turns off `update` and `share` unless you set them, so a shared pair with no explicit `share` prop never morphs, and keyed list items that should move need `update` left on.

**Transition types** tag a navigation so different components animate differently:

```jsx
startTransition(() => {
  addTransitionType("nav-forward");
  navigate("/detail/1");
});

<ViewTransition
  enter={{ "nav-forward": "slide-from-right", "nav-back": "slide-from-left", default: "none" }}
  exit={{ "nav-forward": "slide-to-left", "nav-back": "slide-to-right", default: "none" }}
  default="none"
>
  <Page />
</ViewTransition>
```

Put this in a small reusable wrapper so pages do not repeat the map. Place it in each page component, not in a layout: a layout persists across navigations and never fires enter or exit.

Browser back and forward, and `history.back()`, carry no transition types, so type-keyed animations fall back to `default`. Untyped shared-element morphs still apply. For typed animations use a forward navigation call.

Suspense reveals happen in a separate transition with no type. Use plain string props for them, not a type map.

## Method for an existing app

Follow the steps in order.

1. **Audit.** Find every link and every programmatic navigation; every Suspense boundary and what its fallback shows; every page component; elements that stay on screen across navigation (header, sidebar, player, sticky bars); visual elements shown on both a source and a target view (a thumbnail and its large version); and controls that appear in both a skeleton and the real content. Write a navigation map: route, destination, direction (forward, back, sideways), and the pattern to use.
2. **Add the CSS recipes** you need (below). Always include reduced motion.
3. **Isolate persistent elements.** Give each a real, unique `view-transition-name`, and CSS that stops it animating with page content. If it uses `backdrop-filter`, hide the old snapshot to avoid a flash. If a skeleton shows a control that also exists in the real content, give both the same name so it stays in place.
4. **Add directional page transitions** for hierarchical navigation, using types, as above. Always pair enter with exit.
5. **Add Suspense reveals:** a boundary-level fade or slide for the content, and a short exit on the fallback if wanted.
6. **Add shared element transitions:** the same unique name on source and target (`photo-${id}`), a morph class on both sides, and `default="none"` on the list side so filtering does not cross-fade every item.
   - The target must be in the DOM at the moment of the transition. If it sits behind a loading fallback, no pair forms.
   - Think about every path where no pair forms and make sure the enter and exit still make sense.
   - Do not use a fade-out exit on pages with shared morphs: the fade dissolves the source while it moves. Use a directional slide.
   - When list items contain a shared element, use two nested boundaries: the outer one (keyed by item id) for list identity, the inner (named) for the cross-route pair. Missing either layer means that animation silently does not happen.
7. **Walk every row of the navigation map.** For each: does the boundary mount or stay mounted? Does a pair form, and if not what is the fallback? Does `default="none"` block something you wanted? Do persistent elements stay still? Do reveals and directional slides stay independent?

## CSS recipes

Keep durations as variables so the app has one set of numbers:

```css
:root {
  --duration-exit: 150ms;
  --duration-enter: 210ms;
  --duration-move: 400ms;
}
@keyframes fade { from { opacity: 0; } to { opacity: 1; } }
@keyframes slide { from { translate: var(--slide-offset); } to { translate: 0; } }

::view-transition-old(.fade-out) { animation: var(--duration-exit) ease-in fade reverse; }
::view-transition-new(.fade-in)  { animation: var(--duration-enter) ease-out var(--duration-exit) both fade; }

/* directional slide: old leaves one way, new arrives from the other */
::view-transition-old(.nav-forward) {
  --slide-offset: -60px;
  animation: var(--duration-exit) ease-in both fade reverse,
             var(--duration-move) ease-in-out both slide reverse;
}
::view-transition-new(.nav-forward) {
  --slide-offset: 60px;
  animation: var(--duration-enter) ease-out var(--duration-exit) both fade,
             var(--duration-move) ease-in-out both slide;
}
/* .nav-back is the same with the offsets swapped */

/* shared element morph */
::view-transition-group(.morph) { animation-duration: var(--duration-move); }
```

Keep ordinary cross-fades opacity-only. Add blur only to a specific morph where softness helps.

Other recipes you may need:

- **Persistent element isolation:** `::view-transition-group(persistent-nav) { animation: none; z-index: 100; }`. For an element with `backdrop-filter`, also hide its old snapshot and stop the new one animating.
- **Floating elements** (popovers, menus, tooltips): give them a real unique name and the same "no animation, high z-index" rule, or they are captured in the root snapshot and flicker when a background transition settles. Name a portal wrapper you own, since libraries often unmount their containers.
- **Live root:** the root cross-fade freezes unnamed content behind a stale snapshot, so hover and active styles stop updating. You can hide the old root and stop the new root animating so unnamed content stays live. The trade-off: unnamed content then swaps instantly, so regions that must fade need their own boundary.
- **Pointer events:** the transition overlay catches clicks while it animates. Setting `pointer-events: none` on the overlay lets clicks reach live content, but named participants are skipped by hit testing for the duration, so avoid naming interactive elements unless you must.
- **Tab underline or segmented pill:** one shared name that moves between positions: slide the group, disable old and new so the solid bar slides instead of cross-fading.

## Patterns

- **Enter and exit** of a panel: `<ViewTransition enter="fade-in" exit="fade-out">` around a conditionally rendered part. Render the boundary itself conditionally.
- **List reorder:** a boundary per item with a stable `key`, updates inside a transition, and no wrapper element between the list and the boundary.
- **Content below a changing list:** wrap it in a bare boundary so it glides instead of jumping.
- **Cross-fade without remount:** leave out `key` so the change counts as an update. Use `key` only when identity changes and state should reset. Be careful: a `key` on a Suspense boundary remounts it and refetches.
- **Loading to content:** a bare boundary around the Suspense gives a cross-fade. For a directional reveal, put an exit on the fallback and an enter on the content.
- **An element in both the fallback and the content** flickers on reveal (it fades against itself). Render it outside the boundary.
- **Searchable grid:** use the deferred-value hook so typing stays fast, with the boundary on the items.
- **Expand and collapse:** run the state change inside a transition.
- **Events:** the component offers callbacks for enter, exit, update and share if you need to drive your own animation. Return a cleanup function.
- **Exclude an element** from the animated snapshot by giving it its own name and `default="none"` or the CSS above.

## Timing

| Interaction | Duration |
|---|---|
| Direct toggle (expand, collapse) | about 100 to 200 ms |
| Route transition (slide) | about 150 to 250 ms for the enter, with a longer move |
| Content reveal after loading | about 200 to 400 ms |
| Shared element morph | about 300 to 500 ms |

Shorter is better for things people do often. Updates that arrive during an animation are batched: A to B to C to D can animate as B to D.

## Accessibility

Always add the reduced-motion rule to the global stylesheet:

```css
@media (prefers-reduced-motion: reduce) {
  ::view-transition-old(*),
  ::view-transition-new(*),
  ::view-transition-group(*) {
    animation-duration: 0s !important;
    animation-delay: 0s !important;
  }
}
```

Motion never carries meaning that is not also available without it. Focus management and screen reader announcements do not wait for the animation.

## Troubleshooting

| Symptom | Likely cause and fix |
|---|---|
| Nothing animates | The component is not before any DOM node, or the update is not inside a transition. A raw `view-transition-name` alone only isolates an element; it does not start a React transition |
| "Two components with the same name" | Names must be unique at snapshot time. Use ids in names. If one reusable component appears on two surfaces at once, move the name to the consumer or make it conditional |
| Unrelated content cross-fades | A bare boundary fades on every trigger. Set `default="none"` and list the triggers |
| A shared morph does not fire | `share` resolved to none: `default="none"` without a `share` prop, or a type-keyed `share` where the navigation never added the type |
| Page fade fights the morph | Remove the fade exit, use a directional slide |
| Enter plays although the fallback never showed | The content boundary became the outermost entering part. Add a host element immediately outside the Suspense boundary |
| Section below a list jumps | It is outside any active boundary, has `default="none"` (which disables update), or is not an immediate sibling |
| Back button skips the slide | Traversals carry no types. Use a forward navigation call for typed animations |
| Synchronous flush skips animation | Use `startTransition` instead of a forced synchronous update |
| Only updates animate, no enter or exit | Without a Suspense boundary a swap counts as an update. Render the boundary conditionally, or wrap in Suspense |
| A layout boundary stops page boundaries animating | Nested boundaries skip their own enter and exit when they mount or unmount together with a parent. Keep route boundaries in pages |
| List reorder does not animate with optimistic state | Optimistic values resolve before the snapshot. Use committed state for the order |
| Popover closes when clicked during a transition | Named participants are skipped by hit testing. Portal the popover |
| Open popover flickers when a background transition ends | It is in the root snapshot. Give it a real name and isolation |
| Scrolling stalls during a long transition | The overlay does not scroll. Keep durations short |
| Border radius lost | Put the radius on the captured element itself |
| Hash links jump | Navigate without the hash, then scroll in code |

## Checklist

- [ ] React version and browser support were checked. Unsupported browsers skip the animation cleanly.
- [ ] Every boundary has a reason. No decorative motion.
- [ ] `default="none"` is set where background updates must stay silent.
- [ ] Directional boundaries are in pages, not layouts. Enter is paired with exit.
- [ ] Names are unique. Persistent and floating elements are isolated.
- [ ] Reduced-motion CSS is present.
- [ ] Every navigation path in the audit table was tried.
