# Sources of design-interface

License of this skill: MIT

Some reference files adapt text that is under Apache-2.0 (marked in the table). Those parts keep their Apache-2.0 notice and say what we changed. Keep each copyright line below in the library's `LICENSES/` folder, and the Apache-2.0 text for the two Apache sources.

Reviewed commits come from the safety audit's `clone.log` of 2026-12-01.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| emilkowalski/skills | `emil-design-eng`, `animate` (+ RECIPES), `review-animations` (+ STANDARDS), `choreograph`, `gestures`, `animation-performance`, `apple-design`, `mobile-native`, `break-ui` (+ CATALOG), `animation-vocabulary` | cdc447ac47ade70daa931b5134a56f9ba0b26e95 | MIT, Copyright (c) 2026 Emil Kowalski | The animate-or-not frequency gate, purpose list, easing decision and the three custom curves, duration table, scale-from-0.95 and origin rules, press scale, transitions versus keyframes, choreography (cast, relationships, stagger limits, exits), the two phases of a gesture, velocity projection and release rules, the frame budget and property cost tiers, the traps (inherited CSS variables, per-frame state, blur), `will-change` rule, reduced-motion approach, mobile web fixes and the baseline, the worst-case data method, catalog and failure signatures, truncate or wrap rules, the fluid-interface and materials notes | Merged ten skills into one motion reference and one states reference. Dropped the branded first reply, the forced Before/After table, library-specific advice and the `pick-ui-library` hand-offs. Resolved the contradictions listed below. Re-ordered and shortened |
| anthropics/skills | `frontend-design/SKILL.md` | e4bb5d960d87126ff3b3a8af1a104b7db67560ba | Apache-2.0, `LICENSE.txt` inside the skill folder | Ground it in the subject, the five named generated looks, the two-pass plan then review, restraint and self-critique, the writing-in-design rules | Changed: reorganized into the taste reference, removed the role-play framing, the memory-lookup line and the client-confirmation step, added the floor and the page rules from other sources. This is a modified version, not the original text |
| nextlevelbuilder/ui-ux-pro-max-skill | `.claude/skills/ui-ux-pro-max/SKILL.md` (priority table only) and `references/pro-rules.md`, `references/quick-reference.md` | 8dcc92c1970fa40d204dcdcce42bda9862371501 | MIT, Copyright (c) 2024 Next Level Builder | The priority order of rule categories, the native pre-delivery checklist (icons, interaction, light and dark contrast, layout), many single rules (forms and feedback timing, navigation, charts and maps, loading states, perceived performance) | Left out every search-tool step, the stack tables and the data files. Rewrote the rules into the structure, states, color and motion references, kept values |
| nutlope/hallmark | `skills/hallmark/SKILL.md` (The Floor), `references/brand-truth.md`, `references/interaction-and-states.md`, `references/dark-mode.md` | 04977e15f3dfd6ee4b74c887dac3eb52665d6c92 | MIT, Hallmark contributors | The floor rules, the eight states table and the field recipe, the brand-truth protocol with its safety limits, the dark-mode derivation table and discipline | Dropped the stamp rule, the lint command, the theme dealing, the cache folder, the vendor branding and every script call. Marked rules 9 and 12 of the floor as marketing rules |
| Leonxlnx/taste-skill | `skills/taste-skill/SKILL.md` (without the frontmatter hook), `references/layout-v4.md`, `references/motion.md`, `references/system.md` (read for values) | 952435f63acece7d2fcb4b4d3c1786c1c43603e0 | MIT, Copyright (c) 2026 Leonxlnx | House rules for company pages: kind of business decides the page, one section per screen, equal edges, hero rules, plain copy, hover layer values, never list, final checklist | Left out the Stop hook, all dealing and gate scripts, the asset kit, the dealt palettes, Google-hosted fonts, the history files and the forced run steps. Kept only the rules that hold without the kit and marked which apply to marketing pages only |
| pbakaus/impeccable | `reference/ios.md`, `harden.md`, `critique-rubric.md`, `clarify.md`, `typeset.md`, `audit.md`, `audit.native.md`, `adapt.md`, `adapt.native.md`, `layout.md`, `colorize.md`, `polish.md`, `craft-floor.md` | e133001fee028d577d3640aecc107f4d6805cf34 | Apache-2.0 (`LICENSE`). Its notice says `ios.md` is itself distilled from ehmo/platform-design-skills (MIT) | The iOS checklist and slop test, the hardening dimensions (extreme input, errors, i18n, edge cases, Arabic-script notes), the cognitive load checklist, heuristic scoring guide and personas, the clarify method, the typography assessment and line-break rules, the audit dimensions and severity, the adapt strategies, the layout and color method, the polish triage order, the craft floor bans | Changed: removed every call to its engine and the detector, report storage, hooks, command routing, live-mode parameters, visitor modes and the "roll" catalog. Removed the `/impeccable` command names. Shortened and merged. Everything is our rewording. This is a modified version |
| garrytan/gstack | `ios-design-review/SKILL.md` (the rubric, lines 105 to 149 and 164 to 185 only) | dac70abdc0e1a7d0881642478c8e361d0f6a2fca | MIT, Garry Tan | The ten scored dimensions for a native screen | Left out the preamble, telemetry, the QA daemon loop and the output path. Reworded as a table with what a 10 looks like |
| Community-Access/accessibility-agents | `cognitive-accessibility` (plain-language checks only) | a538edc9edfb98cdd8bae96d6b79542874b478f7 | MIT, Copyright (c) 2026 Taylor Arndt | Sentence length limits (15 to 20 words, flag 25), error messages that name the problem, cause and fix without blame | Merged into `interface-copy.md`. The rest of that skill is used in `check-accessibility` |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| vercel-labs/agent-skills | `skills/web-design-guidelines` | 5a37a6329fbad3666c3207392a6a7c0110e92efb | No license file in the repository or the skill folder | A compact web review list: typography characters, content handling, images with dimensions, touch rules, dark-mode meta tags, locale formatting, anti-patterns. Written here in our own words. Rules that conflict with ours (title case headings) were not taken |
| miqdadbadjuber/anti-slop (our copies `antislop-ui`, `antislop-layoutmobile`, `antislop-human`) | whole skills | not cloned | License not checked. Chief to confirm | The slop tells list, the app and dashboard defaults (default shell, invented stat cards, filler feed, charts without a question, generic table columns, filler data) and the Tell/Why/Fix shape. Written in our own words |
| jakubkrehel/skills (our copies `better-layout`, `better-typography`, `better-colors`, `better-motion`, `better-ui`, `better-interface`, `interface-review`) | whole skills and their reference files | not cloned. Our copy of `better-interface` carries an MIT license file for this source (Copyright 2026 Jakub Krehel) | The clone was not available to check. Chief to confirm the license and the pin | Exact values for group spacing, line height by role, tracking by size, the concentric radius formula, image outline recipe, icon stroke table, the ramp rules, the escalation list and the cheaper-fix order, spring and press values. The facts and numbers are in this skill in our own words. Chief may upgrade this row to "adapted" once the license is checked |
| VoltAgent/awesome-design-md (our copy `design-references`) | the wrapper skill and its completeness checklist | not cloned | License not checked here (our copy says MIT, pinned fcc7028) | The idea of comparing a design with well-made products and the checklist of what a design system should state. Used in `taste-and-originality.md` section 6 in our own words. The 84 analyses are data about other brands and are not included |
| Leonxlnx/taste-skill (our copy `design-taste-frontend`) | the installed copy | n/a | n/a | Our installed copy carries the Stop hook and the scripts. We used the clone's text without them |

## Written by us

- The decision to open with "use the project's tokens and components first" and the ordering of the method (frame, structure, type, color, surfaces, states, motion, taste, adapt and review).
- The state matrix in `states.md` (the full list including partial data, read-only, offline, no permission, right to left, large text, light and dark), and the order of work.
- Light and dark parity as a rule that applies to every state, not only colors, and the suppression of theme-switch transitions with the first-paint rule.
- The native Apple reference as one design reference: the text-size reflow rule, the Mac notes, the cross-platform translation table, the evidence rule for simulators versus hardware.
- The decision tables in the motion reference that merge sources: bounce policy, press value, the reduced-motion policy, the gentler-variant rule.
- The slop tells list in `SKILL.md`, the checks before "done", the not-covered table and the reading map.
- The merge of the copy rules into one reference, with a check that the final text is as short as it can be without losing meaning or recovery.

## Contradictions resolved

| Topic | Sources | We chose | Why |
|---|---|---|---|
| Spring bounce | `emil` allows 0.1 to 0.3 on drag release and playful UI. A polish skill we only informed from says bounce is always 0 | Default 0. 0.1 to 0.3 only after a momentum gesture | Both are right in their case. Overshoot reads as physical only when force was applied |
| Press scale | 0.97 (emil), 0.96 (polish skill), 0.95 to 1.05 (ui-ux-pro-max) | 0.97 default inside a 0.95 to 0.98 band. The project's own value wins | The band is the real rule. The exact value is a project decision |
| Dropdown and modal duration | emil 150 to 250 and 200 to 500. The polish skill 250 and 350 to 450 | emil's table, exits at 60 to 70 percent of the enter | One table is easier to follow, and it matches the "under 300ms for UI" rule |
| Reduced motion | emil: fewer and gentler. A polish skill: wrap motion in a no-preference query. A community skill: global near-zero duration reset. `impeccable` audit: flag a global kill that destroys useful feedback | Gentler variant per animation. A global reset is a last-resort fallback | Keeps useful feedback and still lowers vestibular triggers |
| Heading case | vercel guidelines: title case. frontend-design, hallmark and taste-skill: sentence case | Sentence case, project's convention wins | Four sources against one, and it reads plainer |
| Labels in capitals | hallmark and frontend-design: no tracked capitals or eyebrows. A type skill: tracking 0.05em for uppercase labels | Do not default to tracked capitals. If the project uses them, 0.05em at 14px or smaller | Avoids the generated tell, and still gives the value when the system needs it |
| Validation timing | ui-ux-pro-max: on blur. hallmark: on blur once touched, then on input. A form skill: on submit | After the first blur with a value, then on input. Empty required fields at submit. Never pre-disable submit | Matches the most careful version |
| Accordions and animated height | emil tolerates height animation for accordions. taste-skill shows every answer open and never animates height | Tolerated for accordions, measured, short | Different goal: a long document page versus an interface |
| Captions | taste-skill bans every caption under a picture | Not adopted as a general rule. Kept only for decorative pictures on marketing pages | An informative picture needs text. The ban was a house look |
| Section height | taste-skill makes every section one or two screens | Kept only as a marketing page option | A rule about long documents and apps would harm them |

## Left out on purpose

- The branded "Initial Response" blocks of every `emil` skill and the forced output tables: they stall a worker that loads the skill with no question and clash with our report shape.
- `emil` `learn-taste` (reads past session transcripts), `ask-sonner`, `pick-ui-library`, `animate-expo`, `prototype`, `improve-animations`, `remove-animations`, `find-animation-opportunities`, `ask-emil`: off topic, tied to one library, or reading private files.
- `ui-ux-pro-max` search tool, CSV databases, GSAP presets, stack tables, the design, brand, slides and styling skills, the `stack/` template: they need scripts, paid image services and unpinned installs.
- `hallmark` stamp, lint run, theme dealing, picture and capture tools, image generation, the hook installer, the vendor branding.
- `taste-skill` Stop hook, gate, dealers, asset kit, scenes and effects, fonts from a third-party host, symlink installer.
- `impeccable` main skill, all engine calls, hooks, telemetry, the catalog roll, new-work and live modes, onboard, delight, bolder, overdrive, quieter, distill, document and doctor references, and `optimize.md` (performance belongs to `write-web`). We took only the guidance text named in the table.
- `anthropics/skills` everything except `frontend-design`.
- `gstack` everything except the iOS rubric.
- Brand-specific lists and sample values inside the sources.
