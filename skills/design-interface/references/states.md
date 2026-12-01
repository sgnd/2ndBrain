# States of a component

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

A component is not finished until every state it can be in has a design. Demo data is chosen, usually without anyone noticing, to make the design look good: names that fit on one line, every optional field filled in, counts that never need a separator. This file undoes that choice.

The state list, the field recipe and the worst-case catalog are adapted from nutlope/hallmark (MIT) and emilkowalski/skills (break-ui, MIT), with edge-case and error lists from the harden and polish references of impeccable. The full state matrix, the order of work and the right-to-left, large-text and light/dark columns are written by us. See `../SOURCES.md`.

## 1. The state matrix

Fill a row for each component. A cell may say "not applicable", never "forgot".

| State | Question to answer |
|---|---|
| Default | What is the resting design? |
| Hover | One signal (a color step, a small lift or a border step). Pointer devices only |
| Focus | A visible ring, instantly, 3:1 against the element and the page. See `check-accessibility` |
| Pressed | Feedback on pointer down: a small scale or one step darker |
| Disabled | What shows and why it is unavailable. Native disabled attribute, or an ARIA disabled flag if it must stay focusable, plus reduced emphasis, plus a pointer change. Say why near the control |
| Loading | Does the label stay readable and does the width stay put? Inline progress, not a layout jump |
| Empty | First use, nothing matches, filtered to nothing, no permission and failure are different screens |
| Error | What failed, why if known, how to recover. Never color alone |
| Success | The result itself. No success state where no request was made |
| Partial data | Some optional fields filled and others not in the same list. Do rows still align? |
| Long text | The longest value the backend accepts |
| Short or missing text | One letter, empty, only an email |
| Many items | A list long enough to hurt (try 1,000 rows). Virtualize or paginate when the measured cost or the length demands it, and say which |
| One item | Singular wording, a grid that does not look broken |
| Selected, expanded, current | Each distinct from default without relying on color |
| Read-only | Different from disabled, visually and semantically |
| Offline or slow | Message and retry |
| No permission | Does the row still lay out the same? Explain why |
| Right to left | Mirrored layout, icons, order of trailing actions |
| Large text and zoom | No clipping at the largest text size or 200 percent |
| Light and dark | Every state in both themes. See `color-and-themes.md` |

A disabled control near the person's attention says why it is disabled.

## 2. The field recipe

For text inputs, textareas, selects and comboboxes.

- The border never changes width. State moves to `background-color`, `border-color`, `outline` or `box-shadow`. Reserve a transparent outline at rest so the ring appears without a shift. Never animate `border-width`, `padding` or `height`, and never animate the ring.
- Edge contrast: the field boundary needs 3:1 against its surroundings (a hairline rule never has it).
- Height matches the button beside it (44 to 52px on marketing pages; about 40px is acceptable only in a dense tool used with a pointer alone, never on touch). Vertical padding is `(height - line height) / 2`.
- Reserve a right-edge slot of about 24px for a clear button, an error glyph or a spinner, so nothing reflows when one appears.
- Label 4 to 8px above. Helper text about 4px below, quieter, in a line that reserves `min-height: 1lh`. The error replaces the helper in that line, it does not add a second line.
- Error: error color on the border, the message in the helper line, an error icon, `aria-invalid`. Success only after a real check returned, and it clears when the person edits.
- Textarea: `resize: vertical` and a sensible minimum height. Select: native, with a custom chevron on a wrapper, and fully custom only if it keeps native keyboard and screen-reader behavior. Checkbox and radio: native with `accent-color`, styled by state in CSS, never toggled by script. A switch is a checkbox with the same contract. Range: thumb takes focus and has a 44px hit target.
- Validate once a field has been touched and left, then on every input. Report empty required fields on submit. Do not flag a field before the person finished with it. Keep submit enabled and show what to fix on click: disable it only while the request is in flight.
- A failed submit shows the form again with every value kept.
- Forgiving formats: trim spaces, ignore hyphens and brackets in numbers and codes, accept accents and apostrophes in names. Never block paste.

## 3. Loading, empty, error, success

- Skeletons where the shape of content is known (lists, cards, tables). They match the final layout. A spinner only inside a button, next to the original label. Do not show a flashing indicator for near-instant work, and do not leave a long wait unexplained. Over a second, show progress or a skeleton.
- Loading text names the real operation. Determinate progress where available, and never fake progress.
- Empty: one line naming what is empty, one line on why it matters or what fills it, one action. Never a bare "No results". Distinguish first use, no results, filters, permissions, failure.
- Error: what failed, why when known and useful, how to recover. No internal codes as the primary message. Do not promise a cause or fix the system cannot know. Keep the person's input. Do not block the whole interface when one part fails.
- Success: confirm the completed outcome. Routine success is brief. Reversible actions run at once and offer undo for 5 to 10 seconds. Irreversible ones (delete an account, drop a table) keep a confirm where the person types the name of the thing being destroyed.
- Handle each network status on purpose: 400 shows validation, 401 sends to sign-in, 403 explains permission, 404 shows not found, 429 a rate message, 500 a generic error with a way to get help.
- Prevent double submission: disable the action while pending (see the field recipe for the focus caveat), handle races, use optimistic updates with rollback where it helps.
- Time-limited actions have a warning and a way to extend.

## 4. Worst-case data

Test the realistic worst case for every value the component renders, not nonsense. Each value must be something a real person could produce, or the true limit from the validation schema, database column or API. If you find no limit, that is a finding: "no limit found". Use `example.com`, `example.org` or `.test` for emails and URLs so a fixture never points at a real inbox.

Method:

1. List every rendered value with its source, type, limit and whether it is optional. Include counts in headers, relative times, badge text, labels that come from data, tooltips, avatars and the list length.
2. Build one worst-case fixture shaped exactly like the demo data and let the first few rows hit different failures. Also cover empty, one, and huge.
3. Change the data at its entry point (fixture, mock, props, API stub), never hand-edit markup to fake a break.
4. Check at the real container width, at 320px, at the widest layout, at 200 percent zoom, in dark, and in right-to-left.
5. Report before fixing: severity (Broken, Ugly, Fragile), value, what happens, the fix. Keep the fixture afterward as a regression test.

Catalog of values that break things:

| Kind | Values and what they break |
|---|---|
| Names | A long hyphenated name with diacritics (wraps, hyphen is a break point). A name with a suffix such as "III" (naive initials give "CI"). A very short name (one or two letters). A leading accented capital. Stacked Vietnamese diacritics (clipped by tight line height with `overflow: hidden`). A CJK name with no spaces. An Arabic-script name (RTL). A name with an apostrophe and accents. Lowercase particles ("de la Cruz"). All lowercase. An emoji first (`charAt(0)` returns half a surrogate pair). A joined emoji sequence (length is 7 or more). Leading, trailing and repeated spaces. A missing name with only an email |
| Identifiers | A very long email with a long domain (pushes siblings off the row). The shortest email. Plus-addressing. Many subdomains. A long URL with a query. A UUID (middle truncation). A long file name with brackets and a version and extension (end truncation hides the part that differs). A camera file name. Handle extremes |
| Labels from data | A long job title in a secondary slot. A long status badge. A German compound word (30 characters, no spaces). A French expansion (about 30 percent longer). Twelve tags (a wall: needs a "+8" overflow). One tag wider than its container. Untitled, empty or whitespace-only titles (zero-height row). Markup characters and entities (must show as text). A newline in a single-line field. A 2,000-character description |
| Numbers | 0 (zero states, division by zero), 1 (plurals), 1284 (separator), 1000000 (width, compact form), a big currency amount, a negative number, `0.1 + 0.2`, 142 percent and -3 percent on a bar (past bounds), null, undefined, NaN, `1.284` in German versus `1,284` in English, a live value changing from 99 to 100 (jitter without tabular figures) |
| Collections | 0 items, 1 item, exactly a page and a page plus one (off by one, empty page 2), 1,000 or more unpaginated, one item ten times the size of the others (stretches grid rows), identical names |
| Time | Now ("0 seconds ago" instead of "just now"), 12 days, 11 months, 3 years (switch to an absolute date after about a week), a future date ("in 3 days" not "-3 days ago"), the epoch date, a time that falls on a different day in UTC and in the person's zone, a duration of 1,284 hours (roll up to days) |
| Media | An avatar URL that 404s, no avatar at all (initials fallback and size parity), a very wide and a very tall image, a transparent or dark logo on a dark theme, a slow image (layout shift without dimensions) |
| Situation | Loading, an API error with the raw message, partial data, every status at once (badge widths vary), no permission, the current user in the list ("You" labels, actions that do not apply to yourself), a second finger or a cancelled pointer mid-drag |
| Environment | Container at 320px, a 280px sidebar placement of a component made full width, 2560px wide (lines too long), 200 percent zoom or a large text setting (fixed heights clip), dark mode (hardcoded colors, invisible borders and logos), `dir="rtl"`, a touch device (hover-only actions are unreachable) |

## 5. Failure signatures and fixes

| What you see | Cause | Fix |
|---|---|---|
| Avatar or icon squished into an oval | Flex child shrinking | `flex-shrink: 0` on fixed-size boxes |
| Text overflows its box | Flex or grid child with `min-width: auto` | `min-width: 0` on the text column, `minmax(0, 1fr)` in grid |
| An email or URL runs past the edge | No break opportunities | `overflow-wrap: anywhere` on that element |
| A trailing action (menu, button) is pushed off | Middle content took all the space | `min-width: 0` on the middle, `flex-shrink: 0` on the action |
| A badge wraps to two lines | Badge allowed to shrink | `white-space: nowrap; flex-shrink: 0` and decide what yields |
| Avatar centered against a three-line name looks adrift | Center alignment on rows of varying height | Top align once text can wrap |
| Last row cut mid-glyph at a hard edge | Fixed-height container, no fade or scroll cue | Visible scrollbar or fade mask |
| A long word breaks mid-word in a heading | `word-break: break-all` | `overflow-wrap: anywhere` breaks only when needed |
| Wrong initials, or a broken glyph for an emoji | Indexing by code unit | Segment by grapheme (`Intl.Segmenter`), first plus last word skipping suffixes, fallback icon |
| An orphaned dash or empty line where an optional field was | A placeholder rendered for a missing value | Omit the line or reserve its height on purpose |
| "1 members", "0 member" | Hardcoded plural | `Intl.PluralRules` or a separate string per count |
| Numbers jitter, columns misalign | Proportional figures | Tabular figures |
| `NaN`, `undefined`, long floats | Raw value rendered | `Intl.NumberFormat`, guard null |
| A translated button label overflows | Fixed width | Content width with a minimum |
| Tall scripts clipped | Tight line height with overflow hidden | Looser line height or no clipping on text boxes |
| Broken image icon in an avatar | No error fallback | Initials fallback |
| Truncated text with no way to read it | Ellipsis and nothing else | Tooltip or title and the full value elsewhere |
| Scrolling 1,000 rows stutters | Every row rendered | Virtualize or paginate |
| Raw `<b>`, `&amp;` or `**text**` shown | Wrong escaping layer | Escape once at render. Never inject user data as HTML |

## 6. Locale and plural pitfalls

- Use the platform's locale formatters for numbers, currency, dates and relative times (`Intl` on the web, the platform formatters on Apple platforms). Hardcoded separators are wrong for half the world.
- Plural rules differ by language: a language may have one, two or six forms. Use the proper plural tool, not `count !== 1`.
- Write complete translatable messages, not concatenated fragments. Keep variables structured so translators can reorder them.
- Pick the interface language from the person's saved choice, then from the browser or system language list. A network address tells you where a device is, not which language its owner reads.
- Persian and Arabic locales use their own digits and often their own calendars. Let the locale formatter decide.
- Test with a pseudo-locale (long, accented) and with right-to-left.
