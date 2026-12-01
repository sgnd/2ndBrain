# React component composition

Read this when a component grows boolean props, when you build a reusable component or a design-system part, or when a refactor asks "how should this API look". The patterns are about React, but the idea (small parts that compose, one place that owns state) holds in any component framework.

The patterns here are written from several public sources (see `SOURCES.md`). Check the project's React version before you use the "newer React" notes at the end.

## Contents

- Principle
- Avoid boolean prop sprawl
- Compound components
- Explicit variants
- Children over render props
- State: lift it, hide it, give it an interface
- Newer React notes
- Review checklist

## Principle

A component API should make the rendered structure obvious from the usage. Each boolean prop doubles the states a component can be in and adds a conditional to its body. Parts that the caller composes keep the body small and let each caller include only what it needs.

## Avoid boolean prop sprawl

Warning signs: `isThread`, `isEditing`, `isForwarding`, `showAttachments`, `compact`, `withFooter` on one component, with nested ternaries in the body.

```tsx
// Hard to read and grows every time a mode is added
<Composer isThread isEditing={false} channelId="abc" showAttachments showFormatting={false} />

// Each mode is its own component that composes shared parts
<ThreadComposer channelId="abc" />
<EditMessageComposer messageId="xyz" />
```

Fix: make the shared parts into small components (`Composer.Frame`, `Composer.Input`, `Composer.Footer`, `Composer.Submit`), and write one small component per mode that arranges the parts it needs.

A boolean is fine when it is a true on-off option of one behaviour (`disabled`, `loading`) and does not change the structure.

## Compound components

For a complex component, make the parts separate components that share state through context. The caller composes them.

```tsx
const ComposerContext = createContext<ComposerContextValue | null>(null);

function Composer({ children, state, actions, meta }: ProviderProps) {
  return <ComposerContext value={{ state, actions, meta }}>{children}</ComposerContext>;
}
function useComposer() {
  const value = useContext(ComposerContext);
  if (!value) throw new Error("Composer parts must be used inside <Composer>");
  return value;
}
function Frame({ children }: { children: React.ReactNode }) {
  return <form>{children}</form>;
}
function Input() {
  const { state, actions } = useComposer();
  return <TextInput value={state.input} onChange={v => actions.update(s => ({ ...s, input: v }))} />;
}
function Submit() {
  const { actions } = useComposer();
  return <Button onClick={actions.submit}>Send</Button>;
}
export const ComposerParts = { Frame, Input, Submit };
```

Make the hook throw a clear error when it is used outside the provider. In the example, the context syntax follows the newest React; with older versions write `<ComposerContext.Provider value={...}>`.

Accessibility for compound parts (menus, tabs, dialogs, listboxes, comboboxes) follows the WAI-ARIA authoring patterns exactly. Prefer the platform's own element where one exists.

## Explicit variants

Create a named component per variant instead of a mode flag. Each variant documents itself:

```tsx
function ThreadComposer({ channelId }: { channelId: string }) {
  return (
    <ThreadProvider channelId={channelId}>
      <Composer.Frame>
        <Composer.Input />
        <AlsoSendToChannelField channelId={channelId} />
        <Composer.Footer><Composer.Submit /></Composer.Footer>
      </Composer.Frame>
    </ThreadProvider>
  );
}
```

Each variant is self-contained and uses the shared parts. Adding a new variant does not touch the others.

## Children over render props

Use `children` (and named child components) for composition. Callers read it like markup.

```tsx
<Composer.Frame>
  <CustomHeader />
  <Composer.Input />
  <Composer.Footer>
    <Composer.Formatting />
    <SubmitButton />
  </Composer.Footer>
</Composer.Frame>
```

Keep a render prop for the case where the parent must hand data back to the caller's markup, for example a list that supplies each item to a custom row: `<List data={items} renderItem={item => <Row item={item} />} />`. If you only use a render prop to place a fixed piece of content, use children.

## State: lift it, hide it, give it an interface

1. **Lift state into a provider** when siblings outside the main component need to read or change it (a preview next to the input, a button in a dialog footer). Do not sync it up with an effect (it lags and duplicates), and do not read it through a ref on submit (it hides the data flow).
2. **Let only the provider know how state is stored.** The UI parts read the context. They do not know whether it is local state, a store, or a server sync. Then the same UI works with different state sources.
3. **Define the context as an interface with three parts:** `state` (what to show), `actions` (what can happen), `meta` (refs and other non-render details). Any provider that implements it can drive the same UI. This is dependency injection in React form.

```tsx
interface ComposerContextValue {
  state: { input: string; isSubmitting: boolean };
  actions: { update: (fn: (s: State) => State) => void; submit: () => void };
  meta: { inputRef: React.RefObject<HTMLInputElement> };
}
```

Provider A may use `useState` for a throwaway form. Provider B may use a shared store and a sync hook for a channel. The input, footer and submit parts are the same for both.

## Newer React notes

Check the project's React version. Only use these if it supports them.

- In React 19 and later, `ref` is an ordinary prop for function components, so `forwardRef` is no longer needed in new code, and `use(Context)` can replace `useContext` (and can be called conditionally). On older versions keep `forwardRef` and `useContext`.
- Do not mass-migrate working code to the newer form in a feature change.

## Review checklist

- [ ] No component with more than two or three booleans that change structure.
- [ ] Complex components expose parts, not a pile of `renderX` props.
- [ ] Variants are named components.
- [ ] State shared outside the component lives in a provider. No effect that syncs state upward.
- [ ] UI parts depend on a context interface, not on a specific store.
- [ ] The hook that reads the context throws outside its provider.
