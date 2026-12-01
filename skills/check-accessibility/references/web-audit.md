# Web audit: WCAG 2.2 AA checklist, test script, report

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

Use as the minimum baseline. Automated tools are a smoke test and do not prove keyboard or screen-reader behavior. This file adapts the `accessibility-engineering` skill and checklist of addyosmani/agent-skills (MIT) and the audit text of the source named above. Criterion numbers are from WCAG 2.2. See `../SOURCES.md`.

## 1. Checklist by area

### Keyboard (2.1.1, 2.1.2, 2.4.3, 2.4.7, 2.4.11, 2.4.1)

- [ ] Every interactive element can be focused with Tab and used with the keyboard.
- [ ] Focus order follows the visual and logical order.
- [ ] Focus is visible on every focused element (the ring, instantly).
- [ ] Custom widgets support Enter or Space to activate and Escape to close.
- [ ] No keyboard trap: a person can always Tab away.
- [ ] A skip-to-content link is the first focusable element and shows on focus.
- [ ] Modals hold focus while open and return it on close.
- [ ] Sticky bars and banners do not hide the focused element (2.4.11).
- [ ] Single-character shortcuts can be turned off, remapped or work only on focus (2.1.4).

### Screen reader (1.1.1, 1.3.1, 2.4.2, 2.4.4, 2.4.6, 4.1.2, 4.1.3)

- [ ] Images have `alt`, empty for decoration.
- [ ] Form controls have labels. Icon-only buttons have names.
- [ ] Link and button text is descriptive out of context.
- [ ] The page has a meaningful `title`, one primary `main`, a heading outline that is sensible.
- [ ] Changes are announced (status messages, errors) without moving focus (4.1.3).
- [ ] Tables have header cells with scope. Lists are real lists.

### Visual (1.4.1, 1.4.3, 1.4.4, 1.4.10, 1.4.11, 1.4.12, 1.4.13)

- [ ] Text 4.5:1, large text 3:1. Never round a failing ratio up.
- [ ] Controls, icons that carry meaning and focus indicators 3:1.
- [ ] Color is not the only cue.
- [ ] Text resizes to 200 percent. Content reflows at 320 CSS px wide without two-dimensional scrolling, except for tables, maps and code, which scroll inside their own container (1.4.10).
- [ ] Text spacing overrides (line height 1.5, paragraph spacing 2 times, letter spacing 0.12em, word spacing 0.16em) do not cut off content (1.4.12).
- [ ] Content on hover or focus (tooltips) can be dismissed without moving the pointer, stays visible while hovered, and remains until the person dismisses it, moves hover or focus away, or its information is no longer valid (1.4.13).
- [ ] Nothing flashes more than three times per second (2.3.1).

### Forms (1.3.5, 3.3.1, 3.3.2, 3.3.3, 3.3.4, 3.3.7, 3.3.8)

- [ ] Every input has a visible label. Required fields are marked other than by color.
- [ ] Errors are specific, next to the field, and tied to it.
- [ ] A failed submit summarizes errors and moves focus to the summary or the first invalid field.
- [ ] Fields about the person carry a valid `autocomplete` token.
- [ ] Legal, financial or data-deleting submissions can be reversed, checked or confirmed.
- [ ] Information already entered in the same process is not requested again (3.3.7).
- [ ] Sign-in works with a password manager and paste, and does not rely on remembering or transcribing alone (3.3.8).

### Content and structure

- [ ] The language of the page and of foreign phrases is declared (3.1.1, 3.1.2).
- [ ] Links are distinguishable from the text around them by more than color.
- [ ] Empty states are meaningful, not blank screens.
- [ ] Moving, blinking or auto-updating content longer than five seconds can be paused, stopped or hidden (2.2.2).
- [ ] Time limits can be turned off, extended or adjusted (2.2.1).
- [ ] Help links and contact in the same place across pages (3.2.6).
- [ ] Repeated components keep the same order and the same names (3.2.3, 3.2.4).

### Pointer and touch (2.5.1, 2.5.2, 2.5.3, 2.5.7, 2.5.8)

- [ ] Path, multi-finger and drag gestures have a single-pointer alternative (2.5.1, 2.5.7).
- [ ] Actions fire on release, so they can be cancelled by moving off the control (2.5.2).
- [ ] The accessible name contains the visible label (2.5.3, label in name).
- [ ] Targets are at least 24 by 24 CSS px, or spaced so a 24px circle centered on each undersized target touches no other target and does not meet another undersized target's circle. Exceptions: an equivalent control exists, inline text links, a user-agent control, or the size is essential (2.5.8). Our design target is 44 by 44.
- [ ] Decorative layers that cover controls take no pointer events.

### Media

- [ ] Prerecorded video has captions, prerecorded audio a transcript, no autoplay with sound, controls that work by keyboard (1.2.1, 1.2.2, 1.4.2).
- [ ] Autoplaying muted looping video has a pause control and stops under reduced motion.

## 2. Manual test script

Keyboard (about ten minutes per flow):

1. Tab through every interactive element. Can you see where you are? Does the order make sense?
2. Activate buttons and links with Enter and Space. Close modals with Escape. Move inside lists, tabs and menus with the arrow keys.
3. Look for traps. Look for controls that only react to the mouse.
4. Open every dialog, menu and popover. Is focus placed, held and returned?

Screen reader (VoiceOver on macOS or iOS, NVDA on Windows, TalkBack on Android, at least one):

1. Move by headings. Is the structure logical? Move by landmarks (open the rotor on VoiceOver) and links. Do link names make sense out of context?
2. Fill a form. Are labels, required state and errors announced?
3. Trigger a dynamic update. Is it announced once, politely?
4. Check the names and states of custom controls: expanded, selected, pressed, checked.

Visual:

1. Measure contrast. Zoom to 200 percent and reflow to 320px wide.
2. Try forced colors or high contrast mode on a platform that has it. Do boundaries and meaning survive?
3. Turn on reduced motion. Is movement replaced and nothing important lost?
4. Is the focus ring visible on every background (light, dark, images, colored fills)?

Name the real pairs you used (for example "Safari with VoiceOver on macOS") or write "manual, not verified".

## 3. Severity and what it costs

| Severity | Meaning | Examples |
|---|---|---|
| Critical | Blocks access to the content or the task | Empty buttons, a field with no label, an informative image with no alt, a keyboard trap, content only reachable by hover, flashing above three per second |
| Serious | Very hard or impossible for a group | Low contrast, a label that is vague or leaves out the visible text, no focus indicator, large or looping movement that ignores reduced motion |
| Moderate | Confusion or extra effort | Heading level skips, redundant ARIA, a vague error, a small transition with no reduced-motion variant |
| Minor | Small friction, or an enhancement | Missing language on an inner element |

This is the same scale as in `SKILL.md`, method step 8. Items that are at least this level on sight, once confirmed:

| Item | Level |
|---|---|
| A control or field with no accessible name at all | Critical |
| A pointer path with no keyboard path | Critical |
| An error with no recovery | Critical |
| A keyboard-reachable control with no visible focus | Serious |
| Large or looping movement (parallax, autoplay loops, big slides) that ignores reduced motion | Serious |
| Content or a control clipped or unreachable at 320px or 200 percent zoom | Serious, Critical when it blocks the task |
| A failing text pair | Serious |
| Meaning by color alone | Serious |
| A destructive action with no confirm, undo or distinct treatment | Serious |
| Truncated content with no way to the full value | Serious |
| A small decorative transition with no reduced-motion variant | Moderate |

## 4. Report format

```text
Scope:     <screen or flow>, <platform and browser>, <states covered>
Tested:    <keyboard walk / screen reader + browser / device / automated tool + version>
Not tested: <what and why>

| # | Where (file:line or screen) | Criterion or task | Severity | Effect on people | Fix |

Works well: <what to keep>
```

One root cause is one row with every location listed. Cap the list. Say what you did not verify.

## 5. Common excuses and the answer

| Excuse | Answer |
|---|---|
| "We'll fix it later" | Late fixes compound across components and sometimes create legal exposure. Audit before shipping |
| "The automated tool passed" | Tools cannot prove keyboard or screen-reader behavior. Passing a tool is the start |
| "Few people use a screen reader" | The requirement does not depend on usage share. Keyboard, captions and clear structure help many people |
| "It is an internal tool" | Staff and contractors with disabilities need access too, and the same rules apply |
| "I will add `aria-label` everywhere" | ARIA is a bridge, not a foundation. Use the native element first. Overuse hurts |
| "Our design system handles it" | It provides accessible parts. How you compose them decides the result |
| "A green Lighthouse score" | Not a conformance claim |

## 6. Red flags to grep for

- Click handlers on `div` or `span`.
- `outline: none` with no replacement near it.
- `tabindex` above 0.
- A role without the key handler for its pattern.
- An `img` with no `alt`.
- `aria-label` text that omits the visible label.
- `aria-hidden` on or above a focusable element.
- A viewport tag that blocks zoom (`maximum-scale=1`, `user-scalable=no`).
- `transition` or animation with no reduced-motion guard.
- A form control with no label.
- A submit button disabled by an invalid state.
- A drag handler with no button alternative.
- Autoplaying media with no controls.
- A toast that holds the only link to an undo.
