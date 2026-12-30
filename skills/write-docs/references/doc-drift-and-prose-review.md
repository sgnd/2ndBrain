# Keeping documents true: drift checks and prose review

Read this when a document may be out of date, when you are asked "which of these docs are still accurate?", when you edit text without changing what it says, or when you set up a way for docs to stop going silently stale.

## 1. Documentation drift

A document that was true when written still reads as authoritative after the code moves on. A confident tone is not evidence. When a document may be stale, decide from version control and from the code, not from how sure it sounds.

### 1.1 Which changed last: the doc or the code?

For one document and the code it describes, compare the last commit that touched each:

```bash
code=$(git log -1 --format=%H -- src/rate-limiter.go)
doc=$(git log -1 --format=%H -- docs/rate-limiter.md)
shallow=$(git rev-parse --git-path shallow)
if   [ -z "$code" ] || [ -z "$doc" ]; then echo "cannot tell: no commit touches one of the paths"
elif [ -f "$shallow" ] && grep -qx -e "$code" -e "$doc" "$shallow"; then
  echo "cannot tell: shallow boundary commit, older history was not fetched"
elif [ "$code" = "$doc" ]; then echo "current: changed together"
elif git merge-base --is-ancestor "$doc" "$code"; then echo "stale: the code changed after the doc"
elif git merge-base --is-ancestor "$code" "$doc"; then echo "current: the doc changed after the code"
else echo "cannot tell"; fi
```

(Read-only, safe to run.) Things to remember:

- Unordered history (divergent branches, a rebase, a pair cut apart by a shallow boundary) means **cannot tell**. Say that. Never report "cannot tell" as "current".
- A shallow clone fails at its boundary. Git treats the oldest fetched commit as a root, so every path last changed below the cut resolves to that commit, two such paths compare equal, and a plain check reports "changed together" for files that never moved together. With `--depth 1` the boundary is the tip, so every path resolves to it. When both commits are newer than the boundary, nothing the check reads was cut off and the normal answer stands. CI checkouts are shallow by default: when the answer matters there, ask for the full history (`git fetch --unshallow`) before answering.
- Two empty answers (a renamed path, a typo, an untracked file) are no evidence of a shared change.
- "The doc changed after the code" is a weak signal that it was updated; it does not prove it is right. Spot-check the claims.
- A document may describe many files. List the files it depends on and check each, or the command whose output it describes.
- A document that depends on a version or a date is stale when those change.

### 1.2 Check the content, too

Pick the claims a reader would act on and test them:

- Run each command shown only when it is read-only; for a build, a test or a `--help` of your own repository in a throwaway copy, follow "Check every fact" in the method of `SKILL.md`. A command that changes state (deploy, restart, migrate, delete, send, anything that writes outside a throwaway copy) is read and reasoned about, or run only when the person asked for that command to be run (say in one line what it changes first); otherwise list it as "not run". Compare the output of the ones you ran with what the text says.
- Find the target of each link into the project and each referenced path. Do not open links to the web on your own: ask the person first, naming the addresses (only the addresses leave the machine). Until they say yes, list those links as "cannot tell: link not checked".
- Compare each named function, flag, field, option and default with the code.
- Check each number and version.
- Check each statement of the form "X always does Y" against the code that does it.

Make a short list: **current** (checked, with how), **stale** (what differs), **cannot tell** (why). The list is the deliverable; do not fix everything silently.

### 1.3 Changing a document that has a change log

If the document keeps a log of changes or decisions, add a dated entry that says what changed and why. Never rewrite or collapse earlier entries. Git keeps the old text, but the log holds the reasons.

### 1.4 Stopping the next drift

- Put the document next to the code it describes, so a change to one prompts a look at the other.
- Name, at the top, the files or commands it depends on, so a later reader can check.
- Prefer generated documentation (a command's `--help`, an API description generated from code, a schema diagram generated from the schema) to hand-copied text.
- Add a check that fails when the document and its source disagree (a test that runs the README's commands, a CI step that compares the version in the docs with the tag, a link checker). Add it when the person asks for it; otherwise propose it.
- Date or version-stamp content that ages quickly.

## 2. Prose review: edit without changing the meaning

After the technical content is right, review the prose for the people who will use it. Clearer wording must not change the decision, the numbers or the limits.

1. **Mark what must survive the edit**: names, numbers and units, commands, paths, links, conditions, trade-offs and uncertainty. Check them against the code and the decision context. Flag anything you cannot substantiate.
2. **Replace** stock introductions, promotional adjectives and repeated summaries with the concrete information the reader needs. Do not swap an unsupported claim for an invented example or a stronger guarantee. Keep necessary technical repetition and the project's established terms.
3. **Compare** the edited text with the original and its sources. Restore any qualifier or caveat that was lost. Check that command and code examples still work as written. Explain any unresolved factual question instead of polishing it away.

What to look for, in order of cost to the reader:

| Problem | Fix |
|---|---|
| A fact that is no longer true | Correct it, or mark it stale |
| A claim with no source | Add the source or cut the claim |
| A paragraph before the point | Move the point first |
| Long sentences with several ideas | One idea per sentence |
| Same thing under two names | Pick one and use it everywhere |
| Repeated summary at the end | Cut |
| Hedge on a known fact; confidence on an unknown one | Match the words to what is known |

`tone-for-docs.md` lists the patterns that make text read as generated and the patterns to keep.

## 3. When you cannot fix it

Say so. "I could not check the rate-limit default; the code reads it from an environment variable that is not set in this repository" is a better outcome than a confident guess. List what you checked, what you could not, and what you need from the person.

## 4. Checks

- [ ] For each document judged current, I can say what I compared (a commit order, a command, a code path).
- [ ] "Cannot tell" is reported as such.
- [ ] Earlier log entries were left alone; new ones are dated and give the reason.
- [ ] Prose edits kept every name, number, unit, command, path, condition and qualifier.
- [ ] Examples still run as written.
- [ ] Open factual questions are stated, not smoothed over.
