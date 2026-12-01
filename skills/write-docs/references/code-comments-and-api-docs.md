# Code comments, API documentation and doc comments

Adapted from miqdadbadjuber/anti-slop (MIT); changed by us. That covers sections 1 to 3; other parts are adapted from addyosmani/agent-skills (MIT). What was taken and what changed: `../SOURCES.md`.

Read this when you add or review comments, document a public function or interface, or document an HTTP API. A comment is a note to the next maintainer. It earns its place when it says something the code cannot: the reason, the constraint, the trap.

## 1. What a comment is for

A comment carries what a reader cannot get from the code and the names: the reason behind a choice, a limit that is not visible, a danger.

```python
# Weak: says again what the line says.
# Add one to retries.
retries += 1

# Useful: gives the reason, which no line of code can.
# The upstream service answers 503 for about two seconds while it reloads its
# config, so the first retry waits that long. Shorter waits just fail again.
time.sleep(RELOAD_GRACE_SECONDS)
```

Worth a comment:

- the reason for a rule that looks arbitrary (a business rule, a legal limit, a contract with another system);
- a choice that has a better-looking alternative that was tried and failed, with a pointer to the decision record for the long story ("see 0007");
- a hazard: what breaks, and how it shows, if someone changes this line;
- who may call this, from which thread, holding which lock, and who owns the memory afterwards;
- a workaround: what it works around, and the condition under which it can be removed;
- a format or protocol detail copied from an outside specification;
- an assumption the code relies on that nothing checks;
- a speed or memory trade made on purpose;
- a security or licence note that must stay with this code.

```python
# The payment provider may deliver the same webhook more than once, for days
# after the first attempt. Ignore an event whose id is already stored.
```

## 2. What to leave out

A comment that fails the test in section 1 is noise, and noise hides the notes that matter. Cut these:

| Kind | Looks like | Do this instead |
|---|---|---|
| Echo | the comment repeats the next line, the type or the function name | Delete it |
| Narrated flow | numbered or "first, then, finally" notes down a function | Delete them; if the flow is hard to follow, split the function and name the parts |
| Heading with no content | "main logic", "helpers", "error handling", "important" | Delete it, or say the one fact that makes it important |
| Wish | "could be better", "needs more checks" | Delete it, or write the task: what, where, why |
| Decoration | rows of `=` or `-`, capitalised banners, box drawing, emoji | One plain line, or nothing |
| Closing marker | a note after a brace saying which block just ended | Delete it; shorten the block if it is too long to see its start |
| Dead code | code in comment form | Delete it; version control has it |
| Blanket commenting | a note on every line | One note per logical block, and no note where the block is clear |

A task note is acceptable when it names the task and gives enough context for someone else to do it. If you can do the task now, do it instead of leaving a note.

## 3. Writing the comment

- **Brief.** One line. Two lines when the second adds a different fact. A long block that wraps history, issue numbers and arguments around one constraint hides the constraint. Keep the constraint and the reason; leave the ticket number, the release history and the chain of reasoning to the commit message or the decision record.
- **Spoken, not formal.** Write as one developer leaves a note for another: `# Reject empty names before the lookup.` rather than "This routine is tasked with verifying that the supplied name is non-empty prior to lookup."
- **Current.** Change or delete a comment in the same commit as the code it describes. A comment that is wrong is worse than a missing one.
- **Plain.** No emoji, no capitals for emphasis.
- **Length is not worth.** A note can be true and useful and still be three lines too long; shorten it, and keep the fact.

When the task is only to tidy comments, change only comments: leave code, names, imports, spacing and formatting alone, and if you are unsure whether something is a comment worth keeping, keep it. Do not shorten real documentation (rules, limits, side effects, algorithms, API behaviour, security notes) into nothing; shorten its wording and keep its facts.

## 4. Known gotchas, close to the code

Put the warning where the trap is:

```go
// Open must be called before the first Read. A Read on a closed Store returns
// no error and an empty result, because the cache is filled by Open and the
// zero value looks like a valid empty cache. See decision 0003.
func (s *Store) Open(path string) error { /* ... */ }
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

```go
// ParseDuration reads a length of time such as "90s" or "1h30m".
//
// The unit is required: "90" is an error. A negative value is accepted and
// returned as is, so callers that need a positive duration must check it.
// It returns ErrSyntax for text it cannot read and ErrRange when the value
// does not fit in 64 bits of nanoseconds.
//
//	d, err := ParseDuration("1h30m") // 90 minutes
```

Do not restate what the signature already says (a parameter documented as "the name" when it is called `name`). If the name and type say it, leave it out and spend the words on rules, limits and edge cases.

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
- [ ] None of the kinds in section 2: no echo, no narrated flow, no heading with no content, no wish, no decoration, no closing marker, no dead code.
- [ ] Comments are short and in plain sentence case; nothing is stale.
- [ ] Gotchas sit next to the code they warn about.
- [ ] Public interfaces document purpose, parameters where needed, results, errors, side effects and a working example.
- [ ] Each documented behaviour was checked against the code; examples were run.
- [ ] A comment-only change touches only comments.
