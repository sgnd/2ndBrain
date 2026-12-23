#!/bin/sh
# issue-for-row.sh: opens the GitHub issue for one row and writes it into the row's issue cell (owner/repo#n).
# Usage: sh issue-for-row.sh <row ID> [--dry-run]
# An issue is optional: open one when someone works on the row or the public should see it.
# On a public repository whose row IDs are private (products.<name>.public_ids = no) the title leaves the ID
# out, and the title and the text pass the privacy gate first. The link from the row to the issue is then kept
# in your list only.
# An open that fails or times out is read back first (the issues with that title) and made again only when it did not
# take place, three times in all (write_sure in lib.sh); then the tool prints the command that opens it by hand.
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
# titled: the numbers of the issues with this title, lowest first. An open that fails is read back (one more such issue
# than before means it took place after all) before it is made again (write_sure in lib.sh).
titled() {
  _o=$(kit_gh issue list -R "$R" --state all --limit 1000 --json number,state,title -q '.[] | "\(.number)\t\(.state)\t\(.title)"') || return 1
  printf '%s\n' "$_o" | KIT_TEXT=$title awk -F'\t' '$3 == ENVIRON["KIT_TEXT"] { print $1 }' | sort -n
}
had=$(titled) || die "cannot read the issues of $R: no issue opened"
before=$(printf '%s\n' "$had" | grep -c .) || true
made() { _now=$(titled) || return 1; [ "$(printf '%s\n' "$_now" | grep -c .)" -gt "$before" ]; }
url=$(write_sure made kit_gh issue create -R "$R" -t "$title" -b "From the list of planned work.") ||
  die "could not open the issue (three tries, each read back): open it by hand (gh issue create -R $R -t \"$title\" -b \"From the list of planned work.\") and write $R#<number> in the issue cell of row $id"
n=${url##*/}
# A create that answered no address took place after all: its issue is the newest one with this title.
case $n in ''|*[!0-9]*) n=$(titled | tail -1) || n= ;; esac
case $n in ''|*[!0-9]*) die "gh did not return an issue address: $url" ;; esac
set_cell "$id" issue "$R#$n"
say "row $id: issue $R#$n"
