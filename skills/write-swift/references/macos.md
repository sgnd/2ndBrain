# SwiftUI on macOS: scenes, windows, AppKit bridges, signing, logging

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
- Drag region: if you hide the toolbar background or the toolbar, extend the draggable area into the content with a window drag gesture on a transparent, non-interactive header. Insert it between media and transport controls so the controls keep their input.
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

1. Name the capability gap exactly (window, text system, menu validation, drag and drop, file panels, first responder).
2. Pick the smallest boundary. Do not port a whole screen to AppKit for one control.
3. SwiftUI owns value state, selection and observable models. AppKit objects stay inside the representable, coordinator or bridge object. Do not keep two sources of truth.
4. Expose a narrow interface back: bindings for editable state, small callbacks for events, a focused service only if needed.
5. Check life cycle assumptions: SwiftUI can re-create representables. Coordinators hold delegate and target-action glue only.

Update the platform view only when the value differs from what it shows (avoids loops). Never set `frame` or `bounds` on a view that SwiftUI manages. Keep open and save panels behind a small helper. Do not keep global references to windows.

## Signing, entitlements, notarisation

Use these when launch fails with a signature message, a sandbox mismatch, a missing entitlement, or a Gatekeeper rejection, and when preparing a distributable build.

Inspect first (these commands read; they do not change anything):

```
codesign -dvvv --entitlements :- <path-to-app-or-binary>
spctl -a -vv <path-to-app-or-binary>
security find-identity -p codesigning -v
plutil -p <path-to-entitlements-or-plist>
```

Classify the failure before proposing a fix:

- Unsigned or ad hoc signed.
- Wrong identity.
- Entitlement mismatch.
- Hardened runtime issue.
- App Sandbox issue.
- A nested helper, framework or tool that is not signed.
- A distribution prerequisite (notarisation) that is missing.

Rules:

- Do not invent entitlements. Name the exact one and why.
- Local debug signing and notarisation are different things. Notarisation is not required for a local debug run.
- If the real cause is a build setting or a provisioning profile, say so.
- When you do not have the exported artefact, say that you are inferring from project settings.
- For a distribution check: confirm the goal (local archive check, a signed app, or notarisation troubleshooting), validate the bundle structure, nested code, hardened runtime, identity and entitlements, then say whether the app looks ready and what the top missing prerequisite is.
- Signing identities, notarisation credentials and uploads are the person's to run. Do not print or paste a key, a password or a profile. Do not submit anything for notarisation or publish a build unless asked.

## Logging for runtime checks

- Use `Logger` from `OSLog`, not `print`, for app events. One subsystem (the bundle identifier) and a category per feature (`Windowing`, `Commands`, `Sync`).
- Log action boundaries and state transitions: a window opened, a menu command ran, a sync finished, an unexpected fallback. One high-signal line per user action. Debug level for noisy detail.
- Do not log secrets, tokens, personal data or document contents. Mark interpolated values with the right privacy level.
- To check an event fires, read it from Console with a process or subsystem filter, or from the terminal with `log stream --style compact --predicate 'subsystem == "..." && category == "..."'`. Do not claim an event is wired until you have seen it.
- Remove or demote temporary debug logs before you finish.
- Add signposts only to measure a time span.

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
