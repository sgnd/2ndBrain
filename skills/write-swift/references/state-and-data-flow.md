# State and data flow in SwiftUI

Read this before you add a property wrapper, a model class, a binding or an environment value. The rule behind all of it: each `View` type is an invalidation boundary. Give a view only the data it reads, and keep fast-changing data close to the smallest view that needs it.

## Contents

- Which wrapper
- Observable models
- Local state
- Passing data down
- Bindings
- Environment
- Identity in lists
- Things that live in views, not in models
- Persistence and secrets
- Scenes and windows
- SwiftData notes
- Legacy `ObservableObject`
- Checklist

## Which wrapper

| You need | Use | Notes |
|---|---|---|
| Private UI state owned by this view | `@State private var` | Always private |
| A model class owned by this view | `@State private var model = Model()` with an `@Observable` class | Do not use a plain `let`: the parent may rebuild the instance |
| A model passed in that the view reads | A plain `let` or `var` | `@Observable` tracks reads on its own |
| A model passed in that the view needs bindings into | `@Bindable var model` | For the `$model.field` form |
| A child that changes the parent's value | `@Binding var value` | Not for read-only data: pass a `let` |
| A value shared by a whole subtree | `@Environment` with an `@Entry` key | Not for values that change many times a second |
| Window-specific state (selected tab, path) | `@State` at the scene root, or `@SceneStorage` | See "Scenes and windows" |
| A user setting stored on disk | `@AppStorage` in a view | Not in a model class (see below) |

If the project's deployment target is older than the first SDK that has `@Observable` (check its `@available` declaration), it still needs `ObservableObject` with `@StateObject` (owner) and `@ObservedObject` (injected). Use them only when the deployment target or an existing architecture requires it. Check the project's deployment target first.

## Observable models

- Mark `@Observable` classes `@MainActor` when they drive UI, unless the project already sets main-actor default isolation (then the attribute is redundant).
- Observation tracks reads per stored property. A computed property records every stored property its getter reads, so a getter does not narrow the dependency.
- A struct stored property is one dependency. If a view reads `session.user.name`, it also updates when `session.user.email` changes. When one field changes often, store it as its own property on the model.
- Reading one element of a stored array subscribes to the whole array. A row that gets the parent model plus an index depends on the whole collection, so one edit updates every row. Pass the row its element.
- Give custom value types stored in a model `Equatable` conformance. In recent Swift releases the generated setter then skips notifications for writes that do not change the value (check the toolchain). An array is `Equatable` only if its elements are.
- To narrow a computed result, store it and refresh it from `didSet` of each input. Use this only for a measured problem, and cover every update path or the UI goes stale.
- A model that many views read in small parts can be split into smaller `@Observable` objects. Do this for a measured problem, not because a model has many properties.

## Local state

- `@State` is `private`. A non-private `@State` invites callers to pass a value that is then ignored, and its initial expression may be rebuilt every time the parent rebuilds the view. With recent SDKs the initial expression of a private `@State` is kept for one-time evaluation. Check the SDK in use.
- Initialise a `@State` property in one place: the declaration or `init`, not both. If `init` seeds it, leave the declaration without a value and assign once.
- Do not store a parent-owned input as `@State`. The parent's later updates would not reach the child. Use a plain value or `@Binding`. A `@State` seed from an initial value is legitimate only when documented as one-time.
- A non-observable object that is costly to build (a formatter context, a renderer) may live in `@State` as a cache: it persists, and nothing tracks it.

## Passing data down

- Pass the specific values a view reads, not a big config object. As a rule of thumb from the sources, pass a few fields individually so unrelated changes do not update the view, and measure before you rely on a count.
- Do not push a very large value through many layers: whole-value comparison on each parent update is expensive. Pass a smaller value, or the model that owns the data. Do not turn a struct into a class just to avoid comparison.
- Rows get their element. Rows that own separate observable models get models that were created once and are kept, not rebuilt inside `body`.

## Bindings

- Prefer a binding projected from `@State`, `@Binding` or `@Bindable` (including key paths) over `Binding(get:set:)` in `body`. A closure binding allocates on every pass and cannot be compared, which causes extra updates.
- For a conversion, add a writable computed property on the model and bind to it (`$model.distanceInMiles`). For a lookup with a parameter, a labelled subscript works (`$model[scoreFor: player]`).
- A binding that a view reacts to must be declared `@Binding`. A plain `let x: Binding<T>` is not tracked, so external changes may not reach the view. It may behave differently between debug and release builds.
- Do not swap a binding setter for `onChange` without checking what changes. A setter runs on every write through that binding, including equal-value writes. `onChange` runs when the observed value changes, including programmatic changes. When no equivalent is clear, leave the custom binding.
- Numeric text fields: bind a numeric value with a format (`TextField("Score", value: $score, format: .number)`) and set the keyboard type to match. The keyboard modifier alone does not parse input.

## Environment

- Define custom keys with `@Entry`. An `@Entry` default must be equal on every read. A default of `Model()`, `.now` or `UUID()` is a new value each read and updates readers for no reason. Use an optional entry with no default (`@Entry var library: Library?`) or a shared `static let`.
- Never store closures in custom environment or focused-value keys. A closure cannot be compared, so readers update without a real change. Pass a small struct or `@Observable` object with a method. System actions such as `\.dismiss` are fine.
- Keep fast-changing values (scroll offset, drag position, timer ticks) out of the environment. Every write makes SwiftUI inspect the subtree. Put the raw value in an `@Observable` object and expose a coarse result such as `hasReachedEnd`.
- Remove key-path `@Environment` and `@FocusedValue` properties the view does not read: the declaration alone subscribes the view.
- Read locale, calendar, time zone and display scale from the environment (`\.locale`, `\.calendar`, `\.timeZone`, `\.displayScale`), not from global state such as `Locale.current` or `UIScreen.main`.

## Identity in lists

Identity decides whether a row keeps its state and animates correctly.

- Use stable ids from the element: an `Identifiable` model, or an explicit key path to a stable field.
- Never use `.indices`, or `enumerated()` identified by `\.offset`, for data that changes. Positions are not identities. `ForEach(items.enumerated(), id: \.element.id)` is fine where the toolchain allows it directly; otherwise wrap in `Array(...)`.
- The id must outlive the view and not change when the user edits. Do not derive it from editable text (`var id: String { title }`).
- Do not make ids inside `body` (`items.map { Item(title: $0) }` with a `UUID` per item makes every row new on every update). Create ids once in storage.
- Keep the id cheap to hash. `id: \.self` on a large struct hashes every field per row per update. Use a UUID, an integer, a short string or a URL.
- Every element of a `ForEach` in a list or lazy container produces the same number and kind of top-level views. A bare `if` or `switch` at the top of a row breaks that. Wrap it in a container such as `VStack`. `Group` does not help. See `performance.md`.
- Classes that conform to `Identifiable` without an explicit `id` get an object identity that can be reused after deallocation. Provide a real id.

## Things that live in views, not in models

`@AppStorage`, `@SceneStorage` and `@Query` need SwiftUI to install them, which happens only inside a `View`. Inside an `@Observable` class they compile at best (with `@ObservationIgnored`) and the views that read the model do not update. Keep them in the view. If a persisted value must live in the model, wrap the storage access in `access(keyPath:)` and `withMutation(keyPath:)` so Observation tracks it. Views then update on writes made through the model, not on writes from elsewhere.

## Persistence and secrets

- `@AppStorage` and `UserDefaults` are for preferences. Never store passwords, tokens or other secrets there. Use the Keychain.
- Never commit secrets (API keys, certificates) to the repository.
- Store only what the UI needs from a server response. Version the keys and migrate when the shape changes.

## Scenes and windows

Keep window-specific state (the tab, the open record, the navigation path) in `@State` or `@SceneStorage` at the scene root. A singleton or a shared model for it couples separate windows, and an iPad or Mac app can show several windows that must navigate independently.

## SwiftData notes

- A count of matching items without loading them: `ModelContext.fetchCount` with a descriptor. It does not update live; `@Query` does.
- With CloudKit sync: no unique constraints, every property has a default or is optional, and every relationship is optional.
- `@Query` lives in a view.

## Legacy `ObservableObject`

If you must use `ObservableObject` (for example a Combine debouncer), import `Combine` explicitly. Avoid nesting one `ObservableObject` in another: the outer one does not republish the inner one's changes.

## Checklist

- [ ] `@State` is private and set in one place.
- [ ] Owned observable models live in `@State`.
- [ ] No parent-owned input is stored as `@State`.
- [ ] `@Binding` only where the child writes.
- [ ] No `Binding(get:set:)` in `body` unless nothing else fits.
- [ ] `ForEach` ids are stable, unique, cheap, and not positions.
- [ ] Rows take their element, not the collection plus an index.
- [ ] Environment keys use `@Entry`, stable defaults, no closures, no fast-changing values.
- [ ] No `@AppStorage`, `@SceneStorage` or `@Query` inside a model class.
- [ ] No secrets in `@AppStorage` or in the repository.
