# Apple platforms: iOS, iPadOS, macOS

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

API names here are pointers; confirm each against Apple's documentation for the project's deployment target.

For SwiftUI and UIKit (and AppKit where noted). Use the project's accessible components and helpers first. Native first applies here too: a system control already carries names, traits, text scaling, focus and keyboard behavior, and a custom view has to rebuild each of them.

The modifier and property tables are adapted from the `kb-mobile-accessibility` skill of Community-Access/accessibility-agents (MIT, SwiftUI and UIKit parts only). The target and appearance checks adapt the native audit text of the first source above and text of nextlevelbuilder/ui-ux-pro-max-skill (MIT). The sections on Dynamic Type, Reduce Motion and display settings, Voice Control, Switch Control, keyboard and the test matrix are written by us because no source covered them. Names and minimum OS versions change: check each one against Apple's documentation for the lowest version you ship to, and say so when you cannot. See `../SOURCES.md`.

## 1. What to check on a native screen

| Area | Question |
|---|---|
| Names | Does every control have a name that contains its visible label? |
| Roles and traits | Does each element say what it is (button, header, link, image, selected)? |
| Order and grouping | One phrase, one stop. Reading order matches the visual order |
| Actions | Is every gesture-only action reachable another way? |
| Announcements | Are changes announced without stealing focus? |
| Text size | Do all text styles scale, including accessibility sizes, with no clipping? |
| Motion and display settings | Reduce Motion, Reduce Transparency, Increase Contrast, Bold Text, Differentiate Without Color |
| Voice Control | Can every control be activated by saying its name? |
| Switch Control | Can every function be reached by scanning, in a sensible order? |
| Keyboard and pointer | Full Keyboard Access, hardware keyboard, shortcuts, pointer |
| Targets | 44 by 44 points, spacing |
| Appearance | Light, dark and increased contrast checked separately |

## 2. Names, traits, values, hints

SwiftUI modifiers:

| Modifier | Purpose |
|---|---|
| `.accessibilityLabel("...")` | The spoken name. Short, no role word ("Delete", not "Delete button") |
| `.accessibilityValue("...")` | The current value (sliders, progress, a stepper) |
| `.accessibilityHint("...")` | What happens, spoken after a pause. Use rarely, only when the result is not obvious from the name |
| `.accessibilityHidden(true)` | Removes the element from the VoiceOver tree. For decoration only |
| `.accessibilityElement(children: .combine)` | Merges the children into one element |
| `.accessibilityElement(children: .contain)` | Keeps children as sub-elements of a group |
| `.accessibilityElement(children: .ignore)` | The container is the element, children are hidden. You must then provide the label |
| `.accessibilityAddTraits(.isButton)` | Adds a role trait. Also `.isHeader`, `.isLink`, `.isImage`, `.isSelected`, `.isSearchField`, `.isModal`, `.updatesFrequently`, `.isSummaryElement` and others |
| `.accessibilityRemoveTraits(.isImage)` | Removes a wrong trait |
| `.accessibilityInputLabels([...])` | Alternative names for Voice Control |
| `.accessibilitySortPriority(n)` | Reading order inside a container (higher is earlier) |
| `.accessibilityAction(named: "...") { }` | A custom action in the actions rotor |
| `.accessibilityAdjustableAction { direction in }` | Swipe up or down to adjust a value |
| `.accessibilityActivationPoint(point)` | Where a double-tap activates |
| `.accessibilityRotor(...)` | A custom rotor for jumping between items |
| `.accessibilityFocused($state)` | Moves VoiceOver focus programmatically |
| `.accessibilityRepresentation { }` | Presents a custom control as a standard one |
| `.accessibilityIgnoresInvertColors()` | Keeps images and video natural when Smart Invert is on |

The rotor, focus and representation modifiers, and newer traits such as a toggle trait, need newer OS versions than the rest. Check the minimum version of each against the project's target before using it.

UIKit properties:

| Property | Notes |
|---|---|
| `isAccessibilityElement` | `true` on a custom view that should be read |
| `accessibilityLabel`, `accessibilityValue`, `accessibilityHint` | As above |
| `accessibilityTraits` | A set of traits (`.button`, `.header`, `.selected`...) |
| `accessibilityFrame` | The focus rectangle |
| `accessibilityCustomActions` | Custom actions |
| `accessibilityElements` | Sets the order of a container's children |
| `shouldGroupAccessibilityChildren` | Groups children in one navigation unit |
| `accessibilityViewIsModal` | `true` traps VoiceOver inside (for a custom modal) |
| `accessibilityElementsHidden` | Hides all children |
| `accessibilityPerformEscape()` | The two-finger scrub to dismiss a modal |
| `accessibilityPerformMagicTap()` | The two-finger double tap for the main action |
| `accessibilityActivate()` | Override what double-tap does |

Rules:

- Label in name: the spoken label contains the visible text. Voice Control depends on it.
- Do not put the role in the label. The trait says it.
- Icon-only buttons need a label. Images that carry meaning need a label. Decorative images are hidden.
- A control with a value announces label, then value, then role. Keep the value current while it changes (a slider).
- State is spoken through traits and values (selected, expanded, on or off), not by changing the label.
- Mark real headings with the header trait. People navigate by heading with the rotor.
- Hints are not a substitute for a clear label.

## 3. Grouping and reading order

- "One phrase, one stop." A row made of an avatar, a name, a time and a preview text reads as one element ("Ada, 6:37 PM, Lunch tomorrow?"), not four swipes. Use `.accessibilityElement(children: .combine)`, or set a label that composes the parts. Keep real controls inside a row reachable as custom actions or children.
- Do not combine so much that a real control is buried. A row with a primary tap and a secondary button keeps the button as its own stop or a custom action.
- Reading order follows the layout order. When the visual order differs from the code order, fix the layout or set the sort priority. Do not rely on a screen reader guessing.
- Decorative backgrounds and separators are hidden.
- A custom modal: set the modal trait or view flag so VoiceOver does not read the content behind it, and post a screen-changed notification when it appears.

## 4. Actions, rotor, announcements

- Every gesture-only action also exists as a custom action or a visible control. Swipe to delete is reachable as a custom action named "Delete". A drag to reorder has move up and move down actions.
- A value adjusted by a slider or stepper is adjustable (swipe up and down) with a spoken value.
- Rotor entries for long, sectioned content (headings, links, custom items).
- Announce changes that matter without moving focus:
  - SwiftUI, on recent OS versions: a SwiftUI announcement API exists (look for `AccessibilityNotification.Announcement` in Apple's documentation and confirm its minimum OS). On older targets use the UIKit call below.
  - UIKit: `UIAccessibility.post(notification: .announcement, argument: "...")`. After a layout change that adds or removes elements, post `.layoutChanged` (with the element to focus). After a whole new screen, `.screenChanged`.
  - Keep announcements short. Do not announce on every frame or every keystroke.
- Never rely on a visual toast alone: pair it with an announcement. Never move VoiceOver focus into a toast.
- Time-limited prompts can be extended.
- Escape: a custom modal supports the two-finger scrub (`accessibilityPerformEscape`). Magic Tap performs the app's primary action (answer a call, play or pause).

## 5. Dynamic Type

People set a text size in Settings, and some use the larger accessibility sizes. The sizes run: extra small, small, medium, large (the default), extra large, extra extra large, extra extra extra large, then accessibility 1 to 5. Layouts that only work at the default are a defect, and a very common one.

Rules:

1. Use the system text styles (large title, the title levels, headline, body, callout, subheadline, footnote and the caption levels) so text follows the setting. SwiftUI: `.font(.body)`. UIKit: `UIFont.preferredFont(forTextStyle:)` with `adjustsFontForContentSizeCategory = true`.
2. A custom font scales through the type metrics: SwiftUI `Font.custom(_, size:, relativeTo:)` or a scaled metric, UIKit `UIFontMetrics(forTextStyle:).scaledFont(for:)`. A fixed point size ignores the setting.
3. Values that belong with text scale too: icon size, padding that frames text, row height. SwiftUI `@ScaledMetric`. UIKit `scaledValue(for:)` called on an instance (`UIFontMetrics.default` or `UIFontMetrics(forTextStyle:)`). Row heights are minimums, not fixed.
4. Let text wrap. No fixed line limit of one where the content matters. Do not rely on `minimumScaleFactor` to shrink text to fit, because it defeats the setting. Use it only for short, non-essential labels, and say so.
5. Reflow, do not clip. When the setting gets large, a horizontal row of label and value becomes a vertical stack. SwiftUI: read `dynamicTypeSize` from the environment and switch layout when it is an accessibility size, or use a view that picks the first layout that fits (look up `ViewThatFits` and confirm its minimum OS). UIKit: change the stack axis when `traitCollection.preferredContentSizeCategory.isAccessibilityCategory`.
6. Items that cannot grow (tab bar and toolbar items, a segmented control) use the large content viewer, so a long press shows them large. SwiftUI: `.accessibilityShowsLargeContentViewer()`. UIKit: the large content viewer interaction and `UILargeContentViewerItem`.
7. Capping the range is a last resort and must be justified: SwiftUI `.dynamicTypeSize(...DynamicTypeSize.xxxLarge)` on a specific constrained element (a tab bar), never on a whole screen to avoid the work. Say what you capped and why.
8. Test at the default, at the largest standard size, and at the largest accessibility size. Also test with Bold Text on.
9. Images of text are not allowed to replace real text.
10. Multi-column layouts and side by side buttons collapse to one column at large sizes.
11. Do not truncate names, amounts or dates to fit.
12. Scroll: a screen with much larger text must scroll. A fixed one-screen layout breaks.

Checks in the code: `Font.system(size: 14)` or `.font(.system(size: ...))` for body text, `UIFont.systemFont(ofSize:)` for reading text, a fixed `frame(height:)` around text, `lineLimit(1)` on a body label, `.minimumScaleFactor` used everywhere, no `@ScaledMetric` for icons next to text, no `adjustsFontForContentSizeCategory`.

## 6. Reduce Motion and display settings

Respond to each setting that applies. Read it from the environment (SwiftUI) or from the accessibility properties (UIKit) and observe changes.

| Setting | SwiftUI environment | UIKit | What to do |
|---|---|---|---|
| Reduce Motion | `accessibilityReduceMotion` | `UIAccessibility.isReduceMotionEnabled`, with the status-did-change notification | Replace parallax, zoom, large slides, spring overshoot and autoplaying animation with crossfades or a short opacity change. Keep the transitions that explain what changed, tone them down |
| Prefer Cross-Fade Transitions | no environment value known here: check the target SDK | `UIAccessibility.prefersCrossFadeTransitions` | Use a crossfade for view transitions |
| Auto-Play Video Previews | no environment value known here: check the target SDK | `UIAccessibility.isVideoAutoplayEnabled` (confirm) | Do not autoplay looping video where the person turned it off |
| Reduce Transparency | `accessibilityReduceTransparency` | `UIAccessibility.isReduceTransparencyEnabled` | Use solid fills instead of blur materials |
| Increase Contrast | `colorSchemeContrast` | `UIAccessibility.isDarkerSystemColorsEnabled` | Use stronger colors and borders. System colors adapt |
| Bold Text | `legibilityWeight` | `UIAccessibility.isBoldTextEnabled` | Layout survives wider glyphs. Custom text follows |
| Differentiate Without Color | `accessibilityDifferentiateWithoutColor` | `UIAccessibility.shouldDifferentiateWithoutColor` | Add a shape, icon or label to anything shown by color |
| Button Shapes | `accessibilityShowButtonShapes` | `UIAccessibility.buttonShapesEnabled` | Show a button shape or underline |
| On/Off Labels | no environment value known here: check the target SDK | `UIAccessibility.isOnOffSwitchLabelsEnabled` | Custom toggles show a label |
| Smart Invert | `.accessibilityIgnoresInvertColors()` modifier | `accessibilityIgnoresInvertColors` | Mark photos and video so they are not inverted |
| Dark appearance | `colorScheme` | trait collection | Design and test it separately |

Rules:

- Reduce Motion is a gentler version, not a switch to nothing. Keep feedback.
- Do not make a state change depend on motion alone.
- No flashing above three per second.
- Provide a way to pause any looping or moving content that lasts over five seconds.
- Moving objects across the whole screen, parallax and depth effects are the first to go.
- Haptics and sound are not a substitute for a visual or spoken cue.

## 7. Voice Control

Voice Control lets people operate the device by speaking: "Tap Send", "Show numbers", "Show names", "Show grid", "Scroll down", dictation into text fields.

- The spoken name of a control is its accessibility label. It must contain the visible text. A button that shows "Send" and is labeled "Submit message" cannot be activated by saying "Tap Send".
- Add alternative names with `.accessibilityInputLabels([...])` (UIKit `accessibilityUserInputLabels`) for controls whose label is long or differs from what people will say.
- Controls without names show up only with numbers. Give every control a name, so people do not have to use "Show numbers" for everything.
- Names are unique on a screen where you can manage it. Several controls named "More" make people disambiguate.
- Gesture-only actions cannot be spoken. Give a visible control or a custom action. A swipe action should also appear on a named element.
- Text fields: allow dictation, do not block paste or editing commands.
- The tap lands at the element's activation point. Check that the activation point is on the control, not on empty space or a decorative layer above it.
- Test by turning Voice Control on and speaking names, "Show names" to see what is recognized, and "Show numbers" to see what has no name.

## 8. Switch Control

Switch Control scans the screen and lets a person act with one or two switches (a button, a head movement, a tap on the screen). It finds controls the same way VoiceOver does.

- Everything must be reachable as an accessible element: every control, every action, every state change. Anything reachable only by a swipe, a long press, a pinch, a drag or a shake needs another route (a custom action, a visible button, a menu).
- Scanning order follows the accessibility order. A good order reduces effort. Group items in meaningful units so a scan does not stop 40 times on one list row.
- Keep the number of stops reasonable: combine decorative or redundant elements, and keep real controls separate.
- Targets are large and spaced. Do not place small controls next to each other. Do not rely on precise taps.
- No actions that need two simultaneous touches, a timed press or a rapid sequence. A hold-to-confirm must have an alternative.
- Do not time out a task the person can only perform slowly. Allow extra time or let them extend it.
- Custom controls expose adjustable actions for values, and activation points that match the visible control.
- Do not hide an essential control behind hover, long press or a gesture.
- Test: turn Switch Control on with the on-screen or tap-based switch and finish the main flow. Count the steps. Look for a control that never receives scanning focus.

## 9. Keyboard, pointer and the Mac

- Full Keyboard Access (iOS and iPadOS, in Settings under Accessibility) and hardware keyboards: every control is focusable and operable. Tab moves focus, Space activates. Custom views that act as controls need to be focusable. SwiftUI: `.focusable()` and `@FocusState` (both need a recent OS version on iOS: check the target). Provide visible focus. Provide keyboard shortcuts for common actions (`.keyboardShortcut`, menu commands on iPad and Mac).
- Do not conflict with system and assistive shortcuts. Document yours in the menu bar or a help screen.
- Pointer: hover feedback where a pointer exists (iPad and Mac). Never put a function only behind hover.
- macOS: every control reachable by keyboard and VoiceOver, labels on toolbar items, the menu bar carries the full command set with shortcuts, resizable windows with sensible minimum sizes, sidebar items are real list items. Respect system accessibility display preferences through the display-option properties of `NSWorkspace` (confirm the exact names in Apple's documentation).
- Catalyst and iPad apps on Mac get the keyboard and pointer for free only if you built for them.

## 10. Targets, gestures and layout

- 44 by 44 points minimum for every tappable control, with spacing between neighbors. A smaller glyph gets a larger tap area through padding or a content shape.
- Do not redefine or block system gestures (edge swipe back, control center, home).
- One primary gesture per region. Avoid nested tap and drag conflicts. Avoid horizontal swipe on main content that competes with scrolling.
- Provide a visible control for any critical action in addition to a gesture.
- Safe areas respected. The keyboard does not hide the focused field.
- Rotation: support portrait and landscape unless the task needs a lock, and never lock to dodge a layout bug.

## 11. Appearance and contrast

- Use semantic system colors. They adapt to dark appearance and increased contrast.
- Light and dark are checked separately. A color pair that passes in light may fail in dark.
- Text 4.5:1 (3:1 large). Controls and meaningful icons 3:1.
- Do not rely on color alone for status. Test the palette for common color blindness.
- Check text over images and materials: translucent materials let colors through. Measure the worst case.

## 12. Testing on Apple platforms

Name the evidence you used for each claim.

| Tool | Use | Limit |
|---|---|---|
| Accessibility Inspector (in Xcode's developer tools) | Inspect names, traits, order. Run its audit. Change settings on a device or simulator | Does not replace VoiceOver |
| Environment overrides in the Xcode debug bar (verify which your Xcode version lists) | Change text size, appearance and several accessibility display settings on a running app | A subset of real settings |
| SwiftUI previews | Show a view at an accessibility text size, in dark, in right to left: set the dynamic type size, color scheme and layout direction on the preview environment | Layout only |
| Simulator | Breadth across devices, text sizes and appearance. The simulator command line can set content size and appearance (check its help for the option names) | No VoiceOver, no real touch, no real performance |
| A real device | VoiceOver, Voice Control, Switch Control, Full Keyboard Access, haptics, gestures | Slower, needs setup |
| UI test accessibility audit | An automated audit inside the project's UI tests, where the Xcode and OS version support it (look for `performAccessibilityAudit` in Apple's documentation and confirm) | Finds only part of the problems |

Test matrix for a screen: VoiceOver on, Voice Control on, Switch Control on, the largest accessibility text size, Bold Text on, Reduce Motion on, Increase Contrast on, Reduce Transparency on, dark appearance, light appearance, right to left if localized, a hardware keyboard with Full Keyboard Access, a small phone and a large one, an iPad window of phone width. Do the main flow in each. Write down what you did not run.

VoiceOver basics for the tester: toggle it with the Accessibility Shortcut (a triple click of the side or home button, set in Settings), swipe right and left to move, double-tap to activate, rotor by rotating two fingers, two-finger scrub to go back, two-finger double tap for Magic Tap, three-finger swipe to scroll. VoiceOver does not run in the simulator.

## 13. Red flags to look for in the code

- `Text` with a fixed font size or a fixed frame height.
- A `Button` or tap gesture on a view with no label.
- An `Image` with a meaning and no label, or a decorative image that is not hidden.
- `onTapGesture` on a view that is a control, with no button trait and no keyboard route.
- Custom swipe, drag or long-press actions with no custom action alternative.
- `.accessibilityHidden(true)` on something interactive.
- A label that repeats the role ("Close button").
- Animations with no check of Reduce Motion.
- A color-only state (a red label for an error with no text or icon).
- Tiny tap targets: icons at 24 points with no padding.
- A layout that places label and value in a row with no reflow at large sizes.
- A screen that cannot scroll.
- `.dynamicTypeSize` limits across a whole screen.
- A custom modal with no modal trait and no way to dismiss with the scrub gesture.
