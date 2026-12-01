# Layout that adapts: windows, safe areas, size classes, text size

Read this when you lay out a screen, work on iPad or Mac windows, change safe-area behaviour, or support new device shapes such as folding phones. Treat the window as something that changes shape while the app runs.

Accessibility and visual design are their own skills (`check-accessibility`, `design-interface`). This file keeps the layout and code side.

## Contents

- Principles
- Choosing layouts by size class
- Flexible frames and measuring
- Safe areas
- Resizable windows, iPad, folding devices
- Dynamic Type and text size
- Localisation in layout
- Accessibility essentials in code
- Checklist

## Principles

- Relative over fixed. Hard-coded widths, heights and paddings break at other sizes, with long translations and with larger text.
- Views work in any context: full screen, sheet, popover, embedded. A view does not assume how it is presented.
- Keep the same features at every window size. More width may reveal more of the hierarchy (list and detail side by side). It does not change what the app can do.
- Do not use screen-global values: not `UIScreen.main` (a device can have more than one display, and it is deprecated in recent SDKs). Read space from the nearest view (`containerRelativeFrame`, `visualEffect`, `onGeometryChange`, or `GeometryReader` when nothing else fits) and read scale from `@Environment(\.displayScale)`.

## Choosing layouts by size class

- Base layout choices on `horizontalSizeClass` and `verticalSizeClass`, not on device idiom or orientation. A phone can show a regular-width layout (large display, split view), and a portrait-only app can still get regular width.
- Test `== .regular` to choose the expanded layout. Size classes are optional, so `!= .compact` treats a missing value as roomy.
- Do not force a size class with `.environment(\.horizontalSizeClass, ...)` except as a reviewed exception: it stops descendants from reacting to real changes.
- When size classes select different hierarchies, keep selection and navigation paths above the branch. State inside a replaced hierarchy resets.
- Screens that assume everything fits (account setup, purchase, introductions) get scrolling or a `ViewThatFits` fallback. A short, wide window pushes bottom actions out of reach.
- A resize does not relaunch the app and does not change the scene phase. It needs no special save or restore flow. With two windows open, the system may background one when the device closes. Background-save logic should expect this.

## Flexible frames and measuring

- Prefer flexible frames (`minWidth`, `maxWidth`) unless a fixed size comfortably holds the content.
- `ViewThatFits` tries the preferred layout and then a smaller one (a horizontal row, then a vertical stack).
- `containerRelativeFrame` for sizes relative to a container. `Layout` for custom arrangements. `visualEffect` for effects that depend on geometry.
- Keep `GeometryReader` for what nothing else does, and keep it out of lists and deep hierarchies: it is a layout-thrash risk.
- Shapes near a screen or sheet boundary can use a concentric shape on systems that have it, so corners follow the container. A fixed radius cannot match every display. Shapes far from the edge keep `.rect(cornerRadius:)`.
- Minimum tap target: 44 by 44 points.

## Safe areas

- Remove padding that imitates a safe-area inset (a fixed bottom gap to clear the home indicator). The system already respects the boundary, and its size varies.
- Do not replace such padding with `safeAreaPadding` unless you want extra design spacing.
- To pin your own bar, use `safeAreaInset` (or `safeAreaBar` on systems that have it): it reserves space and places the content, and adapts when bars move. Do not layer a bar in a `ZStack` and guess the clearance.
- When content must extend past a safe area, name the edges (`.ignoresSafeArea(edges: .top)`). A bare `ignoresSafeArea()` suits backgrounds, gradients, images and scrims. On text and controls it can put them under system bars.
- Do not apply `GeometryProxy.safeAreaInsets` on top of content that already respects the safe area.
- Content that should extend behind a sidebar or bar can use the background extension effect, where available, instead of hiding part of an image under the bar.

## Resizable windows, iPad, folding devices

- iPad windows resize freely. Folding phones change their available space when opened and closed, and have two displays with different shapes. New device shapes follow the same rules: size classes, system containers, safe areas.
- Use `TabView`, `NavigationSplitView`, system toolbars and system sheets. They adapt around folds, cameras and bars. Custom bars do not.
- Do not hard-code positions or sizes of folds, cameras or bars. If the SDK in use offers reserved-region geometry for fold and camera areas, read it from the geometry of the view, check the `@available` declaration, and keep a fallback layout. Add that handling only for a custom full-screen layout that overlaps, or when testing shows overlap.
- Do not choose the technique from the device name. Classify the screen by structure:
  1. Rows that push further screens: a split view, with no device-specific code.
  2. Cards or a feed in one scroll view: reflow into columns with the gutter over a vertical fold.
  3. Two peer regions with no navigation (media and controls): an arrangement API of the SDK if it exists and the deployment target allows it, otherwise a split with size classes.
  4. A main view plus a supplementary panel: keep the compact pattern (a persistent bar that pushes the full view), or an inspector around the stack.
  5. Custom edge-to-edge chrome only: read reserved regions.
- Hinge or fold angle callbacks are for effects. They do not decide layout.
- Do not plan simultaneous content on two displays.
- What to test: every screen, sheet and popover on each display shape, in each rotation, with bars on either side, with split-screen on either side, and in a right-to-left language. Say what you could not test.
- Do not add newer layout APIs just to modernise working code. Keep the deployment target, and keep an older-system fallback behind `#available`.

## Dynamic Type and text size

- Use text styles (`.body`, `.headline`) and let the system scale. Do not force font sizes.
- For a custom size that must scale, `@ScaledMetric` (or the scaled font API on newer systems).
- Read `@Environment(\.dynamicTypeSize)` and its `isAccessibilitySize` to change layout (a row becomes a column) at the largest sizes. Do not use the older size category types.
- Avoid the smallest text styles (caption2, and caption with care).
- Use `bold()` rather than `fontWeight(.bold)`; use other weights only with a reason.
- Avoid hard-coded padding and stack spacing literals. Use shared constants or the design system's tokens.

## Localisation in layout

- Allow room for longer translations (German and Finnish run long). Do not cut off or fix widths.
- Right-to-left languages mirror the layout. Use leading and trailing, not left and right. Test one.
- Do not build sentences from fragments or concatenate text. Pass whole strings with placeholders so translators can reorder.
- Case belongs in the string, not in a `.textCase` modifier.
- Details of strings and formatting: `swift-language.md`.

## Accessibility essentials in code

The full checklist is `check-accessibility`. What you write in code:

- Every control has a text label. Icon-only buttons keep their text and use `.labelStyle(.iconOnly)`.
- Decorative images: `Image(decorative:)` or hidden. Informative images: a label.
- Buttons for taps. Group related elements with `accessibilityElement(children:)`; combine, ignore or contain on purpose.
- For custom controls, `accessibilityRepresentation` or an adjustable action.
- Buttons with a changing label can add an input label so voice control works ("Apple" for a live share price).
- Reduce Motion, Differentiate Without Color and Dynamic Type are respected.

## Checklist

- [ ] Layout is chosen by size class and measured near the view, not by device name or global screen.
- [ ] Safe-area padding is not imitated by constants.
- [ ] Content works at the smallest and largest window and at the largest text size.
- [ ] No feature is gated to a layout class.
- [ ] Navigation state is above any layout branch.
- [ ] A right-to-left language and a long translation were tried (or listed as not tested).
