# Release notes and changelogs

Read this when you write or review release notes, a changelog entry, an announcement, or store "what's new" text. Release notes tell the people who use the product what changed and whether they need to act. A changelog is the same record kept in the repository over time.

This file makes the notes true. How they are shaped so that people read them (headline, lead, New, Fixes by area, Upgrade, Rollback, length, marks) is `release-notes-readable.md`; read both.

The first rule overrides style: **a release note is a claim about the code, and every claim is checked against the code before the tag.**

## 1. Notes, changelog, commit log: three different things

| Document | Reader | Content | Written |
|---|---|---|---|
| Commit log | Maintainers | Every change, with reasons | With each commit |
| Changelog | Everyone who uses or builds on the project | Curated, grouped by effect, newest first | With each change, finished at release |
| Release notes or announcement | Users | The highlights, in the user's words, with actions required | At release, from the changelog |

A changelog is not `git log`. Dumping commit messages buries what matters and exposes internal detail. Write the changelog entry in the same change that makes the change, while the effect is fresh; reconstructing it at release time from memory drops half of it.

## 2. Procedure

1. **Gather the raw material for the range** `<previous tag>..<candidate commit>`: merged pull requests, commit subjects, issue titles, the scope list. Use the actual range, not "since last week".
2. **List candidate notes** from that material: what changed, who is affected, why it matters, what to do.
3. **Read the code for each one.** Open the diff or the file. Run the feature if you can. Find the test that covers it.
4. **Build the claim ledger** (section 3). Keep, cut or move each line.
5. **Group** the kept lines (section 4). Put breaking changes and required actions first.
6. **Write** each line (section 5), in the shape of `release-notes-readable.md`.
7. **Add known issues** for what you found that is wrong, missing or unproven.
8. **Read the result once more** against the ledger, and give it to the person. Publishing it follows the rule in `SKILL.md`, section 2: a request to publish is the yes, an unasked publish is never done.
9. **Save it where the project keeps release text.** Do not overwrite earlier entries.

## 3. The claim ledger

For every sentence in the draft, one row:

| Sentence | Evidence (file and line, commit, test, run) | Verdict |
|---|---|---|
| "Dashboards load up to 3x faster." | Benchmark output in PR 118: 410 ms to 130 ms on the sample data | keep, with "in our benchmark" |
| "Export to CSV." | Branch not merged | cut: moves to the next release |
| "Sync now retries on failure." | `sync.go:88` retries once; no test; the log line is never reached in the manual run | move to known issues: "retry added, untested" |
| "Faster search." | No measurement | cut, or measure first |

Verdicts:

- **keep**: the code does what the sentence says, and you saw it.
- **cut**: nothing behind it. It may be a plan or a hope. Remove it.
- **move to known issues**: the code exists but you could not prove it, or it works with limits the user should know.

A sentence with no code behind it is never kept. When a number appears (faster, smaller, more), the number has a source and a condition ("on the sample data", "on a 2 GB file"). No source, no number.

What counts as evidence: a diff you read, a test that passes in CI, a command you ran with its output, a screenshot of the real build. What does not: a ticket title, a pull request description, a commit message, an old note, or your expectation.

## 4. Groups

Use few groups and use the same names every time, so readers know where to look.

| Group | What goes in |
|---|---|
| Breaking changes | Anything that makes existing use stop working. Each with "Action required" and the steps |
| New | New capabilities (the "Added" group of the common changelog format) |
| Changed | Different behaviour or improved existing features |
| Fixes | Bugs removed, described by what the user saw, grouped by area (the "Fixed" group of the common format) |
| Removed | Features taken away, after the notice period if you gave one |
| Deprecated | Still works, will go; say when and what to use instead |
| Security | Fixes of vulnerabilities, with the version where they landed; follow the project's disclosure policy |
| Known issues | Problems you know about in this release, with workarounds |

Leave out groups with no entries. Internal refactors, test changes, build tweaks and dependency bumps with no visible effect do not belong in user-facing notes (they stay in the commit log). A dependency bump that closes a security issue does.

## 5. Writing a line

- Start with what the user gets or what changed for them, not the technical mechanism.
- Plain words. No internal names, ticket numbers or code names. Link the issue or pull request if the audience is developers.
- One to three sentences. Name the feature and the benefit.
- Say who is affected when it is not everyone.
- Match the product's voice: terse for a developer tool, warmer for a consumer app. Avoid the marketing words listed in `write-docs`, `references/tone-for-docs.md`.
- For a fix, describe the symptom, not the code: "Fixed an issue where some orders could fail during busy periods", not "fixed a race condition in the checkout lock".
- A breaking change has: what changed, who is affected, what to do, and a version it applies from.

Before and after:

| Technical | For the reader |
|---|---|
| Implemented Redis caching layer for dashboard endpoints | Dashboards load faster. In our test with 10,000 rows, the first load went from 410 ms to 130 ms. |
| Fixed race condition in concurrent checkout flow | Fixed an issue where an order could fail when two people bought the last item at once. |
| Bumped lib to 4.2.1 | (leave out) |
| Removed legacy export endpoint | **Removed:** `GET /v1/export`. Use `GET /v2/export`, which returns the same data in pages. |

## 6. Template

This is the changelog form, kept in the repository. The text of a release page uses the shape in `release-notes-readable.md`, section 7, from the same entry: one source, no second list.

```markdown
# <Product> <version> (<YYYY-MM-DD>)

<One sentence: what this release is about. Omit if there is nothing to say.>

## Breaking changes
- **Action required:** <what changed, who is affected, steps>

## New
- **<Feature>**: <what it does and why it matters>.

## Changed
- **<Area>**: <what is different and how it helps>.

## Fixes
- **<Area>:** <the symptom the user saw, now gone>, <another symptom>.

## Removed
- <what, and what replaces it>.

## Security
- <summary and affected versions>.

## Known issues
- <problem>. Workaround: <steps>, or "none yet". Tracked in <link>.

Rollback: <exact command or step to go back to the previous version>. <What stays changed afterwards, data included, or "nothing stored changes".>
```

Every entry ends with one `Rollback:` line, also a patch release and also when going back is simple: the release page is built from this entry, and `sync-check.sh` reports a release whose notes have no `Rollback:` line. Where data does not allow going back (a migration that cannot be reversed), the line says so and names the restore from backup instead.

The date is the date of the tag, read from the clock when you tag. The version matches the tag exactly (`versioning-and-tags.md`).

## 7. Store and announcement text

- Store "what's new" text has length limits and review rules; write short lines from the same ledger. For native apps also read `app-store-review.md`: some words (for example "free" or price words in metadata) cause rejections.
- An announcement or email takes the highlights only and links to the full notes. It carries no claim that the notes do not.
- Different audience, same facts. Translate by meaning, not word for word, and check the translated text says the same thing.

## 8. Mistakes to catch

| Mistake | Fix |
|---|---|
| Notes written from the scope list rather than from the diff | Use the ledger; scope says intent, the diff says what happened |
| A feature listed that was merged behind an off flag | Either say "behind a flag, not yet enabled" or leave it out |
| A feature listed that was in the plan and not merged | Cut it |
| A number with no source | Measure or remove |
| A breaking change under "Changed" | Move to Breaking changes with the action |
| Notes that promise "improved stability" | Name the fixes or cut |
| Release notes that disagree with the changelog or README | One source; copy from the changelog |
| A date or version typed from memory | Read the tag and the clock |

## 9. Checks before handing over the notes

- [ ] Every sentence has a row in the ledger with evidence and a verdict.
- [ ] Nothing kept lacks code behind it; cut items are in the scope list as deferred.
- [ ] Numbers have sources and conditions.
- [ ] Breaking changes and required actions are at the top, with steps.
- [ ] Known issues are present and honest, including what you could not verify.
- [ ] Version and date match the tag and the clock.
- [ ] The entry ends with a `Rollback:` line: the exact command or step, and whether the data allows going back.
- [ ] Prose follows `write-docs`: plain, concrete, no filler.
- [ ] The shape checklist of `release-notes-readable.md`, section 8, passes.
