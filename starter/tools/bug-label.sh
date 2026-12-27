#!/bin/sh
# bug-label.sh: gives every repository of every product the label "bug", so that the open bugs of a product can be
# counted (bug-count.sh). A product is called stable when few bugs are open; without the label nobody can count them.
# Usage: sh bug-label.sh [--product <name> | --repo <owner/name>] [--fix] [--dry-run]
#   No option: every products.<name>.repo row of the organization file. --product <key>: every repository of the
#   product that key belongs to, the keys sharing one list of planned work (by shares_list_with or the same list path,
#   as bug-count.sh groups them; KIT_PRODUCT does not choose it).
#   --repo: that repository only, whether the organization file names it or not.
# The label: name bug, colour d73a4a, description "Something does not work as it should" (GitHub's own default).
#   missing        it is created
#   the same       nothing is done
#   different      a "bug" label with another colour or description (GitHub names have no letter case, so "Bug" is
#                  this label too) is reported and left as it is: someone may have chosen it. --fix sets the colour and
#                  the description; the name is never changed.
# Changes nothing else: no other label, no issue. --dry-run prints each create or edit and makes none.
# Needs: gh. Exit: 0 every repository has the label as above (in a dry run: would have), 1 a repository could not be
# read or written, or a label differs and --fix was not given, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
usage() { echo "usage: sh bug-label.sh [--product <name> | --repo <owner/name>] [--fix] [--dry-run]" >&2; exit 2; }
name=bug color=d73a4a desc="Something does not work as it should"
fix=0 only_p='' only_r=''
while [ $# -gt 0 ]; do
  case $1 in
    --dry-run) dry=1; shift ;;
    --fix) fix=1; shift ;;
    --product) [ $# -ge 2 ] || usage; only_p=$2; shift 2 ;;
    --repo) [ $# -ge 2 ] || usage; only_r=$2; shift 2 ;;
    *) usage ;;
  esac
done
[ -z "$only_p" ] || [ -z "$only_r" ] || usage
case $only_r in ''|*/*) ;; *) usage ;; esac

if [ -n "$only_r" ]; then repos=$only_r
elif [ -n "$only_p" ]; then repos=$(product_repos "$only_p") || exit 1; repos=$(printf '%s\n' "$repos" | cut -f2)
else
  repos=$(org_all | awk -F'\t' '$1 ~ /^products\.[^.]+\.repo$/ && $2 != "" { print $2 }' | sort -fu) || exit 1
  [ -n "$repos" ] || die "no products.<name>.repo row is in $(org_file)"
fi

failed=0
for r in $repos; do
  got=$(kit_gh label list -R "$r" --limit 1000 --json name,color,description \
    -q '.[] | "\(.name)\t\(.color)\t\(.description // "")"') || { echo "$r: cannot read the labels"; failed=1; continue; }
  have=$(printf '%s\n' "$got" | awk -F'\t' -v n="$name" 'tolower($1) == n')
  if [ -z "$have" ]; then
    if [ "$dry" = 1 ]; then echo "dry-run: $r: would create the label $name"; continue; fi
    if kit_gh label create "$name" -R "$r" --color "$color" --description "$desc" >/dev/null; then echo "$r: created the label $name"
    else echo "$r: could not create the label $name"; failed=1; fi
    continue
  fi
  hn=$(printf '%s\n' "$have" | cut -f1); hc=$(printf '%s\n' "$have" | cut -f2 | tr '[:upper:]' '[:lower:]'); hd=$(printf '%s\n' "$have" | cut -f3)
  if [ "$hc" = "$color" ] && [ "$hd" = "$desc" ]; then echo "$r: the label $hn is in place"; continue; fi
  if [ "$fix" = 0 ]; then
    echo "$r: the label $hn differs (colour $hc, description \"$hd\"): left as it is; --fix sets colour $color and \"$desc\""
    failed=1; continue
  fi
  if [ "$dry" = 1 ]; then echo "dry-run: $r: would set the colour and description of the label $hn"; continue; fi
  if kit_gh label edit "$hn" -R "$r" --color "$color" --description "$desc" >/dev/null; then echo "$r: set the colour and description of the label $hn"
  else echo "$r: could not edit the label $hn"; failed=1; fi
done
exit "$failed"
