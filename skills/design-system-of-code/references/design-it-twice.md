# Design it twice

Adapted from the `codebase-design` skill of mattpocock/skills (MIT), which builds on the "design it twice" idea from John Ousterhout's work on software design. See `../SOURCES.md`.

Your first idea for an interface is unlikely to be the best. Use this when the module matters: many callers, a hard-to-reverse choice, or a seam that decides how the rest is tested.

Vocabulary: module, interface, seam, adapter, leverage, locality (see `deep-modules.md`).

## Process

### 1. Frame the problem

Write a short explanation for the person before you design anything:

- the constraints any new interface must satisfy;
- the dependencies it relies on, and the category of each (in-process, local stand-in, remote but owned, true external);
- a rough sketch that makes the constraints concrete. It is not a proposal.

Show it, then go on at once. The person reads while you work.

### 2. Produce at least three different designs

Each design must be radically different from the others, not a variation in naming. Give each a different constraint:

| Design | Constraint |
|---|---|
| A | Minimise the interface: one to three entry points. Maximise leverage per entry point. |
| B | Maximise flexibility: support many use cases and extension. |
| C | Optimise for the most common caller: make the default case trivial. |
| D (when remote or external dependencies exist) | Design around ports and adapters at the cross-seam dependencies. |

If the environment can start separate fresh-context helpers, give each helper its own technical brief (file paths, coupling details, dependency categories, what sits behind the seam) and the shared vocabulary plus the project glossary, so each names things consistently. Fresh context matters: a helper that has seen design A will drift toward it. If there are no helpers, do the designs one after another and state first what makes each different.

Each design reports:

1. The interface: types, methods, parameters, plus invariants, ordering and error modes.
2. A usage example showing how callers use it.
3. What the implementation hides behind the seam.
4. The dependency strategy and the adapters.
5. Trade-offs: where leverage is high and where it is thin.

### 3. Compare and recommend

Present the designs one at a time so they can be taken in, then compare them in prose on three axes:

- depth (leverage at the interface);
- locality (where change concentrates);
- seam placement (where the adapters go, and whether the seam is real).

Then give your own recommendation: the design you think is strongest, and why. If parts of different designs combine well, propose the hybrid. Be opinionated. The reader wants a strong judgement, not a menu.

## A small comparison table

| | A: smallest | B: flexible | C: common case |
|---|---|---|---|
| Entry points | 1 | 6 | 2 |
| What a caller must know | The event shape | Plugin hooks and event shape | One default call |
| Where a rule change lands | One file | Several plugins | One file |
| Tests at the interface | Few, broad | Many | Few |
| Risk | Unusual cases need an escape hatch | Surface grows, shallow | Rare cases are awkward |

Fill one in for your own candidates. A comparison with numbers in it prevents the vague "all three are fine".
