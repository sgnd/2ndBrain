# Sources of check-accessibility

License of this skill: MIT, except the files listed here under CC BY-SA 4.0: none

Files that adapt Apache-2.0 text say so at their top ("Adapted from pbakaus/impeccable (Apache-2.0); changed by us"): `SKILL.md` and `references/apple-platforms.md`, `contrast-and-tokens.md`, `motion-and-zoom.md`, `web-audit.md`. Copyright notices and license texts of every source below are kept in the library's `LICENSES/` folder.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| jakubkrehel/skills | `better-accessibility` (whole skill and its reference files) | 672ae44ace6a | MIT, Copyright (c) 2026 Jakub Krehel | The criteria-not-conventions rule; the escalation list; the ordered decision for how to announce a change; the roving tabindex and key table; the disabled versus `aria-disabled` treatment; the pending-submit rule; the hit-area collision rule; the rules on forms, motion and zoom that sit next to them (in `keyboard-focus-aria.md`, `screen-readers.md`, `forms-and-errors.md` and `motion-and-zoom.md`) | Reworded, merged with the sources below and reordered. Passages that also appear in vercel-labs/agent-skills (see "Informed by") were rewritten from scratch |
| miqdadbadjuber/anti-slop | `antislop-human` | 6437589dbe16 | MIT, Copyright (c) 2026 Miqdad Badjuber (antislop) | The Tell, Why, Fix shape and the list of human-side failures (removed focus outline, div as control, icon-only control, motion that ignores the setting). Two short code patterns (`aria-invalid` with `aria-describedby`, a reduced-motion media query) overlap with a third-party MIT notice shipped inside that source (`LICENSE-web-quality-skills`, Addy Osmani); both are standard patterns | Merged into the quick fixes and the checks in `SKILL.md` and the reference files |
| Community-Access/accessibility-agents | `design-system-auditor` and `kb-design-system` | a538edc9edfb | MIT, Copyright (c) 2026 Taylor Arndt | Token-level audit of color pairs, focus ring tokens, spacing and target tokens, motion tokens; the contrast formula and code; the threshold table; the table of known failing default colors with replacements; the severity table for token findings | Removed the three-question phase, framework-specific token paths, the component-workshop install lines and the JSON output contract. Rewrote as prose and tables, kept the numbers |
| Community-Access/accessibility-agents | `aria-specialist/references/flex-and-grid-text-runs.md` | a538edc9edfb | MIT, Copyright (c) 2026 Taylor Arndt | The flex and grid text run finding: split phrases, glued words, the report guidance and fixes. Contributor credit of the original: chrisnestrud | Reworded and merged into the keyboard and ARIA reference |
| Community-Access/accessibility-agents | `keyboard-navigator/references/keyboard-shortcut-conflicts.md` | a538edc9edfb | MIT, Copyright (c) 2026 Taylor Arndt | The reserved keys by operating system, screen reader and browser; the single-character shortcut rule | Merged into section 8 of the keyboard reference. Added our note about terminal interfaces and input method editors |
| Community-Access/accessibility-agents | `cognitive-accessibility` and its WCAG 2.2 criteria reference | a538edc9edfb | MIT, Copyright (c) 2026 Taylor Arndt | Plain-language checks; the four parts of an error message; instruction and memory rules; the criteria notes for 2.2.1, 2.2.2, 2.4.6, 3.1.3 to 3.1.5, 3.2.3, 3.2.4, 3.2.6, 3.3.2, 3.3.4, 3.3.7, 3.3.8, 3.3.9; the severity mapping | Dropped the question phase and the JSON findings format. Reordered. Corrected the three options of 2.2.1 (turn off, adjust, extend) |
| Community-Access/accessibility-agents | `screen-reader-lab` | a538edc9edfb | MIT, Copyright (c) 2026 Taylor Arndt | The four narration modes; the accessible name precedence; the statement that a simulation is not real testing | Shortened. Added how to label the output |
| Community-Access/accessibility-agents | `email-accessibility` and `kb-email-accessibility` | a538edc9edfb | MIT, Copyright (c) 2026 Taylor Arndt | The email limits table, layout table and image rules; the bulletproof button; dark mode; reading order; the checklist | Resolved a contradiction inside the source (see below). Dropped the two framework snippets. Added a retest note and a doubt about the Outlook for Windows cells |
| Community-Access/accessibility-agents | `kb-mobile-accessibility` (SwiftUI and UIKit parts only) | a538edc9edfb | MIT, Copyright (c) 2026 Taylor Arndt | The SwiftUI modifier table; the trait list; the UIKit property table; the target size table | Extended with more modifiers, Voice Control and Switch Control. Removed the React Native and Android parts. That source has nothing on Dynamic Type, Reduce Motion, Voice Control or Switch Control testing. Names and OS versions were not checked against Apple's documentation (see "Written by us") |
| addyosmani/agent-skills | `accessibility-engineering` and `references/shared/accessibility-checklist.md` | e997ac5b9a74 | MIT, Copyright (c) 2025 Addy Osmani | The audit flow (automated, manual keyboard, manual screen reader, visual); severity groups; the checklist by area; the live region table; anti-patterns; the red flags; the "common rationalizations" idea | Removed the shell script that runs unpinned package commands. Package commands are named only with a pinned version, shown first, and run when the person gave the command or says yes to it. Reorganized and extended with WCAG 2.2 criteria |
| emilkowalski/skills | `emil-design-eng` and `apple-design` (the reduced motion, reduced transparency and increased contrast parts) | cdc447ac47ad | MIT, Copyright (c) 2026 Emil Kowalski | Reduced motion means fewer and gentler; three independent signals; what to avoid (moving backgrounds, slow oscillation, brightness jumps) | Merged into the motion and display settings sections |
| nextlevelbuilder/ui-ux-pro-max-skill | `references/quick-reference.md` (accessibility, forms and charts categories) and `pro-rules.md` (accessibility checklist) | 8dcc92c1970f | MIT, Copyright (c) 2024 Next Level Builder | The WCAG 2.2 rules on focus not obscured, dragging alternatives, target size, consistent help, redundant entry, accessible authentication, auto-rotation controls, live badge updates, error summary and focus; the chart and map accessibility rules | Reworded and merged into checklists |
| nutlope/hallmark | `references/interaction-and-states.md` | 04977e15f3df | MIT, Hallmark contributors | The focus ring rule, hit target expansion, the field rules, modal and overlay rules | Merged into the focus and forms sections |
| pbakaus/impeccable | `reference/audit.md`, `audit.native.md`, `ios.md`, `harden.md` (accessibility resilience part), `critique-rubric.md` (assistive-technology persona) | e133001fee02 | Apache-2.0 (full text and notice in `LICENSES/`) | The accessibility audit dimension; the 2.5.8 spacing rule; the signs of broken touch interaction; the native audit dimension for VoiceOver and text scaling; the Simulator evidence rule; the cautions about global motion kills | Changed by us: removed every call to its engine and its detector, report storage and command routing; shortened and reworded. This is a modified version, marked at the top of each file that uses it |
| ehmo/platform-design-skills | origin of impeccable's `ios.md`, as impeccable's own NOTICE states | 38dad6e1e3c7 | MIT (copyright line in `LICENSES/`) | Reached us only through the impeccable material above | As for impeccable |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| vercel-labs/agent-skills (https://github.com/vercel-labs/agent-skills) | `skills/web-design-guidelines` | 5a37a6329fba | None: no license file at the root, in the skill folder or in its header | A compact web review list: names, focus, forms, touch, anti-patterns. Every passage of ours that followed it (labels and hit targets, spellcheck and return-key hints, focus rings and `:focus-within`, unsaved-change warnings, zoom and touch-action rules) was rewritten from scratch with our own wording; none of its wording or examples is kept. Rules that conflict with ours were not taken |

## Written by us

- The whole of `references/apple-platforms.md` apart from the tables adapted above. Our review of the sources found four gaps none of them covered: Dynamic Type, Reduce Motion, Voice Control and Switch Control on Apple platforms. We wrote the rules, the API pointers, the display settings table, the reflow rules, the test matrix and the red flags. API names and version availability were not checked against Apple's documentation here: the file says so at its top ("API names here are pointers; confirm each against Apple's documentation for the project's deployment target"), and names we were not sure of are described or marked "confirm".
- The method order and the principles in `SKILL.md`, the combined severity table, the checks before "done", the not-covered table.
- The "native first, then ARIA as a bridge" ordering as a rule for both web and Apple.
- The merge of web and Apple checks into one walk (keyboard, screen reader, visual, forms, platform).
- The rule that a simulation of narration is labeled as a simulation.

## Left out on purpose

- The `accessibility-agents` hooks, the gate that blocks edits, the plugin manifests, the MCP server and its `glow` tools (they upload files to a third-party service), the installer, the GitHub administration skills, the router and wizard skills and the JSON findings contract.
- The `npx --yes` commands of `accessibility-agents` and the audit script of `accessibility-engineering`. Tool names appear only with a pinned version, shown before it runs.
- The Android, React Native and Expo parts of `kb-mobile-accessibility`, and the Office, PDF, ePub and desktop Windows skills.
- Anything from `impeccable` that calls its engine or sends data to its servers, and its 0 to 4 audit scoring.
- An editor auto-approval mode for scans, suggested by one source: against our rule that a person decides.

## Where sources disagreed

| Topic | Sources | We chose | Why |
|---|---|---|---|
| Reduced motion implementation | accessibility-agents: a global reset to near-zero duration. impeccable audit: flag a global kill. emilkowalski/skills and jakubkrehel/skills: a gentler variant, opacity stays; a no-preference wrapper is also shown | A gentler variant per animation first, a no-preference wrapper acceptable, a global reset only as a last resort | Keeps feedback and still removes vestibular triggers |
| Email ARIA support | accessibility-agents says Gmail and Yahoo strip ARIA and `role`. Its own reference table says Gmail supports `role`, `aria-label` and `aria-hidden` | Treat ARIA as an enhancement, make meaning work in plain HTML, retest on the public support table | The source disagreed with itself |
| Target size | WCAG 2.5.8 AA: 24 by 24 CSS px with spacing. 2.5.5 AAA: 44. Apple: 44 points. Android: 48 dp | The AA floor is the criterion. 44 is our design target on every platform. Android 48 noted | One rule people can remember, and the stricter one |
| Validation timing | better-accessibility: validate on submit, never disable submit. ui-ux-pro-max-skill and hallmark: validate on blur | After the first blur with a value, then on input. Empty required fields at submit. Submit never pre-disabled | Combines both and respects the criteria |
| Focus indicator size | 2.4.13 (AAA) wants a 2px perimeter and 3:1 change. Some sources set 2px as the rule | 2px with offset and 3:1 as our target, labeled AAA where it is | Keeps the criterion honest |
| Focus ring source | Browser default versus a custom ring | Keep the browser's indicator, add offset. A custom ring only from a verified token | The default adapts to platform and forced colors |
| Hints | Some native skills give hints on many controls | Hints rarely, only when the result is not clear from the name | Hints are spoken after a pause and slow VoiceOver users |

## Choices where two places disagreed

| Place A | Place B | Chosen | Why |
|---|---|---|---|
| `SKILL.md` step 8 table: "unlabeled field" is Serious, "a control with no name" is Critical | `references/web-audit.md` section 3: "a missing field label" is Serious, and its on-sight list gave a control with no name no level | A control or field with no accessible name at all is Critical; a name that exists but is vague or leaves out the visible text is Serious. One table in `SKILL.md`, the same rows in `web-audit.md` | A field with no name blocks the task for a screen reader user, the same as an empty button. A weak name only makes the task hard |
| `references/web-audit.md`: "motion that ignores reduced motion" is on the Critical-or-Serious list but has no row in either table | `SKILL.md` step 8: no row for it | Large or looping movement is Serious; a small transition with no variant is Moderate; flashing above three per second is Critical | Vestibular harm depends on the size and repetition of the movement; flashing can cause seizures |
