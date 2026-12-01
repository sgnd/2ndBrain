# Core Data and Swift concurrency

Read this when you use Core Data with `async`/`await` or actors, when managed objects cross contexts or isolation domains, or when generated managed object classes clash with main-actor default isolation. Adapted from AvdLee/Swift-Concurrency-Agent-Skill (MIT, pin 3b1580d8398e), changed by us. See `SOURCES.md`. `concurrency.md` ("Core Data and other framework types") has the two core rules; this file has the patterns behind them.

## Contents

- Rules that do not change
- Choosing how to move data
- Value types (DAO) pattern
- Object ids pattern
- A small store type that enforces isolation
- Loading the persistent stores with async
- Default main-actor isolation and generated classes
- Custom actor executor
- SwiftUI
- Finding violations
- Mistakes
- Checklist

## Rules that do not change

Swift concurrency does not change Core Data's own thread rules.

- A managed object belongs to one context and must be used on that context's queue. It cannot be `Sendable`: its properties are mutable and bound to the context.
- `@unchecked Sendable` on a managed object hides the warning and fixes nothing.
- `NSManagedObjectID` is `Sendable`. Pass ids between contexts, actors and tasks.
- All work on a background context goes through `perform` (async form) or `performAndWait`. The view context belongs to the main actor.

The framework gives an async `perform` on the context. It has no async form for loading the persistent stores, so that one is bridged by hand (below).

## Choosing how to move data

| Situation | Use |
|---|---|
| Passing one object to another context, task or actor | The object id; load the object again in the receiving context |
| A screen or an actor needs the values, not the live object | A `Sendable` value type copied from the object |
| Heavy cross-context use in many places, and you can change the fetch code | Value types for each entity |
| Large change to many rows | A batch request on a background context |
| UI reads | `viewContext` on the main actor |

## Value types (DAO) pattern

Copy the fields you need into an immutable struct on the context's own queue, and pass that.

```swift
struct ArticleDAO: Sendable, Identifiable {
    let id: NSManagedObjectID
    let title: String
    let timestamp: Date

    init?(managedObject: Article) {
        guard let title = managedObject.title,
              let timestamp = managedObject.timestamp else { return nil }
        self.id = managedObject.objectID
        self.title = title
        self.timestamp = timestamp
    }
}
```

| Gain | Cost |
|---|---|
| `Sendable` and immutable, so safe across domains | One struct per entity and the mapping code |
| An explicit data contract for the UI or an actor | Fetch and mutation code must be changed to use it |

Build the struct inside `perform`, not outside it, since reading the object is itself context work.

## Object ids pattern

```swift
@MainActor
func article(for id: NSManagedObjectID) -> Article? {
    viewContext.object(with: id) as? Article
}

func process(articleID: NSManagedObjectID) async throws {
    let context = container.newBackgroundContext()
    try await context.perform {
        guard let article = context.object(with: articleID) as? Article else { return }
        // change the article
        try context.save()
    }
}
```

Set `automaticallyMergesChangesFromParent = true` on the view context so a background save shows up in the UI.

## A small store type that enforces isolation

A thin wrapper makes the wrong isolation a compile error and needs no custom executor.

```swift
nonisolated struct CoreDataStore {
    static let shared = CoreDataStore()
    let container: NSPersistentContainer

    private init() {
        container = NSPersistentContainer(name: "MyApp")
        container.viewContext.automaticallyMergesChangesFromParent = true
    }

    @MainActor
    func perform<T>(_ block: (NSManagedObjectContext) throws -> T) rethrows -> T {
        try block(container.viewContext)
    }

    @concurrent
    func performInBackground<T: Sendable>(
        _ block: @escaping (NSManagedObjectContext) throws -> T
    ) async rethrows -> T {
        let context = container.newBackgroundContext()
        return try await context.perform { try block(context) }
    }
}
```

| Part | What it enforces |
|---|---|
| `@MainActor` on `perform` | The view context is only used on the main actor |
| `@concurrent` on `performInBackground` | The work leaves the caller's actor. On a toolchain without `@concurrent`, use `nonisolated` and check the feature note in `concurrency.md` |
| Callers pass ids, not objects | The result type `T` must be `Sendable` (a value type or ids), or `sending T` where the toolchain has it |

Batch work goes through the same helper, with the batch request executed on the background context (`NSBatchDeleteRequest`, `NSBatchUpdateRequest`). Batch requests change the store directly, so merge the result into the contexts you hold if the UI shows those rows.

## Loading the persistent stores with async

```swift
extension NSPersistentContainer {
    func loadStores() async throws {
        try await withCheckedThrowingContinuation { continuation in
            var remaining = persistentStoreDescriptions.count
            var finished = false
            loadPersistentStores { _, error in
                guard !finished else { return }
                if let error {
                    finished = true
                    continuation.resume(throwing: error)
                    return
                }
                remaining -= 1
                if remaining == 0 {
                    finished = true
                    continuation.resume()
                }
            }
        }
    }
}
```

The completion handler runs once per store description. A bridge that resumes in every callback crashes with more than one store. The sketch counts the stores, resumes once after the last, and stops after a failure. The captured counters are mutated from the handler: check that your compiler accepts this under strict checking, and test a model with two stores.

## Default main-actor isolation and generated classes

When the target's default isolation is the main actor, generated managed object subclasses inherit it and clash with `NSManagedObject`, which is not main-actor. A typical error says a main-actor-isolated initializer differs from the nonisolated overridden declaration.

Fix:

1. Set the entity's code generation to manual or none.
2. Generate the class definitions into the project.
3. Mark each class `nonisolated`.

```swift
nonisolated class Article: NSManagedObject {
    @NSManaged public var title: String?
    @NSManaged public var timestamp: Date?
}
```

You now own the isolation of every entity. Check the error text against your compiler: the wording changes between releases.

## Custom actor executor

An actor can be given the context's queue as its executor (a serial executor whose `enqueue` calls `context.perform`), so the actor's methods run on the context. It works, but:

- It hides Core Data behind actor syntax and needs `@unchecked Sendable` on the executor.
- It forces async calls even for main-thread work.
- It is easy to use the wrong context.

Prefer the store type above. Reach for the executor only when an actor that owns one context is a real requirement, and then keep one executor per context.

## SwiftUI

Inject the view context with the environment key and read with `@FetchRequest` in a view. Both live in views, not in models (see `state-and-data-flow.md`). A model that needs data uses the store type, not the environment.

## Finding violations

| Tool | Use |
|---|---|
| Launch argument `-com.apple.CoreData.ConcurrencyDebug 1` | Crashes at the first access from the wrong queue. Put it on the scheme of the debug configuration |
| Thread Sanitizer in the scheme | Finds data races Core Data's check does not |
| `assert(Thread.isMainThread)` in a main-actor function | A cheap guard when you hand-check old code |
| Tests with the debug argument on | Catch the violation in CI instead of in the field |

The person decides whether to change the shared scheme; a local scheme is fine for your own check.

## Mistakes

| Mistake | Instead |
|---|---|
| A function takes a managed object across an actor boundary | Take the id or a value type |
| `viewContext` used in a background task | Use a background context, or hop to the main actor |
| `@unchecked Sendable` on a managed object | Value type or id |
| Saving a background context outside `perform` | Always inside `perform` |
| Generated classes with main-actor default isolation | Manual generation, `nonisolated` |
| A continuation bridge that resumes per store | Resume once, after the last store |

## Checklist

- [ ] No managed object crosses an actor, task or context boundary.
- [ ] Every background context use is inside `perform`.
- [ ] The view context is used only from main-actor code.
- [ ] Generated classes are manual and `nonisolated` where default isolation is the main actor.
- [ ] The concurrency debug argument and Thread Sanitizer were run once on the changed code.
- [ ] Changes from background saves reach the UI (automatic merge on the view context).
