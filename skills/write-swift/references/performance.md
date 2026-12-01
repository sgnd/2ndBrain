# SwiftUI performance: read the code first, then measure

Adapted from openai/plugins `build-ios-apps` `swiftui-performance-audit` (MIT; the plugin's `.codex-plugin/plugin.json` line 12 declares `"license": "MIT"`), twostraws/SwiftUI-Agent-Skill and AvdLee/SwiftUI-Agent-Skill (both MIT); changed by us. See `SOURCES.md` for pins.

Read this when a screen is slow, scrolling drops frames, CPU is high, memory grows, the UI hangs, or a review asks about performance. For the cost of async code itself (suspensions, actor queues, task counts) read `concurrency-memory-and-performance.md`. The method: classify the symptom, review the code for known causes, ask for runtime evidence when the code does not explain it, fix one thing, measure again.

## Contents

- Method
- Intake questions
- Triage order
- Code smells and fixes
- Lists and rows
- Frequent changes
- Images
- Deeper structure changes (only for a proven problem)
- Profiling
- Hang tiers
- Report template
- Checklist

## Method

1. **Classify the symptom:** slow rendering, janky scrolling, high CPU or battery, memory growth, hangs, or too many view updates.
2. **Read the code first** against the smells below. Many problems are visible without a trace.
3. **If the code does not explain it,** ask for runtime evidence (see "Profiling").
4. **Fix the top cause only.** One change at a time.
5. **Measure again** in the same way. Keep the change only if the number moved by more than the noise. Say so when a conclusion is a hypothesis and not trace-backed.

Present optimisations as suggestions with their cost. Structural rewrites (see "Deeper structure changes") are for a measured problem, not for tidiness.

## Intake questions

- The exact symptom and the exact interaction (scrolling, typing, first load, push or pop, a sheet, an animation, a background refresh).
- Device and OS, and whether it reproduces on a real device or only in the simulator.
- Debug or Release build. Debug builds distort timing and allocations.
- Whether the person has a baseline or a before-and-after.
- The target view's code, its data flow (`@State`, `@Binding`, environment, observable models), and the deployment target.

## Triage order

When several smells appear, fix in this order of impact:

1. Broad invalidation: wide observation or environment reads, large values passed through many views.
2. Unstable identity and list churn.
3. Main-thread work during render (sorting, formatting, decoding in `body`).
4. Image decoding and resizing.
5. Layout and animation cost.

## Code smells and fixes

| Smell | Why it costs | Fix |
|---|---|---|
| `DateFormatter` or `NumberFormatter` created in `body` | Expensive to build, built on every pass | Use `Text(date, format: ...)`; or a shared formatter in a helper |
| `items.filter { ... }` or `sorted` in `body` or in a `ForEach` initialiser | Runs on every pass | Derive once per input change in the model; or keep a derived property that is cheap |
| `ForEach(items, id: \.self)` for non-stable or large values | Hashes everything, breaks identity | A stable id |
| Top-level `if`/`else` swapping two root views | Root identity churn, state loss | One stable base view; localise conditions |
| `Image(uiImage: UIImage(data: data)!)` of a large image on the main thread | Decode cost during scroll | Decode and downsample off the main thread, store the result |
| A big `@Observable` model read by many views | One change updates many views | Narrower inputs, smaller observable objects, per-item models |
| `GeometryReader` or deep preference chains everywhere | Layout thrash | System layout (`containerRelativeFrame`, `Layout`, `visualEffect`) |
| `AnyView` | Defeats diffing | Generics or extracted views |
| Creating objects in `body` | Allocations per pass | Create once in a model or `@State` |
| Side effects in `body` | Unpredictable re-runs | Move to `.task`, `onChange`, or an event handler |
| `@State` used as a cache for expensive arbitrary computation | Stale values unless invalidation is owned | Precompute in the model, update on a specific input change |
| Animation applied at the root or on layout properties | Whole-tree work | Scope narrowly; animate transforms and opacity |

`equatable()` on a view helps only when comparing inputs is cheaper than rebuilding the subtree and the inputs are plain values. It is not a blanket fix. If you add state to such a view, update its `==`.

## Lists and rows

- Use `LazyVStack`/`LazyHStack` in scroll views with many children. Nested lazy stacks inside scroll views are loaded on demand on recent systems; check the SDK, because on older targets they may load eagerly.
- **Pass each row its element.** A row that gets the store plus an id or index searches the collection, so it depends on the whole collection and one change updates all rows.
- If rows own observable models, create each model once and keep it. `BookmarkRow(model: BookmarkModel(bookmark: b))` inside `ForEach` builds a new model on every update.
- **Constant top-level views per element.** In `List` and lazy containers, every element must produce the same number and kind of top-level views, normally exactly one. A bare `if`, `if`/`else` or `switch` at the top of a row breaks it, even when each branch yields one view. SwiftUI then runs every row's `body` to count views, and the cost grows with the list. Wrap such content in a container such as `VStack`. To leave elements out, filter the collection before `ForEach`. A ternary is fine when only modifier values differ.
- To find offenders, the sources name the launch argument `-LogForEachSlowPath YES`, which logs the affected `ForEach` instances. It is not in Apple's documentation and may be removed in a later SDK: try it, and if it prints nothing, find the offenders by reading the rows.
- Cheap inline transforms (a `prefix(n)` of a ready array) are fine. The rule is about work that grows with the collection or allocates new elements.

## Frequent changes

- Keep scroll offsets, geometry, drag points, animation progress and timer ticks out of the environment (see `state-and-data-flow.md`).
- Convert a raw measurement into a coarse stored property in the model (`hasReachedEnd`). Converting it inside `body` still subscribes the view to every raw update.
- For scroll-driven looks (fade, scale, rotate), use `scrollTransition` or `visualEffect`: they avoid re-evaluating `body`. Keep state only when the scroll position also drives logic. For thresholds, use the scroll geometry change callback and extract only the value you need.
- A view whose `body` is expensive and that reads a value only for `onChange` can move that read into a small modifier so the body is not re-evaluated for data it does not show. Do this only when the cost is established.
- Some closures are not main-actor isolated and may be called off the main thread (`Shape.path(in:)`, `visualEffect`, `Layout` methods, the transform of `onGeometryChange`). Copy the values they need into the capture list.

## Images

- Downsample large images to the display size before rendering. Convert points to pixels with the environment's display scale. Do it off the main thread.
- `AsyncImage`: handle empty, success and failure phases. Do not add an image cache or a package only to get HTTP caching: check what the platform already does before you add one (a package follows rule 4 of `SKILL.md`).
- `UIImage(named:)` caches in the system cache; use `NSCache` for controlled caching of your own.
- Use SF Symbols with the right rendering mode instead of bitmap icons.

## Deeper structure changes (only for a proven problem)

These make code more complex. Use them after a measurement shows excessive updates, and never as a style rule.

- When a view reads only a few fields of a struct, passing those fields individually can avoid updates for unrelated changes. The sources give "up to three fields, then pass the struct" as a rule of thumb, not a measured limit: measure. This does not apply to observable objects, whose properties are tracked separately.
- Do not change a struct into a class only to avoid comparison cost.
- When one fast-changing field inside an observed struct invalidates unrelated readers, move that field into its own stored property.
- Where many views consume a small part of a large model and still update too often, extract that part into its own `@Observable` and pass it directly.
- Where row fields change independently, give each element its own `@Observable` instance, created once and kept by the parent.
- Cache a computed property's result from `didSet` of its inputs, with every update path covered.
- For per-row results that come from scrolling (visibility), store the result in the row's own model.
- Reading several properties of one `@Observable` object is not a reason to split a view: Observation already tracks them one by one.

## Profiling

Ask for or run, with the person's approval, a capture in a Release build on a real device where possible:

- The SwiftUI template in Instruments, with Time Profiler, covering only the problem interaction.
- The SwiftUI lanes and the Time Profiler call tree (screenshots or an export).
- Device, OS and build configuration, and a one-line note on what happened during the capture.
- For memory: the memory graph or Allocations.
- A second capture if the first mixes interactions. A before-and-after pair if a fix was tried.

The simulator can miss device-only rendering and memory issues. The SwiftUI lane may be empty in the simulator; use Time Profiler there.

How to read it:

- A main thread that is mostly **running** during a hang is CPU-bound: look at the hot symbols. A main thread that is mostly **idle** during a hang is blocked on I/O, a lock or a synchronous call. Low CPU is not proof the app is fine.
- Many updates for one view: find what invalidates it. Wide environment writers and user-defaults observers with many dependents are structural bugs, and fixing one often clears many downstream views.
- High "update" cost points at `body` work. High "creation" cost points at `init` work. High "layout" cost points at geometry readers and preference chains.

Running scripts or tools that record traces is a decision for the person. Name the command and ask first, and write traces to a scratch folder, not to a fixed shared path.

## Hang tiers

These are the labels and thresholds one of our sources (AvdLee's trace-analysis notes) gives for how long the main thread was unresponsive. They are not quoted from an Apple page and Instruments may change them: verify against Apple's documentation on hangs before you cite them as Apple's terms.

| Name | Longer than |
|---|---|
| Potential interaction delay | 33 ms |
| Brief unresponsiveness | 100 ms |
| Microhang | 250 ms |
| Hang | 500 ms |
| Severe hang | 2 s |

## Report template

Use this shape for a performance note. Keep each part to a line or two.

```
Bottom line
The likeliest cause, and whether the code or a recording supports it.

Problems, most costly first
1. Name of the problem
   What is slow: what the person sees or measures
   Why: the root cause
   Where: file and line, or the recording and the lane
   Change: the specific edit
   How we will know: what to measure after the edit

Numbers (leave out if there are none)
CPU, dropped frames, memory peak: before, after, how each was taken

Do next
One step: apply the fix, record a better trace, or try it on a device.
```

## Checklist

- [ ] The symptom was named and the interaction is reproducible.
- [ ] Causes found in the code were fixed in order of impact, one at a time.
- [ ] Rows take their element and have constant top-level views.
- [ ] No sorting, filtering, formatting or decoding in `body`.
- [ ] Release build and device used for any number you quote.
- [ ] The before and after were measured the same way, and the gain is larger than run-to-run noise.
- [ ] Debug helpers (`_printChanges`, extra logs) were removed.
