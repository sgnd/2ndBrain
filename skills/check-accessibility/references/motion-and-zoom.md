# Motion, timing, zoom and text size on the web

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

Use the project's motion tokens and zoom behavior first. This file adapts the reduced-motion text of emilkowalski/skills (MIT), the `accessibility-engineering` checklist of addyosmani/agent-skills (MIT), the `design-system-auditor` motion notes of Community-Access/accessibility-agents (MIT) and the better-accessibility skill of jakubkrehel/skills (MIT, pin 672ae44ace6a), and the impeccable audit text named above. See `../SOURCES.md`. Apple text size and motion settings are in `apple-platforms.md`. Motion design values are in `design-interface` (`motion.md`).

## 1. Reduced motion

Reduced motion targets vestibular triggers, not feedback. It means fewer and gentler animations, not none.

| Disable entirely | Replace | Keep |
|---|---|---|
| Parallax | Slide, scale and zoom transitions become opacity crossfades | Loading spinners and progress |
| Autoplaying video, GIFs, looping decoration | Smooth scrolling becomes an instant jump | Instant state changes (hover color, focus ring) |
| Spinning or large movement across the screen | Auto-rotating carousels start paused | Brief functional feedback (a button press) |
| Full-viewport moving backgrounds | Large moving objects become semi-transparent while moving | |
| Slow looping oscillation (our rule of thumb: about one cycle in five seconds) | Abrupt brightness jumps are eased (dark to light theme) | |

```css
.card { /* static styles */ }
@media (prefers-reduced-motion: no-preference) {
  .card { transition: transform 200ms ease-out; }
}
```

Or give each animation a gentler variant under `prefers-reduced-motion: reduce` that keeps timing and drops the movement:

```css
@media (prefers-reduced-motion: reduce) {
  .element { animation: fade 200ms ease; }  /* opacity only */
}
@keyframes fade { from { opacity: 0; } }
```

Policy:

- A gentler variant per animation is the aim. A global rule that sets every duration to about zero is a fallback of last resort, because it destroys feedback that helps people. An audit flags a global kill that removes useful state change.
- Script-driven motion needs its own check: a motion library has a configuration or a hook for the preference, and a stylesheet rule does not reach it. Animated filters need a branch in code.
- Direct manipulation stays: when the person is producing the motion (a drag), tracking is fine. What reduces: momentum flings, bounce, decorative motion around it.
- Also read related preferences: reduced transparency (more solid surfaces), increased contrast (a defined border), and for videos and transitions the cross-fade preference.
- Test with the setting on. A state change carried only by motion must leave a static cue (color, icon, label).

## 2. Moving, blinking and timed content

- Moving, blinking or scrolling content that starts automatically and lasts longer than five seconds, next to other content, needs a visible pause, stop or hide control (2.2.2). Auto-updating content needs one however long it runs, and a control for the update frequency counts.
- A muted looping video used as decoration is still moving content: it needs a pause control, and it stands still when the person has asked for less motion.
- An auto-advancing carousel pauses while it is focused or hovered, stays still under the reduced-motion setting, and offers previous and next buttons.
- Auto-dismissal is for low-stakes confirmations only. A message that holds an action, or reports a failure, stays until the person closes it. If one must expire, show it for at least five seconds (our default, not a WCAG number) and stop its timer while it is hovered or focused.
- Critical information never lives only in a timed element. A vanished toast with the only link to an undo is data loss on a schedule.
- Time limits (2.2.1): offer at least one of three options. Turn off: the person can switch the limit off. Adjust: the person can set it to a range of at least ten times the default. Extend: the person is warned at least 20 seconds ahead, can extend with a simple action, and can do so at least ten times. See `forms-and-errors.md`.
- Flashing: nothing flashes more than three times in any second (2.3.1).
- Do not move focus into a toast.

## 3. Zoom and reflow

- Text must survive 200 percent resize without loss of content or function (1.4.4).
- Content reflows at 320 CSS px wide with no horizontal scrolling for text (1.4.10). That is a 1280px window at 400 percent. Two-dimensional content (data tables, maps, code blocks) scrolls inside its own container.
- Text containers use `min-height`, never `height`, so growing text does not clip.
- Write media queries in `rem` or `em` where the codebase allows. At a larger browser font size such a query switches to the narrow layout when the text needs it, and a `px` query does not.
- Leave browser zoom alone: no `maximum-scale=1` or `user-scalable=no` in the viewport tag. If a phone browser zooms in when an input gets focus, give the input a font size of 16px or more instead of blocking zoom (this is iOS Safari behavior; verify it on the version you target).
- Do not size text in a way that ignores the user's font size (root `px`).
- Non-text content: do not rely on zooming into a bitmap. Use real text.

## 4. Text spacing (1.4.12)

Content must not lose information or function when a person applies these overrides together: line height at least 1.5 times the font size, paragraph spacing at least 2 times, letter spacing at least 0.12em, word spacing at least 0.16em.

Check: no fixed-height boxes holding text, no `overflow: hidden` on text boxes, buttons and badges that can grow, no text clipped by a container with a set height. A person-supplied stylesheet or a browser extension is the usual way to test.

## 5. Text size and layout

- Body text 16px or more on the web. Do not go below 12px for anything people must read.
- Layouts must survive a larger text setting. Test the browser's default font size set to its largest, and the operating system text size.
- Buttons and labels may wrap. A single-line fixed-width label is the riskiest thing in a translated or enlarged UI.
- Truncation hides meaning: if you truncate, provide the full value by a route that keyboard and screen reader users can reach.
- Letter-spacing in `em`, line height unitless.
- Language: `lang` on the document and on foreign phrases so a screen reader pronounces them and the browser picks hyphenation (3.1.1, 3.1.2).

## 6. Pointer gestures

- Path-based and multi-finger gestures (pinch, swipe, multi-finger tap) need a single-pointer alternative (2.5.1).
- Drag needs a single-pointer alternative, such as move-up and move-down buttons on a sortable row, or a menu on a kanban card (2.5.7).
- Actions fire on pointer release (2.5.2), so a mistaken press can be cancelled by moving off the control.
- Use `touch-action: none` only on a surface that handles its own gestures. On a page-level element it turns off scrolling for the whole page.
- An element that looks clickable is clickable across its whole visible extent.
- Hit area: make a small control easier to hit with padding, a minimum size, or a pseudo-element stretched over its button or label. The enlarged area must not cover a neighboring control, and a decorative layer above a control must let pointer events through.

## 7. Checks

| Pattern | Fix |
|---|---|
| Animation or transition with no reduced-motion handling | Add a gentler variant |
| `animation: ... infinite` on decoration | Remove, or pause control plus reduced-motion stop |
| A toast with an undo that disappears on a timer | Keep until dismissed, or add another route to undo |
| `height` fixed on a box with text | `min-height` |
| `maximum-scale=1` or `user-scalable=no` | Remove |
| A `px` media query for a breakpoint that should follow text size | Use `rem` or `em` |
| Drag handler with no button alternative | Add a single-pointer route |
