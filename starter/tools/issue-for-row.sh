#!/bin/sh
# issue-for-row.sh: opens the GitHub issue for one row and writes it into the row's issue cell (owner/repo#n).
# Usage: sh issue-for-row.sh <row ID> [--dry-run]
# An issue is optional: open one when someone works on the row or the public should see it.
# On a public repository whose row IDs are private (products.<name>.public_ids = no) the title leaves the ID
# out, and the title and the text pass the privacy gate first. The link from the row to the issue is then kept
# in your list only.
# Needs: gh. Exit: 0 linked (or already linked), 1 failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
id=
for a in "$@"; do case $a in --dry-run) dry=1 ;; -*) echo "usage: sh issue-for-row.sh <row ID> [--dry-run]" >&2; exit 2 ;; *) id=$a ;; esac; done
[ -n "$id" ] || { echo "usage: sh issue-for-row.sh <row ID> [--dry-run]" >&2; exit 2; }
R=$(repo)
line=$(rows | awk -F'\t' -v id="$id" '$1 == id')
[ -n "$line" ] || die "row $id is not in $(list_file)"
cell=$(printf '%s\n' "$line" | cut -f3)
case $cell in ""|none|-) ;; *) say "row $id already links $cell"; exit 0 ;; esac
cols=$(columns)
[ "${cols% *}" != 0 ] || die "this list has no issue cell (products.$(product).columns): open the issue by hand and write \"Issue: <address>\" in the gap text of row $id"
gap=$(printf '%s\n' "$line" | cut -f6 | cut -c1-70)
if ids_public; then title="$id: $gap"; else title=$gap; fi
tmp=$(mktemp "${TMPDIR:-/tmp}/kit-issue.XXXXXX"); trap 'rm -f "$tmp"' EXIT; trap 'exit 130' INT TERM
printf '%s\n\nFrom the list of planned work.\n' "$title" >"$tmp"
[ "$(visibility)" != public ] || private_check "$tmp"
if [ "$dry" = 1 ]; then echo "dry-run: would open an issue in $R titled: $title"; exit 0; fi
url=$(kit_gh issue create -R "$R" -t "$title" -b "From the list of planned work.")
n=${url##*/}
case $n in ''|*[!0-9]*) die "gh did not return an issue address: $url" ;; esac
set_cell "$id" issue "$R#$n"
say "row $id: issue $R#$n"
