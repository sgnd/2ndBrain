# Commit messages and pull request text

Read this when you write a commit message, a pull request description, a merge note or a tag message. The diff shows what changed. The message exists for what the diff cannot show: why the change was needed, why this approach, and what is safe to assume. Splitting and ordering commits is in `ship-releases`, `references/commits-and-branches.md`. You write messages for commits the person asked you to make. You push only when the person asked for the push; that request is the yes, after your checks and one line on what you push.

## 1. Follow the repository first

Read the last 30 to 50 subjects (`git log --oneline -50`) and the contributing guide if there is one. Use what the project uses: an area prefix (`parser: handle empty input`), a type prefix (`fix(parser): ...`), or plain sentences. Do not impose Conventional Commits on a repository that does not use it, and do not drop it from one that does. If the project has a rule about attribution lines, follow it.

## 2. Subject

For our own projects, and for any repository with no rule of its own, use the shape in section 2a. In a repository that has its own convention, section 1 wins.

### 2a. The shape we use

`type(scope): what now works, or what changes, for the user or the code`

| Part | Rule | Why |
|---|---|---|
| `type` | One of `feat`, `fix`, `perf`, `docs`, `refactor`, `test`, `build`, `ci`, `chore`, `revert` | The type tells a reader, and the release notes, whether a user can notice the change. Only `feat`, `fix`, `perf` and a breaking change go into the release notes |
| `(scope)` | The area a user or maintainer knows by name, in lowercase: `doctor`, `vault`, `sidebar`. Leave it out only for a change that spans the whole repository | A reader scans down a log for one area. Scopes that are file names or ticket codes cannot be scanned |
| description | Starts with a lowercase verb in the base form (`keep`, `show`, `stop`). Names the effect: what now works, what no longer breaks, what is now possible. No full stop | The effect is what a reviewer and `git blame` need; the mechanism is in the diff |
| `(#123)` | The pull request number, last on the line. A squash merge adds it; do not type it by hand on a commit that is not squashed | A reader reaches the review and the discussion from the log |
| length | 72 characters or fewer including the prefix | Tools cut longer subjects. A subject that needs more is two commits |
| breaking | A `!` before the colon, and a `BREAKING CHANGE:` line in the body that says who must do what | Section 4 |

Never in a subject: a row or ticket id, a branch name, "WIP", "address review", a person's name, emoji.

Before and after (ours, shortened):

| Before | After |
|---|---|
| `doctor: --credential-duplicates lists credential names two records share, --rename gives the newer one a new name` | `feat(doctor): list credential names that two records share and rename the newer one` |
| `cli: komando alone says when its saved data does not open` | `fix(cli): say in one line when the saved data does not open` |
| `Errors reach a person in plain words on every path, with a lint` | `fix(errors): show plain words on every error path`, and the lint as its own `test(errors): ...` commit |

### When a body is needed, and what it holds

A `fix`, a behaviour change, a new dependency or a change of 40 lines or more gets a body. A `docs`, `test`, `chore` or `ci` change of a few lines does not. The body has four short parts: the problem (what the user saw), the cause or the choice, how it was checked (the test that fails without the change, or the command run), and a trailer `Fixes #123` or `Refs #123` for the issue. Section 3 has the detail.


- **Imperative mood.** It completes the sentence "If applied, this commit will ...". "Add retry to the upload client", not "Added" or "Adds".
- **Short.** About 50 characters is the aim; 72 is the point past which many tools cut it off. No full stop. With a type prefix, count the prefix.
- **Specific.** "fix", "update", "address review comments", "misc" give `git bisect` and `git blame` nothing. Name the thing: "Reject two-letter currency codes at the API".
- **Area first when the project does it.** `area: description`.
- **One change.** If the subject needs "and", you probably have two commits.

## 3. Body

Leave a blank line after the subject. Wrap lines at about 72 characters. The body answers, in this order:

1. **The problem.** What is wrong or missing without this change?
2. **Why this is better.** What does the result do, and why this approach?
3. **Alternatives you dropped,** if any, and why.

Also say: what you did not change on purpose; what could surprise a reader (a behaviour change, a migration, a new dependency); how you checked it (a test that now exists, a command you ran). Only claim a check you ran.

A body that lists the files touched repeats the diff. A body that only says "fix bug" says nothing. As a rule of thumb (the default threshold of one commit linter), a body is expected for a change of about 40 lines or more or four files or more; it can be skipped for dependency bumps, formatting, docs, tests, CI and reverts.

Example:

```text
Reject two-letter currency codes at the API

Invoices with a two-letter currency code reached the ledger and failed at
month-end close, because validate() checked only the total. The schema now
rejects them at the boundary, where the caller can still fix the request.

Covered by TestInvoiceCurrencyCode, which fails without this change.

Refs #412
```

Bad examples and why:

| Message | Problem |
|---|---|
| `update auth.ts` | Names the file, not the change or the reason |
| `fixes` | No information |
| `Refactor validation and add phone field` | Two changes in one commit |
| `WIP` | Not for history that goes to review |
| `Fix bug where user could not log in (see Slack)` | The reason lives in a place the reader cannot open |

## 4. Breaking changes and trailers

- If the repository uses Conventional Commits: a breaking change is marked with `!` before the colon (`feat(api)!: remove v1 export`), or a footer line `BREAKING CHANGE: <description>`. The spec itself defines `feat` and `fix`; the other types (`docs`, `refactor`, `test`, `chore`, `build`, `ci`, `perf`, `style`) come from a widely used convention.
- Otherwise, say it in the body in plain words: "Breaking: clients must now send `currency`."
- Trailers (`Refs: #412`, `Co-authored-by: ...`, `Signed-off-by: ...`) go in the last paragraph, one `Key: value` per line.

## 5. Things that do not belong

- Secrets, tokens, private hostnames, customer data.
- Emoji and decoration.
- Promises ("this will fix all timeouts"). State what the change does.
- Apologies, jokes at others' expense, blame.
- References to private chats or tickets the reader cannot reach, as the only reason. Put the reason in the message and the link next to it.

## 6. Pull request text

A pull request description helps a reviewer decide fast and helps the person merging understand the risk. Keep it short and factual:

```markdown
## What and why
Two or three sentences: the problem, the change.

## Included
- <fix or change> (<branch or issue>)
- <fix or change>

## How it was checked
- <command run and result>
- <manual check done, with the build or version>
- Not checked: <what you could not verify>

## Risk
- One-way or two-way: can it be reverted cleanly?
- What it could break, and how we would notice.

## Notes for the reviewer
- Where to start; anything surprising; conflicts resolved and how.
```

Include the smallest useful visual when it helps (a diagram, a before and after screenshot, a file tree). Say what you did not test. Link the decision record if one exists. For a batch of related fixes list each fix and where it came from.

Do not paste the whole diff, do not repeat the commit messages, and do not claim a green CI result before you have read it. Follow the project's pull request template if there is one; fill every field or write "n/a" with a reason.

## 7. Merge and squash messages

When a pull request is squashed, the squash message becomes the history. Write one subject that covers the whole change and a body that keeps the why. Remove "fix typo" and "address review" lines. If the host builds the message from the pull request title and body, edit those first.

## 8. Checks

- [ ] The subject is imperative, specific, within about 50 (at most 72) characters. In our projects it has the shape of section 2a: `type(scope): effect`, no id, no full stop.
- [ ] The body says why, not just what, and mentions surprises and checks that were really run.
- [ ] One logical change; the repository's own convention is followed.
- [ ] Breaking changes are marked.
- [ ] No secrets, no emoji, no unverifiable claim.
- [ ] A pull request text states what was checked and what was not.
