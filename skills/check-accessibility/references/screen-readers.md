# Screen readers: names, announcements, alt text, simulation

Use the project's components first. Adapted from the `screen-reader-lab` skill of Community-Access/accessibility-agents (MIT) for the simulation method, the `accessibility-engineering` checklist of addyosmani/agent-skills (MIT) and the better-accessibility skill of jakubkrehel/skills (MIT, pin 672ae44ace6a: the ordered decision for announcing a change and the rules after it). See `../SOURCES.md`.

## 1. Hiding text from sight but not from the reader

The canonical pattern keeps content in the accessibility tree while hiding it visually:

```css
.sr-only {
  position: absolute; width: 1px; height: 1px; padding: 0; margin: -1px;
  overflow: hidden; clip: rect(0 0 0 0); clip-path: inset(50%);
  white-space: nowrap; border: 0;
}
```

- Use 1px boxes, not 0, because some screen readers skip zero-sized elements. `nowrap` stops words being read as one string.
- Never use `display: none` or `visibility: hidden` for this: both remove the content from assistive technology.
- Use it for context sighted people get from layout: "Opens in a new tab", table captions, an icon-only control's label where an attribute is not an option.
- To hide from everyone, use `hidden` or `display: none`. To hide only from assistive technology (a decorative duplicate), use `aria-hidden="true"`, and never on or above a focusable element.

## 2. Announcing a change

Work down this list and stop at the first match.

1. Focus moves there anyway (an opened dialog, the first invalid field): nothing extra. The focus move is the announcement.
2. The message is tied to one control (a field error, a character count): `aria-describedby` on the control.
3. Non-urgent and not tied to a control (a saved message, a result count, a loading state): `role="status"`, which equals a polite live region.
4. Urgent and not tied to a control (a form-level failure, an expired session): `role="alert"`, which interrupts.

Rules:

- For repeated polite updates, render a stable empty region first and change its text later. Inserting a region together with its content is announced inconsistently. Test alerts inserted dynamically: support varies.
- Default to polite. Assertive interrupts what the person was reading.
- Keep messages short and self-contained. `aria-atomic="true"` re-reads the whole region.
- Never move focus to a toast. Announce it and leave focus where the person is working.
- Loading: `aria-busy="true"` on the updating region, announce "Loading..." politely, then announce the outcome ("Loaded, 12 results").
- Do not announce on every keystroke. Debounce.
- Route changes: update the title and move focus (see `keyboard-focus-aria.md`).
- Changed counts and badges: announce a complete contextual phrase ("3 unread messages"), not the bare number, without moving focus.

## 3. Alt text by purpose

| Purpose | Alt | Example |
|---|---|---|
| Decorative, or the same as adjacent text | `alt=""` (empty but present) | A logo beside the company name in text |
| Informative | The meaning it adds | "Ticket QR code" |
| Functional (the image is the link or button) | The action or destination | A search icon: "Search", not "magnifying glass" |
| Image of text | The exact text (better: real text) | "50% off everything" |
| Complex (chart, diagram) | A short summary in alt, the full data as a table or text nearby | "Revenue by quarter, described below" |

A missing `alt` is worse than an empty one: screen readers read the file name.

## 4. SVG, icons, video, audio

- Decorative SVG: `aria-hidden="true"`.
- Meaningful inline SVG: `role="img"` plus `aria-label`, or a `<title>` as the first child referenced by `aria-labelledby`. A plain `<img src="icon.svg" alt="...">` is the most reliable delivery.
- A meaningful icon beside visible text is hidden. The same glyph can be decorative in one place and the only label in another: decide by use, not by the glyph.
- Prerecorded video has captions (1.2.2), prerecorded audio a transcript (1.2.1). No autoplay with sound (1.4.2). Controls always render and work by keyboard.
- Charts: a short summary naming the key insight, a data table alternative, focusable and keyboard-operable data points where interaction exists, and tooltips that keyboard users can reach. Maps: a named region, a text summary, a feature list that follows the filters, keyboard pan and zoom with buttons.

## 5. Structure that helps navigation

- Headings describe their sections. Landmarks are labeled when repeated.
- A table of data uses `th` with `scope` and a caption. Layout tables are avoided on the web.
- Lists are real lists. If CSS removes list styling in a browser that then drops the list role, restore it where the list matters.
- Link text makes sense out of context. Avoid repeated "Read more" with no distinguishing text.
- Sortable columns expose `aria-sort`.

## 6. Simulating narration (a labeled estimate)

When you have no screen reader, you can simulate narration from the markup. State clearly that it is a simulation based on the ARIA and name computation rules, and that real screen readers differ between products and browsers, so real testing is still required.

Modes:

1. Reading order: walk the tree top to bottom, following `aria-owns`, skipping `aria-hidden` and `display: none` parts. For each element say role, name, state (expanded, checked, disabled, pressed), and description.
2. Tab order: visit only focusable elements in DOM order, respecting `tabindex`.
3. Headings: list headings in order with levels. Flag skipped levels, no `h1`, several `h1`.
4. Forms: list every control with its label. Flag a control with no label or no required indicator.

Accessible name precedence for the simulation: `aria-labelledby` (concatenate), then `aria-label`, then the native label (`<label for>`, wrapping label, `alt`, `legend`, `caption`, `figcaption`), then content for roles that take a name from content (button, link, heading), then `title`, then `placeholder` as a last resort. If no name results, write: "no accessible name: a screen reader announces only the role, or skips it".

Report: elements with no name, ARIA problems, tab order problems, heading problems, labeling gaps, and the fix.

## 7. Real testing

- macOS and iOS: VoiceOver. On macOS toggle it with Cmd+F5. The rotor (Ctrl+Option+U) lists headings, landmarks, links and form controls. Navigate by heading with Ctrl+Option+Cmd+H.
- Windows: NVDA (free) or JAWS. Linux: Orca. Android: TalkBack.
- VoiceOver does not run in the iOS Simulator. Test VoiceOver on a device.
- Test the browser and screen-reader pairs your people use (Safari with VoiceOver, Chrome or Firefox with NVDA are common).
- Record which pair you used. If you did not test, write "not verified".
