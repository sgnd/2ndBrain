#!/bin/sh
# add-row.sh: adds one row to the list of planned work, with the next free ID, and prints the ID.
# Usage: sh add-row.sh "<what is missing>" [--priority P1] [--size S] [--prefix AB] [--dry-run]
# The row is written after the last table line of the list, in the format of docs/planned-work.md, with the
# status "Open (<today>)". The list is a file in your notes; nothing is committed or pushed.
# Needs: a POSIX shell, awk. Exit: 0 written, 1 failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
gap=; prio=P2; size=S; prefix=
while [ $# -gt 0 ]; do
  case $1 in
    --priority) prio=${2:?}; shift 2 ;;
    --size) size=${2:?}; shift 2 ;;
    --prefix) prefix=${2:?}; shift 2 ;;
    --dry-run) dry=1; shift ;;
    -*) echo "usage: sh add-row.sh \"<what is missing>\" [--priority P1] [--size S] [--prefix AB] [--dry-run]" >&2; exit 2 ;;
    *) [ -z "$gap" ] || { echo "add-row.sh: give the text once, in quotes" >&2; exit 2; }; gap=$1; shift ;;
  esac
done
[ -n "$gap" ] || { echo "usage: sh add-row.sh \"<what is missing>\" [--priority P1] [--size S] [--prefix AB] [--dry-run]" >&2; exit 2; }
list=$(list_file)
[ -f "$list" ] || die "no list at $list"
# A dry run only peeks: it reserves no ID.
peek=; [ "$dry" != 1 ] || peek=--peek
# shellcheck disable=SC2086  # $peek is empty or one word
id=$(if [ -n "$prefix" ]; then sh "$kit_dir/next-id.sh" --list "$list" --prefix "$prefix" $peek; else sh "$kit_dir/next-id.sh" --list "$list" $peek; fi) || exit 1
safe=$(printf '%s' "$gap" | sed 's/|/\\|/g')
cols=$(columns); icol=${cols% *}; scol=${cols#* }
# The first six cells are fixed; the issue and status cells go where products.<name>.columns says. Any other cell is empty.
row=$(KIT_ID=$id KIT_GAP=$safe KIT_PRIO=$prio KIT_SIZE=$size KIT_ST="Open ($(today))" awk -v icol="$icol" -v scol="$scol" 'BEGIN {
  c[1] = ENVIRON["KIT_ID"]; c[2] = ENVIRON["KIT_GAP"]; c[3] = ENVIRON["KIT_PRIO"]; c[4] = ENVIRON["KIT_SIZE"]; c[5] = "not assigned"; c[6] = "none"
  if (icol > 0) c[icol] = "none"
  c[scol] = ENVIRON["KIT_ST"]
  m = (scol > icol) ? scol : icol; if (m < 6) m = 6
  r = "|"; for (i = 1; i <= m; i++) r = r " " c[i] " |"
  print r }')
if [ "$dry" = 1 ]; then echo "dry-run: would add to $list:"; echo "$row"; exit 0; fi
last=$(awk '/^\|/ { n = NR } END { print n + 0 }' "$list")
[ "$last" -gt 0 ] || die "no table in $list: start it from docs/planned-work.md"
tmp=$(mktemp "${TMPDIR:-/tmp}/kit-add.XXXXXX")
KIT_ROW=$row awk -v at="$last" '{ print } NR == at { print ENVIRON["KIT_ROW"] }' "$list" >"$tmp"
cat "$tmp" >"$list"; rm -f "$tmp"
# The row holds the ID now: its reservation goes.
rmdir "$(id_holds "$list")/$id" 2>/dev/null || true
echo "$id"
