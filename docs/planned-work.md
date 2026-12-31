# The list of planned work

Reader: someone who keeps a product's planned work in one file and wants the kit's tools to read and update it.
The tools that use this format are in [starter/tools](../starter/tools). A sample list is
[starter/notes/planned-work/index.md](../starter/notes/planned-work/index.md).

## The format

One Markdown table per product, with these eight columns in this order:

| Column | Holds |
|---|---|
| ID | Letters and a number: `AB12`. One to three capital letters, then digits. An older list may hold a hyphen and one to three more letters before the digits, such as `A-MV1`: it is read, and `next-id.sh` does not make such an ID. One lowercase letter may follow the digits, such as `Q42b`, for a row that was split by hand: it is read everywhere an ID is, and `next-id.sh` never makes such an ID. The letter is not part of the number: `next-id.sh` reads `Q42b` as the number 42, so it never gives 42 again. The letters are `products.<name>.prefix` in `ORGANIZATION.md`, or several separated by commas (`A,C,PQ`) when one list uses more than one; `next-id.sh` and `add-row.sh` then take `--prefix`. The ID is never reused. `next-id.sh` reserves each ID it hands out until the row holds it, so two takes never get the same ID within the hold time (an hour by default, `KIT_ID_HOLD`). |
| Gap | What is missing, in one or two sentences. |
| Priority | `P0` before the next release, `P1` the next one or two, `P2` when there is room, `later` only when asked. |
| Size | `S` up to 2 days, `M` 1 to 2 weeks, `L` more. |
| Owner | The person or session that does the work, or `not assigned`. |
| Depends on | Another ID, an outside thing, or `none`. |
| Issue | `owner/repo#12` once an issue exists, otherwise `none`. `issue-for-row.sh` writes it. A list with no Issue cell, or a row whose cell is empty or `none`, may name its issue in the gap text as `Issue: https://github.com/<owner>/<repo>/issues/<n>`; the tools read that as `owner/repo#n`, and a real Issue cell wins. A row may link several issues (one in each repository the work spans): write each `owner/repo#n` in the cell, or each `Issue: <address>` in the gap text or the status cell (both are read); a Markdown link to an issue without the word `Issue:` before it is no link of the row. `sync-check.sh` reads all of them in the repositories of the product's keys, and names any other repository on a `not read:` line (never "in sync"). Each address needs its own `Issue:` word: in `Issue: <address> <address>` the second address is not read, and `sync-check.sh` reports it as `bare-issue-address`. |
| Status | The newest state first, then `Earlier:` and the older text. The tools write it. |

Text before and after the table is free. A pipe inside a cell is written `\|`. A pipe that is not written so splits the row into more cells than its table has and shifts every cell after it; the tools read the row by position, so only an `Issue:` address in the text is still found, and only when the list has no issue cell or the cell is empty.

## The states

The first word of the Status cell is the state. `rows.awk` reads it.

| First word | State | Meaning |
|---|---|---|
| `Open`, `Started`, `Part done` or anything else | open | Work is not finished. `mark-row.sh <ID> open "<note>"` adds a dated note and keeps the row open. |
| `Done`, `Merged`, `Shipped`, `Fixed` | done | The change is in. `mark-row.sh <ID> done` writes it with the pull request address. |
| `Released` | done | A release brought it. `release.sh` writes it. |
| `Deferred` | deferred | Waiting. The text says why and on what. |
| `Folded into <ID>` | folded | The work lives on in that row. It needs no open issue of its own while that row is open or deferred; `sync-check.sh` reports `folded-row-missing` when it is not. |
| `Dropped`, `Closed`, `Superseded` | dropped | Only on a person's word. |

The list has no cell for the kind of work, so a tool cannot tell a bug row from another. Bugs are counted on GitHub, by the label `bug` (`bug-label.sh`, `bug-count.sh`); a row whose issue is private (the issue cell says `private`, or the gap or status cell says `issue: private`) is counted, and said to be unseen. A product with `products.<name>.bug_bar` gets a verdict per deliverable that exists (`products.<name>.deliverables` and `platforms`; one that does not is `not released yet`, whatever its bugs, with its counts shown) from the labels `severity:`, `platform:`, `area:` and `deliverable:`, which are set by hand (`starter/README.md`, `bug-count.sh`). Any open high or medium bug makes its deliverable over, whatever its area; for the cloud, a bug with no severity label also counts, and makes a released cloud `unknown`; `area:` only decides which low bugs count toward the bar.

## How the chain uses the list

| Link | Where the list is read or written |
|---|---|
| Row to issue | `issue-for-row.sh` writes the issue into the Issue cell. |
| Row to branch | `start-branch.sh` makes `<kind>/<ID>-<slug>`. |
| Pull request to row | The pull request text has a line `Row: XY12` (finishes the row: done when every issue it links is closed), `Row: XY12 part` (part of it), `Part-of: XY12` (part of it, and its issues stay open: the text says `Refs #12`, and `ship.sh` refuses one that closes an issue of that row; where row IDs stay out of public text, `Part-of: #12` names the row by its issue, and closing an issue of that row is refused; a row named as done and as part is refused) or `Row: none, <reason>` (no row), or `Closes #12`. `Refs #12` names an issue without closing it. So does `Part of #12`, for work that takes part in an issue another person closes: it needs no row for that issue, a row that links it is marked "Part done", never done, and a finished row is left as it is. `ship.sh`, and `merge-when-green.sh` (so also `land.sh`) on the live title, text and commit messages, refuse a closing word for that issue in any form GitHub may act on. Repository names in issue links and in `products.<name>.repo` match without letter case, as on GitHub. `ship.sh` refuses a text that has none of them. With `products.<name>.row_required_from` set, it refuses from that day a text without a `Row:` line. In a public repository with `products.<name>.public_ids` set to `no`, the line is `Row: none, the public issue names the work`, next to `Closes #12`, and no row ID of any product stands anywhere in the title, the text or a commit message. |
| Merge to row | `land.sh` closes the issues the text closes, then marks the named rows, and the rows that link a closed issue (by any of the issues they link), as done, with the pull request address. A row that still links an open issue, here or in another repository, is marked "Part done" and names it. A row named `part` or on a `Part-of:` line, and a row that links an issue the text says `Part of` (anywhere in it, such as `Part of #12`), is marked "Part done" with the pull request address and stays open; a finished row is not rewritten. |
| Release to row | `release.sh` marks each done row that is not marked released yet with the first tag that holds the squash merges of all its pull requests: the new tag for work it brings, an earlier tag for work that shipped before and was never marked. A row with a pull request that is not merged stays as it is. Each row is marked once; a second run changes nothing. A pull request is known by its address, repository and number. |
| Check | `sync-check.sh` lists every place where the list, the issues, the pull requests and the releases disagree. It also lists open pull requests with no commit for a number of days (`stale-pr`) and a release that its notice note or a consumer's pinned version does not know (`release-not-known`). |

The tools change the list file only. They never commit it: commit your notes with your own tool. The notes around the list are plain Markdown files: [notes are plain files](notes-are-plain-files.md).
