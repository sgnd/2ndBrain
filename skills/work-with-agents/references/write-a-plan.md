# Write an implementation plan

Read this when you have a spec or requirements for work with several steps and must write the plan before anyone touches code. The plan is for an engineer or an agent who has not seen the code or the spec. To run a finished plan, read `run-a-plan.md`.

Adapted from obra/superpowers `writing-plans` (MIT). See `SOURCES.md`.

## 1. What a plan is

A plan is the set of decisions the reader cannot make alone: which files, which names and signatures, which values from the spec, which tests prove each task. Assume the reader writes good code in the project's language once they know the exact interface and the test, and that they make a reasonable choice wherever the plan leaves one open.

Keep the steps small, avoid repeating yourself, build only what the spec needs, and write the test first.

A plan that is longer than the code it describes has written the code instead. A plan full of lines that decide nothing ("handle edge cases", "add appropriate validation", "write tests for the above", "TBD") is the opposite failure. A self-review catches both.

## 2. Check the scope

If the spec covers several independent subsystems, suggest splitting it into one plan per subsystem. Each plan should produce working, testable software on its own.

## 3. Map the files first

Before you define tasks, list the files to create or change and what each is responsible for. This is where the split into parts is decided.

- Design units with clear boundaries and clear interfaces. Each file has one responsibility.
- People and agents reason best about code they can hold in mind at once, and edits are more reliable in focused files. Prefer small, focused files to large ones that do too much.
- Files that change together live together. Split by responsibility, not by layer.
- In an existing code base, follow its patterns. If it uses large files, do not restructure them on your own. If a file you must change has grown unwieldy, a split can be part of the plan.

## 4. Size the tasks

A task is the smallest unit that carries its own test cycle and is worth a separate review. Fold setup, configuration, scaffolding and documentation into the task whose result needs them. Split only where a reviewer could sensibly reject one task and approve its neighbor. Each task ends in something that can be tested alone.

## 5. Size the steps

A step is one action with a checkable result:

- write the failing test
- run it and see it fail
- write the smallest code that makes it pass
- run the tests and see them pass
- save the work (commit, only if the person asked for it or the person's rules say so)

A step is done when the reader can write exactly one reasonable thing from it. It must be unambiguous. It does not need to be complete. Each kind of step carries what makes it unambiguous and nothing more:

- **Test step**: the test's name and its assertions as code, with the spec's exact values.
- **Code step**: the exact signature (name, parameters, return type), the file it lives in, and the values the spec fixes. The reader writes the body. A body appears only when the signature and the tests do not determine it, or for exact copy the spec fixes.
- **Verification step**: the command to run and the output that means pass.
- **Reference to another task**: that task's interface block says what to use. Do not repeat its code.

## 6. The plan header

Start every plan with:

```
# <Feature> implementation plan

Goal: <one sentence>
Approach: <two or three sentences>
Tools: <the key technologies and libraries>
Spec: <path to the spec this plan argues from. Executors read both>

## Global constraints
<The spec's project-wide requirements, one line each, with exact values copied
from the spec: version floors, dependency limits, naming and copy rules,
platform needs. Every task includes these.>

## Review focus
<The five input types or failure modes the spec implies, that no task's tests
exercise, and that are most likely to hurt someone using the software. One line
each: the input or condition and what a reasonable person expects. Most likely
first. For each line, add the test that pins it to the task that owns the code.>
```

The spec says what the software must do. It does not list everything the software will meet. Silence in the spec is not permission for an input to break the program.

## 7. A task

```
### Task N: <component>

Files:
- Create: <exact path>
- Change: <exact path>
- Test: <exact path>

Interfaces:
- Consumes: <what this task uses from earlier tasks, with exact signatures>
- Produces: <what later tasks rely on: exact names, parameter and return types>

- [ ] Step 1: write the failing test
      <the test code>
- [ ] Step 2: run it and see it fail
      Run: <command>   Expected: FAIL with "<message>"
- [ ] Step 3: implement <signature> in <path>
      <one line on approach if the choice is open>
- [ ] Step 4: run it and see it pass
      Run: <command>   Expected: PASS
- [ ] Step 5: save the work (only if allowed)
```

A worker sees only its own task. The interfaces block is how it learns the names and types the neighboring tasks use.

## 8. Self-review

After writing the whole plan, read the spec again with fresh eyes. Do this yourself. It is a checklist, not a dispatch.

1. **Spec coverage.** For each requirement, point to a task that implements it. List the gaps and add tasks.
2. **Step scan.** Every step lets the reader write exactly one reasonable thing, and carries no more than that. A line that decides nothing is a gap. A body the signature and tests already determine is a transcript. Fix both.
3. **Type consistency.** Names, signatures and properties in later tasks match those defined in earlier ones. A function called `clearLayers()` in task 3 and `clearFullLayers()` in task 7 is a bug.
4. **Review focus.** For each input or failure mode the spec implies, a task's tests exercise it. The five most likely to hurt go in the review focus, and each gets its test.
5. **Proportion.** Compare the plan's length with the spec's. A plan several times longer than its spec is a transcript. If code blocks are most of the document, replace bodies with signatures, test names and assertions, and check that each step is still unambiguous.

Fix problems inline. No second review is needed.

## 9. Handoff

After saving and self-reviewing, give the plan to the person and ask them to review it. Wait for their confirmation that it says what they want before you start the work; this is one of the points where an agent waits (do other useful work meanwhile).

If they have not chosen how to run it, recommend one and say why in one sentence (how much the tasks depend on each other's interfaces, how many there are, what a mistake would cost):

- **One agent per task with a reviewer for each task, then a review of the whole branch.** Most thorough. It costs a fresh context per task and per review.
- **One agent does every task in this session, then one fresh reviewer for the whole branch.** Cheapest and fastest. No independent review until the end.

Then follow `run-a-plan.md`.
