# Navigation, presentation, toolbars, scrolling

Read this when you add a screen, a sheet, an alert, a toolbar item, a tab, or scroll behaviour.

## Contents

- Navigation stacks and split views
- Sheets, alerts, dialogs, popovers
- Row actions: swipe and delete
- Toolbars
- Tabs and sidebars
- Inspector
- Scrolling
- Focus
- Checklist

## Navigation stacks and split views

- Use `NavigationStack` or `NavigationSplitView`. `NavigationView` is deprecated.
- Declare destinations with `navigationDestination(for:)` on a data type. Do not use `NavigationLink(destination:)` in the same hierarchy as `navigationDestination(for:)`: mixing them causes real problems. Where the old form already exists, flag it and migrate in its own change.
- Register `navigationDestination(for:)` once per data type per stack. Independent stacks (for example one per tab) may each register the same type.
- Programmatic navigation: a `NavigationPath` (or a typed array) held in state. Keep it above any size-class branch so it survives a layout change.
- `NavigationSplitView` gives two or three columns that collapse to a stack in compact width. For rows that push further screens (settings, mailboxes, folders) it needs no special code for wide displays.
  - Column visibility: bind a `NavigationSplitViewVisibility`.
  - Column widths: `navigationSplitViewColumnWidth(min:ideal:max:)`.
  - Which column shows when compact: `preferredCompactColumn`.
  - Attach toolbar items to the column whose content they control.

## Sheets, alerts, dialogs, popovers

- Present an optional model with `sheet(item:)`, not `sheet(isPresented:)`. The sheet then receives a non-optional value. When the sheet view takes the item as its only argument: `sheet(item: $selected, content: DetailView.init)`.
- Several sheets on one screen: one enum state and one `sheet(item:)`, instead of one boolean and one modifier per sheet. It also prevents two sheets at once.
- A sheet handles its own dismiss with `@Environment(\.dismiss)`. Avoid passing `onSave`/`onCancel` closures down from the parent.
- Alerts: an alert with only an OK button that does nothing but dismiss needs no button: `.alert("Saved", isPresented: $shown) { }`.
- Attach `confirmationDialog` to the control that triggers it so the system animates it from the right source. A control inside a system-owned overflow menu is an exception: attach the dialog to a view outside the menu and drive it from state.
- Item-driven alert and dialog overloads exist in newer SDKs; check availability against the deployment target.
- System sheets with detents and popovers adapt to different window shapes. A hand-built sheet from a `ZStack`, an offset and a drag gesture does not.
- `fullScreenCover` for a flow that must take the whole screen.

## Row actions: swipe and delete

- Put row actions on the row with `swipeActions(edge:allowsFullSwipe:)`, and mark a delete button `Button(role: .destructive)`. Give every swipe button a text and an icon. On a list that supports edit mode, `onDelete` on the `ForEach` gives the system delete control.
- `onDelete` hands you an `IndexSet` of positions. Do not delete by position from a copy of the array. Map the positions to elements and send the model the ids, so a list that changed in the meantime does not delete the wrong row.
- Put the deletion in the model, not in the row. The view calls one method, and the model owns the list and the error.
- When the delete is a call that can fail (network, disk, a database), say which of two choices you make. Either wait for the call and then remove the row, or remove the row at once and put it back if the call fails. The second one feels faster and needs the rollback below.

```swift
@MainActor @Observable
final class ItemStore {
    var items: [Item] = []
    var deleteError: String?

    func delete(_ item: Item) async {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let removed = items.remove(at: index)
        do {
            try await service.delete(id: removed.id)
        } catch {
            // Put the row back where it was, or at the end if the list is shorter now.
            items.insert(removed, at: min(index, items.count))
            deleteError = "Could not delete \(removed.title). It is back in the list."
        }
    }
}
```

- The row view calls it from a task: `Button("Delete", systemImage: "trash", role: .destructive) { Task { await store.delete(item) } }`. Show `deleteError` with an alert bound to it, so the person learns that the row came back and why.
- Keep a confirmation or an undo where the project already has one, or where the data cannot be restored. A destructive swipe on data with no other copy asks first (`confirmationDialog` on the row's trigger) or offers undo. Do not remove an existing confirmation to make the swipe faster.

## Toolbars

- Buttons in toolbars have a text and an icon: `Button("Compose", systemImage: "square.and.pencil", action: compose)`. The system shows icons only where it should, and VoiceOver reads the title.
- Prefer placements that say what the item is for: `.cancellationAction`, `.confirmationAction`, `.primaryAction`. Use `.topBarLeading` and `.topBarTrailing` only when no role fits. Do not use `.navigationBarLeading` and `.navigationBarTrailing` (deprecated).
- Put related controls (previous, next) in one `ToolbarItemGroup`, not in separate items with fixed spacers.
- For toolbar visibility use the `toolbarVisibility` and `toolbarBackgroundVisibility` modifiers instead of the older bar-hiding modifiers. Keep `toolbarBackground` where it supplies a style.
- A menu for one job can be a submenu with a descriptive icon. Give a `Menu` a title and an icon, not an icon alone.
- Newer systems move toolbar items that do not fit into an overflow menu, using visibility priorities if you set them. Where the SDK offers priority and overflow controls, give frequent actions and status items high priority and expendable items low priority, and reserve any "pinned" position for one indispensable action. Check availability first.
- Content-led screens can minimise the navigation bar while scrolling down; check the SDK's modifier for it.
- Custom bars do not get the system's adaptive behaviour. Prefer the system toolbar and tab bar.

## Tabs and sidebars

- Use the `Tab` API, not `tabItem()`, where the deployment target allows it (see `api-currency.md`). Bind the selection to an enum.
- Each tab has an icon and a title.
- A tab view can turn into a sidebar on wide layouts through an adaptable style, where the SDK and platform support it. Check availability.

## Inspector

`inspector(isPresented:content:)` is a trailing column at regular width and a sheet at compact width. It replaces hand-built panel-plus-sheet pairs. Attach it around the `NavigationStack`, not on a pushed screen, and test pushes after you add it.

## Scrolling

| Need | Use |
|---|---|
| Scroll to an id | `ScrollViewReader` with a stable id, or a scroll position binding |
| Read scroll geometry | The scroll geometry change callback (recent systems) and extract one value; else a geometry reader plus a preference |
| Fade, scale, parallax while scrolling | `scrollTransition`, `visualEffect` |
| Paging | `scrollTargetBehavior(.paging)` with `scrollTargetLayout()` on the container |
| Snap to items | `scrollTargetBehavior(.viewAligned)` |
| Hide indicators | `.scrollIndicators(.hidden)`, not an initialiser argument |
| Custom list background | `scrollContentBackground(.hidden)` first, or the background has no effect |

Derive thresholds (is the header hidden?) instead of publishing every offset.

## Focus

- `@FocusState` is private. Use an enum for several fields.
- Seed initial focus with `defaultFocus` rather than an `onAppear` write.
- Do not write `@FocusState` redundantly inside tap handlers on focusable views.
- Commands and menus read `@FocusedValue` published by views (declared with `@Entry`). Keep closures out of these keys (see `state-and-data-flow.md`).
- On macOS and tvOS: focus scope, focus sections and default focus preferences control where focus lands.

## Checklist

- [ ] Stack, split view and tabs use the current types, with `navigationDestination(for:)`.
- [ ] One destination registration per type per stack.
- [ ] Optional-driven sheets use `sheet(item:)`. One enum for several sheets.
- [ ] Sheets dismiss themselves.
- [ ] Toolbar items have text plus icon and a semantic placement.
- [ ] Navigation state survives layout changes.
- [ ] A swipe delete maps positions to ids, deletes in the model, and puts the row back and tells the person if the call fails.
