# Rules for notes

Read it when you write, move or tidy a note.

- A note is a plain Markdown file in the folder of its kind, named `YYYY-MM-DD-<name>.md`. Links are relative.
- Every folder that holds notes has an `index.md`. Add a line to it with the note, newest first.
- A conversation leaves a trace the same day: a line in the minutes for what was asked, decided and done.
- A note that a newer one replaces moves to `notes/trash/` and is linked from the new one. Nothing is deleted for good
  without the person's yes.
- Raw tool output is not a note. Keep it in `raw-archive/`, which Git ignores.
- Names are lower case with hyphens, never blanks or underscores. `check-kit.sh --layout .` checks it.
