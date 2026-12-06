# Deep modules: vocabulary, principles, seams, tests

Adapted from the `codebase-design` skill of mattpocock/skills (MIT) and its deepening notes. See `../SOURCES.md`.

The aim is leverage for callers, locality for maintainers and testability for everyone.

## Glossary

Use these terms as written. Do not swap in "component", "service", "API" or "boundary" for them inside a design discussion. Consistent words are the point.

**Module.** Anything with an interface and an implementation. Deliberately scale-agnostic: a function, a type, a package, a slice that spans tiers.

**Interface.** Everything a caller must know to use the module correctly: the type signature, and also invariants, ordering constraints, error modes, required configuration and performance characteristics. "Signature" and "API" are too narrow because they name only the type-level surface.

**Implementation.** What is inside the module. Different from an adapter: a thing can be a small adapter with a large implementation (a database repository), or a large adapter with a small implementation (an in-memory fake). Say "adapter" when the seam is the topic, "implementation" otherwise.

**Depth.** Leverage at the interface: how much behaviour a caller or a test can exercise per unit of interface they have to learn. A module is deep when much behaviour sits behind a small interface and shallow when the interface is almost as complex as the body.

**Seam** (after Michael Feathers). A place where you can change behaviour without editing at that place. It is the location at which a module's interface lives. Where to put it is its own design decision, apart from what goes behind it.

**Adapter.** A concrete thing that satisfies an interface at a seam. It names a role (which slot it fills), not its contents.

**Leverage.** What callers get from depth. One implementation pays back across N call sites and M tests.

**Locality.** What maintainers get from depth. Change, bugs, knowledge and verification concentrate in one place instead of spreading over callers. Fix once, fixed everywhere.

Relationships: a module has exactly one interface. Depth is a property of a module, measured against its interface. A seam is where a module's interface lives. An adapter sits at a seam and satisfies the interface. Depth produces leverage for callers and locality for maintainers.

## Deep and shallow

```
Deep module                           Shallow module
+---------------------+               +---------------------------------+
|   Small interface   |               |        Large interface          |
+---------------------+               +---------------------------------+
|                     |               |  Thin implementation            |
|  Deep implementation|               |  (mostly passes calls through)  |
|  (complex logic     |               +---------------------------------+
|   hidden)           |
+---------------------+
```

Questions to ask of any interface:

- Can I reduce the number of methods?
- Can I simplify the parameters?
- Can I hide more complexity inside?

## Principles

- **Depth belongs to the interface, not the body.** A deep module may be built from small, swappable, mockable parts. They are just not part of its interface. A module can have internal seams (private to the body, used by its own tests) and one external seam at its interface.
- **The deletion test.** Imagine deleting the module. If complexity vanishes, it was a pass-through. If complexity reappears across N callers, it was earning its keep.
- **The interface is the test surface.** Callers and tests cross the same seam. If you want to test past the interface, the module probably has the wrong shape.
- **One adapter means a hypothetical seam, two adapters mean a real one.** Introduce a seam only when something actually varies across it.

## Designing for testability

1. Accept dependencies, do not create them.

   ```
   testable:      process_order(order, payment_gateway)
   hard to test:  process_order(order)   // builds its own gateway inside
   ```

2. Return results, do not produce side effects.

   ```
   testable:      calculate_discount(cart) -> discount
   hard to test:  apply_discount(cart)     // mutates cart.total
   ```

3. Keep the surface small. Fewer methods need fewer tests. Fewer parameters need simpler setup.

## Framings we do not use

- Depth as a ratio of implementation lines to interface lines. It rewards padding the body. We measure depth as leverage.
- "Interface" as only the language keyword (`interface`, a trait, a class's public methods). Too narrow: the interface here includes every fact a caller must know.
- "Boundary" as a general word. In domain-driven design it already means a bounded context. Say seam or interface.

## Dependency categories

When you consider deepening a cluster of shallow modules, classify each of its dependencies. The category decides how the deepened module is tested across its seam.

### 1. In-process

Pure computation, in-memory state, no I/O. Always deepenable. Merge the modules and test through the new interface. No adapter is needed.

### 2. Local-substitutable

Dependencies with a local stand-in: an embedded or containerised test database, an in-memory file system. Deepenable when the stand-in exists. The module is tested with the stand-in running in the suite. The seam is internal and no port appears at the external interface.

### 3. Remote but owned (ports and adapters)

Your own services across a network. Define a port (an interface) at the seam. The deep module owns the logic. The transport is injected as an adapter: an HTTP, gRPC or queue adapter in production and an in-memory adapter in tests. The logic then sits in one deep module even though it runs across a network.

### 4. True external

Third-party services you do not control. The deepened module takes the dependency as an injected port, and tests provide a fake or recorded adapter. Parse every response from it as untrusted input.

## Seam discipline

- Do not add a port unless two adapters are justified. A single-adapter seam is only indirection.
- Keep internal seams internal. A test using one is no reason to put it in the interface.
- A seam is a cost: every reader must learn it. Add one where behaviour really varies (environment, vendor, transport) or where a test cannot otherwise reach.

## Testing strategy: replace, do not layer

- Unit tests on the old shallow modules become candidates for retirement once tests at the deepened interface exist. Do not delete them as a side effect of the same change: fill in the retirement card of `test-code` (`references/auditing-tests.md`). An explicit request that names those tests is the yes to delete them; a general request to clean up is wider than named, so list the tests and ask. When the change removes a shallow module itself, its tests go with it in the same change and are named in the change description (`test-code`, step 2).
- Write the new tests at the deepened interface.
- Assert on observable outcomes through the interface, not on internal state.
- Tests should survive internal refactors because they describe behaviour. A test that must change when the body changes is testing past the interface.

## Small checks you can run in a review

| Signal | What it suggests |
|---|---|
| A change needs edits in more than five files in one directory | Shallow modules, no locality |
| A function exists only to be called by one other function and is tested alone | Extracted for tests, not for depth |
| Callers repeat the same three calls in the same order | The ordering rule belongs inside one module |
| An interface needs a comment explaining "call A before B" | Hide the order |
| A mock of your own module is needed in many tests | The seam is in the wrong place or too wide |
| A constructor takes a dozen dependencies | The module does several jobs |
