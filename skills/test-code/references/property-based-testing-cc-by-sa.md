License of this file: CC BY-SA 4.0

Author of the source text: Trail of Bits. Source: https://github.com/trailofbits/skills, folder `plugins/property-based-testing/skills/property-based-testing/`, commit 149d7b21f406. License: https://creativecommons.org/licenses/by-sa/4.0/

This file is adapted from that text and stays under CC BY-SA 4.0. Changes we made: the five source files were merged into one; the code samples were rewritten in neutral pseudocode; the library table was shortened; the smart-contract section was reduced to a few lines; the wording was shortened and reordered. The numbers of examples and thresholds are the source's rules of thumb, not ours. Nothing here implies that Trail of Bits endorses this text. The rest of the `test-code` skill is MIT; this file is not mixed into it, and anyone who reuses this file must keep this notice and the CC BY-SA 4.0 license.

# Property-based testing

Read this when you write or review property tests, when the code has an inverse, an invariant or an oracle, when a generated test failed, or when you wonder if code can be tested this way at all.

## The idea

An example test asserts one point. A property asserts a rule over a whole domain of inputs and lets a generator hunt for a counterexample. The trade is worth making when the code has an algebraic shape (an inverse, an invariant, an oracle) and not otherwise. Code with no such shape gets example tests, and saying so is a valid outcome.

Check first whether the shape is missing or only hidden. A calculation wrapped in I/O, a string built by joining pieces, an in-place change: each has a property and no place to assert it. See "Rearranging code" below before you conclude there is nothing to assert.

## Property catalog

| Property | Formula | Where it applies |
|---|---|---|
| Roundtrip | `decode(encode(x)) == x` | Serialization, conversion pairs |
| Inverse | `f(g(x)) == x` | Encrypt and decrypt, compress and decompress |
| Oracle | `new(x) == reference(x)` | Optimizations, rewrites, reimplementations |
| Idempotence | `f(f(x)) == f(x)` | Normalization, formatting, sorting |
| Invariant | holds before and after | Any transformation; stateful objects |
| Easy to verify | `is_sorted(sort(x))` | Complex algorithms with a cheap checker |
| Commutativity | `f(a, b) == f(b, a)` | Binary and set operations |
| Associativity | `f(f(a, b), c) == f(a, f(b, c))` | Combining operations |
| Identity | `f(x, e) == x` | Operations with a neutral element |

Strength, from weakest to strongest: no crash, type preserved, invariant, idempotence, roundtrip or oracle. Assert the strongest property the code supports. "No crash" alone rarely justifies a new dependency. If it is all you can find, a small rearrangement may expose more, or the honest answer is that this code is a poor candidate.

## Two ways a property test asserts nothing

- **Tautology.** `add(a, b) == a + b` repeats the implementation, so no bug that both share can fail it. Choose a property that constrains the function without recomputing it (commutativity, identity, associativity). Exception: `f(x) == f(x)` is a real determinism property when `f` might not be pure: serializers over dictionaries or sets, hashing, code that reads the clock.
- **Vacuity.** A filter (`assume`, `where`) that throws away nearly every input passes while exercising nothing, and a self-contradictory filter passes after running zero cases. Put constraints into the generator so it makes valid inputs directly.

## Writing property tests

- **Constraints go in the generator, not in the filter.** A filter discards after generation, wastes the budget and eventually trips an "exhausted filter" guard that people do not read. Ask for the range directly (integers of at least 1, not integers filtered to positive). Keep the filter for conditions you cannot express as a generator, usually a relation between two values you already generated. Build compound inputs with a builder, and derive dependent fields from earlier draws (draw a list, then an index within its length) instead of generating independently and filtering.
- **Pin the edge cases you already know.** Random generation finds boundaries eventually. An explicit example finds them every run and shows that you thought of them. Typical: empty, one element, all duplicates, zero, negative, the largest representable value.
- **Settings.** Defaults are wrong at both ends. Use a small count (about 10) when iterating locally, about 200 in CI, about 1000 or more nightly. Turn off per-case deadlines for work that is not instant: a default deadline turns a slow machine into a failing test, and that flake gets the whole suite deleted.
- **Determinism as a property.** Assert it where a broken implementation could falsify it (anything with hashing, iteration order or time), and nowhere else.
- **Error paths.** Throw random bytes at a decoder. The contract is usually "returns a value or raises the documented error, never crashes, never hangs." Catch only the documented error and let everything else fail the test.
- **Match the project's library** (one per language: Hypothesis for Python, fast-check for TypeScript and JavaScript, proptest or quickcheck for Rust, rapid or gopter for Go, jqwik for Java, ScalaCheck, FsCheck, StreamData, QuickCheck, test.check, RapidCheck and similar). Do not add a second one beside an existing one. Adding the first is a dependency decision that belongs to the person: offer it once, name the exact property you would write, and take the answer either way.

For stateful systems such as smart contracts, property fuzzers exist that call random sequences of operations and check invariants after each (solvency, conservation of supply, access control, monotonic counters, round trips of conversions). Type-bound facts such as "an unsigned value is at least zero" are not properties, and an invariant that only reads state the fuzzer can never reach is vacuous: check coverage output.

## Reviewing property tests

A property test can pass for years while asserting nothing. Report every issue with its severity and do not decide for the author that a medium issue is not worth mentioning.

| Issue | Severity | How it shows |
|---|---|---|
| Tautological | Critical | The assertion is true whatever the implementation does |
| Vacuous | Critical | The filter removes nearly everything or contradicts itself |
| No assertion | High | The body calls the function and stops |
| Reimplementation | High | The assertion recomputes the function's own logic |
| A weaker property than available | Medium | Length checked but order not |
| Over-filtered | Medium | Stacked filters where the generator should be constrained |
| Settings | Low | A very small example count, or no deadline handling for an expensive generator |

Find the tests with a search for the library's entry points. Compare each test with the catalog and name the strongest property the code supports and the suite does not assert; the usual case is a suite that checks `len(sort(xs)) == len(xs)` and never checks order. Also flag: floating-point equality with no tolerance, assertions about dictionary or set iteration order, and anything that reads the clock. They produce flakes that get blamed on the library and then deleted.

## When a property test fails

A failure means one of three things, and each needs a different answer:

- the property is wrong (you asserted something the code never promised);
- the specification is ambiguous (behavior at this edge was never decided);
- the code is wrong (a documented guarantee is broken).

Ground the property before you trust the failure. Check what the code promises, in order of authority: an external specification, type annotations, docstrings, existing tests, and last the function name (the weakest signal: plenty of functions called "normalize" do something narrower than the word suggests).

Example: idempotence fails for the input `"\u0000"` in a function documented as normalizing "any Unicode string". A null character is in the domain, so the property is grounded and it is a real bug. If the documentation said "printable ASCII only", the same failure would be a generator problem and the fix is to restrict the alphabet.

| Symptom | Cause | Action |
|---|---|---|
| Breaks a documented guarantee | Code bug | Report the shrunk input and quote the documentation |
| Input breaks a documented precondition | Generator too wide | Narrow the generator |
| Property contradicts the docstring or type | Wrong property | Fix the property |
| Edge the specification never addresses | Ambiguous specification | Ask the maintainer: a discussion, not a bug report |
| Disappears under realistic constraints | Test artifact | Fix the generator |
| Differs from a sibling function | Possible inconsistency | Raise it and say how unsure you are |

Precondition violations and explicitly undefined behavior are not bugs. Report what you find with its classification, including unsure cases ("ambiguous, needs a maintainer decision"). A suppressed finding cannot be triaged by anyone else.

Recurring shapes:

- Lone surrogates break text roundtrips. Whether that is a bug depends on whether the format claims to accept any string or only valid UTF-8.
- Very small floating-point values (denormals) break numeric invariants. A probability function that returns a negative value for `1e-320` against a documented range of 0 to 1 is a real bug, and exactly the input nobody writes by hand.
- Equal values with different hashes break a language-level contract, not just a docstring. Report it with no grounding needed.
- A custom iterator that drops the last element shows up as `list(it(xs)) != xs`. It is almost always real.

## Rearranging code so that a property can be tested

"No algebraic shape" is often a fact about how the code is arranged. Suggest the rearrangement, name the property it unlocks, and let the author decide. Changing production code to make a test possible is the author's call, as is adding a dependency.

1. **Extract the pure core.** The most valuable move. Put I/O at the edges and the calculation in the middle, and assert on the middle. A function that reads an order from a database, computes a discount and saves it becomes: a pure function `orderTotal(order, rules)` and a wrapper that reads, calls, saves. The pure function supports invariants (never negative, never above the undiscounted total), monotonicity in the discount rate and an oracle against a reference. The wrapper keeps example tests with a fake database. The same move works for side effects: build the message, request or query object, then send it. Construction is testable, delivery is faked.
2. **Add the missing inverse.** A one-way operation has no roundtrip. Sometimes the inverse is worth having in production, sometimes only in tests; say which. A serializer nobody can read back is usually a latent bug.
3. **A structured value plus a renderer.** Building text by joining strings leaves nothing to assert but a substring. Split the value from its rendering and add a parser: now render and parse are a roundtrip, and escaping bugs show up under generated values that no hand-written example reaches.
4. **Return a value instead of changing in place.** After an in-place change the input is gone, so there is nothing to compare. A copy-and-return wrapper unlocks "is sorted", "is a permutation", idempotence and length preservation.
5. **Inject the dependency.** A function that reads a global, a module constant or an environment variable can only be tested at whatever those are. Pass the bound as a parameter and a generator can drive it to 0, 1 and the maximum, where validators break.

When not to suggest this:

- The property you would unlock is only "no crash". It is a bad trade to restructure production code for the weakest property. Say the code is a poor candidate and stop.
- The module needs wholesale restructuring. Say that once. Twenty reasonable suggestions on one file read as a rewrite request.
- The rearrangement breaks a public API. Flag it as breaking and offer the compatible version.
- Existing tests cover the code. Run them after any rearrangement and say you did. Unlocking one property test while breaking two example tests is not progress.
