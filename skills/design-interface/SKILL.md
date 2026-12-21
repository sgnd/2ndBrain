---
name: design-interface
description: "Read before designing, building, restyling or reviewing the look and feel of an interface, web or native Apple: structure, type, color, light and dark, surfaces, states, motion and taste. For keyboard, screen reader, contrast and text-size checks read check-accessibility next to it."
---

# Design an interface

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

Adapted from anthropics/skills, `frontend-design` (Apache-2.0); changed by us.

This skill turns "make this screen" or "this screen feels off" into decisions that can be defended: what leads, how it groups, what it says in every state, how it moves, and why it does not look like a template. It works for web pages and for native Apple apps.

## 0. Use the project first

Use the project's own tokens, components and conventions before any value from this skill. The numbers here are starting points for a project that has none. If the project already has a spacing scale, a type scale, a color system, a motion curve or a component for the job, use it. A deliberate and consistent convention is a choice, not a defect. The same detail done two ways inside one project is a defect.

Read what the project says about itself before judging it: a design-system doc, token files, a `DESIGN.md`, an `AGENTS.md`, component stories. Say which you found, or that there are none. Write fixes in the project's own styling idiom, never as a request to switch stack.

When this skill and a person's brief disagree, the brief wins. When it and the project's design system disagree, the design system wins.

## When to read this

- Building or redesigning a page, a flow, a component, a native screen or an email layout.
- A screen "looks generic", "looks AI-made", feels cramped, noisy or flat.
- Reviewing a screen or a change for layout, type, color, states, motion or polish.
- Choosing between two designs, or deciding whether something should animate.

Read `check-accessibility` for every UI task as well. It owns keyboard, focus, screen-reader, contrast-requirement and text-size behavior. This skill owns how the thing looks, reads and moves.

## Method

Do the steps in order. Skip a step only when the project or the brief already settled it, and say so.

### 1. Frame the job

Write down, in plain words, before any pixel:

1. **Subject.** What is this product or screen about? Its materials, vocabulary and real content. A toy for children and a dashboard for analysts differ in every visual choice.
2. **Person and moment.** Who uses it, where, with what attention, on what device and input (touch, pointer, keyboard, voice)?
3. **The one job.** The single thing the screen exists to help someone do. One primary action per view.
4. **Real material.** The real copy, numbers, images and states. Never invent a metric, a testimonial, a logo or a customer. A missing fact stays missing, and a missing picture is a labeled slot.
5. **Platform.** Web, native Apple, email. Native follows the platform, see `references/native-apple.md`.

If the brief does not say what the product is, state your proposal in one sentence and carry on with it: it is a design choice and cheap to change. Do not stall on design questions. Ask first only for facts you must not invent (a brand's real colors, a factual or legal claim, a price, a person's data), and carry on with a labeled placeholder while the answer is pending.

### 2. Structure

Decide reading order and grouping before decoration. Details: `references/structure-and-layout.md`.

- Squint test. Blur the screen mentally: the primary element, the secondary element and the main groups must still show in order.
- Group with space first, then a background shape, then a line. The gap between groups is at least twice the gap inside one.
- One primary action per view. More than three secondary actions go in a menu.
- Controls look like controls. A control styled like the text beside it is not found.
- Density follows use. A tool opened a hundred times a day is dense and still. A page seen once is roomy.
- A settings page has a rule for saving (autosave for a safe switch, a Save button for a form) and a plan for how a sidebar of categories becomes a phone list: see `references/structure-and-layout.md`, section 11.
- Hidden content has a visible cue: a peeking next item, a disclosure control, a scroll edge fade.
- Breakpoints come from the content, not from a device list.

### 3. Type

Few families, few sizes, roles not values. Details: `references/type-and-text.md`.

- At most two families, three with a clear job for the third. Hierarchy comes from size, weight and space together.
- A role scale, each role fixing size, weight and line height. Same role, same look, on every screen.
- Body text 16px or the platform's body style, line height 1.5 to 1.6, measure 45 to 75 characters.
- Numbers that change or line up use tabular figures.
- Text grows. Containers take `min-height`, never a fixed height.

### 4. Color and themes

Roles, not swatches. Details: `references/color-and-themes.md`.

- Neutral ramp, one accent ramp, only the status ramps the product shows. Tokens name roles (`text-secondary`), not hues.
- One color, one meaning. Color is never the only carrier of meaning.
- Light and dark are two designed themes from one token set, not an inversion. Check both, state by state.
- A real brand color comes from material the person gives you (a design file, tokens, a pasted stylesheet, a hex value), not from memory and not from a lookup online, because a recalled color is usually wrong. If the person gives an address instead, say "I did not open it" (not "I could not fetch it", since you did not try), say what you did and did not do, and ask for the colors or the stylesheet pasted in. Detail: `references/color-and-themes.md`, section 6.
- Measure every text and control pair you use. Do not eyeball. The formula and the thresholds are in `references/color-and-themes.md`, section 4, so no other skill is needed to do it.

### 5. Surfaces, icons, depth

Polish only after the interaction is sound. Details: `references/surfaces-and-icons.md`.

- Concentric corners: outer radius is inner radius plus padding plus border width.
- Depth carries meaning (layering, state), not decoration. One elevation scale.
- One icon family and stroke per surface. Icons take their color from text color.
- Hover styling only where hover exists.
- Icons, illustration and depth are parts of the design, not polish to skip. Which parts each kind of page and screen carries: `references/taste-and-originality.md`, section 9.

### 6. States

A component is not finished until every state it can be in has a design. Details and the data-extremes catalog: `references/states.md`.

Default, hover, focus, pressed, disabled, loading, empty, error, success, partial data, long text, short text, many items, no permission, offline, right-to-left, large text, light, dark. Run the worst-case data through it, not the demo data.

### 7. Motion

Decide whether it should move before deciding how. Details and exact values: `references/motion.md`.

1. How often is it seen? Repeated hundreds of times a day, or started from the keyboard: no animation. Seen once or rarely (a marketing page, onboarding, a success or an empty state): motion is a required part, `references/taste-and-originality.md`, section 9.
2. What is the purpose: feedback, spatial continuity, state change, preventing a jarring change, explanation. "It looks cool" on something seen often is a reason to stop.
3. Pick the cheapest tool: CSS transition, then CSS animation, then Web Animations, then a library for springs and shared layout.
4. Animate `transform` and `opacity`. Use ease-out for entering and leaving, short durations, transitions (not keyframes) for anything the user can trigger twice in a second.
5. Reduced motion and hover gating ship with the animation.
6. One authored moment, two on a long page, beats scattered effects.

### 8. Taste

The default output of a model clusters on a few looks. Escape them on purpose. Details: `references/taste-and-originality.md`.

- Write a small plan first: palette (4 to 6 named values), type roles, layout idea, the one memorable thing. Then test the plan: would you arrive at the same one for any similar brief? If so, change the part that is generic.
- Spend boldness in one place. Quiet everything around it.
- Rich, not bare. Avoiding slop takes out the cheap form of a part, never the part. A page or screen carries the icons, illustration, motion, micro-interactions and depth its kind needs (`references/taste-and-originality.md`, section 9).
- A decoration that serves nothing is reworked until it does: its tokens, its timing, its tie to the subject. Removing a decoration, entrance, icon or illustration that is already there needs the person's word, and the report lists each one removed.
- Words are design material. Name things by what people understand. A button says what happens. Failures explain and offer a way out. Empty screens invite one action. See `references/interface-copy.md`.

### 9. Adapt, then review

- Adapt by rethinking for the new context (touch, small screen, tablet, print, email, native), not by scaling. See `references/structure-and-layout.md` and `references/native-apple.md`.
- Review with `references/review-rubric.md`: cognitive load, heuristic scores, personas, severity, report shape.

## Checks before saying "done"

Answer each with something you saw or measured. "Looks fine" is not an answer.

1. The squint test still shows primary, secondary and groups in order, at the smallest and the widest supported size.
2. One primary action per view, and it is the easiest thing to find.
3. Every text and control color pair was measured, in light and in dark.
4. Every state in step 6 that applies was looked at with worst-case data: empty, one item, very long text, a long unbroken string, many items, an error, large text, right-to-left.
5. Nothing is clipped at 320px width, at 200% zoom or at the largest text size.
6. Every animation has a stated purpose, uses `transform` or `opacity`, can be interrupted, and has a reduced-motion version.
7. Hover styling is gated to devices that hover. Touch targets are at least 44 by 44 points or CSS px.
8. No invented number, quote, logo or customer. No placeholder text left in.
9. The design reads as made for this subject. Another company could not be mistaken for it.
10. Values come from the project's tokens. Any new token is named for its role and added in the right place.
11. You say what you could not check (no real device, no browser, one theme only) instead of implying it was checked.
12. Sibling check, when the maker has other products: read this page next to their pages and list what matches: section order, headline shape, class names, footer, promise. A page whose list is more than one item is reworked until, with the names and logos hidden, a reader could still tell the products apart.
13. A product page shows the product as it will ship. A part that is not built yet stays in its place with a "Coming soon" label, never hidden, hedged or written as a plan. What the page shows as working is true of the shipped version (`references/taste-and-originality.md`, section 7).
14. Not bare: every part of `references/taste-and-originality.md`, section 9, that fits this kind of page or screen is there, and each was looked at in the render. A missing part is a finding, as a slop tell is. Nothing that was there before was removed without the person's word.

## Worked example

A request: "Make the notifications panel nicer."

1. Frame: people open it many times a day on a laptop and a phone, to find what needs a reply. One job: triage. No invented counts.
2. Structure: unread items lead, grouped by day with more space between days than between rows. One primary action ("Mark all read"), the rest in a row menu. Hidden items show a visible "Show 12 earlier" control.
3. Type and color: the project's role scale, tabular figures for times, unread marked with weight and a dot plus a text cue, not color alone. Measured in light and dark.
4. States: empty ("You are up to date" with a link to settings), loading skeleton with the final row layout, error with a retry, one item, 1,000 items virtualized, a 90-character sender with an unbroken email, right to left, 200 percent zoom.
5. Motion: the panel opens from the bell with the trigger as origin, about 200ms ease-out, and closes faster. Opened by keyboard shortcut means no open animation. Rows do not stagger. Reduced motion becomes a short fade.
6. Taste: no card-in-card rows, no gradient header, no status dot that marks no state. Each row keeps the icon of its kind (mention, review, failed job) from the one icon family. "Mark all read" answers with a short check that cross-fades back to its label. The empty state gets a small drawing in the product's style beside its one action. The one memorable thing is the clear grouping.
7. Check, then say what was not verified (no real phone, one theme only, and so on).

## Slop tells to cut on sight

These are defaults, not bans: a brief that asks for one earns it. When the axis is free, they are a sign nobody decided.

- Identical rounded cards of icon, heading and text as the page structure. A card inside a card.
- The big-number, small-label, three-stats hero. Numbered sections that are not a sequence.
- A tracked all-caps label above every heading. One word of a headline in italic or accent color.
- Gradient text. A purple-to-blue gradient. Glass and blur as decoration.
- A colored bar down one side of a rounded box. Hard offset shadows outside a world that chose them.
- Emoji or a font glyph standing in for an icon. Mixed icon families.
- A logo row or "trusted by" strip with no real customers. Stat cards with invented numbers.
- A default dashboard shell (sidebar, four stat cards, a chart, a table) chosen before anyone asked what the screen is for.
- Meta strings joined with middle dots, an arrow appended to every link, status dots that mark no state.
- The same fade-and-slide entrance on every section. A hover lift on a card that links nowhere.
- The page of one product built from the template of a sibling product of the same maker: the same section order, class names, footer, headline formula or tagline shape.
- Copy on a product page that reads like a test report: commit hashes, version numbers in the body, "and no more", "every example runs on vX", a list of what is not built yet.
- Copy that hedges the product's state: "early", "no date yet", "where it is going", a roadmap in place of the product. A part not built yet keeps its place with a "Coming soon" label (check 13).
- A row of three or four boxed facts as a section. Short headings that end with a full stop, used as a formula.

## Bare tells to fix on sight

A page can pass every slop check and still read as unfinished. These are the opposite failure: the parts a professional designer adds are missing. Each one is a finding.

- No icon on any feature, action, navigation item or status.
- No picture of the subject but text and one screenshot: no illustration, diagram or scene that shows how the thing works.
- Nothing answers the pointer: no hover, press or focus change. A page seen once has no entrance and no authored moment.
- Every section the same flat ground with text on it: no layered surface, no depth, no change of ground.
- An empty, loading or success state that is one line of grey text.
- A decoration, entrance or icon taken out in a clean-up with nothing in its place.

## What this skill does not cover

| Need | Read |
|---|---|
| Keyboard, focus, screen readers, contrast requirements, Dynamic Type and Reduce Motion behavior, Voice Control, Switch Control | `check-accessibility` |
| Component code, composition, rendering, performance of web UI | `write-web` |
| Swift and SwiftUI code: state, concurrency, performance | `write-swift` |
| What to build, requirements, priorities; trying several structurally different looks of one page as a throwaway prototype | `plan-product` (its `references/prototype-to-answer-a-question.md`) |
| Landing page positioning, conversion copy, pricing, search | `grow-product` |
| Technical docs and README text | `write-docs` |
| Module boundaries and API design | `design-system-of-code` |

If two skills disagree on how a UI should behave for keyboard, screen reader or contrast, `check-accessibility` wins (the library `README.md` lists which skill wins where two overlap). On how it looks, the project's design system wins, then this skill.

## Reference files

| File | Read it when |
|---|---|
| `references/structure-and-layout.md` | Grouping, reading order, density, responsive and adaptive behavior, mobile web baseline, right-to-left layout |
| `references/type-and-text.md` | Type scale, line height, measure, wrapping, numerals, truncation, font loading |
| `references/color-and-themes.md` | Palettes, tokens, contrast values, light and dark parity, brand colors, charts |
| `references/surfaces-and-icons.md` | Radius, shadows, borders, materials, icons, image edges |
| `references/states.md` | Designing every state of a component, worst-case data, plural and locale pitfalls |
| `references/motion.md` | Whether and how to animate: values, recipes, choreography, gestures, performance |
| `references/native-apple.md` | iOS, iPadOS and macOS design: platform fit, text styles, materials, adaptivity, review rubric |
| `references/taste-and-originality.md` | Escaping generic output, the plan-then-review pass, marketing page rules, brand truth, the parts each kind of page and screen needs (section 9) |
| `references/interface-copy.md` | Labels, errors, empty and loading text, confirmations |
| `references/review-rubric.md` | Reviewing a screen: cognitive load, heuristics, personas, severity, report format |
