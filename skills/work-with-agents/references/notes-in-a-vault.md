# Keep plans and notes in a markdown vault

Read this when plans, findings, handover files or decision notes live in a folder of markdown files that people open with a notes app that understands wikilinks (a "vault"), and you must write them in the syntax the app reads. It is one short file for three formats: notes, database views and canvases.

Adapted from the `obsidian-markdown`, `obsidian-bases` and `json-canvas` skills of obsidianmd/obsidian-skills (MIT). Only the syntax is kept. Everything about installing, syncing, publishing, running commands in the app and plugin work is left out on purpose. See `SOURCES.md`.

Before you write, look at the neighbours: the folder, file names, property names and link style the vault already uses. The vault's own conventions win over everything below.

## 1. Notes

Standard markdown plus a few extensions.

**Links.** Use wikilinks for notes inside the vault. The app tracks renames. Use normal links for outside addresses.

```markdown
[[Note name]]                   a link
[[Note name|Shown text]]        a link with other display text
[[Note name#Heading]]           to a heading
[[Note name#^block-id]]         to a block
[[#Heading in this note]]       same note
```

- Links resolve by file name, not by aliases in the properties. A bare `[[Alias]]` stays unresolved. Write `[[Note|Alias]]`.
- Inside a markdown table, escape the alias bar: `[[Note\|Alias]]`, or it splits the cell. Leave a blank line above a table that follows a paragraph, or it renders as plain text.
- Give a block an id by adding `^my-id` at the end of the paragraph. For a list or a quote, put the id on its own line after the block.

**Embeds.** Put `!` before a link to show the content in place: `![[Note]]`, `![[Note#Heading]]`, `![[image.png|300]]` (width), `![[document.pdf#page=3]]`.

**Callouts.**

```markdown
> [!note]
> A basic callout.

> [!warning] Custom title
> With a title.

> [!faq]- Collapsed by default
> A minus folds it, a plus expands it.
```

Common types: note, tip, warning, info, example, quote, bug, danger, success, failure, question, abstract, todo.

**Properties** (frontmatter at the top):

```yaml
---
title: My note
date: 2026-01-15
tags:
  - project
  - active
aliases:
  - Other name
---
```

Default properties are `tags`, `aliases` and `cssclasses`. Use the property names the vault already uses. Do not add a second set. Dates are written as year-month-day.

**Tags.** `#tag`, `#nested/tag`. Letters, numbers, underscore, hyphen and slash. At least one non-digit (`#1984` is not a tag, `#1984book` is). A space ends the tag.

**Comments** are hidden in reading view: `%%hidden text%%` inline, or a `%%` fence around a block.

**Other.** Highlight `==text==`. Math `$x^2$` inline, `$$ ... $$` as a block. Footnotes `text[^1]` with `[^1]: note`. Diagrams in a fenced block of type `mermaid`. Task lists `- [ ]` and `- [x]`.

## 2. Database views (`.base` files)

A base is a YAML file that shows notes as a table, cards, list or board, picked by filters. Write it directly as valid YAML.

```yaml
filters:
  and:
    - 'status == "active"'
    - not:
        - 'file.hasTag("archived")'

formulas:
  days_old: '(now() - file.ctime).days'

properties:
  note.status:
    displayName: "Status"
  formula.days_old:
    displayName: "Days old"

views:
  - type: table          # table, cards, list, kanban (and map with a plugin)
    name: "Active"
    order:
      - file.name
      - status
      - formula.days_old
    sort:
      - property: file.mtime
        direction: DESC   # must be uppercase ASC or DESC
```

Rules and traps:

- A filter is a single string, or an object with exactly one key: `and`, `or` or `not`, nested as needed.
- Three kinds of property: note properties (from frontmatter, `note.author` or `author`), file properties (`file.name`, `file.mtime`, `file.tags`, `file.folder` and others), and formulas (`formula.name`).
- In the top-level `properties:` section always write `note.status`, not a bare `status`. A bare key is ignored and the column shows its raw name.
- Quote strings that contain special YAML characters. Mismatched quotes inside a formula are a common error. Referencing `formula.x` without defining `x` under `formulas` is another.
- The difference of two dates is a duration, not a number. Read a number out of it first: `(date(due) - today()).days`. Do not call `.round()` on the duration itself.
- A sort written as a string, or with a lowercase direction, is silently ignored.
- A board view needs a `groupBy` property. Dragging a card changes that property in the note.
- Reading a list of backlinks is slow in a large vault. Prefer reversing the lookup with `file.links`.
- Check after writing: valid YAML, every property and formula you refer to exists, and the view opens.

## 3. Canvases (`.canvas` files)

A canvas is JSON with two arrays:

```json
{
  "nodes": [
    { "id": "6f0ad84f44ce9c17", "type": "text", "x": 0, "y": 0,
      "width": 300, "height": 150, "text": "# Idea\n\nFirst point." },
    { "id": "a1b2c3d4e5f67890", "type": "file", "x": 400, "y": 0,
      "width": 300, "height": 200, "file": "Notes/Plan.md" }
  ],
  "edges": [
    { "id": "0123456789abcdef", "fromNode": "6f0ad84f44ce9c17",
      "toNode": "a1b2c3d4e5f67890", "label": "leads to" }
  ]
}
```

- Node types: `text` (needs `text`), `file` (needs `file`, optional `subpath` starting with `#`), `link` (needs `url`), `group` (a container; optional `label`).
- Every node has `id`, `type`, `x`, `y`, `width`, `height`. Ids are unique 16-character lowercase hex strings, across nodes and edges together.
- Array order is stacking order: the first node is at the bottom.
- Edges need `id`, `fromNode`, `toNode`. Optional: sides (`top`, `right`, `bottom`, `left`), ends (`none`, `arrow`), `label`, `color`.
- Colors: preset `"1"` to `"6"` or hex like `"#FF0000"`.
- `x` grows to the right, `y` grows down, position is the top-left corner, and coordinates can be negative. Leave 50 to 100 units between nodes and 20 to 50 of padding inside groups.
- Write line breaks in text as `\n`, never `\\n`. Escape double quotes in text and file names as `\"`. Use a JSON serializer if you build the file with code, not string joining.
- Check after writing: valid JSON, unique ids, every edge points to an existing node, required fields present, sides and ends valid.

## 4. Habits for plans and notes in a vault

- Use one name pattern per kind of note. Look at the neighbours before you add a file. Dates are written year-month-day.
- Put a new file where its kind already lives. No loose files at the top of a folder where a group exists.
- Link to the one place where a fact lives instead of copying it.
- Date every claim about code, production or a release, and add the commit for code. When it changes, add a new dated line and mark the old one superseded (`coordinate-and-hand-over.md`, section 8).
- A plan, findings and progress file for a task go together (see `plan-in-files.md`). Raw text copied from outside goes in the findings note only (see `untrusted-content.md`).
- Do not publish, sync or share a vault, and do not run commands in the notes app, unless the person asks. A vault can hold private notes.
