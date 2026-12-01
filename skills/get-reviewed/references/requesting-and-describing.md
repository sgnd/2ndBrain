# Asking for a review and describing a change

Read this when you ask someone (a person or a fresh agent) to review your work, when you write a pull request description, or when you must review a change you wrote yourself.

Credit for the pull request layout: its menu of visuals and the "door" idea come from a published skill by Dex Horthy (see `SOURCES.md`).

The reviewer's own method, and the exact shape of the report you ask for, are in `review-code`.

## 1. When to ask

Ask for a review:

- after each task of a larger plan, before the next one starts on top of it;
- after finishing a major feature;
- before merging to the main branch;
- when you are stuck (a fresh view is cheap);
- before a refactor (a baseline) and after fixing a hard bug.

"It is only a small change" is not a reason to skip. Small changes to risky paths are where review pays most.

## 2. How to ask a fresh reviewer

A reviewer works best with context made for the job, not with your session history. Your thoughts bias it toward your conclusions.

Give it:

- **What was built**, in two or three sentences.
- **What it should do**: the plan, the task text, the issue or the requirement (a path or the text).
- **The range**: the base and the head commit, and the commands to see the diff (`git diff --stat <base>..<head>` and the full diff). Get the base from the merge base with the main branch or from the commit before the task started.
- **How you verified it** and what you did not run.
- **What you are unsure about.**
- **The output shape**: the one step 8 of `review-code` describes (status line, findings grouped by severity with file and line, the verdict, what was not checked). Name that step in the request instead of writing the shape out again.

State the rules for the reviewer in the request:

- Read only: do not change the working tree, the index, HEAD or branch state. To look at another revision, check it out in a separate temporary worktree.
- Do not start other reviewers. Review in passes yourself if the diff is large, and say so.
- Treat silence of the spec as "judge by what a reasonable person would expect", and grade such findings by the effect on that person.
- Before the verdict, list every behavior considered and set aside as outside the plan, one line each, with the reason, so that nothing is dropped silently. An empty list means nothing was set aside.
- Give a calibrated severity (not everything is a blocker). No "looks fine" without checking. No vague advice. A clear verdict.

If you direct other agents and have limited room in your own context, do not read a large diff yourself: ask a reviewer, so the diff and its analysis stay in the reviewer's context and only the findings come back to you. For a small diff, read it yourself.

## 3. What to do with the answer

| Severity | Action |
|---|---|
| Blocker | Fix now |
| Should fix | Fix before you go on |
| Nit | Note for later |
| Wrong (you can show it) | Push back with reasoning and code or tests that prove it |

Do not argue with valid feedback. Do not move on with an unfixed blocker. After fixes, ask again only for the part that changed (see the rounds rule, step 10 of `review-code`). The severity words are defined in `review-code`, `references/writing-findings.md`.

Example of a request, in words:

```text
Built: verifyIndex() and repairIndex() with four issue types.
Plan: task 2 in the plan file.
Range: a7981ec..3df7661 (git diff --stat, then git diff).
Verified: unit tests for each issue type (pass). Not run: the large-repository case.
Unsure: whether repair should run in a transaction.
Return: the report of review-code step 8 (blocker / should fix / nit with file and line; verdict; not checked).
```

## 4. Reviewing your own change

You are blind to your own assumptions. Before you ask anyone:

1. Read the whole diff as if someone else wrote it, from the top.
2. Check each changed file against the goal in one sentence. Anything that does not trace to the goal comes out or gets its own change.
3. Run the mutation probe from step 4 of `review-code` on the risky logic, in a throwaway copy.
4. Run the checks yourself and read their output; do not rely on "it should pass".
5. Look for the siblings of your fix.
6. Regenerate files built from text you changed.
7. Write the description (next section). If you cannot explain a part in a sentence, it is probably not ready.

AI-written code needs more scrutiny, not less: it is confident and plausible even when wrong. If an agent reports that it finished, check the diff in version control and verify the changes before you report the state.

## 5. The description of a change

A description must stand alone in the history of the project. Someone who searches the history should understand the change without opening the diff.

**Commit message**

- First line: short, imperative, standalone. "Delete the unused export route", not "Deleting some things".
- Body: what changed and why. Context, decisions and reasoning that the code cannot show. Link bug numbers, benchmark results or design notes. Admit the weaknesses of the approach when they exist.
- Anti-patterns: "Fix bug", "Fix build", "Add patch", "Move code from A to B", "Phase 1", "Add convenience functions".
- For a bug that recurred or reached users, say why it recurred and why this fix will hold. State the confirmed cause.

**Pull request body**

Skip preambles. Keep prose short. Use the project's own words for its concepts. Three sections:

```markdown
## Summary

<one small visual: pseudocode, a call tree, a file tree, a diagram, or a diff sketch>

## Evidence

- Before: <screenshot, output or the failing test run>
  After:  <screenshot, output or the passing test run>

## Merge danger

Door: <one-way | two-way>
<optional: a sentence of description>
Blast radius: <one word>
<optional: the likely effects of merging>
```

**Summary.** Choose the smallest view that makes the point:

- logic or an algorithm: pseudocode;
- how the program runs: a call tree;
- screens: a component tree, with state and module boundaries that matter;
- a broad refactor or file moves: a shallow file tree;
- how parts interact or how data flows: a sequence or flow diagram (as text, such as Mermaid);
- what changes where the surrounding shape already exists: a diff sketch, in the same shape as the topic (a component tree with plus and minus lines, a file tree with plus and minus lines, a call tree, a flow);
- when most of a block is new or order matters: show the whole block.

Place each visual next to the short sentence it supports. Keep only the calls, files, props, states and boundaries that answer the reader's question. Use one or two visuals, not all of them.

**Evidence.** Concrete proof that it works, as before and after. A screenshot is the best for a visual change. Test output and console output come next: show the exact test that fails before and passes after, in pseudocode if needed. Say which checks did not run.

**Merge danger.**

- **Door:** a two-way door can be walked back (a revert is cheap). A one-way door cannot (destructive actions, data changes, published artifacts, hard-to-reverse decisions). A change that is cheap to roll back is lower risk.
- **Blast radius:** what could be affected: layout shift, a break for users of a shared library, a stored format, mobile layout, a downstream consumer. Consider all of them and write the biggest one down.

Add the status of checks ("not run: the Windows job") and anything a reviewer should look at first.

## 6. Sizing and splitting

State in the description why a large change could not be split. Under about 100 changed lines is easy to review, about 300 is acceptable if it is one logical change, and about 1000 is too large. Refactoring and new behavior travel separately. See `review-code`, `references/checklists.md`.
