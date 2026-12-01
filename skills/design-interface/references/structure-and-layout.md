# Structure and layout

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

Grouping, reading order, density, responsive and adaptive behavior, and mirrored (right-to-left) layout. Use the project's spacing scale and breakpoints first. Numbers here apply where it has none.

This file adapts that source's layout and adapt references, and also text from nextlevelbuilder/ui-ux-pro-max-skill (MIT) and jakubkrehel/skills (the better-layout skill, MIT, pin 672ae44ace6a). See `../SOURCES.md`.

## 1. Diagnose before moving boxes

Answer these with evidence from the rendered screen or the source, one line each:

| Question | What a pass looks like |
|---|---|
| Reading order | With detail blurred, the primary element, the secondary element and the major groups still show in that order |
| Grouping | Related items are close and distinct groups are apart. Containers are not compensating for weak spacing |
| Rhythm | Tight and generous gaps alternate on purpose. One spacing value repeated everywhere gives everything the same weight |
| Structure | The layout shape matches the content. Repeated cards are truly equivalent, not a framework default |
| Density | Information per region fits how often it is used and how hard the decision is |
| Adaptation | At narrow, middle, wide, zoomed and translated states, it is clear what reorders, collapses, wraps or scrolls. Focus order still matches visual order |
| Extremes | Long content, empty states, overlays, sticky bars, safe areas and small targets do not break it |

Then state the spatial idea in one sentence: the main path, what belongs together, what leads and what supports, the density, how it changes across sizes and input types.

## 2. Grouping and alignment

- Group by meaning first. Use proximity before adding boxes or lines.
- Order of tools: space, then a background shape, then a separator line, and only where space cannot carry the structure.
- The gap between groups is at least 2 times the gap inside a group. Eight pixels inside means 16 or more between.
- Use a documented scale. A 4-unit base gives the useful middle steps an 8-only scale misses. Typical steps: 4, 8, 12, 16, 24, 32, 48, 64.
- More space above a heading than below it, so the heading attaches to what it introduces.
- Pick a small set of alignment edges and put everything on them. One spacing step per level of nesting.
- Use `gap` for sibling rhythm where it states the relation more directly than child margins.
- Optical corrections come last and only after looking at the render: geometric centering often looks off for play triangles, icons beside text and asymmetric glyphs.
- Variation is not a goal. Repetition supports recognition. Break a pattern only when content or priority changes.

## 3. Hierarchy and the first view

- One primary action per view. Give it the filled emphasis. Peers stay quiet. Once a view has more than three secondary actions, put them behind a menu.
- Lead with the most important content near the top and the leading edge. Within a row, identifying content leads and metadata and actions trail.
- Visual order matches DOM or focus order. Do not move content out of source order with CSS `order`, `row-reverse` or grid placement.
- Prefer a short view that links deeper over a long view that shows everything at the top level.
- Controls look like controls: a background, a border, an underline or a consistent zone such as a toolbar. A control styled like static text does not read as one.
- Every piece of hidden or off-screen content has a visible cue: let the next item peek 16 to 32px past the scroll edge, or show a disclosure control.
- Truncated content that matters has a way to the full value: expand, detail view, or a tooltip that is also reachable by keyboard.

## 4. Cognitive load

Count what the person has to hold in mind at each decision point.

| Items to consider at once | Reading |
|---|---|
| 4 or fewer | Fine |
| 5 to 7 | At the edge. Group or disclose progressively |
| 8 or more | Overloaded. People skip, misclick or leave |

Practical caps: one primary action with one or two secondary ones and the rest in a menu. Top-level navigation of 5 items or fewer. Four or fewer sibling choices per level before grouping.

Common failures and fixes:

| Failure | Fix |
|---|---|
| A wall of options, ten choices with no hierarchy | Group, mark a recommended choice, disclose the rest |
| Step 3 needs something from step 1 | Keep the context visible or repeat it where needed |
| The person must build a map of where things are | Show location: active states, breadcrumbs, progress |
| Jargon | Plain words. Define unavoidable terms inline |
| Every element has the same weight | One primary, two or three secondary, the rest muted |
| The same action works differently in two places | One pattern per kind of action |
| Reading, deciding and navigating at once | Sequence the steps |
| Gathering facts from several screens for one decision | Put the facts for a decision together |

## 5. Responsive structure

Mobile first: base styles for the narrow case, `min-width` queries for more. Let content choose the breakpoints: start narrow, stretch until it breaks, add a breakpoint there. If nothing else guides you, widths near 640, 768 and 1024 px are a common fallback, not a rule. Use `clamp()` for fluid values between them, and container queries for a component that appears in different places. Write queries in `rem` or `em` so a larger browser font size switches layout when the text needs it.

Hold the expanded structure until it stops fitting, then collapse. Test the smallest and largest supported sizes first.

Do not scale, rethink:

| Target | What changes |
|---|---|
| Phone | One column, stacked, full-width components, primary actions within thumb reach, bottom sheets instead of dropdowns, progressive disclosure, shorter text |
| Tablet | Two columns, side panels, list-plus-detail, both touch and pointer, orientation-aware |
| Desktop | Use the width with a max width, always-visible side navigation, keyboard shortcuts, context menus, denser data. Do not stretch to 4K |
| Print | Page breaks at logical points, no navigation or interactive parts, expand hidden content, show full URLs |
| Email | 600px or narrower, one column, inline styles, large buttons, no hover. See also `check-accessibility` |

Avoid: hiding core features on small screens, different information architecture per device, device sniffing instead of feature queries, forgetting landscape, ignoring touch on desktop (many desktops have touchscreens).

Input method is not screen size:

```css
@media (pointer: coarse) { /* bigger targets, more spacing */ }
@media (hover: hover) and (pointer: fine) { /* hover-only polish lives here */ }
```

Never put a function behind hover. Touch cannot hover.

## 6. Room for growth

- Text containers use `min-height` and `max-width`, never a fixed height or width. Rows wrap.
- Translations grow, and short strings grow proportionally more: a one-word button is the riskiest label on the screen. Budget 30 to 40 percent extra. Test with a pseudo-locale and a long-string language such as German.
- Never park a critical action where zoom, resize or scroll can clip it. Keep it in the normal flow or in stable chrome.
- Buttons get width from their content with a minimum, not a fixed width.
- A long list is virtualized or paginated when its measured rendering cost, or its length, demands it. Say which, and say what you measured.

## 7. Mirrored layout (right-to-left)

Write direction-dependent layout as start and end, not left and right.

| Physical | Logical |
|---|---|
| `margin-left`, `margin-right` | `margin-inline-start`, `margin-inline-end` |
| `padding-left`, `padding-right` | `padding-inline-start`, `padding-inline-end` |
| `border-left` | `border-inline-start` |
| `left`, `right` on positioned boxes | `inset-inline-start`, `inset-inline-end` |
| `text-align: left` | `text-align: start` |
| `float: left` | `float: inline-start` |

Newer logical values such as `float: inline-start` are not supported everywhere: check browser support against the project's targets before relying on one.

Rules:

- Direction comes from `dir`, never from `lang` alone. Set `dir` on the document and where direction changes. Wrap a mixed-direction value (a name, a number, a URL) in `<bdi>`.
- Mirror only icons whose meaning follows reading direction (back arrows, chevrons, progress). Do not mirror a clock, a logo, a play triangle for media, or a checkmark.
- Some transforms have no logical form (`translateX`, `background-position: left`): add an override for `dir="rtl"`.
- Centering with `left: 50%` plus `translateX(-50%)` works in both directions as is. Do not convert it.
- Safe-area insets are physical. Use left and right there.
- Judge the rendered result. A physical property on an RTL page is a signal to look, not automatically a defect.
- Arabic-script text: keep the zero-width non-joiner (U+200C), never strip it in a sanitizer. Treat the Persian and Arabic forms of yeh and kaf as equivalent when searching. Format digits and dates with `Intl` for the locale.

## 8. Safe areas and edges (native and web)

- Backgrounds and media may reach the screen edge. Controls and text stay inside the layout margins and the safe area.
- On the web, safe-area insets are zero until the viewport meta includes `viewport-fit=cover`. Give `env()` a fallback.
- Content scrolls under sticky bars. Set `scroll-padding-block-start` to the sticky header height so anchors and focused elements never land under it. Keep fixed bars from hiding the last list item with bottom padding.
- Inset full-width buttons from the edges, about 16px on mobile, unless they follow platform chrome.
- A list must not be hidden behind a fixed bar. Add content insets.

## 9. Mobile web baseline

Ship this floor before the first component of a mobile-facing web app. Details and reasons are the fixes below.

```html
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover, interactive-widget=resizes-content" />
<meta name="theme-color" media="(prefers-color-scheme: light)" content="#ffffff" />
<meta name="theme-color" media="(prefers-color-scheme: dark)" content="#0a0a0a" />
```

```css
html {
  -webkit-tap-highlight-color: transparent;
  -webkit-text-size-adjust: 100%;
  overscroll-behavior: none;   /* drop this for a scrolling document that wants pull-to-refresh */
}
input, textarea, select { font-size: 16px; }
button, a, [role="button"] { touch-action: manipulation; }
button, [role="button"] { user-select: none; -webkit-user-select: none; }
@media (hover: hover) and (pointer: fine) { /* all :hover rules */ }
```

Use the theme colors that match the top of your page, not the brand color. Replace the hex values with the project's tokens. The `interactive-widget` viewport value is honored by some browsers only: check support for the project's targets and treat it as an enhancement.

| Symptom | Cause and fix |
|---|---|
| Hover state stays after a tap | Touch fakes hover. Gate hover rules with `(hover: hover) and (pointer: fine)`. Give touch users press feedback through `:active` |
| Gray flash on tap | Set `-webkit-tap-highlight-color: transparent` once, then make sure every tappable has its own `:active` state |
| App shell has the wrong height | `100vh` is the largest viewport. Use `100dvh` for an app shell that tracks the browser chrome and `100svh` for a hero that must never overflow. `lvh` is almost never wanted |
| Page zooms into an input | iOS Safari has zoomed the page when an input's text is under 16px (verify on the versions you target). Set 16px. Never disable zoom with `user-scalable=no` or `maximum-scale=1` |
| Tap feels laggy | Feedback on pointer down, not on click. `touch-action: manipulation` removes double-tap delay |
| Pull-to-refresh or page bounce hijacks scroll | `overscroll-behavior: none` on the root and `contain` on inner scrollers. Do not use a `touchmove` handler that calls `preventDefault` |
| Content under the notch | `viewport-fit=cover` plus `env(safe-area-inset-*)` on fixed bars and sheets |
| Long press selects button text | `user-select: none` on controls only, never on `body` |
| Carousel scrolls the page | `touch-action: pan-y` on a horizontal carousel, `none` only on a surface that owns every axis. Prefer native scroll snap |
| Status bar color does not match | `theme-color` per color scheme and `color-scheme: light dark` |
| Fine in the desktop emulator, wrong on a phone | Sticky hover, input zoom, viewport units, safe areas, keyboard and overscroll appear only on real hardware. Test there and say what you tested on |

Keyboard hints on inputs: `inputmode="numeric"` for codes, `decimal` for amounts, `type="email"` and `type="tel"`, `autocapitalize="none"` and `autocorrect="off"` for usernames, `enterkeyhint` so the return key names its action.

Make a drag surface cancel cleanly: a second finger must not steal the drag, and a cancelled pointer, lost capture, release outside the control or window blur must clear the dragging state so the next drag works.

## 10. Reflow checks for text that sits in rows

A flex or grid container turns its children into separate blocks. Text that shared a line can stop being read as one phrase, and the space between words can disappear for assistive technology. See `check-accessibility` (keyboard-focus-aria reference, "flex and grid text runs"). Layout rule here: put the pieces of one phrase in one element, and do not carry a word boundary with `gap` alone.

## 11. Settings pages

A settings page is a list of controls with consequences. Decide three things: how a change is saved, how it is grouped, and how it changes between a wide window and a phone.

**Autosave or a Save button.**

| Use | When | How it looks |
|---|---|---|
| Autosave on change | Each control stands alone, the effect is cheap and easy to undo: a switch, a segmented control, a picker | The change applies at once and a polite status says "Saved" (a status region, not a toast that steals focus). A failed save shows the error next to the control and puts the control back |
| One Save button, with Cancel | Fields depend on each other, need validation, are typed text (name, address), or the change costs money or is hard to undo | Changes stay local until Save. Leaving with unsaved changes asks first. Save is disabled only while the request runs |

Pick one rule per page, or per clearly marked group. A page where some switches save at once and others wait for a button hides which is which. Dangerous actions (delete the account, sign out everywhere) sit in their own group at the bottom, with their own confirmation.

**Grouping.** Group by what the person is trying to do (account, notifications, privacy), not by how the software is built. Order by how often it is used. Each row shows its label, its current value and its control, so a person can read the state without opening anything.

**Sidebar to phone list.** On a wide window, the categories sit in a side list and the chosen category fills the pane next to it. On a phone, the same categories become a full-screen list of grouped rows, and each row opens its own screen with a back control and the row's label as its title. Keep the same categories, names and order at both widths, and do not drop a category because the screen is small. A link to one category works at both widths. On a window that resizes across the break, keep the chosen category. Native Apple apps use a grouped list in a navigation stack on a phone and list-plus-detail on a tablet or a Mac (see `native-apple.md`).
