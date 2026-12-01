# React component composition

Adapted from vercel-labs/agent-skills `composition-patterns` (MIT; changed by us). See `SOURCES.md` for the pin and where the license is declared. The structure and every example here are ours.

Read this when a component grows flags, when you build a reusable component or a design-system part, or when a refactor asks "how should this API look". The ideas (small parts that compose, one place that owns state) hold in any component framework. Check the project's React version before you use the notes under "Newer React".

## Contents

- Which problem do you have
- Replace flags with variants
- Share parts through a namespace
- Move shared state to a provider
- Children or render props
- Newer React
- Review checklist

## Which problem do you have

| What you see | Do this | Section |
|---|---|---|
| Three or more flags that change what is rendered | One named component per mode | Replace flags with variants |
| The same inner parts copied between two screens | Export the parts, let callers arrange them | Share parts through a namespace |
| A sibling, a dialog footer or a preview must read or change the form's state | Provider owns the state, parts read it | Move shared state to a provider |
| A prop named `renderSomething` that only places fixed content | Use children | Children or render props |

Each boolean prop doubles the states a component can be in and adds a branch to its body. A flag that is a true on-off option of one behaviour (`disabled`, `loading`) and does not change the structure is fine.

## Replace flags with variants

Warning signs: `isGroup`, `isRescheduling`, `showNotes`, `compact`, `withPayment` on one component, with nested ternaries in the body.

```tsx
// Every new mode adds a flag and a branch
<BookingForm isGroup isRescheduling={false} venueId="v-12" showNotes withPayment />

// Each mode is a component that arranges the parts it needs
<GroupBooking venueId="v-12" />
<RescheduleBooking bookingId="b-77" />
```

Each variant is self-contained and uses the shared parts. A new mode is a new component and touches no other variant.

```tsx
function GroupBooking({ venueId }: { venueId: string }) {
  return (
    <GroupBookingProvider venueId={venueId}>
      <Booking.Frame>
        <Booking.DateField />
        <HeadcountField venueId={venueId} />
        <Booking.Actions>
          <Booking.Confirm />
        </Booking.Actions>
      </Booking.Frame>
    </GroupBookingProvider>
  );
}
```

## Share parts through a namespace

Make the parts separate components that read shared state through context, and export them under one object so callers write `Booking.DateField`. Define every part you use, and the types they depend on.

```tsx
type BookingState = { date: string; guests: number; isSaving: boolean };
type BookingContextValue = {
  view: BookingState;
  commands: {
    setDate: (date: string) => void;
    setGuests: (guests: number) => void;
    confirm: () => void;
  };
  handles: { dateInput: React.RefObject<HTMLInputElement | null> };
};

const BookingContext = createContext<BookingContextValue | null>(null);

function useBooking(): BookingContextValue {
  const value = useContext(BookingContext);
  if (!value) throw new Error("Booking parts must be rendered inside a Booking provider");
  return value;
}

function Frame({ children }: { children: React.ReactNode }) {
  return <form onSubmit={e => e.preventDefault()}>{children}</form>;
}
function DateField() {
  const { view, commands, handles } = useBooking();
  return (
    <label>
      Date
      <input ref={handles.dateInput} type="date" value={view.date}
             onChange={e => commands.setDate(e.target.value)} />
    </label>
  );
}
function Actions({ children }: { children: React.ReactNode }) {
  return <div role="group" aria-label="Actions">{children}</div>;
}
function Confirm() {
  const { view, commands } = useBooking();
  return <button type="button" disabled={view.isSaving} onClick={commands.confirm}>Confirm</button>;
}

export const Booking = { Provider: BookingContext, Frame, DateField, Actions, Confirm };
```

The hook throws a clear error outside the provider, so a misplaced part fails in development, not as a blank screen. Menus, tabs, dialogs, listboxes and comboboxes follow the WAI-ARIA authoring practices; prefer the platform's own element where one exists.

## Move shared state to a provider

1. **Lift state into a provider** when something outside the main component needs it: a live preview, a summary card, a button in a dialog footer. Do not copy it upward with an effect (it lags and duplicates). Do not read it through a ref on submit (it hides the data flow).
2. **Only the provider knows where state lives.** The parts read the context. They do not know whether it is local state, a store or a server sync, so the same parts work with different sources.
3. **Give the context three parts:** `view` (what to show), `commands` (what can happen), `handles` (refs and other things that are not rendered). Any provider that fills this shape can drive the same parts. The names are ours; keep one set of names in the project.

```tsx
// A throwaway form: plain component state
function LocalBookingProvider({ children }: { children: React.ReactNode }) {
  const [date, setDate] = useState("");
  const [guests, setGuests] = useState(1);
  const dateInput = useRef<HTMLInputElement | null>(null);
  const value: BookingContextValue = {
    view: { date, guests, isSaving: false },
    commands: { setDate, setGuests, confirm: () => submitLocal(date, guests) },
    handles: { dateInput },
  };
  return <BookingContext value={value}>{children}</BookingContext>;
}
```

A second provider could keep the same shape on top of a shared store with autosave. `DateField` and `Confirm` do not change.

## Children or render props

Use `children` and named child components for composition. Callers read it like markup.

```tsx
<Booking.Frame>
  <PromoBanner />
  <Booking.DateField />
  <Booking.Actions>
    <Booking.Confirm />
    <CancelLink />
  </Booking.Actions>
</Booking.Frame>
```

Keep a render prop when the parent must hand data back into the caller's markup, for example a virtual list that gives each visible row's data to a custom row. If a render prop only places a fixed piece of content, use children.

## Newer React

Check the project's React version. Use these only where it supports them, and do not migrate working code in a feature change.

- Where `ref` is an ordinary prop for function components, `forwardRef` is not needed in new code. On older versions keep `forwardRef`.
- Where a context object can be rendered directly (as in `<BookingContext value={...}>`), use it. On older versions write `<BookingContext.Provider value={...}>`.
- Where `use(Context)` exists it can replace `useContext`, and it may be called conditionally. Verify against the React documentation for the installed version.

## Review checklist

- [ ] No component has more than two or three flags that change structure.
- [ ] A complex component exposes parts, not a pile of `renderX` props.
- [ ] Every mode is a named component.
- [ ] State needed outside the component lives in a provider. No effect copies state upward.
- [ ] Parts depend on the context shape, not on a particular store.
- [ ] The hook that reads the context throws outside its provider.
