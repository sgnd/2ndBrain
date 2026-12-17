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
    <group>/<owner>/handover/  operations/  research/  plans/  audits/     shared by the owner's products
  work/
    <group>/<owner>/<product>/     task files and operating instructions; checkouts are git-ignored
    inbox/  tools/  audits/
    machine/                       what every assistant reads: global-rules.md, rules/, memory/, skills/, home/
```

`<group>` is a plain word that sorts your owners: `personal`, `business`, `clients`. Use the groups you need and no
others. The owner folder is one person, company or client. In `personal` you are the owner, so there is no owner folder:
`notes/personal/<product>/` and `work/personal/<product>/`. Every name is lower case with hyphens, the same as the
file names in [notes are plain files](notes-are-plain-files.md). The repository may also have
`raw-archive/` at the top for raw tool output; Git ignores it. The shared folders of `personal` sit directly in it.

## The skeleton

[starter/workspace](../starter/workspace/README.md) is this layout ready to copy: every folder has a `README.md` or
`index.md` that says in a line or two what goes there, with a made-up owner and product to rename.

| Part | Where | What it is |
|---|---|---|
| Entry point | `AGENTS.md` | the reading order for any assistant and a table of the rule files; the skeleton has none, `fill-template.sh` writes it from [AGENTS.example.md](../starter/AGENTS.example.md) |
| Rules | `work/machine/global-rules.md`, `work/machine/rules/` | the rules for every session, and one file per kind of task, each read when its row fits |
| Memory | `work/machine/memory/` | one lesson per file and `MEMORY.md`, one line per lesson |
| Skills, dot files | `work/machine/skills/`, `work/machine/home/` | skills as plain text, and copies of the dot files of your home folder |
| Notes | `notes/` | the folders of the table below |
| Ignore list | `.gitignore` | the checkouts under `work/`, raw tool output and the organization file |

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
A note that needs files around it (scripts, copies of a configuration) becomes a folder named like a note; what is
inside keeps its own names.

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
| `<owner>/plans/` | plans that span the owner's products | `YYYY-MM-DD-<name>.md` |
| `<owner>/audits/` | the results of regular checks across the owner's products | `YYYY-MM-DD-<name>.md` |

A folder inside a product stays inside it; a folder of the owner holds only what two or more products share.

## Pointing the tools at it

Each product has its own list, so each gets its own rows in `ORGANIZATION.md`: set `products.<name>.list` to that
product's `planned-work/index.md` and `products.<name>.prefix` to a prefix of its own. The tools then work
per product with no change ([planned work](planned-work.md)). Keep `work/` checkouts out of the notes: add them to
`.gitignore`, so a checkout of any size never enters the history.

## Checking the shape

`sh starter/tools/check-kit.sh --layout <workspace>` tells whether a workspace has the shape of the skeleton. It reads
names only, in seconds. It reports:

| Hit | Meaning |
|---|---|
| required file or folder missing | `AGENTS.md` (made from the template, not shipped), `README.md`, `notes/index.md`, `work/machine/global-rules.md`, `work/machine/memory/MEMORY.md`, the folders `notes/{minutes,inbox,ideas,trash}`, `work/{inbox,tools}` and `work/machine/{rules,memory,skills}` |
| no `index.md` in this folder | a notes folder that holds notes, and every group, owner, product and top-level folder of `notes/` |
| unknown top-level folder, unknown folder here | a folder the layout does not know: `work`, `notes` and `raw-archive` at the top, and the folders named in the tables above |
| unknown kind in a product | a folder in a product that is not one of the five kinds |
| only `index.md` may sit here | a loose file in a group, an owner or a product |
| name must be lower case with hyphens | a folder or `.md` file with a capital, a blank or an underscore (`README.md`, `AGENTS.md`, `MEMORY.md`, `PROJECT.md` and `OPERATIONS.md` are allowed) |

The trash and hidden folders are not checked, and a symbolic link is reported, never followed. Inside `work/`, the
contents of a product folder are not read, so a checkout of any size costs nothing. A loose file at the top, in `notes/`,
`work/` or `work/machine/` is not looked at. A folder of your own that the layout does not know goes in `.layout-extra` at the top of the
workspace, one line each, `<folder>: <why>`; the folder and what is under it are then no hit. A line with no reason, one
for a folder that does not exist, and one for `notes` or `work` themselves is a hit. The summary says how many folders are exempt.
Exit 0 clean, 1 a hit, 2 usage error.

## Moving an existing vault

1. Copy the vault into the new layout on a branch. Move files with `git mv`, so each note keeps its history.
2. Turn wiki-style links into relative links with `starter/tools/convert-links.sh`. Run it with
   `--dry-run` first: it writes nothing and prints what it would change and which links have no note.
3. Check the result: `sh starter/tools/check-kit.sh --notes <notes folder>` must give 0 hits, and for a whole workspace
   `sh starter/tools/check-kit.sh --layout <workspace>`.
4. Move files that only one app reads (its settings folder, templates, a canvas) to `notes/trash/`, and add an
   `index.md` to every folder.

A link whose note never existed becomes plain text and is listed, so you decide whether to write the note or leave
the text.
