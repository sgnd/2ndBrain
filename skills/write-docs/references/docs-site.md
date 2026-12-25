# Documentation of a library or command-line tool

Read this when a library or a command-line tool has more than a README and you write, restructure or audit its documentation: where each piece belongs, and which checks keep it true to the code. For a single README read `readme.md`. For docs that may already be stale read `doc-drift-and-prose-review.md`.

This is a target to measure the docs against. Every gap is a finding. Report the gaps first and restructure only what the person asks for. It holds for any language and any docs tool: each check says what it must guarantee, and the project picks the tool.

## 1. Words used in one sense

| Word | Means |
|---|---|
| Mode | A distinct way to use the tool: a command line and a library interface, or one framework among several |
| Quick start | The shortest path from install to working code, for one mode |
| Concept | An idea a reader must hold to use the tool. Its **home** is a heading with a stable anchor |
| Guide | One task, titled the way a developer would search for it ("Add retries to a fetch call") |
| Reference | One **entry** per public export, plus entries for what is not an export (command-line flags, environment variables, configuration options) |
| Entry | The Reference heading for one export. Its anchor is the export's name |
| Home | The one place a fact lives. Every other place links to it |

Use "concept" where you might write "topic", and "entry" where you might write "API doc".

## 2. Where a fact lives

| Section | Owns | Links out to |
|---|---|---|
| Concepts | What each concept is and why it exists | Reference, on every mention of an export |
| Guides | The steps and choices of one task | Concepts for ideas, Reference for exports |
| Reference | What each export does | The concept behind it |

This is the "one fact, one place" rule of `SKILL.md`, section 4, applied to a whole site. A fact lives in one section. Any other page that needs it links there and adds at most a one-line gloss. A change in behavior is then an edit in one place, and the site cannot contradict itself.

Every mode has a quick start, and the quick starts come first in the navigation. The set is complete when every mode has a quick start, every concept has a home and every public export has an entry. Guides are extra and never needed for completeness.

## 3. The shape of each page

**Quick start and Guide.**

1. The end result, in one or two lines.
2. What it assumes, as links to the concepts the reader needs. A quick start assumes none.
3. Steps. Each step is an action and the code for it.
4. The complete result, checked (section 4, check 1).

A Guide explains no concept: it links to the concept's home. Take Guide topics from real questions (issues, discussions, chat, search terms). A topic found by walking through the API belongs in Reference.

**Entry.**

1. The signature, as a checked code block. When it changes, the build fails until the entry is updated.
2. What it does: parameters, the return value, the errors.
3. At least one link to the concept behind it.

An entry describes. The teaching and the reasons live in the concept, behind the link. Where the signature or the parameter list can be generated from the code, generate it (`doc-drift-and-prose-review.md`, section 1.4: prefer generated text to hand-copied text) and write the rest by hand. Things that are not exports get entries too, and each needs a coverage check against the place its options are defined.

## 4. The checks

Each one should fail the build on a violation. Adding a check changes the project's build: propose it with the tool and what changes in the project files, and add it when the person asks (`doc-drift-and-prose-review.md`, section 1.4; a new tool follows the install rule of the library).

1. **Examples.** Every code block is checked against the current source by the project's own compiler or type checker, either in place or because the block is a region of a real file that is already checked or tested. Checking is required and running is a bonus. Only blocks marked as not code (shell commands, program output, pseudo-code) are skipped, and the mark is explicit on each block. A rename in the code then fails the docs build, not the reader.
2. **Coverage, both ways.** List the package's public exports from its entry points with the language's own tooling. Every export with no entry fails. Every entry whose name is not a public export fails, so a rename or a deletion cannot leave a stale entry. "Public" means what the package exposes to its users, not every symbol. The check reads the code's exports, never its comments.
3. **Cross-links.** Every mention of an export in a concept page or a Guide links to its entry, every mention and not only the first. Every entry links to a concept.
4. **Links.** Every internal link and every anchor resolves.
5. **Redirects.** The repository keeps a list of every published address, every page and every heading anchor, in version control, and the build regenerates it, so a rename shows up as a difference in review. A page that leaves the list needs a redirect to its new home. An anchor that leaves the list needs an alias on its new heading, because a server cannot redirect a fragment. A page or anchor with no new home (a deleted export) redirects to its nearest parent page. Redirects and aliases stay, so links in old answers keep working.

## 5. What no check can judge

Prose and order are judged by reading. Review every changed page against this file and report each finding with the line and the rule:

- a sentence that hedges or holds two ideas;
- a term used outside its sense in the project's glossary, or a synonym where the glossary has a term (`tone-for-docs.md`);
- a fact restated where it should link to its home;
- a concept used on a page before the page that explains it, when another order would remove that.

Selling the tool belongs on the first page a newcomer reads. Every other page states what is true.

This file does not say how to order the concepts for a first-time reader. The source of this target has not settled that part (`SOURCES.md`).

## 6. Product documentation for new users

Use this list for pages read by someone who never used the tool. Sections 1 to 5 still hold.

- Plain words. A term gets a few words and a link to its home where it first appears.
- One idea per sentence. No filler.
- Each quick start and guide says what it does, the command to type, what you see, and what to do when it fails.
- The first line does not restate the title, and the page ends without a summary.
- Guides go by job and start from nothing installed: step one is the install, or a link to it.
- The reference is complete, and generated from the tool's source where it can be. The rest is written by hand (section 3).
- The reviewer of a docs change plays a new user: follows the page from nothing and says where they got lost.

A made-up page, before:

```text
# Export your notes
In this guide we will walk you through exporting your notes, a powerful and seamless feature.
Simply run the export command and you are all set.
```

After, under the same title:

```text
Save a copy of all your notes in one file, so you can move them to another computer.
First, [install notes](install.md). Then type `notes export --out notes.zip`. You see `Saved 12 notes to notes.zip`.
If you see `notes: command not found`, the tool is not installed: do the install step first.
```

## Checks before you finish

- [ ] Each mode has a quick start, each concept a home with a stable anchor, each public export an entry.
- [ ] No fact is stated in two homes. A second place links, with one line at most.
- [ ] The gaps against sections 2 to 4 are listed, with which of the five checks exist and which are only proposed.
- [ ] Nothing was added to the build or the redirect list without the person's request.
- [ ] Gaps against section 6 are listed; changed pages pass it; a reader playing a new user followed each, and steps not run are marked.
