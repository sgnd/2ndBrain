# Workspace

One repository for everything you write down and everything you work on, so a new assistant (or a new laptop) starts
from files and needs nobody to explain. It is the skeleton of the 2ndbrain kit: copy it, fill it in, keep it.

| Folder | What it holds |
|---|---|
| [notes](notes/index.md) | everything written down: minutes, ideas, and per product the list of planned work, plans, research |
| [work](work/README.md) | everything worked on: tasks, tools, the rules and skills of your assistants, and the checkouts of your code |

`AGENTS.md` is the entry point for any assistant. It says what to read first and where each rule lives. The skeleton has
none yet: `fill-template.sh` writes it from `AGENTS.example.md` (see `docs/adopt.md` in the kit).
The two trees use the same group, owner and product names: the notes of `notes/personal/example-product/` and the work of
`work/personal/example-product/` belong together.

Check the shape at any time with `sh <kit>/tools/check-kit.sh --layout .`. A folder of your own that the layout does
not know goes in `.layout-extra`, one line each: `<folder>: <why>`.
