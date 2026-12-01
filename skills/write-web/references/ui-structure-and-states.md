# UI structure, state placement, and the states every screen needs

Read this when you add a component or a page, decide where state lives, or review a UI change for missing states. The rules are framework-neutral. Examples use React syntax because it is common. Follow the repository's own choices first.

## Contents

- Component structure
- Presentation and data
- Where state lives
- Derived state and effects
- States a screen must handle
- Responsive behaviour
- Design system adherence
- Forms
- Browser storage
- Red flags

## Component structure

- Colocate what belongs together: the component, its test, its styles or stories, and a hook if the state is complex. Follow the repository's folder pattern. Do not invent a second one.
- A component does one thing. Over about 200 lines is a signal to split.
- Name by role and keep one component per file, unless the repository groups a family of parts (a compound component) in one file.
- Prefer composition to configuration. A card with `<CardHeader>`, `<CardBody>` children is easier to extend than a card with fifteen props that decide what to render. See `react-composition.md`.
- Keep props small and typed. Pass what the component reads, not whole objects it reads one field of.

## Presentation and data

Separate fetching from rendering so each part is easy to test and reuse.

```tsx
// Container: knows about data
function TaskListContainer() {
  const { tasks, status, retry } = useTasks();
  if (status === "loading") return <TaskListSkeleton />;
  if (status === "error") return <ErrorState onRetry={retry} />;
  if (tasks.length === 0) return <EmptyState />;
  return <TaskList tasks={tasks} />;
}

// Presentation: knows about markup
function TaskList({ tasks }: { tasks: Task[] }) {
  return <ul>{tasks.map(t => <TaskItem key={t.id} task={t} />)}</ul>;
}
```

The container exists to own the loading, error and empty branches. Do not add a container layer where a component has nothing to fetch.

## Where state lives

Use the simplest place that works. Move up only when you have to.

| State | Place |
|---|---|
| Used by one component | Local component state |
| Shared by two or three siblings | The nearest common parent (lift it) |
| Theme, locale, signed-in user (read often, written rarely) | Context |
| Filters, sort, page, selected tab, anything someone may want to link to or reload | The URL (query string or path) |
| Data from a server, with caching and refetch | The data layer the repository uses (a query library, framework loaders), not hand-rolled effects |
| Complex client state shared across the app | A store the repository already has. Do not add one for a small app |

- Prop drilling deeper than three levels: introduce context or change the tree. Do not use context for fast-changing values.
- State that a provider owns can have several implementations behind one interface. See the context-interface rule in `react-composition.md`.
- Server data is not UI state. Do not copy it into local state to "edit" it unless you are building a form draft.

## Derived state and effects

- If a value can be computed from props and state, compute it during render. Do not store it in state and sync it with an effect: that causes extra renders and values that drift.
- Do not set state in an effect only because a prop changed. Derive, or reset with a `key`.
- Put the logic of a user action in the event handler for that action, not in state plus an effect. Effects are for syncing with the outside world (subscriptions, timers, the DOM).
- Every effect that subscribes cleans up. Every effect lists its real dependencies. If you keep silencing the dependency lint, the design is wrong.
- Do app-wide one-time start-up work at module level or in the entry file, not in a component effect that runs on every mount.

## States a screen must handle

Do not ship a screen with only the happy path. For each screen and each data-driven component, decide and build:

| State | Show |
|---|---|
| Loading | A skeleton that matches the final layout (no layout jump), not a bare spinner for content. Mark it busy for assistive technology |
| Empty | What is missing and what to do next, with one clear action |
| Error | What failed in plain words, and a retry. Keep what the user typed |
| Partial | Content that arrived, with a note on what did not |
| Success | The content. For a write, confirmation that is visible and not only colour |
| Permission denied or signed out | Why, and how to get access |
| Offline or slow | A message after a reasonable wait, not an endless spinner |

Optimistic updates give speed: apply the change at once, roll back on error, and tell the user when you roll back.

Use realistic content in development (long names, no image, right-to-left text, very large numbers). Placeholder text hides layout problems.

## Responsive behaviour

- Build for the smallest width first and add rules as space grows. Retrofitting is harder than starting small.
- Check at widths near 320, 768, 1024 and 1440 CSS pixels, and with the text zoomed. The list is a start, not a standard: use the project's breakpoints.
- Use relative units, flexible grids and container-relative rules. Avoid fixed pixel heights for text containers.
- Touch targets are at least 44 by 44 CSS pixels (24 by 24 is the WCAG 2.2 minimum; follow the repository's stricter rule).
- Do not hide features on small screens. Reflow them.

## Design system adherence

- Use the project's tokens and components: its spacing scale, colour tokens, type scale and radii. Do not invent values such as 13px or 2.3rem. A value that is on no scale is a bug.
- Use semantic colour tokens (`text-primary`, `surface`), not raw hex values.
- Do not skip heading levels. One `h1` per page. Do not use heading styles for non-headings.
- Do not rely on colour alone to show state.
- When the product needs a distinct direction, collect two or three reference screens, write down the decisions (hierarchy, density, controls, states), and rebuild the structure with the product's own components and content. Do not copy another product's branding or text.
- Visual taste and the choice of values belong to `design-interface`. Accessibility checks belong to `check-accessibility`. This skill makes the code use the system correctly.

## Forms

- Every input has a visible `label` tied to it. Group related inputs.
- Validate on the server always, and on the client for speed. Show errors next to the field, in text, and move focus to the first error on submit.
- Do not block paste. Use the right `type`, `inputmode` and `autocomplete` values.
- Disable the submit button only while submitting, and keep the user's input after an error.
- A form that changes data has protection against double submit and (for cookie-based sessions) cross-site request forgery. See `secure-code`.

## Browser storage

Use `localStorage` and `sessionStorage` only for per-person conveniences (a remembered tab, a draft). They can throw or be empty (private windows, blocked storage, quota), so wrap every read and write in try and catch and make the page work without them. Version the key (`prefs:v2`), store the fewest fields, and never store tokens or personal data there.

## Red flags

- A component with several boolean props that switch layout.
- Missing loading, empty or error states.
- Inline styles with arbitrary pixel values.
- Colour as the only indicator.
- `div` with a click handler instead of a button or link.
- Data copied into state and synced by an effect.
- An effect that sets state in response to a prop.
- A fetch inside an effect in a component that appears many times.
- No keyboard path through the new UI.
