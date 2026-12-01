# Charts, glass effects, documents, web views, styled text

Short rules for areas that come up less often. Each of these APIs has a minimum OS version that moves with releases: read the deployment target, read the SDK's availability, and gate newer APIs with `#available` and a fallback. For depth, read Apple's documentation for the SDK in use.

## Contents

- Swift Charts
- Liquid Glass and similar new visual styles
- Document-based apps
- Web content in SwiftUI
- Styled text editing

## Swift Charts

- `import Charts` in every file that uses chart types.
- Chart data models are `Identifiable`, or you pass `id:` to `Chart`.
- Pick the mark for the data: bars for categories, lines for trends over an ordered axis, areas for volume, points for scatter, rules for thresholds, sectors for part-of-whole.
- Use `foregroundStyle(by:)` for categorical series. Do not colour each mark by hand.
- Set fixed scales (`chartXScale`, `chartYScale`) when the domain matters, so the chart does not rescale on every update.
- Use `AxisMarks` when default ticks are too dense or unclear.
- Chart-wide modifiers go on the `Chart`, not on single marks.
- Selection: single value with the x or y selection modifier, a range with the range form, a sector with the angle selection modifier. Newer selection and scrolling features need newer OS versions. Check them.
- Accessibility: `.value("Revenue", amount)` labels are read by VoiceOver and used by audio graphs, so write real names and units. Consider a text summary or a table as a fallback for complex charts.
- Do not rely on colour alone to tell series apart: vary shape, pattern or labels.
- Hundreds of thousands of points need aggregation first, not a chart that draws them all.

## Liquid Glass and similar new visual styles

Adopt a new system visual style only when the person asks. Do not convert existing UI on your own.

When it is requested:

- Check availability and keep a fallback for older systems (a material such as a thin or regular material, chosen with `#available`).
- Glass samples the content around it, and glass cannot sample other glass. Group nearby glass elements in one container so they render consistently, and match the container's spacing to the real layout spacing.
- Apply the glass modifier after layout and visual modifiers.
- Mark glass as interactive only on elements that respond to input.
- Use the system's glass button styles for buttons, and unions or morphing identifiers only for elements that should merge or morph.
- Toolbars and bars already adopt the system style when you build with the new SDK. Do not stack custom glass on top of system chrome.
- Check contrast and Reduce Transparency behaviour.

## Document-based apps

- `DocumentGroup` gives the File menu, windows and life cycle. Use the document protocol family your deployment target supports: the older file-document protocols for older systems, and the newer reader and writer based protocols where the SDK offers them.
- Reading and writing happen off the main actor, and applying the result happens on the main actor. Do not block the main actor with file I/O.
- Autosave needs undo registration: changes that are not registered with the undo manager may not be saved.
- Declare content types for what the app opens and saves. Coordinate file access outside the read and write hooks.
- Export through the exporter APIs with explicit content types.
- Security-scoped URLs are balanced (see `macos.md`).

## Web content in SwiftUI

- Where the SDK has a native SwiftUI web view and page type, prefer it to a hand-wrapped `WKWebView` in a representable. It needs `import WebKit` and a recent OS. Both are main-actor types.
- Decide navigation policy explicitly: which URLs load inside the view, which open outside, which are blocked. Treat page content and URLs as untrusted.
- Calling JavaScript from the app runs code in the page. Pass only values you have validated, and never build a script by string concatenation from user input.
- A separate data store keeps cookies and storage away from the shared default one.
- Custom URL schemes handle your own resources. Validate the paths they serve.
- Do not enable broader capabilities (file access, JavaScript from files) than the page needs.

## Styled text editing

- The text editor can edit attributed text on newer systems. Read and change attributes through the selection type, and keep the selection valid when you edit the text.
- Constrain what formatting is allowed with a formatting definition rather than by post-processing.
- Resolve fonts through the environment before you read weight or size.
- Markdown in `Text` renders inline styles for literal strings. A variable holding Markdown needs the attributed or Markdown initialiser.
- Text shown to people goes through localisation (see `swift-language.md`).
