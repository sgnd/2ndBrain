# Type and text

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

How text is set, from the scale to wrapping and loading. The project's type scale and fonts come first. Never propose a new typeface unless the task asks for a type change.

This file adapts that source's typography reference, and also text from emilkowalski/skills (apple-design, MIT), nextlevelbuilder/ui-ux-pro-max-skill (MIT) and jakubkrehel/skills (the better-typography skill, MIT, pin 672ae44ace6a). See `../SOURCES.md`.

## Exact and heuristic

Exact values, a miss is a finding: unitless line height, body weight 400 or heavier below 18px, a 45 to 75 character measure on prose, 16px minimum on web inputs on iOS Safari (verify on the target version), tabular figures on changing numbers.

Heuristics, report only where they break the project's own scale: tracking, pairing, scale ratio.

## 1. Roles, then a scale

State the roles the interface needs (display, heading levels, body, label, caption, data, code), the intended contrast between them, the measure, and which faces and weights are authoritative. Use the fewest roles and families that make hierarchy obvious.

- Build hierarchy from size, weight, space and tone together. Size alone cannot carry it.
- Name roles by purpose (`text-body-sm`), not by value, so the rules survive other people.
- Heading sizes descend with level. A subordinate heading never outweighs its parent. A heading is not smaller than body text unless it is a deliberate overline.
- Same role, same values, on every screen and in every state.
- A starting scale if the project has none (px): 12, 14, 16, 18, 24, 32, 48. Product UI uses a fixed role scale. Marketing display type may be fluid with `clamp()`.
- Use `rem` so the reader's browser font size still applies. Do not set root font size in `px`.
- A second family needs a clear job the first cannot do. Two near-identical sans fonts read as a mistake. A serif headline over a sans body reads as deliberate.
- Prefer the platform system font before a custom face. It already carries optical sizing and tuned tracking tables. Override only with a reason.

## 2. Size floors

| Text | Floor |
|---|---|
| Long-form body on web | 16px |
| UI text in inputs and menus | 14px, and inputs 16px on mobile |
| Captions on the web | 13px, rarely below 12px |
| Native body | the platform body style. On iOS the default body size is about 17 pt and the smallest caption style about 11 pt at the standard text size. Other Apple platforms differ: confirm the values in Apple's typography tables for the platform and OS version you target |

On the web, not below 12px for anything people must read, because smaller text fails many readers at normal zoom. This is a web rule. Native text follows the platform's text styles: the smallest iOS style (about 11 pt at the standard size) is the platform's own floor and is for secondary labels, so use a style for it and keep anything people must read at the footnote style or larger. Do not replace a text-size role with a fixed value in native code, because it stops following the person's reading size (see `native-apple.md`).

## 3. Line height, measure, tracking

| Setting | Value |
|---|---|
| Display text | 1.05 to 1.1 |
| Headings | 1.2 to 1.3 |
| Body | 1.5 to 1.6 |
| Anything wrapping to three lines or more | at least 1.4, even in a height-limited row |
| Line height unit | unitless, so it scales with font size |

- Wider lines need more leading. Taller scripts (Thai, Vietnamese, Devanagari) need more still.
- Serif body gets slightly more line height than sans.
- Measure: prose 45 to 75 characters (60 to 75 on desktop, 35 to 60 on a phone). Cap with `max-width` in `ch`. Interface text is `text-align: start`. Justified text belongs only in specific editorial layouts.
- Tracking is size specific. Large display wants slightly negative tracking, about -0.01em to -0.02em at 24px and up. Body stays at 0. Small uppercase labels, if the project uses them, take about +0.05em. Use `em`, not `px`. Floor of -0.04em.
- Do not disable kerning.
- Light text on a dark surface reads heavier optically. Compensate on three axes: a little more line height, a little more tracking, and one weight step lighter or heavier as the face needs. Check by eye.
- Paragraph rhythm is space between paragraphs or first-line indent, not both.

## 4. Wrapping and truncation

- `text-wrap: balance` for headings and short centered blocks. Not for paragraphs (some engines stop after about six lines). `text-wrap: pretty` for body: it pulls a word down beside a lone last word. Both are progressive: a browser that ignores them keeps normal wrapping.
- Break a heading by hand only between phrases, and check the break at every width.
- `overflow-wrap: anywhere` on emails, URLs and IDs. Do not use `word-break: break-all` on normal prose.
- `white-space: nowrap` on labels and badges that would look broken in two lines, with a decision about what yields instead.
- A flex or grid child holding text needs `min-width: 0` (and `minmax(0, 1fr)` on grid tracks), or the text pushes siblings off the row.
- Single-line truncation: `overflow: hidden; text-overflow: ellipsis; white-space: nowrap`. Multi-line: `-webkit-line-clamp` with `display: -webkit-box; -webkit-box-orient: vertical; overflow: hidden`.
- Per field, choose how a long value behaves:

| Behavior | Use for |
|---|---|
| Wrap | Names and titles the person needs in full to identify something. Two lines is fine, four means the column is too narrow |
| Truncate at the end | Secondary metadata whose start carries the meaning: description, preview |
| Truncate in the middle | Values that differ at the end: file names, long emails, paths, hashes |
| Clamp | Multi-line previews in cards so card heights stay predictable |
| Do not truncate | Numbers, amounts, dates, anything people compare |

Every truncation has a way back to the full value (tooltip that keyboard users reach, detail view, expand).

## 5. Numbers and punctuation

- `font-variant-numeric: tabular-nums` on timers, counters, prices, table columns and anything that updates live. Leave prose figures proportional.
- A number never separates from its unit across lines (use a non-breaking space).
- Use typographic characters in rendered text: the ellipsis character, curly quotes, en dash for ranges, em dash. Code keeps straight quotes.
- Keep text in natural case and set case with `text-transform`, so a redesign does not rewrite copy.
- Format numbers, currency, dates, relative time and plurals with the locale tools (`Intl`), never hand-built strings. See `states.md`.
- Never render `null`, `undefined`, `NaN` or `0.30000000000000004`.
- Keep product names, commands and identifiers as written when a page is machine translated: mark them with the HTML attribute `translate="no"` (see MDN).

## 6. Underlines, selection, inputs

- Link underlines: `text-underline-offset` and `text-decoration-thickness` tuned or `from-font`. Keep `text-decoration-skip-ink` at its default. A dotted underline hints extra information (an abbreviation).
- Keep text selectable. `user-select: none` belongs on drag or gesture surfaces and controls, never across the interface.
- Theme the browser surfaces you did not draw: text selection color, caret color, scrollbars, focus ring, tabular numerals. Shipping browser defaults here is the cheapest signal that a page was assembled, not built. Keep selection legible.
- Inputs at 16px on iOS Safari (verify on the target version). Two fixes hold 16px: size the input up on mobile, or keep 16px and scale it down visually with a transform. Say which one you chose.
- Placeholder is an example of the format, not a label and not an instruction.

## 7. Trim and optical alignment

- Buttons and badges sit low because fonts reserve space above and below letters. `text-box: trim-both cap alphabetic` trims it as a progressive enhancement (check browser support for the project's targets). Put it on the label element, not on a flex container: in an inline-flex button the text is an anonymous item and trim on the button does not reach it. Wrap the label in a block-level span.
- Centered capitals are not a centered word. Most of a mixed-case label sits in the x-height, so a trimmed label can still look low. Judge real labels at every size the control ships.

## 8. Font delivery

- Load every face and weight the design uses and no others. Browsers fake a missing weight or italic and distort the face.
- Use `font-display: swap` or `optional` so text is never invisible. Provide a metric-compatible fallback to limit reflow. Preload only the critical faces.
- Subset to the characters needed where the license allows. Self-host fonts where privacy matters, since a third-party font host sees every visitor.
- Properties over raw tags: `font-weight: 650`, not `font-variation-settings: "wght" 650`. `font-variant-numeric: tabular-nums`, not a raw feature tag. Leave `font-optical-sizing` at `auto`. Keep raw tags for custom axes and features with no property.
- Antialiasing flags go once on the root, not per component.

## 9. Language

- Set `lang` on the document so quotes, hyphenation, pronunciation and fonts are right. Hyphenation (`hyphens: auto`) needs it.
- Text must survive the reader's text-size setting and 200% zoom. See `check-accessibility`.
- Never bake words into pictures. Every word is live text.

## Type checks

| Pattern in the code | Fix |
|---|---|
| `line-height` in `px` or `rem` | Unitless |
| `letter-spacing` in `px` | `em` |
| Body `font-size` in `px` | `rem` |
| Weight 100 to 300 on text under 18px | 400 or heavier |
| `text-wrap: balance` on a paragraph | `text-wrap: pretty` |
| `text-align: justify` in app UI | `start` |
| Timer, counter, price or number column without tabular figures | Add them |
| `...` or `--` in rendered strings | The proper characters |
| Fixed height on a box holding text | `min-height` |
| `font-synthesis: none` on interface text | Remove, unless the fallback stack was verified |
| An input under 16px with no mobile override | One of the fixes in section 6 |
