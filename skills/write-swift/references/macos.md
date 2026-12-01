# SwiftUI on macOS: scenes, windows, AppKit bridges, signing, logging

Adapted from openai/plugins `build-macos-apps` (`appkit-interop`, `window-management`, `signing-entitlements`, `telemetry`, `build-run-debug`; MIT, declared in the plugin's `.codex-plugin/plugin.json` line 12 as `"license": "MIT"`) and AvdLee/SwiftUI-Agent-Skill (MIT); changed by us. The signing section, the bridge steps and the logging rules are reworded and reordered. See `SOURCES.md` for pins.

Read this when the app has a Mac target: scenes and windows, menus and commands, file panels, drag and drop, bridging to AppKit, signing and notarisation checks, or app logging. Window and scene APIs differ by macOS version: check the project's deployment target before you use one, and gate with `#available`.

## Contents

- Scenes
- Windows
- Menus, commands, shortcuts
- Views and files
- AppKit bridges
- Signing, entitlements, notarisation
- Logging for runtime checks
- Building and running a Mac app
- Checklist

## Scenes

| Scene | Use for |
|---|---|
| `WindowGroup` | The main scene: many windows, tabs, an automatic Window menu |
| `Window` | A single, supplementary window (About, welcome). The app quits when a sole `Window` closes |
| `Settings` | The preferences window (Command-comma) |
| `MenuBarExtra` | An item in the menu bar. Menu style for a list of actions, window style for a custom panel. A menu-bar-only app also sets the "agent" Info.plist key so it has no Dock icon |
| `UtilityWindow` | A floating palette or inspector that follows the active main window (newer systems) |
| `DocumentGroup` | Document apps: the File menu and the document life cycle come for free |

- Prefer `Settings` over a hand-made preferences window, and `MenuBarExtra` over managing a status item through AppKit.
- Use `openWindow(id:)` to open or raise windows. Use the settings link or action to open preferences.
- Wrap Mac-only scenes in `#if os(macOS)` in a multiplatform project.

## Windows

- Classify each window's role first (main navigation, utility, About, media, welcome, borderless) and tune it to that role. Different roles want different chrome, resizing, restoration and placement.
- Use scene and window modifiers before any AppKit bridge.
- Size: set minimum sizes on the content (`frame(minWidth:minHeight:)`) and enforce them with `windowResizability(.contentMinSize)`. Always give a `defaultSize` so new windows start at a sensible size.
- Toolbar and title: keep a meaningful window title even when it is hidden (accessibility and menus use it). To hide only the title or the toolbar background, use the specific modifiers, and keep the window controls.
- Drag region: if the toolbar or its background is hidden, the window still needs somewhere to grab. Put a window drag gesture on a transparent strip of the content that has no controls of its own, and keep it clear of buttons and sliders so they still receive input.
- Materials: use system materials for window backgrounds (a thick material for a utility window) instead of hard-coded translucent colours.
- Behaviour: disable minimise or restoration only for windows where it adds little (About, first-run welcome). Keep restoration on for main document and navigation windows unless the person wants a fresh start each launch. The system-wide restoration setting applies by default.
- Launch: choose deliberately which window shows at launch, rather than relying on scene creation order.
- Placement: default placement says where a new window first appears. Ideal placement says how large a zoomed window gets. They are separate policies. Size media and document windows from the content's ideal size, clamp to the display's visible area, and remember external and rotated displays.
- A borderless window (plain style) still needs a visible move or close path.
- Toolbar style: unified or compact unified for most apps. Use an expanded style only for many items.
- Use `NavigationSplitView` for sidebar navigation. `HSplitView` and `VSplitView` are for IDE-style panes of equal peers. Use the inspector for supplementary panels.

## Menus, commands, shortcuts

- Define `Commands` for every repeatable action. Mac users expect menu items and keyboard shortcuts.
- Commands read the active window's state through focused values (`@FocusedValue`, declared with `@Entry`), not through globals.
- Use `CommandGroup` placements to replace, add before or add after a system group.
- Keep menu enablement next to the state it depends on. Use the AppKit responder chain for validation only when SwiftUI cannot express it.

## Views and files

- `Table` for multi-column data. On compact widths columns collapse, so combine info in the first column.
- `fileImporter` and `fileExporter` give the native panels. URLs from an importer are security-scoped: call `startAccessingSecurityScopedResource()` and balance it with the stop call.
- `PasteButton` for paste UI (no permission prompt). Direct pasteboard access only when you need it.
- Drag and drop: `Transferable` with `draggable` and `dropDestination`. Use `NSItemProvider` only for legacy compatibility. Keep file and pasteboard types explicit and validated.

## AppKit bridges

Choose the smallest bridge:

| Need | Bridge |
|---|---|
| The behaviour already exists in scenes, toolbars, commands, inspectors or standard controls | Pure SwiftUI |
| One AppKit view with a light life cycle | `NSViewRepresentable` |
| Controller life cycle, delegation, presentation | `NSViewControllerRepresentable` |
| `NSWindow`, panels, responder chain, menu validation, app-level behaviour | A small, tested bridge object |
| SwiftUI inside AppKit | `NSHostingController` or `NSHostingView` |

Steps:

1. Say what SwiftUI cannot do here, in one phrase (a window property, text system behaviour, menu validation, a file panel, drag and drop, first responder).
2. Bridge only that. Do not port a whole screen to AppKit for one control.
3. Keep one source of truth. SwiftUI owns values, selection and observable models. AppKit objects live inside the representable, its coordinator or the bridge object.
4. Give the bridge a narrow face: a binding for editable state, a small callback per event, a focused service only if one is needed.
5. Expect SwiftUI to re-create representable views. A coordinator holds delegate and target-action glue and nothing else.

Write to the platform view only when the new value differs from what it shows, to avoid update loops. Never set `frame` or `bounds` on a view that SwiftUI manages. Keep open and save panels behind a small helper. Do not hold global references to windows.

## Signing, entitlements, notarisation

Use this when launch fails with a signature message, a sandbox mismatch, a missing entitlement or a Gatekeeper rejection, and when someone prepares a build to hand out.

**Ask the person first: signing, identities and notarisation use their Apple account.** Ask before you run any command in this section, and say what it will show. The commands below only read, but they list identities and entitlements that belong to the person. Never print, paste or store a certificate, a key, a password or a provisioning profile. Do not submit anything for notarisation and do not publish a build unless asked.

| What you want to know | Command (ask first: this uses their Apple account) |
|---|---|
| The signature and entitlements of a built app | `codesign -dvvv --entitlements :- <path>`. Some `codesign` versions warn about this form and expect `--entitlements - --xml`: verify in `man codesign` on this Mac |
| Whether Gatekeeper accepts it | `spctl -a -vv <path>` |
| Which signing identities exist on this Mac | `security find-identity -p codesigning -v` |
| What an entitlements or plist file says | `plutil -p <path>` |

Sort the failure into one class before you propose a fix:

| Class | Typical sign |
|---|---|
| Not signed, or signed ad hoc | No team identifier in the `codesign` output |
| Wrong identity | A development identity on something meant for distribution, or the reverse |
| Entitlement does not match | The app asks for a capability the profile or the sandbox settings do not grant |
| Hardened runtime | A library load or JIT use blocked at launch |
| App Sandbox | A file or network access denied |
| Nested code not signed | A helper, framework or tool inside the bundle is unsigned |
| Not notarised | Gatekeeper rejects a downloaded build |

Rules:

- Name the exact entitlement and the reason for it. Do not guess entitlements.
- A local debug run needs signing but not notarisation. Do not treat the two as one problem.
- If the cause is a build setting or a provisioning profile, say that.
- If you have no built artefact, say that you are reading project settings and not the product.
- Before a distribution check, ask which goal it is (check a local archive, check a signed app, or troubleshoot notarisation). Then check bundle structure, nested code, hardened runtime, identity and entitlements, and say whether the build looks ready and what is still missing.
- Running the signing and notarisation steps themselves (the identity, the credentials, the upload) is the person's job.

## Logging for runtime checks

- Log with `Logger` from `OSLog`, not `print`. One subsystem (the bundle identifier) and one category per feature (`Windowing`, `Commands`, `Sync`).
- Log what the user did and what changed: a window opened, a command ran, a sync finished, a fallback was taken. One informative line per user action; noisy detail at debug level.
- Never log secrets, tokens, personal data or document contents. Give interpolated values the right privacy level.
- To see an event, read it in Console with a subsystem or process filter, or from the terminal with `log stream --style compact --predicate 'subsystem == "..." && category == "..."'`. Do not say an event works until you have seen it fire.
- Remove or lower temporary logs before you finish.
- Use signposts only to measure a time span.

## Building and running a Mac app

- A SwiftPM GUI app run as a raw executable has no Dock icon, no foreground activation and no bundle identifier. Run it as an app bundle, or from Xcode. A command-line tool is the only product that runs raw.
- If the window does not come forward, check that the app sets its activation policy and activates itself.
- When a project has a run script, use it. Do not write run scripts into the app source folders. A run script stops only the process it started (the one you launched), never another process by name.
- Do not start or kill processes you did not start. Do not initialise a git repository or write tool-specific config files unasked.
- Build output can be huge: report the first real error, with the smallest useful snippet and what it means. Classify it (compiler, linker, signing, build settings, missing SDK, script, launch).

## Checklist

- [ ] Each window has a role and the right scene type.
- [ ] Minimum and default sizes are set. A hidden toolbar has a drag region.
- [ ] Repeatable actions are commands with shortcuts.
- [ ] Security-scoped URLs are balanced.
- [ ] Each AppKit bridge is narrow, one-way and has one source of truth.
- [ ] Signing claims come from inspected output, not assumption.
- [ ] Logs carry no secrets and the event was seen firing.
