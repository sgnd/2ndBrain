# Keyboard, focus, names and ARIA

Native elements first. Use the project's accessible components first. This file adapts the references on shortcut conflicts and on flex and grid text runs of Community-Access/accessibility-agents (MIT) and the better-accessibility skill of jakubkrehel/skills (MIT, pin 672ae44ace6a). Where a rule also appears in the web design guidelines of vercel-labs/agent-skills (no license), it was rewritten from scratch here. See `../SOURCES.md`.

## 1. The rules of ARIA

1. If a native element with the semantics and behavior you need exists, use it instead of repurposing another element.
2. Do not change native semantics unless you must.
3. Every interactive ARIA control must work by keyboard. A role is a promise of the full keyboard model, states and behavior.
4. Every interactive element has an accessible name.

A screen reader trusts your roles, so a wrong one is worse than none.

## 2. Button, link or nothing

| Element | Use for | Free with it |
|---|---|---|
| `<a href>` | Navigation: anything that goes somewhere or changes the URL | Open in new tab by modified click or middle click, copy link, Enter |
| `<button>` | Actions: submit, toggle, open, delete | Focus, Enter and Space, form behavior |
| `<div>` or `<span>` with a click handler | Nothing | No role, no focus, no keyboard |

A "button" that navigates is a styled link. A "link" that performs an action is a styled button. When a native element is truly impossible, the full replacement is a role, `tabindex="0"`, and Enter and Space handlers, which is why the native element is always less code.

## 3. Focus rings

- Draw the ring with `:focus-visible` rather than plain `:focus`: it appears for keyboard and assistive-technology focus, and a mouse click on a button stays quiet. Text fields are the exception, because they show it for every kind of focus.
- Do not strip the focus indicator unless a measured replacement takes its place. Each of these removes it: `outline: none` or `outline: 0` on focus, an outline whose color is `transparent`, and clearing both outline and box-shadow in the focus state.
- Preference order: keep the browser's own indicator and add `outline-offset: 2px`, then a custom ring from the project's verified focus token.
- A custom ring is about 2px wide with a 2px offset, and 3:1 against every color it touches (the component fill, the page, images, gradients, hover and selected states). `currentColor` and brand colors pass only if you measure the rendered result.
- Where a design needs a ring that works on light and dark, define a token per theme and check each.
- In forced-colors mode keep the default adjustment or use a system color such as `Highlight`. Use `forced-color-adjust: none` only after checking the control stays perceivable.
- When a wrapper around an input should show the focus (a search box with an icon inside it), put the ring on the wrapper with `:focus-within`.
- Inputs: use an inset ring (negative offset) so it never collides with a neighbor.
- Focus Appearance (2.4.13) is AAA: the indicator area at least the area of a 2px perimeter of the control, and 3:1 between the focused and unfocused pixels. It is a good target, not a requirement.

```css
:focus-visible {
  outline: 2px solid var(--focus-ring);   /* the project's verified token */
  outline-offset: 2px;
}
```

### Focus not obscured (2.4.11)

A focused element must not be fully hidden by a sticky header, a footer or a banner. Set `scroll-padding-block-start` and `scroll-padding-block-end` on the scroller to the height of the sticky chrome. For in-page anchors, `scroll-margin-block-start` works, but the two add up, so set only one for a given header. Cookie banners and chat widgets count.

## 4. Skip link and landmarks

```html
<body>
  <a class="skip-link" href="#main">Skip to content</a>
  <header>...</header>
  <main id="main">...</main>
</body>
```

```css
.skip-link { position: absolute; inset-inline-start: -999px; }
.skip-link:focus { inset-inline-start: 16px; inset-block-start: 16px; }
```

- It is the first focusable element and becomes visible on focus. Its ring is never covered by the header.
- Use `header`, `nav`, `main`, `aside` and `footer`. Several landmarks of one type get labels: `<nav aria-label="Primary">`, `<nav aria-label="Breadcrumbs">`.
- Headings are structure, not styling. Style a level with CSS rather than choosing the tag by size. A heading outline without skipped levels is good practice, not a hard criterion.
- `<title>` states the current context, most specific first.
- `lang` on the document.

## 5. tabindex

- `tabindex="0"` only for custom controls that are not natively focusable.
- `tabindex="-1"` for programmatic focus targets (headings you move focus to, dialog containers, roving members).
- Never a positive value. Fix the DOM order instead.
- Do not put `tabindex="0"` on whole containers that have no interaction.

### Roving tabindex

Tabs, menus, toolbars and radio groups occupy one Tab stop. The active item has `tabindex="0"`, the others `-1`, and the arrow keys move both focus and the `0`. A combobox keeps DOM focus in its input and uses `aria-activedescendant` to point at the highlighted option.

## 6. Dialogs, popovers and focus management

- Prefer the native `<dialog>` opened with `showModal()`: the page behind is inert and Escape closes it.
- A custom overlay: `role="dialog"`, `aria-modal="true"`, a name from `aria-labelledby`, `inert` on everything behind, rendered outside the inert container (an inert ancestor disables the dialog too).
- On open, focus the first focusable element. For a destructive confirmation, focus the least destructive action.
- On close, return focus to the trigger, or to the nearest logical container if the trigger is gone.
- Escape dismisses whatever opened last: tooltip, then menu, then dialog.
- Popover API or equivalent for light dismissal. Never render a popover inside an `overflow: hidden` ancestor that clips it.
- Tooltips shown on hover or focus must be dismissible without moving the pointer, stay visible while hovered, and remain until the person dismisses them, moves hover or focus away, or their information is no longer valid (1.4.13). They are not the only place for essential information.

### Route changes in single-page apps

Client-side navigation does not reset focus or announce anything. On a route change: update the document title, move focus to the new view's `h1` or to `main` (with `tabindex="-1"`), restore scroll on back and forward, scroll to the top on new navigation.

## 7. Keyboard patterns for custom widgets

Native elements already behave like this. Custom widgets must implement it.

| Widget | Keys |
|---|---|
| Dialog | Tab and Shift+Tab stay inside, Escape closes |
| Tabs | Arrow keys move between tabs (wrapping), Tab exits to the panel, Home and End jump to first and last |
| Menu button | Enter, Space or Down arrow opens and focuses the first item, Up arrow opens and focuses the last, arrows navigate, Escape closes and refocuses the button |
| Disclosure or accordion | The header is a `<button aria-expanded>`, Enter and Space toggle |
| Combobox | Down arrow opens or moves into the list, Enter accepts, Escape closes and returns to the input, typing filters |
| Listbox or radio group | Arrow keys move selection, one Tab stop for the group |
| Single-line input | Enter submits its form natively |
| Textarea | Enter inserts a newline. A modifier plus Enter submits only if you implement it |

Tabs choose an activation mode: automatic (the panel switches on arrow focus) when panels render instantly, manual (Enter or Space to activate) when switching is expensive.

## 8. Shortcut conflicts

Custom shortcuts must not collide with the operating system, assistive technology or the browser.

- Operating system: modifier plus Tab, Enter, Space or Escape, Meta plus a single key, Alt plus function keys.
- Assistive technology: Caps Lock, Insert or Scroll Lock plus any key (screen reader commands), Control plus Option plus any key on macOS (VoiceOver), and every single key in a screen reader's browse mode (H, K, T and so on).
- Browser: Ctrl or Cmd plus L, T, W, F5, F6, F11 and similar.
- Single-character shortcuts must be turned off, remapped to include a modifier, or active only while the relevant component has focus (2.1.4).
- Prefer an application-specific modifier combination. Document the shortcuts and give them a discoverable help panel.
- The same holds for keyboard handling in a terminal interface.
- Custom Enter shortcuts in web text fields must respect IME composition: do not submit while a composition is in progress.
- Never rely on hover alone for an action. Never block system gestures (back swipe, control center).

## 9. Accessible names

The order in which a name is computed is listed once, in `screen-readers.md` (section 6).

- Prefer visible text or `aria-labelledby` over `aria-label`. An invisible label drifts out of date and translation tools treat it inconsistently.
- Icon-only buttons have a name, and the icon is hidden: `<button aria-label="Close"><svg aria-hidden="true">...</svg></button>`.
- Label in name (2.5.3): the accessible name contains the visible text, ideally starting with it. A button that shows "Send" and is named "Submit message" breaks voice control ("click Send").
- `aria-label` on a plain `div` or `span` is ignored by most screen readers. Do not name generic elements.
- `aria-hidden="true"` removes an element and its whole subtree from assistive technology. Use it for decorative icons. Never on or above something focusable.
- `aria-labelledby` and `aria-describedby` that point at a missing id produce nothing, silently.

## 10. States and disabled

Native `disabled` removes a control from the tab order, blocks activation and is excluded from form submission. `aria-disabled="true"` only announces the state: you must block the action in code and style it.

- Use native `disabled` when the control is truly unavailable.
- Use `aria-disabled` only if it must stay focusable (for example so a tooltip can explain why). A natively disabled control suppresses pointer events and leaves the tab order, so a tooltip on it never opens for keyboard or touch people.
- Put the reason in visible text beside the control when you can.
- A pending submit button: mark it `aria-disabled` and ignore repeat clicks, because native `disabled` on the focused button drops focus to the page body.
- Expose toggle and expansion state: `aria-expanded`, `aria-pressed`, `aria-selected`, `aria-checked`, `aria-current`.

## 11. Common ARIA mistakes

| Mistake | Why it fails |
|---|---|
| `<button role="button">` | Redundant role, noise |
| `role="menu"` on a navigation list | `menu` promises application menu keys. Site navigation is `nav` with a list |
| A role with no key handling | A promise the control cannot keep |
| `tabindex` above 0 | Breaks the natural order |
| `aria-label` that omits the visible label | Breaks voice control |
| `aria-live="assertive"` on a success message | Interrupts for nothing. Use a polite status |
| `aria-hidden` above a button, link or input | The control is focusable but unannounced |
| Decorative `alt` text on a decorative image | Noise. Use an empty `alt` |

## 12. Flex and grid text runs

Two inline spans can read as one phrase. Make their parent a flex or grid container and the same markup can reach assistive technology differently:

- The phrase splits. Every in-flow child of a flex or grid container becomes an item and is laid out as its own block. In the source's testing WebKit exposes each separately and VoiceOver on iOS in Safari stops on each (behavior can change between releases: recheck), so a message header of an author and a time costs a swipe per piece.
- The words glue together. A run of only white space between flex or grid children is not rendered, so the text the browser exposes has no space between them. Adjacent items can be spoken as one word ("Ada6:37 PM").

Neither shows on screen, because `gap` draws the visual space. Engines differ, so a desktop Chrome check can miss both. Confirm in Safari with VoiceOver, on iOS, or in the Accessibility Inspector, which lists the elements VoiceOver stops on.

Report a glued word against 1.3.1 (the word boundary is information the presentation shows and the text does not carry). A phrase split into several stops does not change the order, so report it as a minor usability finding. Use 1.3.2 only when `order`, `row-reverse` or grid placement makes the visual order differ from the source order in a way that changes the meaning.

Fixes:

- Wrap the pieces of one phrase in a single inline element and make that element the one flex or grid child.
- Where items must stay separate, put a separator that is not a space (a comma) inside one item or in a visually hidden span. A trailing space inside an item is removed with the rest of the trailing white space. Do not put the separator in an `aria-hidden` element.
- Do not rely on `gap`, `margin` or `padding` for the word boundary.

```html
<!-- two flex items, two stops, "Ada6:37 PM" -->
<div class="msg-header"><span class="author">Ada</span><span class="time">6:37 PM</span></div>

<!-- one flex child holding one phrase, with a real separator -->
<div class="msg-header"><span class="msg-meta"><span class="author">Ada</span>, <span class="time">6:37 PM</span></span></div>
```

Check: does a flex or grid row split a phrase into several stops? Do adjacent words run together in speech? Is a boundary carried only by `gap` or margins?
