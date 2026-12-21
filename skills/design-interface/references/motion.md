# Motion

Decide whether something should move, then how. The gate below decides by how often it is seen: interface used many times a day moves little or not at all, and a page seen once or rarely (a marketing page, onboarding, a success or an empty state) has motion as a required part (`taste-and-originality.md`, section 9). An animation that is already there is retuned before it is removed, and removing it needs the person's word. Use the project's own motion tokens, curves and library first. Values here are starting points for desktop web: small elements move faster and shorter than large ones, and full-screen transitions on mobile run longer and travel farther.

Adapted from emilkowalski/skills (design engineering, animate, review, choreograph, gestures, animation performance and apple design skills, MIT) and from jakubkrehel/skills (the better-motion skill, MIT, pin 672ae44ace6a: spring and press values, enter, exit and icon-swap recipes). Some physical-motion text follows Apple's public design talks as summarized in the first source. The press-scale choice, the reduced-motion policy and the decision about spring bounce are ours; see `../SOURCES.md` for the contradictions we resolved.

Apple API names and values in this file are pointers; confirm each against Apple's documentation for the project's deployment target.

## 1. The gate: should it animate?

| How often it is seen | Decision |
|---|---|
| Hundreds of times a day (keyboard shortcuts, a command palette, row hover, tab content) | No animation. Instant, or an opacity or background change of 150ms or less |
| Tens of times a day (hover, list navigation) | Near-imperceptible, fast and subtle, or nothing |
| Occasional (modals, drawers, toasts) | Standard animation |
| Rare or first time (onboarding, success, an empty state, a first load) | Delight allowed |

Keyboard-started actions are a disqualifier, not a judgment call. A menu people open many times a day skips its open animation and animates only as it closes.

Name the purpose in one word before building:

- Feedback: the interface heard the user.
- Spatial consistency: where it came from and where it went.
- State indication: a change made legible.
- Preventing a jarring change: content that would otherwise teleport.
- Explanation: how something works (marketing and onboarding).
- Delight: only at the rare tier.

If you cannot name it, do not build it. Also check function: data a person reads or acts on does not move for style. A decorative pointer-tracking effect belongs on a marketing page, not on a graph in a banking app.

Every animated state change also leaves a static cue (color, icon, label). Motion is never the only channel.

If the answer is "no animation", say so and offer the instant alternative. For interface seen many times a day, zero lines of motion code is a good result. For a page seen once, zero motion is a bare page.

## 2. Pick the cheapest tool

| Need | Tool |
|---|---|
| Hover, press, color, a toggle driven by a class or attribute | CSS transition |
| Entering on mount with no script state | CSS `@starting-style` |
| Predetermined motion that must stay smooth while the page is busy | CSS animation on `transform` and `opacity` (runs off the main thread) |
| Script control with CSS performance, no library | Web Animations API (`element.animate()`) |
| Springs, shared layout animation, exit animation of unmounted elements, gesture-driven values | A motion library |

`@starting-style` and other newer CSS features are not available in every browser: check support for the project's targets, and keep a fallback.

Do not add a library for a fade. If the need is a component (toast, drawer, command menu, dropdown), use a tested headless component instead of hand-rolling focus handling.

## 3. Easing

| Situation | Easing |
|---|---|
| Entering or leaving | ease-out |
| Moving or morphing on screen | ease-in-out |
| Hover or color change | ease |
| Constant motion (marquee, progress, spinner) | linear |
| Default | ease-out |

Never ease-in on UI. It starts slow, delaying the exact moment the person is watching. The built-in CSS curves are weak. Starting curves if the project has none:

```css
--ease-out: cubic-bezier(0.23, 1, 0.32, 1);      /* strong ease-out */
--ease-in-out: cubic-bezier(0.77, 0, 0.175, 1);  /* on-screen movement */
--ease-drawer: cubic-bezier(0.32, 0.72, 0, 1);   /* sheet and drawer: approximates an iOS-style sheet, not an Apple value */
```

Do not hand-roll a curve from memory. Take one from a curve library or keep the three above. Do not invent `cubic-bezier(0.4, 0, 0.2, 1)` because it looks familiar.

A color or opacity change never needs a spring.

## 4. Duration and distance

| Element | Duration |
|---|---|
| Button press feedback | 100 to 160ms |
| Tooltips, small popovers | 125 to 200ms |
| Dropdowns, selects | 150 to 250ms |
| Modals, drawers, sheets, toasts | 200 to 500ms (the documented exceptions) |
| Marketing or explanatory | May be longer |

Rule: UI animations stay under 300ms apart from modals, drawers, sheets and toasts. A 180ms dropdown feels more responsive than a 400ms one. Exits are shorter than enters, about 60 to 70 percent: a dropdown that opens in 250ms closes in 150ms. Speed also changes how fast the app feels: a quicker spinner makes loading feel faster at the same load time, and tooltips that open instantly once one is open make a toolbar feel faster.

Travel only far enough to show direction:

| Movement | Distance |
|---|---|
| A text swap | about 4px |
| A page transition | about 8px |
| Dropdowns, tooltips, most elements | 8 to 32px |
| Sheets and side panels | up to 70 percent of their own size |

Use percentages in `translate()`: `translateY(100%)` moves an element by its own height whatever the content.

## 5. Physical rules

- Never animate from `scale(0)`. Start at 0.9 to 0.97 with opacity 0. Tooltips and dropdowns enter from about 0.96, modals and panels from 0.98 or 0.99 (a big surface scaling from 0.95 changes too much of the screen). Modals exit to about 0.99.
- Popovers and menus scale from their trigger: set `transform-origin` to it (the component library usually publishes it as a CSS variable). Modals are not anchored, so they stay centered.
- Press feedback: `scale()` between 0.95 and 0.98 on `:active`, about 100 to 160ms, ease-out. 0.97 is our default. If the project already has a press value, keep it. A disabled control never scales. Press feedback works on touch too, so it needs no hover gate.
- Asymmetric timing: slow where the person is deciding (a hold-to-confirm press, linear for 2s, because linear is honest about time passing), snappy where the system responds (release, 200ms ease-out).
- Blur can mask an imperfect crossfade: add `filter: blur(2px)` during the swap. Keep animated blur under 20px, heavy blur is expensive, especially in Safari.
- Hover and press: a fine pointer only for hover (`(hover: hover) and (pointer: fine)`). Touch fires false hover on tap.

## 6. Transitions, not keyframes, for interactive state

CSS transitions retarget from the current value when the user reverses mid-motion. Keyframes restart from zero. Use transitions for anything a person can trigger twice in a second (toasts, toggles, expanding rows). Keyframes are for one-time sequences.

```css
.toast {
  opacity: 1;
  transform: translateY(0);
  transition: opacity 400ms var(--ease-out), transform 400ms var(--ease-out);
  @starting-style { opacity: 0; transform: translateY(100%); }
}
```

Without `@starting-style`, set a mounted flag after first render and drive state from an attribute.

Rapid state changes must cancel or replace earlier micro-interactions and set the final state explicitly. Never depend on an animation-end event for correctness.

## 7. Springs

Springs imitate physical things and keep velocity when interrupted, so they suit drag with momentum, an element that should feel alive, a gesture the person can reverse, and decorative pointer tracking.

```js
{ type: "spring", duration: 0.5, bounce: 0 }   // default
{ type: "spring", duration: 0.5, bounce: 0.2 } // only after a flick or throw
```

Bounce policy (we resolved two sources that disagree, see `../SOURCES.md`): default bounce is 0. Allow 0.1 to 0.3 only when the person's own gesture carried momentum (a flick, a throw, a drag release). Overshoot on a menu that just faded in feels wrong, overshoot on a card you flicked feels right. A drawer closed by a button gets no bounce: no force was applied. Smaller elements need more bounce to read the same than large ones.

Spring durations that work as a start: about 0.3 for small swaps, 0.4 for a tab indicator, 0.45 for a drawer. In the response and damping-fraction form of a native spring, a damping fraction of 1.0 gives no overshoot, lower values add bounce (about 0.8 is a common start) and a response of 0.3 to 0.4 seconds is a start for most moves. Parameter names, defaults and the newer duration and bounce form differ between OS versions: confirm them in Apple's SwiftUI documentation before copying a number.

Without a motion library, stand in for a spring with `var(--ease-out)` at the same duration. It has no overshoot, which matches the default bounce of 0.

## 8. Choreography

When two or more things move for the same event:

1. Cast the elements. Lead (the one thing to notice, moves first and furthest), support (follows with shorter motion), decoration (fades only or nothing), static (does not move). Most groups shrink at this step.
2. For each pair choose a relationship: together (same object or same moment), overlap (a stagger, order has meaning and showing both is fine), sequence (overlap would look wrong), or carry (animate the parent and let children come along).
3. Rules: one entrance per container (if the panel slides in, its content is already there). Never stagger high-frequency or keyboard-triggered UI. No uniform stagger: vary delay, distance and duration by importance. Choreography never blocks interaction. Every sequence survives interruption.
4. Stagger in product UI: 30 to 80ms between items, total under about 300ms, only the first few items of a long list. Marketing and first-run may use 100 to 150ms steps. Order follows importance, not DOM order.
5. An element that leaves stops taking space at once so siblings close the gap while it fades. Swapping views in one container is a crossfade: old exits while new enters.
6. Sub-animations of one component share a timing family (one duration scale, one easing family) so it reads as a single object.
7. Exits are simultaneous, shorter and simpler. Do not reverse-stagger on close. An exit matches its entry: what slid in from the right leaves to the right.
8. Direction follows the mental model: forward moves content left and enters from the right, back goes the other way. Pass direction into exits, or the leaving element animates the old way.
9. Sync accents to the moment that matters (the click, the impact), not to the earlier trigger.
10. An idle attention loop waits a few seconds before first run, repeats rarely, stops while the person interacts.
11. Under reduced motion, collapse the choreography: no delays, no movement, keep opacity, show the group together. If the sequence is the explanation, jump between frames.

## 9. Gestures and drag

Two phases:

- Tracking (pointer down): position maps 1:1 to the pointer. No easing, no duration, no spring. The element is the finger. Respect where the person grabbed it. Capture the pointer so tracking continues outside the element. Keep a short history for velocity. No component state update per move event: write `transform` directly or use motion values.
- Release: physics finishes the motion. A spring seeded with the release velocity (or a CSS transition for CSS-only parts). Never a keyframe.

Rules:

- Dismiss on distance or velocity. About 40 to 50 percent of travel dismisses, and so does a flick (for example a velocity above 0.11 px per ms, which is about 110 px per second; tune it on a real device). Distance-only thresholds make flicks feel ignored.
- Project where the motion is going: `projected = position + (velocity / 1000) * rate / (1 - rate)`, with velocity in px per second (so `velocity / 1000` is px per ms) and a rate near 0.998 as a starting value. If you want to match a native scroll view, check its deceleration constants in the platform documentation instead of trusting this number. Snap to the target nearest the projection, then hand off the velocity so there is no seam.
- Boundaries give: past the edge, move a fraction of the distance with rising friction (an elastic factor near 0.2) instead of a hard stop.
- Snap-back is fast. A slow snap-back feels like the interface disagrees with the person.
- Derive linked values (overlay opacity, page scale) from one drag progress value so they never drift apart, including when the person reverses.
- Everything must be interruptible. Never lock out input during a transition. Animate from the current on-screen value, not the target.
- Enter and exit along one path: what slides up from the bottom is dismissed down. That makes the gesture discoverable.
- Ignore extra touch points after a drag begins. Use a small movement threshold (about 10px) before committing to a direction.
- Turn transitions off while the finger is down, or the element trails it.
- Interactive children inside a draggable surface opt out of the drag. A horizontal scroller inside a vertical sheet sets the axis so vertical drags still move the sheet.
- Drag needs a button or keyboard alternative. See `check-accessibility`.
- Test on a real device, not a trackpad or an emulator. A 120Hz phone shows roughness a 60Hz monitor hides.
- Tap targets 44 by 44px minimum. `touch-action` on the drag axis so the browser does not fight the gesture.
- Under reduced motion, tracking stays (the person produces the motion). What reduces: momentum flings, bounce and decorative motion around the gesture. Settle with a short opacity or position change.

Sheets: a steep curve such as the drawer curve at about 500ms approximates the feel of an iOS-style sheet. A small floating panel that does not touch the screen edge should run closer to 200ms. The panel, its height changes and its content crossfades belong to one timing family.

Haptics and sound, where the platform has them: fire on the causal event, on the same frame as the visual, and reserve them for meaningful moments (success, error, commit, snap).

## 10. Performance

60fps gives 16.7ms per frame, 120Hz gives about 8.3ms. Design against the smaller number and the weakest device, not your laptop.

| Tier | Properties | Cost |
|---|---|---|
| Composite only | `transform`, `opacity` | Cheapest |
| Paint and composite | `box-shadow`, `border-radius`, `color`, large `filter` | A redraw every frame |
| Layout, paint, composite | `width`, `height`, `padding`, `margin`, `top`, `left`, `border-width` | Most expensive |

Swap down a tier: grow or shrink with `scale()`, move with `translate()`, fade with `opacity` then set `visibility: hidden` after it ends, and replace an animated `box-shadow` with a shadow on a pseudo-element whose `opacity` is animated instead. Clip-path and measured height (accordions) are sanctioned exceptions. Use `clip-path: inset()` for reveals, hold-to-confirm overlays, tab color transitions and comparison sliders.

Where it runs: script-driven frame loops always run on the main thread and drop frames when the page is busy (navigation, fetching, hydration). Declarative CSS and Web Animations of `transform` and `opacity` can run off the main thread. Use CSS for predetermined motion that plays while the page is busy and script libraries for dynamic, interruptible motion. Acceleration is progressive enhancement: correctness beats a best-effort optimization, so percentage translates stay.

In many motion libraries the shorthand props (`x`, `y`, `scale`) run on the main thread in older versions, and layout animations, drag inertia and values driven every frame stay on the main thread in all versions. Check the version before assuming acceleration.

Traps that look correct:

- Updating state every frame (`setState` inside a frame, pointer or scroll handler) re-renders per frame. Write to the element style or use a motion value.
- A CSS variable changed on a parent recalculates styles for every child. A drag that gets worse as the list grows is the sign. Set `transform` on the element.
- Animated blur above 20px.
- `will-change` is the last step, not the first: add it only once you see a 1 to 2px shift at the start or end of the animation (most visible in Safari on iOS) or measured dropped frames. Name the property (`transform`, `opacity`, `filter`), never `all`. Put it on the animating element, never on large containers. Every promoted layer costs memory.
- Layout reads right after style writes in a loop. Batch reads, then writes.
- `transition: all`. Name the properties.

Diagnose in order of how often each is the cause: which properties animate; does jank coincide with the page being busy; is the framework re-rendering per frame; does it worsen as content grows; is a CSS variable animated; is animated blur above 20px; only then `will-change`. Confirm with a recording on a mid-range phone, not by feel. Say which findings came from code and which need a device recording.

## 11. Reduced motion and pointer gating

These ship with the animation, not after it.

Reduced motion means fewer and gentler, not none. Disable entirely: parallax, autoplaying video or looping decoration, large movement across the screen, autoplay carousels (start them paused). Replace: slides, scales and springs become opacity crossfades or short static changes, smooth scroll becomes an instant jump. Keep: spinners and progress, instant state changes, a brief press scale.

Policy: provide a gentler variant per animation. Wrapping motion in a no-preference query (motion opt-in) is also acceptable, as `check-accessibility` (`motion-and-zoom.md`) says, and that file owns the full policy. A global rule that sets every duration to near zero is a last-resort fallback because it kills useful feedback. Motion libraries need their own switch (a configuration or a hook), a stylesheet rule does not reach them. Also respect reduced transparency and increased contrast (see `surfaces-and-icons.md`). Avoid full-viewport moving backgrounds, slow looping oscillation, and abrupt brightness jumps: fade between dark and light themes.

```css
@media (prefers-reduced-motion: reduce) {
  .element { animation: fade 200ms ease; }  /* same timing, opacity only */
}
@keyframes fade { from { opacity: 0; } }
```

Moving content that lasts over 5 seconds, including a muted looping video, needs a visible pause control. See `check-accessibility`.

## 12. Review checklist

| Issue | Fix |
|---|---|
| `transition: all` | Name the properties |
| Entry from `scale(0)` | `scale(0.95)` plus opacity 0 |
| Ease-in on a UI element | Ease-out or a strong custom curve |
| Popover scaling from the center | Set the origin to the trigger (modals exempt) |
| Animation on a keyboard action | Remove it |
| UI duration over 300ms that is not a modal, drawer, sheet or toast | 150 to 250ms |
| Ungated hover motion | The hover media query |
| Keyframes on a rapidly triggered element | Transitions |
| Same speed for enter and exit | Make exit shorter |
| Everything enters at once | A 30 to 80ms non-uniform stagger, or one entrance for the container |
| Motion with no reduced-motion variant | Add the gentler variant |
| An animation that blocks input | Make it interruptible |
| Animating `width`, `height`, `top`, `left`, `margin`, `padding` | `transform` and `opacity` |

Before finishing, replay what you built at 2 to 10 times its duration, or step it frame by frame in the browser's animation panel. Look at colors (do you see two states overlapping), the easing (does it start or stop abruptly), the origin (does it scale from the wrong point), and whether properties that move together stay in sync. Look again the next day if you can. Say what could not be judged from code.

Also suppress transitions during a theme switch, and skip state animations on first render so default states do not animate in on mount.
