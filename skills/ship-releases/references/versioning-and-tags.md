# Versions, tags and changelog files

Read this when you choose a version number, create or check a tag, or keep a changelog file. Commits are how maintainers track change. A version is how everyone else tracks it. Once anything else depends on the code (another team, a published package, a deployed client, a customer), "latest on main" no longer answers "what am I running, and is it safe to upgrade?".

## 1. Semantic versions

`MAJOR.MINOR.PATCH`:

| Part | Raise it when | Consumers can |
|---|---|---|
| MAJOR | A change makes existing use stop working | Expect to change their code |
| MINOR | New behaviour, backward compatible | Upgrade safely |
| PATCH | A fix, backward compatible | Upgrade safely |

The number is a promise, so the code must match it:

- A "patch" that changes behaviour someone relied on is a major change in disguise. Anything observable can be relied on, including error messages, ordering, timing, and fields you thought nobody used. When unsure whether a change is breaking, treat it as breaking. A surprise major version is cheaper than broken consumers.
- Decide by reading the diff against the public surface (commands, flags, file formats, API shapes, configuration keys, stored data), not by the size of the diff.
- `0.y.z`: the project says "anything may change". Use it honestly: breaking changes raise `y`. A breaking bump of `y` is treated like a major bump: you propose it with the reason and the migration note, and the person decides; a request to tag that version is that decision. A non-breaking `0.y.z` bump needs no extra decision beyond the request to tag. The first `1.0.0` is a statement that the public surface is stable. It is the person's decision, not yours; a request to tag `1.0.0` is that decision, and the stability review still runs first.
- Pre-release versions (`1.4.0-rc.1`) mark candidates. They sort before `1.4.0`.
- Do not write a version in a document that has no tag, and do not reuse a tag for different content: readers cannot tell which code the number means.

Apps with store builds have a marketing version (shown to users) and a build number (must increase for every upload). Keep the marketing version in step with the tag and let the build number come from CI.

## 2. Tags

A release is an immutable point in history, not a moving branch.

- **Annotated tags**, on the commit that was tested: `git tag -a v1.4.0 -m "v1.4.0" <commit>`. An annotated tag records who tagged and when, and has a message.
- **Tag the green commit.** The candidate commit is the one whose run on the default branch you read and found green. If anything merged after, it is not in this release, or the run starts over.
- **Do not move or delete a published tag.** If a tag is wrong, make a new version; say so in the notes. Deleting a public tag breaks everyone who pinned it.
- **The version comes from the tag.** Build scripts derive the version from `git describe` or from the tag name, so the artifact, the tag and the changelog cannot disagree. If a version must also appear in a file, a check in CI compares the two and fails when they differ.
- **Pushing the tag publishes it** and may start release automation. Create the tag only when asked; a standing gate rule of the repository owner can be that request (`SKILL.md`, step 12, which also says what such a rule does not decide). A request to push the tag, or to release or publish the version, is the yes for creating and pushing it, after the gate and one line on what the push starts. A request only to create the tag covers the local tag; the push is another action, so ask for it. Read the result afterwards (`git ls-remote --tags origin <tag>`, then the release run).
- **Release automation** that tags on merge is fine if its trigger and checks are written down and the person agreed. The gate in `SKILL.md`, section 4, still applies: it must hold before the merge that triggers the tag.

Commands (read-only, safe):

```bash
git describe --tags --abbrev=0                  # latest tag reachable from here
git log --oneline <prev-tag>..HEAD              # what is in the candidate
git diff --stat <prev-tag>..HEAD                # size of the change
git -c versionsort.suffix=- tag -l --sort=-v:refname | head             # recent tags, newest version first
git ls-remote --tags origin                     # what the remote has
```

## 3. Choosing the bump, a short procedure

1. List the consumer-visible changes in the range from the diff and the scope list.
2. For each, ask: could existing use break? Could a consumer relying on the old behaviour notice?
3. If yes for any: major (or minor while the project is `0.y.z`). Write the migration note.
4. If no, but there is new behaviour: minor.
5. Otherwise: patch.
6. Say the reason in one line, and show the person. They decide for 1.0.0, for any major and, under `0.y.z`, for any breaking bump of `y`.

A change that is breaking only for a feature that was never released, or that sits behind a flag nobody could enable, is not breaking. Say why.

## 4. The changelog file

A changelog file in the repository records releases, newest first. A widely used format has these groups under each version: Added, Changed, Deprecated, Removed, Fixed, Security.

```markdown
# Changelog

## [Unreleased]
### Added
- ...

## [1.4.0] - 2026-02-11
### Added
- Bulk task import from CSV (#321).
### Fixed
- Timezone drift in recurring task due dates (#319).
### Deprecated
- `GET /v1/tasks/all`: use the paginated `GET /v1/tasks`. Removal in 2.0.

[1.4.0]: https://example.com/project/compare/v1.3.2...v1.4.0
```

Rules:

- Keep an `Unreleased` section at the top that every change adds to. At release time its content becomes the new version's section.
- Append, do not rewrite. If you correct an earlier entry, add a dated note. Git keeps the old text; the changelog keeps the reasons.
- Link versions to comparisons so a reader can see the code.
- The date format is `YYYY-MM-DD`: the UTC day of the tag (`date -u +%F` right before the tag), the same day GitHub and an installer show for the release. Not the local day: a changelog written in a time zone ahead of UTC can name the day after the release page.
- Entries are for readers (`release-notes.md`). Do not paste commit subjects.
- One changelog; do not keep a second copy in the README or the release page by hand. Copy from it.

Some projects generate the changelog from commit messages written in a fixed convention. That works when the team really follows the convention; it still needs a human pass using the claim ledger.

## 5. Deprecation and removal

- A deprecation says what is going, what replaces it, and when it goes. Announce it in a minor release, remove it in a major one.
- Where there are no outside consumers, deprecation shims only add code to keep. Rename or remove cleanly and update every caller in one change. Use deprecation windows for public APIs and for stored data that other systems read.
- A removal is a breaking change in the notes, with the action.

## 6. Common mistakes

| Mistake | Why it hurts | Instead |
|---|---|---|
| Hand-edited version in many files | Files disagree with the tag | One source: the tag |
| Patch for a behaviour change | Consumers break on upgrade | Treat as major |
| Tag on a branch commit that never reached the default branch | The release cannot be rebuilt from main | Tag the default-branch commit |
| Moving a tag after publishing | Consumers hold different code under the same name | New version |
| Changelog entry reconstructed at release time | Half is missing | Write with the change |
| Release page and changelog disagree | Two truths | Copy from the changelog |
| `1.0.0` because "it feels ready" | Promise without a stable surface | Person's decision with a stability review |

## 7. Checks

- [ ] The bump follows from the consumer-visible changes, and I said why.
- [ ] The tag is annotated, points at the green commit, and matches the version in the artifact.
- [ ] The changelog entry exists, grouped by effect, with the date from the clock and a compare link.
- [ ] No published tag was moved or deleted.
- [ ] Pushing the tag was asked for, I did the gate first and said in one line what the push starts, and I read the result afterwards.
