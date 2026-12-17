# Notes are plain files

Reader: someone who wants to know what the notes of the kit are made of, and whether they need a particular app.
They do not.

## What they are

The notes are Markdown files in folders. Any editor opens them: a terminal editor, a code editor, a notes app or
a web page on GitHub. The kit needs no app, no plugin and no configuration folder, and none of its tools reads
anything from an app.

Links are standard relative Markdown links: `[the plans](../plans/index.md)`. They work in every editor and on
GitHub. Wiki-style links with double square brackets are not used, because only some apps follow them.

Front matter (a block of settings at the top of a file) is not used, because no tool reads it. Add it only if a
tool you write reads it.

## The layout

The folder is [starter/notes](../starter/notes/index.md), the notes of one product. In a workspace the same folders sit in the product's folder (`planned-work/`, `plans/`) or the owner's (`handover/`), and `minutes/` at the top. Every folder has an `index.md` that lists its notes.

| Folder | What it holds | File name |
|---|---|---|
| `planned-work/` | the one list of planned work; `index.md` is the list ([format](planned-work.md)) | `index.md` |
| `plans/` | one plan per task of three or more steps | `YYYY-MM-DD-<name>.md` |
| `handover/` | the summary a replacement agent starts from | `YYYY-MM-DD-<name>-handover.md` |
| `minutes/` | what was said and decided in a session | `YYYY-MM-DD-<name>.md` |

For one person with several owners and products, read [the layout for several owners and products](layout-owners-products.md).

Use it where it is, in a clone you keep private, or copy the folder anywhere and point `org.notes_dir` in your
`ORGANIZATION.md` at it. The tools read only the list of planned work, at `products.<name>.list`.

## What keeps it plain

`sh starter/tools/check-kit.sh` fails on a `[[wikilink]]` and on a relative link that points to no file or leaves
the repository, in the notes and in the docs. It checks inline links and reference-style links, and it runs in the
workflow of this repository. Your own notes name your own repositories and words on purpose, so check them in
notes mode, which checks links only and keeps them inside the folder: `sh starter/tools/check-kit.sh --notes <folder>`.
It skips fenced code and inline code, and it does not follow web links.

If you come from an app that uses wiki-style links, `sh starter/tools/convert-links.sh --dry-run <folder>` shows what would become a relative link, and without `--dry-run` it converts them. Keep the folder in git and read the diff.
