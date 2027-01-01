#!/bin/sh
# bug-label.sh: gives every repository of every product the label "bug", and the labels that record how bad a bug is
# and where it is, so that the open bugs of a product can be counted against its bar (bug-count.sh). A product is
# called stable when few bugs are open; without the labels nobody can count them.
# Usage: sh bug-label.sh [--product <name> | --repo <owner/name>] [--fix] [--dry-run]
#   No option: every products.<name>.repo row of the organization file. --product <key>: every repository of the
#   product that key belongs to, the keys sharing one list of planned work (by shares_list_with or the same list path,
#   as bug-count.sh groups them; KIT_PRODUCT does not choose it).
#   --repo: that repository only, whether the organization file names it or not.
# The labels, kept in one place, the list "labels" below:
#   bug                                       d73a4a  "Something does not work as it should" (GitHub's own default)
#   severity: high, medium, low               b60205, d93f0b, fbca04
#   platform: macos, windows, linux, android, ios   1d76db  the platform an app bug shows on
#   area: pay, sign-in, plan                  5319e7  the part of a cloud service a bug is in
#   deliverable: cli, app, site, cloud        0e8a16  what was shipped; without it bug-count.sh reads it from the repository
# Severity is judged by hand, by whoever files or reads the bug; the label only records it. These labels are for
# plain bugs only. A security bug has no public issue, so on a public repository it never gets any of them.
# Labelling is by hand, and for a product with a bar (products.<name>.bug_bar) a second reader checks the labels.
# Never label bugs low in bulk to get under the bar.
# For each label:
#   missing        it is created
#   the same       nothing is done
#   different      a label of that name with another colour or description (GitHub names have no letter case, so
#                  "Bug" is the label bug too) is reported and left as it is: someone may have chosen it. --fix sets the
#                  colour and the description; the name is never changed.
# Changes nothing else: no other label, no issue. --dry-run prints each create or edit and makes none.
# Needs: gh. Exit: 0 every repository has every label as above (in a dry run: would have), 1 a repository could not be
# read or written, or a label differs and --fix was not given, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
kit_pause=${KIT_GH_PAUSE:-1}
usage() { echo "usage: sh bug-label.sh [--product <name> | --repo <owner/name>] [--fix] [--dry-run]" >&2; exit 2; }
# labels: one line a label, "<name>\t<colour>\t<description>".
labels="bug${tab}d73a4a${tab}Something does not work as it should
severity: high${tab}b60205${tab}A bug judged high by hand
severity: medium${tab}d93f0b${tab}A bug judged medium by hand
severity: low${tab}fbca04${tab}A bug judged low by hand
platform: macos${tab}1d76db${tab}An app bug on macOS
platform: windows${tab}1d76db${tab}An app bug on Windows
platform: linux${tab}1d76db${tab}An app bug on Linux
platform: android${tab}1d76db${tab}An app bug on Android
platform: ios${tab}1d76db${tab}An app bug on iOS
area: pay${tab}5319e7${tab}A cloud bug in payments
area: sign-in${tab}5319e7${tab}A cloud bug in sign-in
area: plan${tab}5319e7${tab}A cloud bug in plans and limits
deliverable: cli${tab}0e8a16${tab}A bug in the command-line tool
deliverable: app${tab}0e8a16${tab}A bug in an app
deliverable: site${tab}0e8a16${tab}A bug in the web site
deliverable: cloud${tab}0e8a16${tab}A bug in the cloud service"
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
  while IFS=$tab read -r name color desc; do
    have=$(printf '%s\n' "$got" | awk -F'\t' -v n="$name" 'tolower($1) == n')
    if [ -z "$have" ]; then
      if [ "$dry" = 1 ]; then echo "dry-run: $r: would create the label $name"; continue; fi
      if kit_gh label create "$name" -R "$r" --color "$color" --description "$desc" </dev/null >/dev/null; then echo "$r: created the label $name"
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
    if kit_gh label edit "$hn" -R "$r" --color "$color" --description "$desc" </dev/null >/dev/null; then echo "$r: set the colour and description of the label $hn"
    else echo "$r: could not edit the label $hn"; failed=1; fi
  done <<EOF
$labels
EOF
done
exit "$failed"
