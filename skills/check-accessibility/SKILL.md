---
name: check-accessibility
description: Read before building, auditing or fixing anything people see or touch, web or Apple platforms. It covers keyboard and focus, screen readers and names, forms, contrast, motion, zoom and text size, Dynamic Type, Voice Control and Switch Control, against WCAG 2.2 AA.
---

# Check accessibility

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

This skill makes an interface usable by people who navigate by keyboard, screen reader, voice, switch, zoom, large text, reduced motion or high contrast. It is a method for building it right and for auditing what exists. It reports each failure against a criterion and a task a person cannot finish, and it fixes the cause, not the symptom.

Use the project's own tokens, components and conventions before any value from this skill. A project's accessible component (a dialog, a menu, a focus ring) is the first choice. Numbers here are the requirement or a starting point where the project has none.

## When to read this

- You build or change anything with a visible or touchable surface: pages, components, forms, native screens, emails.
- A report says "the screen reader cannot read this", "I cannot tab to it", "it is too small", "I cannot read it".
- Before shipping a UI change, and as part of any review of one.
- You audit an existing interface, triage automated findings, or fix confirmed violations.

Read `design-interface` next to this skill for layout, type, color and states. Where the two disagree on keyboard, screen reader, contrast or text-size behavior, this skill wins.

## Principles

1. Native first. Use the platform's own element or control. The first rule of ARIA: do not use ARIA when a native element does the job. A role is a promise of the full keyboard model, states and behavior. No ARIA is better than wrong ARIA.
2. Criteria, not taste. A finding cites a WCAG 2.2 level A or AA criterion by number, or a concrete task an assistive-technology user cannot finish. AAA criteria, pattern-guide conventions and preferences are recommendations and never high severity.
3. Two walks, always. Walk it keyboard only, then walk it with a screen reader (or its simulation, labeled as a simulation). Automated tools are a smoke test and find only part of the problems.
4. Say what you verified. Name the browser and assistive technology pair, or the device, or write "not verified". A simulated narration is not a test on a real screen reader.
5. Fix the root cause, then add ARIA only as a bridge, then retest.

## Method

### 1. Scope the surface and the platform

State what you check: a component, a screen, a flow, an email. Name the platform: web (which browsers), iOS, iPadOS, macOS, email. List the states to cover: default, error, empty, loading, open dialog or menu, narrow width, large text, dark. If the scope is too large to inspect, narrow it to one complete flow and say what you excluded.

### 2. Automated pass (optional, ask first)

Automated checks find only part of the real problems and cannot judge keyboard or screen reader behavior. Run them to find the obvious ones, then do the walks. A tool that fetches packages: a request that names it is the yes to adding it. Show the exact command with the pinned version and what changes in the project files. If the person gave that exact command themselves, with a pinned version (for example `npx pa11y@8.0.0 <url>`), or says yes to the one shown, run it and do not ask again. A command without a pinned version (`npx pa11y <url>`) is shown again with the version pinned and waits for a yes. Do not report a clean run as conformance.

- Web: the browser's built-in audit panel and accessibility tree first. A command-line checker (an axe-based one, or an HTML-rule checker such as `pa11y`) when the person named it or says yes. Write the exact version in the command you show them, taking it from the project's lockfile if the tool is already a dependency, and run nothing unpinned. If no lockfile pins it, name the version you propose, say where it came from (your own knowledge, not checked online, unless the person gave it), and let the person confirm or change it, then run it.
- Apple: the Accessibility Inspector audit in Xcode, and an accessibility audit in UI tests where the project has them.
- Group findings by severity: critical (blocks a screen reader entirely: empty buttons, fields with no accessible name at all, missing names on informative images), serious (low contrast, a label that is vague or leaves out the visible text), moderate (heading skips, redundant ARIA), minor. Check each one is real by inspecting the element. Discard false positives.

### 3. Keyboard walk

Without a mouse or touch: Tab and Shift+Tab through the whole flow, Enter and Space to activate, Escape to close, arrow keys inside composite widgets. Pass when all of this holds:

- Every control and every function is reachable and works.
- The focus indicator is visible at every stop, against every background.
- The order matches the visual and reading order. No positive `tabindex`.
- No keyboard trap. Dialogs hold focus while open and return it to the trigger on close.
- A skip link is the first stop where repeated navigation precedes the content.
- Sticky headers and footers never hide the focused control.
- Single-key shortcuts can be turned off, remapped or are active only on focus. They do not collide with the operating system, screen reader or browser keys.
- A route change moves focus and updates the title.

Detail and recipes: `references/keyboard-focus-aria.md`. Apple keyboard and switch behavior: `references/apple-platforms.md`.

### 4. Screen reader walk

Walk by reading order, by Tab, by headings, by landmarks, by links and by form controls. For every control check name, role, state and value. Pass when:

- Every interactive element has an accessible name that includes its visible label text.
- Headings describe their sections and form a sensible outline. There is one primary `main` landmark and repeated landmarks are labeled.
- Images have alt text by purpose: empty for decoration, the meaning for information, the action for a functional image.
- Dynamic changes are announced through the right mechanism (focus move, field description, polite status, alert), without moving focus to a toast.
- One phrase is one stop. Pieces of one phrase inside a flex or grid row are read as one phrase and keep their spaces.
- Decorative icons are hidden from the accessibility tree, never an element that can take focus.

Detail: `references/screen-readers.md`.

### 5. Visual walk

- Contrast measured on the rendered pair: text 4.5:1 (3:1 for large text), meaningful icons, control edges and focus indicators 3:1, both themes, all states.
- Color is never the only cue (error, selected, status, link in text, chart series).
- Zoom to 200 percent and reflow at 320 CSS px width (a 1280px window at 400 percent). No clipping, no overlap, no horizontal scroll for text content. Text spacing overrides do not break it.
- Largest text size on the platform (including the accessibility sizes on Apple) does not clip, truncate meaning or overlap.
- Reduced motion: movement replaced by opacity changes, no parallax, autoplay or looping motion that cannot be paused, no flash above three per second.
- Forced colors, increased contrast, reduced transparency and bold text settings do not erase boundaries or meaning.
- Targets: at least 24 by 24 CSS px with the spacing rule on the web (the AA floor), and 44 by 44 points or CSS px as our design target (Apple requires 44 points, Android 48 dp).

Detail: `references/contrast-and-tokens.md` and `references/motion-and-zoom.md`.

### 6. Forms, content and cognitive load

- Every field has a visible label bound to it, a purpose-specific `autocomplete` token where it asks about the person, and a correct input type.
- Errors are specific, next to the field, linked by description, announced, and never color alone. The first invalid field or an error summary gets focus on a failed submit.
- Do not block paste, because password managers and people with motor or memory difficulty depend on it. Do not require recalling or transcribing to sign in without an alternative (passkeys, password managers, a link), because it shuts out people who cannot do either. Do not ask for information already given in the same process.
- Time limits can be extended. Moving content over five seconds has pause, stop or hide.
- Plain language. One term per concept. Instructions are visible before the step that needs them.

Detail: `references/forms-and-errors.md` and `references/cognitive.md`.

### 7. Apple platforms

For SwiftUI and UIKit: names, traits, values and hints, grouping and reading order, rotor and custom actions, text styles that scale (Dynamic Type), Reduce Motion and the related display settings, Voice Control names, Switch Control reach, Full Keyboard Access, touch target size, light and dark and increased contrast, then test on a device with each setting on. See `references/apple-platforms.md`.

### 8. Triage and fix

| Level | Meaning | Example |
|---|---|---|
| Critical | Blocks a person from the task or from the screen entirely | A control or field with no accessible name at all, a keyboard trap, content unreachable by keyboard, flashing above three per second |
| Serious | Makes the task very hard or impossible for a group | Failing contrast, no focus indicator, a label that is vague or leaves out the visible text, large or looping movement that ignores reduced motion |
| Moderate | Causes confusion or extra effort | Heading skips, redundant ARIA, a poor error message, a small transition with no reduced-motion variant |
| Minor | Small friction or an enhancement | A missing language on a quoted phrase |

This table is the one severity scale; `references/web-audit.md` uses it and lists the items that are Critical or Serious on sight. Rank within a level by how many places a finding reaches and how much one fix buys: a token or shared component fix outranks the same symptom in one leaf. One root cause is one finding with all locations. Fix in this order: root cause with native markup or a native control, then ARIA as a bridge if the platform cannot say it, then retest the same way you found it.

### 9. Report

State the scope, platform and states checked, then the findings table (location, criterion or task, severity, what it does to a person, fix), then what you could not verify and why. Say what works well. Do not pad. A short report or no findings is a valid result. Format and checklist: `references/web-audit.md`.

## Quick fixes, most common first

| Symptom | Fix |
|---|---|
| A clickable `div` or `span` | A `<button>` for an action, an `<a href>` for navigation |
| An icon-only button | A name (`aria-label` or hidden text) that matches any visible text, and the icon hidden from the tree |
| `outline: none` | Restore the browser ring, or a verified `:focus-visible` ring with 3:1 contrast |
| Placeholder used as the label | A visible `<label for>`, the placeholder shows an example |
| Error shown as a red border | Text and icon, `aria-invalid`, `aria-describedby`, focus the first invalid field or a summary |
| A toast not announced | A stable `role="status"` region rendered first, text updated later |
| Low-contrast gray text | Measure the pair, change lightness until it passes in every theme |
| Clipped text at large sizes | `min-height`, wrapping, reflow to a column. On Apple, text styles and a stack that switches at accessibility sizes |
| An animation with no setting check | A gentler variant under reduced motion. Keep feedback, drop movement |
| A gesture-only action | A visible button or a custom action with the same result |
| A dialog that leaks focus | Native `<dialog>` with `showModal()`, or inert background plus focus return |
| Two flex children that read as one word | One inline element for the phrase, a real separator |

## Worked example

A settings row has a toggle drawn as a styled `div` with an icon, and "Saved" appears for two seconds after a change.

1. Keyboard walk: the toggle never gets focus. Fix: use a `<button role="switch" aria-checked>` or a native checkbox with the project's switch styling, so Space toggles it.
2. Screen reader walk: it reads as an unnamed group. Fix: the visible text "Email alerts" is its label (`aria-labelledby`), the icon is hidden, the state is spoken as on or off.
3. The "Saved" message vanishes on a timer and is not announced. Fix: a polite `role="status"` region that exists from the start, and keep the message long enough to read. Nothing needs focus.
4. Visual walk: the off-state track is `#9CA3AF` on white at 2.5:1. Fix: a darker track that reaches 3:1 against the surface, plus a position or icon cue so color is not the only difference.
5. Reduced motion: the thumb slides with a spring. Fix: under the setting, switch it with a short opacity or no travel.
6. Report one row per root cause, with what was tested (browser and screen reader pair) and what was not.

## Checks before saying "done"

1. I walked the flow keyboard only and with a screen reader (real or named simulation) and wrote down which.
2. Every interactive element has a name that contains its visible label, a role and its states.
3. Focus is visible, ordered, trapped only in open dialogs and restored on close.
4. I measured every text and control pair I changed, in every theme.
5. Nothing breaks at 200 percent zoom, at 320px wide, or at the largest text size.
6. Reduced motion is handled with a gentler variant, and nothing moves for over five seconds without a pause control.
7. Errors are announced and tied to fields. No color-only cue is left.
8. A drag, swipe or pinch has a single-pointer alternative.
9. On Apple platforms I tried Dynamic Type at the accessibility sizes, Reduce Motion, VoiceOver, Voice Control names and Switch Control reach, or I wrote which I could not test.
10. I did not claim conformance because an automated tool passed.

### Standards this serves

- Serves: WCAG 2.2 and ISO/IEC 40500:2025 (which adopts WCAG 2.2).
- Leaves: the accessibility test record per screen and criterion, and the accessibility statement, linked from the evidence register.
- How a standard maps to this work, and what an auditor asks for: `meet-standards`.

## What this skill does not cover

| Need | Read |
|---|---|
| Layout, type, color design, states, motion design, taste | `design-interface` |
| Component and rendering code on the web | `write-web` |
| Swift and SwiftUI code quality, concurrency, performance | `write-swift` |
| Writing the product's words and conversion copy | `grow-product` |
| Technical docs accessibility and text for agents | `write-docs` |
| Legal conformance claims and accessibility statements | Out of scope: ask a specialist |
| Office, PDF and ePub files, Windows and Android native, desktop Linux | Out of scope. The principles carry over, the checks differ |

## Reference files

| File | Read it when |
|---|---|
| `references/web-audit.md` | A WCAG 2.2 AA checklist by area, the manual test script, the report format, common excuses |
| `references/keyboard-focus-aria.md` | Keyboard, focus rings, dialogs, roving tabindex, key tables, shortcuts, names, disabled, ARIA mistakes, flex and grid text runs |
| `references/forms-and-errors.md` | Labels, errors, autocomplete, submit behavior, sign-in and multi-step rules |
| `references/contrast-and-tokens.md` | The contrast formula, thresholds, token-level audit, focus ring tokens, target size tokens, forced colors |
| `references/motion-and-zoom.md` | Reduced motion, timed content, flashing, zoom, reflow, text spacing, text size on the web |
| `references/screen-readers.md` | Accessible names, live regions, alt text, SVG, hidden text, narration simulation, how to test |
| `references/apple-platforms.md` | Dynamic Type, Reduce Motion and display settings, VoiceOver, Voice Control, Switch Control, keyboard, testing on Apple |
| `references/cognitive.md` | Plain language, memory, distraction, timeouts, authentication, multi-step flows |
| `references/email.md` | Accessible HTML email and client limits |
