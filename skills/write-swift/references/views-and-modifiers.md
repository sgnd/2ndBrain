# SwiftUI views, modifiers and animation

Read this when you build or restructure a view, add modifiers, or add motion.

## Contents

- Extract views, not computed properties
- Keep `body` and `init` cheap
- Conditional views and modifier identity
- Type erasure and groups
- Controls and small API choices
- Previews
- Text
- Wrapping UIKit or AppKit views
- Animation
- Checklist

## Extract views, not computed properties

When an input changes, SwiftUI runs the `body` of the smallest enclosing view type that depends on it. Splitting `body` into `private var header: some View` properties or `@ViewBuilder` methods keeps everything in the parent's invalidation boundary, so it helps readability and does nothing for update cost. Splitting into separate `View` structs with narrow inputs lets SwiftUI skip a child's `body` when its inputs have not changed.

| Case | Do this |
|---|---|
| A screen section (header, gallery, reviews) | A `View` struct with narrow inputs, in its own file |
| A view with its own `@State`, `@Binding`, `@Environment` | A `View` struct |
| A view inside a `ForEach` whose inputs differ per call | A `View` struct |
| A tiny fragment the same body reuses two or three times, no separate invalidation story | A private helper property or method is fine |

A detail screen with several sections is the place this rule is dropped most. Make one view type per section and let the parent only compose them.

Other structure rules:

- One type per file (struct, class, enum). Folder layout follows features.
- A long `body` is a finding. Extract subviews.
- Button actions call a method (`Button("Add", systemImage: "plus", action: add)`), not inline logic. Business logic does not live in `task`, `onAppear` or `body`. Put it in a model or view model so it can be tested.
- Pass a closure that is just a method reference directly: `Button("Label", action: doIt)`, `.sheet(item: $item, content: DetailView.init)`.

## Keep `body` and `init` cheap

- `body` runs often. It describes structure from state, and nothing more. No sorting, filtering, formatting, decoding or side effects in it.
- A view's `init` does no real work. Move it into `.task`.
- Do not create objects in `body` (formatters, models, view models). Create them once in a model or `@State`.
- Use `.task` rather than `.onAppear` for async work: it is cancelled when the view goes away.
- Do not store escaping `@ViewBuilder` closures on views. Store the built value:

```swift
struct Card<Content: View>: View {
    @ViewBuilder let content: Content   // newer toolchains may offer @ContentBuilder: check the SDK
    var body: some View { VStack { content }.padding() }
}
```

- Remove a `Group` that wraps a single view and put the modifiers on that view. Keep a `Group` that holds siblings, a `ForEach` or branches.
- Prefer a lazy container (`LazyVStack`, `LazyHStack`, `List`) for large collections. Flag eager stacks with many children.

## Conditional views and modifier identity

`if`/`else` in a view builder produces different view types per branch. Flipping the condition replaces the subtree: state resets and animations break. Keep one identity and change the modifier's value.

```swift
// Prefer: same view, different value
Text("Hello").opacity(isUnavailable ? 0.4 : 1)

// Avoid: a view-level branch for a modifier-level difference
if isUnavailable { Text("Hello").opacity(0.4) } else { Text("Hello") }
```

- Do not write a `View.if(_:transform:)` helper. It has the same identity problem for every caller. Report an existing one and leave its removal to a requested change, since it may have many callers.
- If a ternary of two styles will not type-check, erase each style (`AnyShapeStyle(.thinMaterial)` versus `AnyShapeStyle(.clear)`). That keeps the view's identity. Do not reach for `AnyView`.
- Opacity keeps a view in layout and in the accessibility tree. If hidden content must leave layout, hit testing and accessibility, use conditional inclusion on purpose.

## Type erasure and groups

- `AnyView` hides the view type and defeats diffing. Prefer generics, an extracted `View` struct, `Group`, or a view-builder parameter. Replacing `AnyView` by a builder that still branches at the top of a row is only half the fix.
- Use an enum-driven single `sheet(item:)` instead of several boolean sheets (see `navigation-and-presentation.md`).

## Controls and small API choices

- Tappable things are `Button`. Use `onTapGesture` only when you need the tap location or count, and then add the button trait for VoiceOver and a keyboard route (`check-accessibility` holds the full rule).
- An icon with text next to it: `Label`. A title with a value: `LabeledContent`, which also lays out controls in a `Form`.
- Empty or no-result screens: `ContentUnavailableView` (and its search variant).
- Prefer a `TextField` with a vertical axis over `TextEditor` unless full-screen editing is needed: it supports a placeholder. Set a minimum height with `lineLimit(5...)`.
- Tab selection binds to an enum, not an integer or a string.
- Prefer system hierarchical styles (secondary, tertiary) to manual opacity.
- Use `RoundedRectangle` as is: its default corner style is continuous in the SDKs the sources checked. Check the initialiser's default in the SDK you use.
- Put fonts, spacing, colours and animation timings in one shared set of constants or a design-system module so the app looks uniform. Avoid scattered literal values. This skill does not choose the values: see `design-interface`.
- Verify in the SDK before you rely on it: the sources say a `ScrollView` with an opaque, static, solid background may benefit from `scrollContentBackground(.visible)` for scroll-edge rendering. Check that the modifier and value exist for your target, or leave it out.
- To draw a view into an image, use `ImageRenderer`.

## Previews

- Use `#Preview`, not the legacy `PreviewProvider`, in new code.
- One named preview per meaningful state: default, empty, error, loading.
- Self-contained mock data. No live network or disk in a preview. Put `static let sample` on models.
- Inject fakes for async services through a protocol.
- Use `@Previewable` for interactive state where the target allows it, otherwise a small wrapper view.

## Text

- Pass string literals directly to `Text`, `Button`, `Label`: they are localised keys. Use `Text(verbatim:)` only for strings that must not be localised.
- Build text with interpolation, not `+`: `Text("Folder: \(name)")`. Addition produces a plain `String` and loses the localisation key. To style parts, make `Text` values and interpolate them.
- Formatting and localisation details: `swift-language.md`.

## Wrapping UIKit or AppKit views

Keep the bridge small and one-way:

- SwiftUI owns value state. The wrapped object holds only its own UI state.
- Push state into the platform view only when it differs from what it shows, or you create update loops.
- Delegates and target-action wiring live in the coordinator. The coordinator is glue, not an architecture.
- A wrapper that grows into a whole screen means the boundary is wrong.
- Re-created representables are normal. Do not keep long-lived `NSWindow` or `NSView` references in globals.

## Animation

| Need | Use |
|---|---|
| Animate when a value changes | `.animation(.smooth, value: score)`, always with `value:` |
| Animate because of an event | `withAnimation { ... }` |
| Chain animations | The `completion` closure of `withAnimation`, not delays |
| Views entering or leaving | `.transition(...)`, inside an animation context |
| A custom animatable property | `Animatable` conformance; the `@Animatable` macro where available |

- Never use `.animation(_:)` without `value:`. It animates everything and surprises.
- Animate transforms and opacity, not layout, in hot paths. Scope animations narrowly. Do not animate at the root.
- Insertion and removal transitions need an animation context. Without one they do nothing.
- Use the system's curves and springs. Linear timing feels mechanical. Keep motion short.
- Respect Reduce Motion: replace large movement with opacity changes when `accessibilityReduceMotion` is on.
- Use `sensoryFeedback` for haptics rather than UIKit feedback generators.
- Do not drive animation per frame from scroll handlers. For scroll-driven appearance use `scrollTransition` or `visualEffect`.
- To find what is invalidating a view: `Self._printChanges()` or `Self._logChanges()` in a debug build, removed before you finish.

## Checklist

- [ ] Sections are `View` structs in their own files, with narrow inputs.
- [ ] `body` and `init` do no real work.
- [ ] Conditions change modifier values, not view identity, unless the views really differ.
- [ ] No `AnyView`, no `.if` helper added.
- [ ] Tappable elements are buttons with text labels.
- [ ] Every `.animation` has a `value:`. Reduce Motion is respected.
- [ ] Previews cover default, empty, error and loading, with mock data.
- [ ] Text uses interpolation, not `+`.
