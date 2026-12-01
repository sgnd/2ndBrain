# Sources of check-accessibility

License of this skill: MIT

A few passages adapt text under Apache-2.0 (marked in the table). Those keep their Apache-2.0 notice and say what we changed. Keep each copyright line below in the library's `LICENSES/` folder, and the Apache-2.0 text for the `impeccable` source.

Reviewed commits come from the safety audit's `clone.log` of 2026-12-01.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| Community-Access/accessibility-agents | `design-system-auditor` and `kb-design-system` | a538edc9edfb98cdd8bae96d6b79542874b478f7 | MIT, Copyright (c) 2026 Taylor Arndt | Token-level audit of color pairs, focus ring tokens, spacing and target tokens, motion tokens, the contrast formula and code, the threshold table, the table of known failing default colors with replacements, the severity table for token findings | Removed the three-question phase, framework-specific token paths, the component-workshop install lines and the JSON output contract. Rewrote as prose and tables, kept the numbers |
| Community-Access/accessibility-agents | `aria-specialist/references/flex-and-grid-text-runs.md` | a538edc9edfb98cdd8bae96d6b79542874b478f7 | MIT, Copyright (c) 2026 Taylor Arndt | The flex and grid text run finding: split phrases, glued words, the report guidance and fixes | Reworded, merged into the keyboard and ARIA reference. The contributor credit of the original is kept here: contributed to that repository by chrisnestrud |
| Community-Access/accessibility-agents | `keyboard-navigator/references/keyboard-shortcut-conflicts.md` | a538edc9edfb98cdd8bae96d6b79542874b478f7 | MIT, Copyright (c) 2026 Taylor Arndt | The reserved keys by operating system, screen reader and browser, the single-character shortcut rule | Merged into section 8 of the keyboard reference. Added our note about terminal interfaces and IME |
| Community-Access/accessibility-agents | `cognitive-accessibility` (+ its WCAG 2.2 criteria reference) | a538edc9edfb98cdd8bae96d6b79542874b478f7 | MIT, Copyright (c) 2026 Taylor Arndt | Plain-language checks, the four parts of an error message, instruction and memory rules, the criteria notes for 2.2.1, 2.2.2, 2.4.6, 3.1.3 to 3.1.5, 3.2.3, 3.2.4, 3.2.6, 3.3.2, 3.3.4, 3.3.7, 3.3.8, 3.3.9, the severity mapping | Dropped the question phase and the JSON findings format. Reordered |
| Community-Access/accessibility-agents | `screen-reader-lab` | a538edc9edfb98cdd8bae96d6b79542874b478f7 | MIT, Copyright (c) 2026 Taylor Arndt | The four narration modes, the accessible name precedence, the disclaimer that a simulation is not real testing | Shortened, added how to label the output |
| Community-Access/accessibility-agents | `email-accessibility` and `kb-email-accessibility` | a538edc9edfb98cdd8bae96d6b79542874b478f7 | MIT, Copyright (c) 2026 Taylor Arndt | Email limits table, layout table and image rules, bulletproof button, dark mode, reading order, the checklist | Resolved a contradiction inside the source (see below). Dropped the two framework snippets. Added a retest note |
| Community-Access/accessibility-agents | `kb-mobile-accessibility` (SwiftUI and UIKit parts only) | a538edc9edfb98cdd8bae96d6b79542874b478f7 | MIT, Copyright (c) 2026 Taylor Arndt | The SwiftUI modifier table, the trait list, the UIKit property table, the target size table | Extended with more modifiers, Voice Control and Switch Control, and removed React Native and Android parts. That source has no Dynamic Type, Reduce Motion, Voice Control or Switch Control testing |
| addyosmani/agent-skills | `accessibility-engineering` and `references/shared/accessibility-checklist.md` | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT, Copyright (c) 2025 Addy Osmani | The audit flow (automated, manual keyboard, manual screen reader, visual), severity groups, the checklist by area, the live region table, anti-patterns, the red flags and the "common rationalizations" idea | Removed the shell script that runs unpinned package commands. Package commands are named only with a pinned version and an ask-first rule. Reorganized and extended with WCAG 2.2 criteria |
| emilkowalski/skills | `emil-design-eng` and `apple-design` (reduced motion, reduced transparency, increased contrast parts) | cdc447ac47ade70daa931b5134a56f9ba0b26e95 | MIT, Copyright (c) 2026 Emil Kowalski | Reduced motion means fewer and gentler, three independent signals, what to avoid (moving backgrounds, slow oscillation, brightness jumps) | Merged into the motion and display settings sections |
| nextlevelbuilder/ui-ux-pro-max-skill | `references/quick-reference.md` (accessibility, forms and charts categories) and `pro-rules.md` (accessibility checklist) | 8dcc92c1970fa40d204dcdcce42bda9862371501 | MIT, Copyright (c) 2024 Next Level Builder | The WCAG 2.2 rules about focus not obscured, dragging alternatives, target size, consistent help, redundant entry, accessible authentication, auto-rotation controls, live badge updates, error summary and focus, chart and map accessibility rules | Reworded and merged into checklists |
| nutlope/hallmark | `references/interaction-and-states.md` | 04977e15f3dfd6ee4b74c887dac3eb52665d6c92 | MIT, Hallmark contributors | Focus ring rule, hit target expansion, the field rules, modal and overlay rules | Merged into focus and forms sections |
| pbakaus/impeccable | `reference/audit.md`, `audit.native.md`, `ios.md`, `harden.md` (accessibility resilience part), `critique-rubric.md` (assistive-technology persona) | e133001fee028d577d3640aecc107f4d6805cf34 | Apache-2.0. Its notice says `ios.md` is itself distilled from ehmo/platform-design-skills (MIT) | The accessibility audit dimension and scoring, the 2.5.8 spacing rule, the broken touch interaction signs, the native audit dimension for VoiceOver and text scaling, the Simulator evidence rule, the cautions about global motion kills | Changed: removed every call to its engine and detector, report storage and command routing. Shortened and reworded. This is a modified version |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| vercel-labs/agent-skills | `skills/web-design-guidelines` | 5a37a6329fbad3666c3207392a6a7c0110e92efb | No license file in the repository or in the skill folder | A compact web review list: names, focus, forms, touch, anti-patterns. Written here in our own words. Rules that conflict with ours were not taken |
| jakubkrehel/skills (our copy `better-accessibility`) | whole skill and its reference files | not cloned. Our copy carries an MIT license file in `better-interface` for this source (Copyright 2026 Jakub Krehel) | The clone was not available to check. Chief to confirm the license and the pin | The criteria-not-conventions rule, the escalation list, the ordered decision for how to announce a change, the roving tabindex and key table, the disabled-versus-aria-disabled treatment, the pending-submit rule, the hit area collision rule. Written in our own words. Chief may upgrade this row to "adapted" once the license is checked |
| miqdadbadjuber/anti-slop (our copy `antislop-human`) | whole skill | not cloned | License not checked. Chief to confirm | The Tell, Why, Fix shape and a list of human-side failures (removed focus outline, div as control, icon-only control, motion that ignores the setting). Written in our own words |
| addyosmani/agent-skills (our copy `accessibility-engineering`) | the installed copy | n/a | n/a | Same text as the clone. We used the clone |

## Written by us

- The whole of `references/apple-platforms.md` apart from the tables adapted above. The audit named four gaps no source covered: Dynamic Type, Reduce Motion, Voice Control and Switch Control on Apple platforms. We wrote the rules, the API pointers (with an instruction to check availability by OS version), the display settings table, the reflow rules, the test matrix and the red flags. API names and version availability were not checked against Apple's documentation here: a person or agent with the docs should verify them before this skill is merged.
- The method order and the principles in `SKILL.md`, the combined severity table, the checks before "done", the not-covered table.
- The "native first, then ARIA as a bridge" ordering as a rule that applies to both web and Apple.
- The merge of web and Apple checks into one walk (keyboard, screen reader, visual, forms, platform).
- The rule that a simulation of narration is labeled as a simulation.

## Contradictions resolved

| Topic | Sources | We chose | Why |
|---|---|---|---|
| Reduced motion implementation | A community skill: a global reset to near-zero duration. `impeccable` audit: flag a global kill. `emil` and a polish skill: gentler variant, opacity stays | A gentler variant per animation. A global reset only as a last resort | Keeps feedback and still removes vestibular triggers |
| Email ARIA support | One community skill says Gmail and Yahoo strip ARIA and `role`. Its own reference table says Gmail supports `role`, `aria-label` and `aria-hidden` | Treat ARIA as an enhancement, make meaning work in plain HTML, retest on the public support table | The source disagreed with itself |
| Target size | WCAG 2.5.8 AA: 24 by 24 CSS px with spacing. 2.5.5 AAA: 44. Apple: 44 points. Android: 48 dp | The AA floor is the criterion. 44 is our design target on every platform. Android 48 noted | One rule people can remember, and the stricter one |
| Validation timing | A form skill: validate on submit, never disable submit. ui-ux-pro-max and hallmark: validate on blur | After the first blur with a value, then on input. Empty required fields at submit. Submit never pre-disabled | Combines both and respects the criteria |
| Focus indicator size | 2.4.13 (AAA) wants a 2px perimeter and 3:1 change. Some sources set 2px as the rule | 2px with offset and 3:1 as our target, labeled AAA where it is | Keeps the criterion honest |
| Focus ring source | Browser default versus a custom ring | Keep the browser's indicator, add offset. A custom ring only from a verified token | The default adapts to platform and forced colors |
| Hints | Some native skills give hints on many controls | Hints rarely, only when the result is not clear from the name | Hints are spoken after a pause and slow VoiceOver users |
| Autoplay advice | One source suggests an editor auto-approval mode for scans | Not adopted | Against our rule that a person decides |

## Left out on purpose

- The `accessibility-agents` hooks, the gate that blocks edits, the plugin manifests, the MCP server and its `glow` tools (they upload files to a third-party service), the installer, the GitHub administration skills, the router and wizard skills, and the JSON findings contract.
- The `npx --yes` commands of `accessibility-agents` and the audit script of `accessibility-engineering`. Tool names appear only with a pinned version and an ask-first rule.
- The Android, React Native and Expo parts of `kb-mobile-accessibility`, and the Office, PDF, ePub and desktop Windows skills.
- Anything from `impeccable` that calls its engine or sends data to its servers.
- `better-accessibility` text is not copied. See "Informed by".
