# Code comments, API documentation and doc comments

Read this when you add or review comments, document a public function or interface, or document an HTTP API. A comment is a note to the next maintainer. It earns its place when it says something the code cannot: the reason, the constraint, the trap.

## 1. When to comment

Comment the **why**, not the what.

```go
// Bad: restates the code.
// Increment the counter by one.
counter++

// Good: explains an intent that is not visible.
// The window opens on the first request after the previous one expired, not on a
// clock schedule. Known gap: a client can spend the full limit just before a reset
// and again just after.
if now.Sub(windowStart) > windowSize {
	counter = 0
	windowStart = now
}
```

Comments that earn their place explain:

- business rules and the intent behind them;
- architectural decisions (point to the decision record for the long form: "see 0007");
- security considerations;
- performance trade-offs;
- concurrency behaviour (what is guarded by which lock, what may be called from which goroutine or thread);
- protocol details and external contracts;
- workarounds (what is being worked around, and when it can go);
- edge cases and assumptions;
- legal and licence notices.

```go
// Stripe may retry webhook deliveries for up to three days.
// Ignore duplicate events using the event ID.
```

## 2. When not to comment

- Code that explains itself: `func total(items []Item) int` needs no "calculates the total".
- A comment that repeats the next line, the declaration or the signature.
- Step narration (`// Step 1: validate`, `// Step 2: process`, `// Finally, return`). If the flow is hard to follow, restructure the code.
- Empty labels (`// Main logic`, `// Helper function`, `// Error handling`, `// Note: this is important`). A label names a category, not a fact.
- Vague TODOs (`// TODO: improve this`, `// add more validation`). A TODO names a specific task with enough context to act on, or it goes.
- Decorative banners (`// ======== ROUTES ========`), all-caps shouting, box drawing, emoji.
- End markers (`} // end if`, `# end of function`).
- Commented-out code. Delete it; version control has it.
- A comment on every line. When everything is commented nothing stands out. One short comment per logical block, and none where the block needs none.

Do not leave a TODO for something you could just do now.

## 3. How a comment should read

- **Short.** One line; two when the second carries a new fact. A paragraph that stacks reasons, history and issue numbers around one fact buries the fact. Keep the constraint (the platform trap, the silent failure, the protocol rule); drop the issue number, the version history and the reasoning chain.
- **Natural.** Sentence case, a developer's voice, not a formal report: `// Validate credentials before issuing a token.`, not "This function is responsible for validating whether...".
- **True.** Update or delete a comment when the code changes. A stale comment is worse than none.
- **Plain.** No emoji, no capitals for emphasis.
- A comment that is correct but long is still too long. Value is not length.

When your task is to clean up comments, change only comments. Never touch executable code, identifiers, imports, formatting or whitespace. If in doubt, leave it. Keep real documentation (business rules, edge cases, assumptions, algorithms, limits, side effects, API behaviour, security notes) even when it looks verbose; shorten it, do not strip it.

## 4. Known gotchas, close to the code

Put the warning where the trap is:

```ts
/**
 * Call before the first render. After hydration it causes a flash of unstyled
 * content, because the theme context is not available during server rendering.
 * See decision 0003 for the reasoning.
 */
export function initializeTheme(theme: Theme): void { /* ... */ }
```

A gotcha comment states the condition, the symptom, and the reason. Add a link to the decision record if one exists.

## 5. Documenting a public interface

Use the language's own doc-comment convention (Go doc comments, Swift documentation comments, JSDoc/TSDoc, Python docstrings, Rust `///`), because tools read them. State:

- what it does, in one sentence that starts with the name or a verb;
- each parameter's meaning and units, and valid ranges, only where the type does not say it;
- what it returns, and what the caller must do with it;
- errors it can return or throw, and when;
- side effects, blocking behaviour, thread safety, ownership of passed values;
- an example that works.

```ts
/**
 * Creates a task.
 *
 * @param input Task data; `title` is required, 1 to 200 characters.
 * @returns The created task with its server-generated id and timestamps.
 * @throws ValidationError if the title is empty or too long.
 * @throws AuthenticationError if the user is not signed in.
 *
 * @example
 * const task = await createTask({ title: "Buy groceries" });
 */
```

Do not repeat the signature in prose (`@param price The price.`). If the name and type already say it, leave it out and spend the words on rules and edge cases.

Check each documented behaviour against the code. Run the example.

## 6. Documenting an HTTP API

- Keep one machine-readable description (an OpenAPI file or the framework's generated equivalent) as the source of truth, and generate human pages from it where you can.
- For each operation: purpose, authentication needed, parameters with types and limits, the request body, every response code with its body, and the error shape (one shape for all errors, with a stable machine-readable code and a human message).
- Show a complete example request and response with fake data.
- State idempotency: which operations are safe to retry, and how to send an idempotency key. State pagination, rate limits and versioning rules.
- Document the behaviour users rely on even if it is accidental (ordering, field presence). Anything observable will be relied on.
- Mark deprecations with the date, the replacement and the removal version.
- Keep a changelog of the API (`ship-releases`).

```yaml
paths:
  /api/tasks:
    post:
      summary: Create a task
      requestBody:
        required: true
        content:
          application/json:
            schema: { $ref: '#/components/schemas/CreateTaskInput' }
      responses:
        '201': { description: Task created }
        '422': { description: Validation error }
```

## 7. Checks

- [ ] Each comment says something the code does not (a reason, a constraint, a trap).
- [ ] No banner, no step narration, no empty label, no vague TODO, no emoji, no commented-out code.
- [ ] Comments are short and in plain sentence case; nothing is stale.
- [ ] Gotchas sit next to the code they warn about.
- [ ] Public interfaces document purpose, parameters where needed, results, errors, side effects and a working example.
- [ ] Each documented behaviour was checked against the code; examples were run.
- [ ] A comment-only change touches only comments.
