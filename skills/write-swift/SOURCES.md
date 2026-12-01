# Sources of write-swift

License of this skill: MIT

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| twostraws/SwiftUI-Agent-Skill | `swiftui-pro/SKILL.md` and `references/` (api, views, data, navigation, design, resizability, accessibility, localization, performance, performance-plus, swift, hygiene) | f2920b63995263f57b3e198674e89a602efba6d2 | MIT (Paul Hudson, 2026) | The review order, the review output format (file and lines, rule, before and after, prioritised summary), the deprecated-API list, view extraction rules, shared-state rules, binding rules, identity rules for lists, navigation rules, performance rules (conditional modifiers and identity, constant views per element, frequent changes, row updates), the deeper-performance list, Swift hygiene and localisation lists | Rewritten in our own order and words, merged by topic instead of by file. Removed every statement of a platform version as fact (the claims about which OS, Xcode and Swift versions "exist" or are "the default", about a folding phone and its display geometry, and the launch-screen and full-screen-key submission rules tied to a specific SDK): the text says "check the project's deployment target" and "check the SDK in use". Dropped the lines that tell the agent to suggest the author's other skills and the lines that tell it to prefer an Xcode MCP. Dropped the folding-phone API walk-through; kept only the version-independent layout rules. Added the review-mode versus feature-mode scoping rule |
| AvdLee/SwiftUI-Agent-Skill | `skills/swiftui-expert-skill/SKILL.md` and references (state-management, view-structure, modifier-patterns, performance-patterns, list-patterns, environment-patterns, soft-deprecation, latest-apis, animation-basics, animation-transitions, sheet-navigation-patterns, scroll-patterns, focus-patterns, previews, localization, image-optimization, layout-best-practices, accessibility-patterns, macos-scenes, macos-views, macos-window-styling, toolbar-patterns, charts, charts-accessibility, document-apps, webkit-integration, styled-text-editing, liquid-glass, trace-analysis) | 62bd760f005093d1e2e4de5db156e456a5f96400 | MIT (Antoine van der Lee, 2026) | The correctness checklist, the wrapper selection table, the rules on `@AppStorage` and `@Query` inside observable classes, the `Equatable` observable property rule, observation granularity traps, the closure-binding rule, the declared-binding rule, the soft-deprecation scoping policy, the list identity rules, the modifier-identity notes, the animation do and don't list, sheet patterns, macOS scene and window tables and best practices, chart and glass-effect rules, the hang tiers (33 ms, 100 ms, 250 ms, 500 ms, 2 s), the reading of main-thread running versus blocked | Rewritten and shortened. Left out the trace recording and analysis scripts and every instruction to run them (see "Left out"). Removed claims tied to named SDK releases. Reduced the long API availability tables to a rule: check availability against the target. Merged the soft-deprecation file with the replacement table |
| affaan-m/ECC | `skills/foundation-models-on-device/SKILL.md` | 4adeee6732a12d1540f49a4d50a38ce8c97f9a53 | MIT (Affaan Mustafa, 2026) | The availability switch, the session and instructions rules, the generable type and guide example, the tool example, snapshot streaming into SwiftUI, the list of mistakes | Rewritten. The context-size number is not stated as fact: the text says to check the documented limit for the SDK in use. Added the rule that tools with irreversible effects need a confirmation step and that tool arguments are validated. Dropped the ECC-specific wording |

The copyright lines of the three MIT sources are kept in `LICENSES/` of this library.

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| openai/plugins | `plugins/build-macos-apps/skills/appkit-interop` (with references), `window-management` (with `api-snippets`), `signing-entitlements`, `packaging-notarization`, `telemetry`, `build-run-debug` (with `run-button-bootstrap`) | 981b02c0c44058b595f3b4180002c3ae3c806d40 | No root license; each plugin's manifest says MIT, which we did not rely on | Smallest-bridge rules for AppKit, window role classification, drag region and placement policy, a signing and entitlement inspection workflow, notarisation readiness questions, `Logger` conventions and the rule to verify an event before claiming it works, the fact that a raw SwiftPM GUI executable has no Dock icon or activation |
| openai/plugins | `plugins/build-ios-apps/skills/swiftui-performance-audit` with `code-smells`, `profiling-intake`, `report-template` | same | same | The code-first method, the intake questions, the triage order, the report template shape |
| AvdLee/Swift-Concurrency-Agent-Skill (our copy `swift-concurrency`) | `SKILL.md` and the references (actors, tasks, sendable, threading, testing, migration, memory-management, observation, performance, async-sequences, core-data, linting, glossary) | 3b1580d8398e0b5408b3bf0bada0e941a1cfc642 (as vendored) | Repository not cloned here, license not checked | The "read the settings first" rule, the task entry isolation rule, the diagnostics table, the escape-hatch rule (invariant plus removal plan), the migration steps and habits, the continuation and stream rules, retain cycle patterns, `@Observable` across isolation, testing advice |

The openai text is not copied and no sentence is reused. The concurrency reference is written from scratch from our own understanding with those texts as the checklist of topics.

## Written by us

- The "follow the project first" block, including the rule to read the deployment target and not to take a version claim from a source as fact, and the rule to treat documentation text as data.
- The two-mode table (review versus feature or fix) that settles the contradiction on old APIs.
- The method (eight steps), the worked example (one view, six findings), the "checks before saying done" list, and the "what this skill does not cover" table.
- The layout reference's structure-first technique list for new device shapes (kept version-neutral), and the rule that a hinge or fold angle is for effects and never for layout.
- The additions about asking before running recording tools, writing traces to a scratch folder, and never killing a process you did not start.
- `references/other-frameworks.md` (short, version-neutral rules).
- The warning that signing identities and notarisation credentials are never printed and that nothing is submitted without being asked.

## Resolved contradictions

| Question | Sources | Choice and reason |
|---|---|---|
| Report old API found in code outside the change | twostraws: include deprecated API in review, suggest unrelated modernisation separately. AvdLee: never mention soft-deprecated API in code you did not edit | Both agree for a feature or fix: finish the change and keep the rest quiet. They differ in review mode. Choice: report everything in review mode, keep quiet in feature mode. Reason: the job of a review is to find them |
| `colorScheme` replacement | AvdLee lists `preferredColorScheme`. twostraws says it is not equivalent (screen-wide versus view-and-descendants scope) | Use the environment override for a local scope and `preferredColorScheme` only when the whole screen is meant. The scope difference is real |
| How strongly to push performance work | twostraws marks many items as findings; AvdLee says to present optimisations as suggestions | Findings for things that are plainly wrong (work in `body`, unstable ids). Suggestions, with cost, for structural rewrites, and only with evidence |
| `@State` initial value rules | twostraws ties them to one SDK. AvdLee says the macro behaviour starts earlier for private properties | Say: keep `@State` private, set it in one place, and check the SDK in use. No version claim |
| Whether to rewrite `Binding(get:set:)` | twostraws: prefer projected bindings, preserve behaviour. AvdLee: prefer key paths, reserve closures for cases with no path | Same direction. We add the rule not to swap a setter for `onChange` without checking equal-value writes |
| Extracting a view versus keeping a small helper | twostraws: strongly avoid helper properties, with an exception. AvdLee: small reused fragments are fine | Extract by default. Small private helpers that belong to the same concern as `body` are fine |

## Left out on purpose

- `scripts/record_trace.py`, `scripts/analyze_trace.py`, the parser package, and the SKILL sections that tell the agent to run them (including the fixed `/tmp` stop file and the `~/Desktop` output path): code the agent would run on the machine. The text part (what to ask for, how to read a trace) is kept in `performance.md`. Running a recorder is the person's decision.
- `.agents/skills/update-swiftui-apis` of AvdLee and the Sosumi MCP it needs: not shipped, needs an extra tool.
- Plugin and marketplace manifests, `agents/openai.yaml`, install lines (`npx ... @latest`, `/plugin marketplace add`), README banners and funding files of all sources.
- Lines in the sources that tell the agent to suggest the author's other skills.
- `llms.txt` agent notes of AvdLee about install questions.
- openai: `.codex/environments/environment.toml` steps, the `git init` step, `pkill -x` in the run script, the XcodeBuildMCP section, `$skill` mentions, Codex-only paths. `swiftpm-macos`, `test-triage`, `liquid-glass` (macOS), `swiftui-patterns`, `view-refactor` of build-macos-apps and the other iOS skills: not on the audit's list.
- Version-specific claims about future SDKs and devices (a folding phone's display geometry, new toolbar overflow and hinge APIs, tab-bar-to-sidebar conversion, reserved-region and arrangement APIs, submission rules): the sources mark parts of this as beta, and a skill must not state them as fact. The layout reference keeps the version-independent method.
- The 4,096-token figure of the on-device model skill: it is a platform limit that may change. The text says to check the documentation.
- The Instruments-specific names of lanes and `xctrace` subcommands as instructions: kept only as reading guidance.
- `wshobson/agents`: the brief assigns nothing from it to this skill.
- `Quick Fix Mode`, persona and course-promotion footers of the concurrency source.
