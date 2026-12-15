# The layout for several owners and products

Reader: someone who keeps notes for more than one owner (a person, a company, a client) and more than one product,
and wants one repository for all of it. A single product needs none of this: use [the notes folder](../starter/notes/index.md)
as it is.

## What it is

One repository with two trees side by side. `notes/` holds what is written down: lists, plans, research, minutes.
`work/` holds what is worked on: task files, operating instructions, tools, and the checkouts of your code. The two
trees use the same group, owner and product names, so a path in one maps to the same path in the other.

```text
<repository>/
  README.md
  AGENTS.md                        the rules, written from the kit template
  notes/
    index.md
    minutes/  inbox/  ideas/  trash/
    <group>/<owner>/<product>/     one folder per product
    <group>/<owner>/handover/  operations/  research/  audits/     shared by the owner's products
  work/
    <group>/<owner>/<product>/     task files and operating instructions; checkouts are git-ignored
    tools/  audits/
```

`<group>` is a plain word that sorts your owners: `personal`, `business`, `clients`. Use the groups you need and no
others. The owner folder is one person, company or client. Every name is lower case with hyphens, the same as the
file names in [notes are plain files](notes-are-plain-files.md).

## Inside a product

Every product folder has the same kinds, so you always know where a note goes.

| Folder or file | What it holds | File name |
|---|---|---|
| `index.md` | what the product is and links to everything below | `index.md` |
| `planned-work/index.md` | the one list of planned work of the product ([format](planned-work.md)) | `index.md` |
| `planned-work/tests.md` | what is tested and what is not, row by row | `tests.md` |
| `plans/` | one plan per task of three or more steps | `YYYY-MM-DD-<name>.md` |
| `research/` | what you read or measured before you decided | `YYYY-MM-DD-<name>.md` |
| `pre-mortem/` | how a release or a change could fail, written before it ships | `YYYY-MM-DD-<name>.md` |
| `archive/` | notes of a finished plan, kept for the record | as they were |

Create a folder when you have the first note for it, and give it an `index.md` that lists its notes, newest first.

## At the top and per owner

| Folder | What it holds | File name |
|---|---|---|
| `notes/minutes/` | what was said and decided in a session | `YYYY-MM-DD-<name>.md` |
| `notes/inbox/` | what arrived and is not sorted yet; empty it often | any |
| `notes/ideas/` | ideas that are not yet planned work | `YYYY-MM-DD-<name>.md` |
| `notes/trash/` | notes a newer note replaces; each is linked from the new one | as they were |
| `<owner>/handover/` | the summary a replacement agent starts from | `YYYY-MM-DD-<name>-handover.md` |
| `<owner>/operations/` | notes on servers and services that more than one product uses | `YYYY-MM-DD-<name>.md` |
| `<owner>/research/` | research that is not about one product | `YYYY-MM-DD-<name>.md` |
| `<owner>/audits/` | the results of regular checks across the owner's products | `YYYY-MM-DD-<name>.md` |

A folder inside a product stays inside it; a folder of the owner holds only what two or more products share.

## Pointing the tools at it

Each product has its own list, so each gets its own rows in `ORGANIZATION.md`: set `products.<name>.list` to that
product's `planned-work/index.md` and `products.<name>.prefix` to a prefix of its own. The tools then work
per product with no change ([planned work](planned-work.md)). Keep `work/` checkouts out of the notes: add them to
`.gitignore`, so a checkout of any size never enters the history.

## Moving an existing vault

1. Copy the vault into the new layout on a branch. Move files with `git mv`, so each note keeps its history.
2. Turn wiki-style links into relative links with `starter/tools/convert-links.sh`. Run it with
   `--dry-run` first: it writes nothing and prints what it would change and which links have no note.
3. Check the result: `sh starter/tools/check-kit.sh --notes <notes folder>` must give 0 hits.
4. Move files that only one app reads (its settings folder, templates, a canvas) to `notes/trash/`, and add an
   `index.md` to every folder.

A link whose note never existed becomes plain text and is listed, so you decide whether to write the note or leave
the text.
