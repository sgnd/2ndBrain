# Review rubric

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

For reviewing a screen, a flow or a change to either. The bar for reporting is evidence. The bar for "approve" is that you inspected what you claim to have inspected.

This file adapts the critique rubric and audit references of that source (the engine calls, report storage and command routing are left out) and, from jakubkrehel/skills (the better-interface skill, MIT, pin 672ae44ace6a), the escalation list and the cheaper-fix order. See `../SOURCES.md`.

## 1. Scope and evidence

1. Resolve the scope: a screen, a flow, a feature. State it. If it is too large to inspect credibly, narrow it to one complete flow (the one the request centers on, or the entry path every person passes) and state what you excluded. Never imply uninspected surfaces were reviewed.
2. Recon: framework, styling system, component library, tokens, supported viewports. Read what the project says about its own interface.
3. Cover empty, loading, error and narrow-width states where they exist.
4. Every finding cites a file and line (or a screen) and shows what it is today. A visual claim from source alone is not a finding when runtime decides the result. A check you could not run is "not verified", not a finding. When the app cannot run, start from committed visual-regression goldens or screenshot fixtures: check that they match the current tokens, styles, components and assets, and compare the captures of each theme and variant.
5. A review is read-only by default. Do not edit unless asked.

## 2. Cognitive load checklist

Count the failures. Fewer than two is low load, two or three is moderate (address soon), four or more is high (fix now).

1. Single focus: can the main task finish without distraction from competing elements?
2. Chunking: is information in digestible groups (four items or fewer per group)?
3. Grouping: are related items grouped by proximity, borders or shared background?
4. Visual hierarchy: is the most important thing obvious?
5. One thing at a time: can the person decide one thing before the next?
6. Minimal choices: four or fewer visible options at a decision point?
7. Working memory: must the person remember something from another screen to act here?
8. Progressive disclosure: is complexity revealed only when needed?

Three kinds of load: intrinsic (the task itself, manage by steps, defaults and examples), extraneous (bad design, remove it), germane (learning effort, support it with consistent patterns and feedback).

## 3. Heuristic scores

Score each of ten heuristics from 0 to 4. A 4 means genuinely excellent, not good enough.

| Heuristic | Check for | 0 | 4 |
|---|---|---|---|
| 1 Visibility of system status | Loading indicators, confirmations, progress, current location, inline validation | No feedback, the person is guessing | Every action confirms, progress always visible |
| 2 Match with the real world | Familiar words, logical order, recognizable icons | Pure tech jargon | The user's language throughout |
| 3 User control and freedom | Undo, cancel, back, clear filters, escape from long flows | Trapped, only a refresh escapes | Undo, cancel, back and escape everywhere |
| 4 Consistency and standards | Same words, same actions, platform conventions, visual consistency | Feels like different products stitched together | A cohesive, predictable system |
| 5 Error prevention | Confirmation for destructive acts, constraints, smart defaults, autosave | No guardrails | Errors nearly impossible by design |
| 6 Recognition over recall | Visible options, contextual help, recent items, labeled icons | Heavy memorization | Everything discoverable |
| 7 Flexibility and efficiency | Shortcuts, bulk actions, customization | One rigid path | Multiple paths, power features that do not complicate the basics |
| 8 Aesthetic and minimal design | Only needed information, clear hierarchy, purposeful color | Everything competes | Every element earns its place |
| 9 Error recognition and recovery | Plain language, specific problem, a fix, near the source, work preserved | Cryptic or none | Pinpoints, suggests a fix, preserves work |
| 10 Help and documentation | Searchable, contextual, task-focused, concise | None | The right information at the right moment |

Scores 1 to 3 sit between: 1 is mostly failing, 2 is partial with major gaps, 3 is good with minor gaps.

For each heuristic below 4, name the findings whose fixes earn its next point, P0 and P1 findings first: `F3, F7 -> 3`. The score table then shows, per heuristic, the finding behind the score and its next point.

## 4. Personas

Pick two or three that fit the interface, walk the primary task as each, and report specific red flags, not generic concerns.

| Persona | Cares about | Red flags |
|---|---|---|
| Impatient power user | Speed, shortcuts, bulk actions, skipping onboarding | Forced tutorials, no keyboard path for primary actions, slow animations that cannot be skipped, one-at-a-time flows where batch fits, redundant confirmations for low-risk actions |
| Confused first-timer | A clear first action in 5 seconds, labels on icons, help at decisions, undo | Icon-only navigation, jargon, no visible help, ambiguous next steps, no confirmation that an action worked |
| Assistive-technology user | Keyboard-only completion, focus visible, names, contrast, announcements, zoom to 200 percent | Click-only interactions, invisible focus, meaning by color alone, unlabeled fields and buttons, time limits with no extension, custom widgets that break the reading order |
| Deliberate stress tester | Edges: empty, long, special characters, refresh mid-flow, multiple tabs | Features that look like they work and silently fail, raw technical errors, "No results" with no guidance, lost data on refresh, inconsistent behavior between similar interactions |
| Distracted mobile user | One thumb, interruptions, slow connection, little typing | Key actions at the top of the screen, no state saved after interruption, large text input where selection fits, heavy assets everywhere, tiny or crowded targets |

Which to use: landing page (first-timer, stress tester, mobile), dashboard (power user, assistive), checkout (mobile, stress, first-timer), onboarding (first-timer, mobile), data-heavy (power, assistive), forms and wizards (first-timer, assistive, mobile). If the project describes its real users, add one or two personas from that description. Do not invent audience details.

## 5. Audit dimensions (technical review of a web screen)

Score each 0 to 4. Total out of 20: 18 to 20 excellent, 14 to 17 good, 10 to 13 acceptable, 6 to 9 poor, 0 to 5 critical.

| Dimension | What to check |
|---|---|
| Accessibility | Contrast, motion handling, names and roles, keyboard, semantics, alt text, forms. Use `check-accessibility` for the detail |
| Performance | Layout thrash, expensive animation, unoptimized images, over-broad `will-change`, bundle size, needless re-render |
| Theming | Hard-coded colors, broken dark mode, wrong or mixed tokens, values that do not update on theme change |
| Responsive | Fixed widths, small targets, broken touch gestures, horizontal scroll, text that breaks at larger sizes, missing breakpoints. On right-to-left pages, check mirrored layout in the render |
| Implementation integrity | Repeated shortcuts, design-system drift, misleading or decorative content, structure that fits any product, a bare page (a part of `taste-and-originality.md` section 9 missing, or a decoration, entrance or icon removed without the person's word) |

For native screens the dimensions are accessibility, performance, appearance and theming, platform conformance (the most important: does it read as native or as a ported website?) and adaptivity. See `native-apple.md`.

Reading the right-to-left and touch notes: a physical direction property on a right-to-left page is a signal to look at the render, not a defect by itself. A rendered viewport proves layout, not a gesture: exercise a custom slider or drag surface with touch input when you can, and say what produced the evidence.

## 6. Severity

| Level | Meaning |
|---|---|
| P0 blocking | Prevents task completion. Fix now |
| P1 major | Significant difficulty or a WCAG AA failure. Fix before release |
| P2 minor | An annoyance with a workaround. Fix in the next pass |
| P3 polish | No real user impact. Fix if time permits. Keep these few |

Rank within a level by how many places a finding reaches and how much one fix buys. A shared token or component fix outranks the same symptom in one leaf.

Treat these as P0 or P1 on sight, whatever the style guide says: an interactive control with no accessible name; a keyboard-reachable control with no visible focus; a pointer-reachable path with no keyboard path; motion that ignores the reduced-motion setting; content or a control clipped or unreachable at 320px or 200 percent zoom; a text pair that fails its ratio; meaning carried by color alone; a destructive action with no confirmation, undo or distinct treatment; truncated content with no way to the full value; content reachable only past an uncued scroll edge or disclosure; an error that names no way to recover; a semantic color used against its meaning (the danger color on a harmless action); a state change carried by motion alone.

## 7. Prefer the cheaper fix

When more than one fix works, take the earliest on this list:

1. Delete: a separator that space would carry, an animation on a high-frequency action, an ARIA attribute a native element makes redundant, a ramp nothing imports.
2. Use the platform: the native element or control, the browser's own focus ring.
3. Reuse what the project has: an existing token, spacing step or curve.
4. Correct the value: the right easing, radius, gap or contrast pair.
5. Add: a new token, wrapper, media query or ARIA attribute the platform cannot supply.

If the change under review adds something deletion would fix, that is the finding.

## 8. Report shape

1. Score or verdict first (audit health score for a web screen, platform conformance verdict for native: "does this read as native or a ported website?").
2. Summary: the count by severity, the top three to five issues, the next steps.
3. Findings by severity. Give each an ID (`F1`, `F2`, ...) and: the severity, the heuristic it breaks, the location (component, file, line), what is wrong, the impact on people, the standard it breaks (if any), the fix.
4. Systemic patterns: "hard-coded colors in 15 components", "targets under 44px throughout mobile". One root cause is one finding with every location listed.
5. What works well. Name the good practices to keep.
6. Recommended next actions in priority order.
7. A coverage line: what you inspected, what was not verified, and why.
8. Since the last review: only when an earlier written review of the same target exists. Open it after this report is written, so it cannot change this run's scores or findings. For each earlier finding, check its location in the current code (or the page, if it is still up) and mark it fixed, partly fixed, still open, or unchecked when nothing showed its state.

Report every distinct defect as its own finding. Do not cap the list or bundle distinct defects, because the next review checks each one; one root cause with many locations stays one finding. The summary still names only the top three to five. A short review, or no findings, is a valid result. Do not pad. Do not report an issue without saying why it matters, and verify a finding before reporting it so you do not pass on false positives. Everything cannot be P0.
