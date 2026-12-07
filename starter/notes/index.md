# Notes

Plain Markdown files, one folder per kind of note. Any editor works, and nothing here needs a notes app: links are
ordinary relative links, and there is no hidden folder and no special syntax. How and why:
[notes are plain files](../../docs/notes-are-plain-files.md).

| Folder | What it holds | File name |
|---|---|---|
| [planned-work](planned-work/index.md) | the one list of planned work of a product | `index.md` is the list |
| [plans](plans/index.md) | one plan per task of three or more steps | `YYYY-MM-DD-<name>.md` |
| [handover](handover/index.md) | the summary a replacement agent starts from | `YYYY-MM-DD-<name>-handover.md` |
| [minutes](minutes/index.md) | what was said and decided in a session | `YYYY-MM-DD-<name>.md` |

Every folder has an `index.md` that lists its notes, newest first. Add a line to it when you add a note.

Point `org.notes_dir` in your `ORGANIZATION.md` at this folder, or at a copy of it. A note that a new one replaces
moves to a `trash/` folder and is linked from the new one. Nothing is deleted for good without a person's word.
