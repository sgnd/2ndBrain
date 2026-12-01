# Native Apple design (iOS, iPadOS, macOS)

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

API names here are pointers; confirm each against Apple's documentation for the project's deployment target.

For SwiftUI and UIKit screens on Apple hardware. The test for every native screen: would a fluent iPhone or Mac user trust this app, or pause at off-spec controls? The tell of a weak native app is "ported from a website": reinvented navigation bars, a custom back gesture, web-shaped buttons, hover-dependent affordances. Default to the platform's components. Depart only for a reason the person would thank you for.

On native, the platform's guidelines govern structure, navigation and interaction. A brand expresses itself through the layer the platform leaves open: tint color, type accents, motion personality and content.

Use the project's own tokens and components first. Adapted in part from the iOS and native-adapt references of pbakaus/impeccable (Apache-2.0). Its notice says its iOS reference is itself distilled from ehmo/platform-design-skills (MIT, pin 38dad6e1e3c7), which is therefore the origin of that material; see `../SOURCES.md`. Also adapted from the iOS design review rubric of garrytan/gstack (MIT). The cross-device checklist is written by us. Platform values below (sizes, counts, durations) are starting points: confirm them against Apple's current guidance for the OS versions you ship to.

## 1. Layout and structure

- Lay out inside the safe-area insets. No controls under the notch, the Dynamic Island, the home indicator or rounded corners. Backgrounds may reach the edges.
- Navigation: a tab bar for a few top-level sections (about five at most on a phone; confirm the count in Apple's current guidance), never for actions, a navigation stack for hierarchy, a sheet for a self-contained task. No custom global navigation, no mixed metaphors.
- Do not disable or cover the left-edge swipe back. It is muscle memory.
- Large titles on top-level screens collapsing to inline on scroll. Deep detail screens stay inline.
- Settings-shaped content uses grouped or inset lists, not a pile of custom cards. The saving rule (autosave or a Save button) and the change from a sidebar to a phone list are in `structure-and-layout.md`, section 11.
- Information density: content fits without horizontal scroll. Long screens have anchors or sections. Lists use real platform patterns (swipe actions, context menus).
- Respect the keyboard: inputs must not hide behind it. Adjust insets.

## 2. Touch targets and spacing

- On touch platforms, 44 by 44 points minimum for every tappable control, with breathing room between neighbors. Text-only tappable regions are not an excuse to go below it. On the Mac, which is driven by a pointer, use the platform's standard control sizes (see Apple's macOS guidelines) instead of this number.
- A 4 or 8 point grid. No magic 17 or 23 point paddings.
- Primary actions within thumb reach on phones.

## 3. Type

- Use the system text styles (large title through caption) so text follows the person's reading size. Do not hard-code point sizes. On iOS at the default text size the body style is about 17 pt and the smallest styles about 11 pt. These differ on macOS and watchOS and by OS version: confirm them in Apple's typography tables.
- The system font carries the UI. A brand face may appear in display moments, and where it does, scale it with the system text styles too.
- Hierarchy from weight, size and leading together. Display text tightens tracking as it grows and small text opens slightly. Do not fix one tracking value for every size.
- Layout must survive the largest text sizes (including the accessibility sizes). The behavior and the code are in `check-accessibility` (`apple-platforms.md`). Design rule here: a row that fits at the default size reflows to a stack at large sizes, labels wrap instead of truncating, and images and spacing that belong to text scale with it.

## 4. Color, materials, appearance

- Use semantic system colors, named by role (primary and secondary text, background, separator, tint). The API names differ between UIKit, AppKit and SwiftUI: look them up for the platform you target. They adapt to Dark Mode and increased contrast. Raw hex breaks there.
- Dark Mode is a first-class appearance. Design and test both, and test them separately, not by inference. Contrast ratios must hold in both: 4.5:1 for body text and 3:1 for large text and controls.
- One tint color drives interactive elements. Decoration is not its job.
- Use the platform's own material styles for blur and translucency behind bars and sheets (confirm what the target OS offers). No hand-rolled glass imitation.
- Meaning is never carried by color alone. People can turn on system options that add shapes or labels (see the display settings in `check-accessibility`, `apple-platforms.md`), and your design should already work without color.
- Color blindness: test the palette for the common types (red-green first).

## 5. Controls and components

- Use platform controls: switch, segmented control, stepper, system pickers, action sheets, alerts, context menus, swipe actions. Reinventing them for flavor is the most common native slop.
- Symbols: use the system symbol set rather than a web icon set. Symbols are designed to sit with text of the same size and weight; check Apple's symbol documentation for the weights, scales and behaviors your target OS supports.
- Modality is deliberate: a sheet for a focused dismissible sub-task, a full-screen presentation for immersion. Clear Cancel and Done. Honor swipe to dismiss unless data loss needs a guard.
- Destructive actions use the destructive style and are separated from normal actions.
- Loading, empty and error states exist and are intentional: no blank screen during async work, and an empty state explains what to do next. See `states.md`.

## 6. Motion

- Use the system transitions. Push slides, sheets rise, and dismissal reverses the entrance. Custom transitions that fight the navigation model disorient.
- Keep few things moving at once, and keep feedback short (roughly 200 to 300ms is a starting range; this is a heuristic, not an Apple rule). Springs with damping that fits the flow: serious flows are not bouncy.
- Honor Reduce Motion: crossfade instead of parallax and large slides. Details in `check-accessibility`.
- Fluid feel: respond on touch down, track 1:1 while dragging, hand the release velocity to the animation, make every transition interruptible, and give soft resistance at boundaries. See `motion.md`.

## 7. Adaptivity

- Drive structure from the available size (size classes or window size), never from device-model checks.
- Phone to tablet: restructure, do not stretch. A scaled-up phone UI on a tablet is the failure mode. On larger screens a tab bar may adapt into a sidebar, lists become list-plus-detail and sheets may become popovers. What adapts automatically depends on the OS version: check the target.
- Multitasking is a size: on a tablet your app can be given a narrow window. Lay out from the size you are actually given.
- Landscape restructures into side-by-side panes and never clips or letterboxes. Lock orientation only when the task needs it.
- Web or other platform to Apple: reconform, do not reflow. Replace web navigation with the platform's model, HTML-shaped controls with platform controls, hover with touch-first affordances, and pixel type with text styles.
- Mac: sidebar navigation, a menu bar with real menu items and shortcuts, keyboard focus, resizable windows with sensible minimums, pointer hover is available there (unlike touch). Do not ship a stretched iPad layout.

## 8. Verification

- Take screenshots from the Simulator or a device, not from a browser. Capture every device class the app ships to: at least one iPhone, and an iPad when it is a target.
- Include Dark Mode and a large text size in the pass. A check at a large text size catches the truncation a fixed layout hides.
- Simulators give breadth. Gestures, posture and performance need hardware. Say which one produced the evidence and what stayed untested.
- Do not hand an app over on one device, one appearance and one text size.

## 9. Review rubric for a native screen

Score each screen 0 to 10 per dimension and say what would raise it to 10. Report findings with the screen and, where you have the code, the file and line. Ask for a decision on anything under 7.

| # | Dimension | What a 10 looks like |
|---|---|---|
| 1 | Type hierarchy | System text styles at the right scale, line height matching size, no small body text |
| 2 | Spacing rhythm | A 4 or 8 point grid used consistently, safe-area insets respected |
| 3 | Color hierarchy | Primary action highest contrast, secondary muted, destructive distinct. Dark mode renders correctly. 4.5:1 body, 3:1 large |
| 4 | Touch targets | Every interactive element on a touch platform at least 44 by 44 points. On the Mac, the platform's standard control sizes |
| 5 | Loading, empty, error | Each present and intentional, empty states say what to do next |
| 6 | Accessibility | Names on every control, large text does not break layouts, Reduce Motion honored, palette checked for color blindness |
| 7 | Animation discipline | Few things move at once, feedback is short (a heuristic of about 200 to 300ms), damping right for the flow |
| 8 | Platform idiom | Native navigation and components, no web-style hamburger on a phone |
| 9 | Information density | Fits without horizontal scroll, real list patterns, section anchors on long screens |
| 10 | Slop check | No generic stock layout, no leftover sample data, no Material Design pasted from another platform, no machine-looking gradients |

For a cross-platform review, translate idioms and never transplant them:

| Apple | Other platform |
|---|---|
| Tab bar | Navigation bar, rail or drawer |
| Edge-swipe back | System back gesture or button |
| Switch, segmented control, system pickers | The platform's own switch, chips, pickers |
| Action sheet | Bottom sheet or dialog |
| System symbols, system font, text styles | The platform's symbols, font and text scaling |
| Semantic system colors, materials | The platform's color roles and elevation |
