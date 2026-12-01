# SwiftUI API currency: old to new, and when to change code

Read this when you write SwiftUI (so you do not introduce an old API), when you review (so you flag one), or when you migrate.

The table lists replacements. The lowest OS version of each replacement varies: before you use a newer API, check the project's deployment target, and gate with `#available` plus a fallback when the target is lower. Do not change the deployment target. When you are unsure of an API's status, read its `@available` attribute in the SDK or its documentation. Do not rely on memory: Apple adds and renames APIs every year.

## Contents

- Hard and soft deprecation
- What to do when
- Replacement table
- Details worth knowing
- Checklist

## Hard and soft deprecation

Many older SwiftUI APIs are only soft-deprecated: the SDK marks them with a placeholder version, the compiler stays quiet, and they still work. A clean build therefore does not prove the code uses current API. Look at the source.

## What to do when

| Task | Old API found in code you are editing | Old API found in code you are not touching |
|---|---|---|
| Review, audit, "modernise" | Report it with the replacement | Report it (this is the review's job) |
| Add a feature or fix a bug | Leave it as it is. Mention it once after the change, as a separate suggestion. A swap such as `NavigationView` to `NavigationStack` can reset state and change behaviour, so it is its own change | Say nothing. Do not ask "want me to migrate the rest?" |
| Write new code | Do not introduce an old or soft-deprecated API. The one exception is the `else` branch of an `#available` check, when the deployment target is lower than the new API needs: the old API is the fallback there, with a comment naming the version after which it can go | n/a |
| Migration requested | Change it, in a focused change with tests | Only what was requested |

A hard-deprecated API (a compiler warning or error) is replaced when you touch the code that uses it.

## Replacement table

| Old | New | Note |
|---|---|---|
| `foregroundColor(_:)` | `foregroundStyle(_:)` | |
| `accentColor(_:)` | `tint(_:)` | An asset catalog accent colour sets the app default |
| `cornerRadius(_:)` | `clipShape(.rect(cornerRadius:))` | |
| `tabItem(_:)` | `Tab` API | Bind selection to an enum |
| `NavigationView` | `NavigationStack` or `NavigationSplitView` | Also drop `navigationViewStyle` |
| `NavigationLink(destination:)` | `NavigationLink(value:)` with `navigationDestination(for:)` | |
| `navigationBarTitle`, `navigationBarItems` | `navigationTitle`, `toolbar { ToolbarItem }` | |
| `.navigationBarLeading/Trailing` placements | `.cancellationAction`, `.confirmationAction`, `.primaryAction`, or `.topBarLeading/Trailing` | |
| `onChange(of:perform:)` with one parameter | `onChange(of:) { }` or the two-parameter form | Add `initial: true` to run it at first |
| `animation(_:)` without `value:` | `animation(_:value:)` | |
| `edgesIgnoringSafeArea` | `ignoresSafeArea(_:edges:)` | |
| `colorScheme(_:)` | `.environment(\.colorScheme, ...)` | `preferredColorScheme` is not the same: it changes the whole screen or sheet, the environment value keeps the view-and-descendants scope. Use `preferredColorScheme` only when the whole screen is intended |
| `ContentSizeCategory`, `sizeCategory` | `DynamicTypeSize`, `dynamicTypeSize` | |
| `autocapitalization(_:)` | `textInputAutocapitalization(_:)` | `.never` replaces `.none` |
| `disableAutocorrection(_:)` | `autocorrectionDisabled(_:)` | |
| `coordinateSpace(name:)` | `.coordinateSpace(.named("..."))` | Lookups still use `.named` |
| `Color.cgColor` | `color.resolve(in: environment)` | `cgColor` is nil for dynamic and asset colours |
| `overlay(_ view)`, `background(_ view)`, `mask(_ view)` with a view argument | The closure forms (`.overlay { ... }`) | Style forms such as `.background(.indigo)` stay correct |
| `actionSheet` | `confirmationDialog` | |
| `alert(isPresented:content:)`, `alert(item:content:)` | `alert(_:isPresented:actions:message:)` and the `presenting:` form | |
| `sheet(isPresented:)` for an optional model | `sheet(item:)` | |
| `PresentationMode` | `dismiss` or `isPresented` environment values | |
| `PreviewProvider` | `#Preview` | |
| `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, `@EnvironmentObject` | `@Observable`, `@State`, `@Bindable`, `@Environment` | Where the target allows |
| Manual `EnvironmentKey` | `@Entry` | |
| `onTapGesture` for a tappable control | `Button` | |
| `onCommit`, `onEditingChanged` | `onSubmit`, `focused` | |
| `MagnificationGesture`, `RotationGesture` | `MagnifyGesture`, `RotateGesture` | |
| `UIImpactFeedbackGenerator` and friends in views | `sensoryFeedback(_:trigger:)` | |
| `ScrollView(showsIndicators:)` | `scrollIndicators(_:)` | |
| `accessibility(label:)` and other generic forms | `accessibilityLabel`, `accessibilityValue`, `accessibilityHint`, `accessibilityAddTraits`, `accessibilityHidden` | |
| `AnimatableModifier` | `Animatable` conformance, or `@Animatable` where available | |
| `toolbar(_:for:)` with a visibility, `navigationBarHidden` | `toolbarVisibility(_:for:)` | |
| `toolbarBackground(_:for:)` visibility overload | `toolbarBackgroundVisibility(_:for:)` | Keep `toolbarBackground` when it supplies a style |
| `Text("Folder: " + name)` | `Text("Folder: \(name)")` | Keeps the localisation key; see `views-and-modifiers.md` |
| Hand-wrapped `WKWebView` in a representable | The native web view type of the SDK, where the target allows | Needs `import WebKit` |
| `UIGraphicsImageRenderer` for views | `ImageRenderer` | |
| `GeometryReader` for sizes | `containerRelativeFrame`, `visualEffect`, `onGeometryChange`, `Layout` | `GeometryReader` is not deprecated and is still right for some layouts |
| `UIScreen.main` | Environment values, `containerRelativeFrame`, `onGeometryChange` | |

## Details worth knowing

- A `Section(header:footer:)` with positional views is replaced by trailing closures (`Section { } header: { } footer: { }`). The single-title form `Section("Title")` is current.
- `ForEach` over `enumerated()` needs `Array(...)` below the toolchain version where the sequence became directly usable. Check the toolchain.
- A `NavigationLink(value:)` needs a matching `navigationDestination(for:)` in the hierarchy, or it does nothing visible.
- A fill and a stroke can be chained on one shape (`.fill(...).stroke(...)`) on current systems; an overlay is not needed.
- Asset catalog images can use generated symbols (`Image(.avatar)`) when the project enables them. Otherwise keep string names.
- Text with grammar agreement: `Text("^[\(count) person](inflect: true)")` for supported languages.
- Use `Date.now`, `URL.documentsDirectory`, `appending(path:)` and Swift-native string methods (`replacing(_:with:)`). See `swift-language.md`.

## Checklist

- [ ] No old API in new code, except a commented `#available` fallback.
- [ ] In a feature or a fix, unrelated old APIs were left alone and at most mentioned once.
- [ ] Each replacement was checked against the deployment target, and gated when needed.
- [ ] A swap that can change behaviour (navigation, colour scheme) was tested.
