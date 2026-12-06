---
name: design-system-of-code
description: Read before you split code into modules, move a boundary, design an interface or an HTTP API, name domain concepts, or change a schema or contract that other code already uses. Covers deep modules, seams, domain language, API contracts, idempotency and safe change over time.
---

# Design the system of code

How to decide what the parts of a program are, where one part ends, what the parts say to each other, and how to change them later without breaking the people and code that depend on them.

## When to read this

- You are about to add a module, split one, merge several, or move a seam.
- You are designing a function signature, a package surface, an HTTP or RPC API, an event, or a table that other code reads.
- A change keeps touching many files, or a concept has two names in the code.
- You are asked to "clean up the architecture" or to find what to refactor.
- You must rename, remove or retype something that has consumers.

## The words used here

Use these terms exactly. A shared vocabulary is what makes a design review short. The full glossary, with the reasons for the choices, is in `references/deep-modules.md`.

| Term | Meaning |
|---|---|
| Module | Anything with an interface and an implementation: a function, a type, a package, a service. Scale does not matter. |
| Interface | Everything a caller must know: the types, and also the invariants, ordering rules, error modes, configuration and cost. |
| Depth | How much behaviour a caller gets per unit of interface they must learn. Deep: much behind little. Shallow: the interface is nearly as complex as the body. |
| Seam | A place where behaviour can change without editing in that place. The interface of a module lives at a seam. |
| Adapter | A concrete thing that fills a seam (a real database client, an in-memory fake). |
| Leverage | What callers get from depth. |
| Locality | What maintainers get from depth: change, bugs and knowledge sit in one place. |

Say "seam" or "interface" for the inside of one program. Say "API" or "contract" for a surface that other teams, services or the public consume. Avoid "boundary" alone: it also means a bounded context in domain-driven design.

## Method

### 1. Fix the language first

Before drawing modules, check that the domain words are settled.

1. Look for a glossary file (`GLOSSARY.md` or similar) and for decision records. Read the parts that touch your area.
2. List the nouns the task uses. For each, check that the code uses the same word and means the same thing.
3. Where one word means two things ("account" as customer and as login), or two words mean one thing, stop and settle it with the person. When it is settled, say the entry in your reply (the term and its meaning). Write it into the glossary file only when the person says yes or has asked you to keep the docs up to date, because the glossary is the team's file, not yours.
4. Stress the model with two or three concrete cases that probe edges (partial cancellation, a refund after close, two owners). If the code and the person disagree, say so with the case as the example.

Details and the file format: `references/domain-model.md`.

### 2. Find where the friction is

Do this when asked to improve a design with no named target. If the person named a module or a pain point, start there and skip the search.

1. Read the recent history (`git log --oneline`, by path) to find hot spots: files that keep changing together. Deepening pays off where change is frequent.
2. Walk the hot spots and note friction: understanding one idea needs six small files; an interface as long as its body; a pure helper extracted "for tests" while the bugs sit in how it is called; modules that leak across their seam; code that is hard to test through its public surface.
3. Apply the deletion test to anything that looks shallow. Imagine deleting it. If the complexity vanishes, it was a pass-through. If the complexity reappears in many callers, it earns its keep.
4. Rank the candidates and present them as text: files, problem, proposed change, benefit in terms of leverage and locality, and a strength (strong, worth exploring, speculative). Do not draft new interfaces yet. Ask which candidate to explore.

Reading and listing change nothing. Do not edit, and do not open windows or fetch anything, while you survey. The report format is in `references/find-deepening-candidates.md`.

### 3. Shape the module

1. State the interface in a few sentences a stranger could follow: what goes in, what comes out, what can fail, what must be true before and after. If that takes a page, the module is shallow or does two jobs.
2. Push complexity behind the interface. Reduce the number of entry points, simplify the parameters, hide the ordering rules.
3. Accept dependencies, do not create them inside. Return results, do not mutate the caller's data as a side effect. Both make the module testable at its interface.
4. Keep tests at the interface. If a test must reach past it, the module is the wrong shape, or an internal seam leaked.

### 4. Decide where the seam goes

Classify each dependency of the cluster you are shaping:

| Kind | Example | How to handle it |
|---|---|---|
| In-process | Pure computation, in-memory state | Merge into the deep module. No adapter. |
| Local stand-in exists | A database with a local test instance, an in-memory file system | Test with the stand-in. The seam stays internal. |
| Remote but owned | Your own service across the network | Define a port at the seam. One adapter for the real transport, one in-memory for tests. |
| True external | A third-party service | Inject it as a port. Tests use a fake or a recorded adapter. |

One adapter means a seam you only imagine. Two adapters (real and test, for example) make it real. Do not add a port without a second adapter you can name. Do not expose an internal seam through the public interface only because a test uses it.

When you deepen, replace tests, do not stack them: list the old unit tests of the shallow pieces as candidates for retirement once tests exist at the new interface. Fill in the retirement card first (`test-code`, `references/auditing-tests.md`). An explicit request that names those tests is the yes to delete them, and you say in one line what you are about to delete. A general "clean up the old tests" is wider than named: list the tests and ask. Never delete those tests as a side effect of this change, because a deletion hidden in a design change escapes review. Tests of a piece that the change itself removes are different: they go with it in the same change and are named in its description (`test-code`, step 2, "Remove what the change replaces"). Tests that must change whenever the body changes are testing past the interface.

Details and the dependency categories in full: `references/deep-modules.md`.

### 5. Design it twice

The first interface you think of is rarely the best. For a module that matters, produce at least three designs under different constraints (smallest possible surface; most flexible; best for the most common caller; ports and adapters for the remote parts), then compare them by depth, locality and seam placement and give a recommendation with a reason. Where the environment offers fresh-context helpers, give each design to a separate helper so they do not copy each other. Otherwise do them one after another and write down why each differs. The procedure is in `references/design-it-twice.md`.

### 6. Write the contract

When the interface is an API that others call (HTTP, RPC, a library, an event), these rules decide most outcomes:

1. Define the contract before the code. The types and a sentence per operation are the spec.
2. One error shape and one error strategy everywhere. A stable machine-readable code, a human message, optional details. Do not leak internals in a server error, because clients start to depend on them and attackers learn from them.
3. Validate at the edges where outside data enters, and treat responses from third parties as untrusted. Do not re-validate between your own functions.
4. Every observable behaviour will be depended on by someone (Hyrum's law): error text, ordering, timing, extra fields. Expose only what you mean to keep.
5. For a surface other teams, services or the public consume at their own pace: add, do not change. New fields are optional. Do not retype or remove a field in place, because a consumer you cannot see breaks. For an interface only your own team uses and can change in one commit, change the interface and every caller together instead (step 7).
6. One naming style, the one the surface already uses. Do not mix.
7. List endpoints are paginated from day one. Updates are partial. State-changing operations either honour an idempotency key or are documented as unsafe to retry.

The idempotency section is where money is lost, so read it in full before you build a payment, an order, a message send or any effect that must not run twice: `references/api-design.md`.

### 7. Change it without breaking its users

Stored data, and any interface that other teams, services or deployments consume at their own pace, is changed in steps where old and new code are both valid at every step.

The exception is code that only your own team consumes and can change in one commit (a function inside one repository, a private package). There, do not keep a compatibility layer: change the interface and all its callers in one change and let the compiler or the tests find the misses, because a layer nobody removes is its own cost. If you are not sure who the consumers are, count them first (search the repository, ask the person); until you know, treat it as published.

1. Expand: add the new shape next to the old one. Nothing breaks.
2. Migrate: move writers (write both), backfill old data in batches, check parity, move readers.
3. Contract: after nothing reads the old shape, remove it in a later, separate release.

Rules: additive first, destructive last and alone; every step can be rolled back by rolling the code back; every migration has a tested way back on a copy of real data; do not ship a schema change and the code that needs it in one deploy, because old and new code run side by side during a rollout. If you must break an interface that consumers cannot move at once, run old and new side by side for a bounded window with a named owner and an end date, count remaining users by measurement, then remove the old one. Full procedure and gates: `references/safe-change-over-time.md`. Postgres lock details and SQL: the `use-postgres` skill.

### 8. Make it observable

Code you cannot observe is code you cannot operate. Write the two to four questions on-call will ask about the feature, add the smallest set of logs, metrics and traces that answer them, keep secrets out of logs (logs are stored and read by many people), and send nothing off the machine until the person has decided where telemetry goes. See `references/observability.md`.

### 9. Record what was decided

- Glossary: when a term is decided, offer the entry at once (term and meaning) and write it to the file once the person agrees. A glossary holds meanings, not implementation.
- Decision record: write one only when all three hold: hard to reverse, surprising without context, and the result of a real trade-off. Otherwise skip it.
- When the person rejects a candidate for a lasting reason, offer to record it so the next review does not suggest it again. Skip ephemeral reasons ("not now").

Formats: `references/domain-model.md`. The `write-docs` skill owns the general rules for decision records.

## Worked example: five small pieces, six callers

Situation: sending a notification takes six calls in the same order in six handlers: load template, resolve recipient, pick channel, check rate limit, call the transport, record result. Each step is its own module with its own tests. Bugs keep appearing in the order of the calls.

- Deletion test on "resolve recipient": delete it and the logic reappears in six handlers. It earns its keep, but it is not a module callers should have to call.
- Friction: the interface of the cluster is the sum of five interfaces plus an ordering rule that lives only in the handlers. Locality is poor.
- Candidate: one module, `Notifier`, with one entry point `send(event) -> result`. The result says delivered, skipped (rate limited, recipient opted out) or failed (retryable or not). Template loading, recipient lookup, channel choice and rate limiting move behind it.
- Seam: the transport is a remote service you own. Define a `Transport` port. Two adapters: the real client and an in-memory one that records messages. That is two, so the seam is real.
- Tests: write them at `send`, asserting on the recorded messages and the result. List the five unit-test files for the old pieces as retirement candidates once these pass.
- Result: six handlers each make one call. The ordering rule has one home. A change to the rate-limit rule touches one file.

Counter-case: a `slugify(text)` helper used in three places. It is shallow, but its interface is tiny and its job is pure. Leave it alone. Depth matters where complexity hides, not everywhere.

## Checks before you say done

- [ ] Each module's interface can be said in a few sentences, including errors and ordering.
- [ ] The deletion test was applied to every module you added or kept in doubt.
- [ ] No seam exists without two adapters, or a named reason a second one will come.
- [ ] Tests sit at the interface; no test reaches into the body.
- [ ] Domain words in code, tests, docs and messages match the glossary; new terms are offered for the glossary (written once the person agreed).
- [ ] Every change to a contract that others consume is additive, or runs through expand, migrate, contract with owners and dates. The one exception is an interface only your own team uses, changed with all its callers in one commit.
- [ ] Each error comes in the one shared shape; no internal detail leaks.
- [ ] Outside input and third-party responses are validated at the edge.
- [ ] Every state-changing operation honours an idempotency key or says it is unsafe to retry.
- [ ] Logs, metrics and traces answer the written on-call questions, and none carry secrets.
- [ ] You changed nothing you were not asked to change, and you named what you left alone.

## What this skill does not cover

| Need | Skill |
|---|---|
| SQL, indexes, locks and migration mechanics inside Postgres | `use-postgres` |
| Writing decision records, READMEs and docs in general | `write-docs` |
| Reviewing a change someone else wrote | `review-code` |
| Trying a state model or a data shape in a throwaway prototype before it goes into the code | `plan-product` (its `references/prototype-to-answer-a-question.md`) |
| Test design and mutation testing | `test-code` |
| Security checks on inputs, secrets and dependencies | `secure-code`, `audit-security` |
| Language specifics (Go, Swift, web UI) | `write-go`, `write-swift`, `write-web` |
| Releases, pipelines and incident response | `ship-releases`, `run-servers` |

## Reference files

| File | Read it when |
|---|---|
| `references/deep-modules.md` | You need the full vocabulary, the dependency categories, seam rules or the testing approach |
| `references/find-deepening-candidates.md` | You are asked to find what to improve and must report candidates |
| `references/design-it-twice.md` | You are choosing the interface of an important module |
| `references/domain-model.md` | Words are fuzzy, or you write a glossary or a decision record |
| `references/api-design.md` | You design an HTTP, RPC, library or event interface, or a retried effect |
| `references/safe-change-over-time.md` | You rename, retype, remove or migrate something with consumers |
| `references/observability.md` | You add logging, metrics, tracing or alerts |
