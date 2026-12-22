# Release notes people want to read

Read this when you write the text a user sees on a release page, in the changelog entry it comes from, or in an update dialog. `release-notes.md` makes the text true (the claim ledger, the groups, the checks). This file makes it worth reading: the shape, the length, what stays out. Do both. A true note that nobody finishes is a note nobody checks.

Setting: `emoji_marks: on`. Set it to `off` and drop section 6; nothing else in this file changes.

## 1. The reader and the test

The reader has just updated, or is deciding whether to. They give the page about thirty seconds. They want three answers, in this order:

1. What do I get?
2. Do I have to do anything?
3. Can I go back?

The headline and the lead answer the first. "Upgrade" answers the second. "Rollback" answers the third. A note passes when a reader who stops after the lead still knows what the release is about, and a reader who skips to the bottom finds the steps.

## 2. The shape

The parts come in this order. Leave out a part that has no content, except Rollback.

| # | Part | What it holds |
|---|---|---|
| 1 | Headline | The first line of the body, as a `##` heading. It names what the user gets: the one to three biggest changes, in plain nouns and verbs, about ten words. No version number and no "improvements". The release title stays the tag |
| 2 | Lead | Two sentences. The first says what the release does in the user's words. The second names the rest in one clause, or says who should read on |
| 3 | New | One bullet for each change a user can notice. Three to eight bullets |
| 4 | Fixes | One bullet for each area (Chat, Files, Windows, Install). The bullet lists the fixes of that area as the symptoms the user saw, separated by commas. Group by where the user meets the problem, not by file. With five fixes or fewer, use at most three areas; a fix that has no neighbour joins the nearest area instead of getting a bullet of its own |
| 5 | Upgrade | Only when updating needs steps beyond the usual update command, and not when a Breaking changes section already holds the steps (one place for the steps). Numbered steps with the exact commands. For a library or tool with a stable interface, one line that says what did not change. Otherwise leave the part out and put the update command in Links |
| 6 | Rollback | Always. The exact command or step to go back to the previous version, and what stays changed after going back |
| 7 | Known issues | Only what you know is wrong or unproven, with the workaround |
| 8 | Links | The full changelog, and the install or update command |

Order inside New: the change most users will notice first. Order inside Fixes: the area most users touch first. Breaking changes are never in New or Fixes: they come right after the lead, as "Breaking changes" with the steps (`release-notes.md`, section 4).

### A line in New

A bold lead-in of two to five words that names the thing, then one or two plain sentences about what the user can now do, then, if the user must learn something, how.

- Aim at 25 to 45 words. Past 60, split the bullet or move the detail to the docs and link it.
- Write what the user does or sees, not how the code works. Put field names, environment variables and settings in the docs; keep at most one name the reader must type.
- One idea per bullet. A bullet that holds a second idea after "and also" is two bullets.

Example (invented tool): `**Dark mode:** The editor follows your system setting, and you can pin it to light or dark in Settings.`

### A line in Fixes

An area as the bold lead-in, then one sentence of symptoms, each in the form "X no longer does Y" or a noun for what now works.

Example: `**Search:** Results no longer repeat a file twice, and a search in a folder with unreadable files finishes instead of stopping.`

## 3. One source, no drift

The changelog entry is the source. The release body is that entry, copied as it stands, with the install and update footer added. There is no second list written for the release page.

- Write the entry in this shape in the same change that makes the change (`release-notes.md`, section 1). At release time you add the headline and the lead and read the whole against the ledger.
- Never keep a "Highlights" list beside "Added": the same change then exists twice and the two copies drift. One list, in the shape above.
- Detail the reader does not need to decide anything (settings names, field lists, internal flow) lives in the docs. The entry links to it.
- A store text or an announcement is cut from the same entry, by taking the headline, the lead and the first New bullets. It adds nothing the entry does not say.

Check: the release body and the changelog entry differ only in the footer. `diff` them.

## 4. What stays out

- Internal refactors, test changes, build and CI changes, and dependency bumps with no visible effect.
- Row ids, issue numbers of a private tracker, branch names, internal product or tool names, and anything about a person. A public page names none of them.
- Mechanisms in place of effects: "rewrote the cache layer", "moved the check to a worker".
- Plans and promises ("coming soon"). A sentence with no code behind it is cut by the ledger; a plan is such a sentence.
- Marketing words and adjectives that measure nothing (`tone-for-docs.md`).
- A long list of every change. If more than eight things changed that a user can notice, the release is large: name the three biggest in the lead and group the rest under Fixes by area.

## 5. Length

| Part | Aim | Past this, do something |
|---|---|---|
| Headline | 8 to 12 words | Cut to the one or two biggest changes |
| Lead | 2 sentences, up to 50 words | Move the second sentence into New |
| A New bullet | 25 to 45 words | Over 60: split it, or link the docs |
| A Fixes bullet | up to 40 words, one area | Over 60: split the area |
| Whole body, patch or minor | 150 to 400 words | Over 600: link a longer guide for the big change |

Check with `wc -w` on the body, and read the longest bullet.

## 6. Marks

With `emoji_marks: on`, one mark leads each section heading, chosen by the kind of change. The set is fixed; do not add to it.

| Kind | Mark |
|---|---|
| New | ✨ |
| Fixes | 🐛 |
| Changed (behaviour that differs) | 🔧 |
| Security | 🔒 |
| Breaking changes, or a step the user must take | ⚠️ |
| Removed | 🗑️ |

Where the marks are allowed: the section headings of release notes and of the changelog entry they come from. Where they are forbidden: commit subjects and bodies, error messages, documentation, UI copy, the README, a pull request title, and the bullets inside a section. Reason: a mark on a heading helps the eye find the kind; the same mark on every bullet, or in code and docs, only adds noise and breaks tools that read plain text. Rollback, Upgrade and Links have no mark.

## 7. Template

```markdown
## <Headline: what the user gets, about ten words>

<Lead sentence 1: what this release does, in the user's words.> <Lead sentence 2: the rest in one clause.>

### ⚠️ Breaking changes
<Only for a breaking change or a required step. What changed, who is affected, the steps.>

### ✨ New

- **<Thing, two to five words>:** <What the user can now do, one or two sentences.>

### 🐛 Fixes

- **<Area>:** <Symptom no longer happens>, <symptom no longer happens>.

### Upgrade

1. <Exact step or command.>

<For a tool with a stable interface: one line on what did not change.>

### Rollback

Rollback: <exact command or step to go back to the previous version>. <What stays changed afterwards, data included, or "nothing stored changes".>

### Known issues

- <Problem>. Workaround: <steps>, or "none yet".

Full list of changes: <link to the changelog entry>. Install or update: <command>.
```

## 8. Checklist

Each line can be checked by reading or by a command.

- [ ] The first line of the body is a `##` headline of about ten words with no version number.
- [ ] The lead is two sentences and answers "what do I get".
- [ ] New and Fixes exist only where there is content; Fixes are grouped by area, one bullet each.
- [ ] Every New bullet starts with a bold lead-in and has one or two sentences; none is over 60 words (`awk '{print NF": "$0}' body.md | sort -rn | head`).
- [ ] No row id, internal name, branch name or word about a person (`grep -n -E '[A-Z]{1,3}[0-9]{2,}|wt-|PR-TEXT' body.md` and a read).
- [ ] No em dash or en dash (`LC_ALL=C grep -n -e $'\xe2\x80\x94' -e $'\xe2\x80\x93' body.md` prints nothing).
- [ ] A required step is numbered, with the exact command.
- [ ] Rollback is present as a line that starts `Rollback:`, with the exact command and what stays changed (`grep -c '^Rollback: *[^ ]' body.md` prints 1). The kit's `sync-check.sh` reads that line and reports a release without it as `release-without-rollback`.
- [ ] No second list: the body and the changelog entry differ only in the footer.
- [ ] Every sentence has a row in the claim ledger (`release-notes.md`, section 3).
- [ ] With `emoji_marks: off` the text reads the same with no mark; with `on`, marks are only on section headings.
