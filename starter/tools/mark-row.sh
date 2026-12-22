#!/bin/sh
# mark-row.sh: writes a new state at the start of one row's status cell and keeps the old text after "Earlier:".
# Usage: sh mark-row.sh <row ID> <open|done|part|released|deferred|dropped> "<text>" [--list <file>] [--dry-run]
#   open      "Open (<date>): <text>"       a note on a row that stays open; no work is claimed
#   done      "Done (<date>): <text>"       the row is finished; <text> names the pull request
#   part      "Part done (<date>): <text>"  the row stays open
#   released  "Released (<date>): <text>"   <text> names the version
#   deferred  "Deferred (<date>): <text>"   <text> says why and what it waits on
#   dropped   "Dropped (<date>): <text>"    only on the person's word
# It refuses when the row is missing or on two lines, or when the file changed while it worked.
# It changes the list only; it commits nothing. Exit: 0 written, 1 failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
list=
set -- "$@" --end
id=; how=; text=
while [ "$1" != --end ]; do
  case $1 in
    --list) list=${2:?}; shift 2 ;;
    --dry-run) dry=1; shift ;;
    *) if [ -z "$id" ]; then id=$1; elif [ -z "$how" ]; then how=$1; elif [ -z "$text" ]; then text=$1
       else echo "mark-row.sh: too many words" >&2; exit 2; fi; shift ;;
  esac
done
[ -n "$text" ] || { echo "usage: sh mark-row.sh <row ID> <open|done|part|released|deferred|dropped> \"<text>\" [--list <file>] [--dry-run]" >&2; exit 2; }
case $how in
  open) label=Open ;; done) label=Done ;; part) label="Part done" ;; released) label=Released ;;
  deferred) label=Deferred ;; dropped) label=Dropped ;;
  *) echo "mark-row.sh: the second word is open, done, part, released, deferred or dropped, not $how" >&2; exit 2 ;;
esac
[ -n "$list" ] || list=$(list_file)
set_cell "$id" status "$label ($(today)): $text" "$list"
[ "$dry" = 1 ] || say "row $id: $label ($(today)) in $list, not committed"
