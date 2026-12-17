# Example lesson

One lesson per file, named after the rule, and one line for it in `MEMORY.md` (`- [Title](file.md) — what it says`).
Write a lesson when a mistake or a decision should not have to be learned again.

Rule: stage files by path, never with `git commit -a`.

Why: another session had left files uncommitted in the same folder, and `commit -a` swept them into the change.

How to apply: before every commit, name the files; read `git status` first.
