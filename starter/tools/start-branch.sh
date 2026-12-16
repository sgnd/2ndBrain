#!/bin/sh
# start-branch.sh: makes the branch and worktree for one row, from the newest default branch.
# Usage: sh start-branch.sh <row ID> <kind> <slug> [--dry-run]
#   kind: feat, fix, docs, chore, refactor or release; slug: lowercase words joined by hyphens
# Branch <kind>/<ID>-<slug> in a worktree wt-<ID>-<slug> beside the checkout. On a public repository whose row
# IDs are private, the ID is left out of both names, because branch names are public.
# The main checkout stays on the default branch. It refuses when origin is another GitHub repository than the product's.
# Exit: 0 made, 1 failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
id=; kind=; slug=
for a in "$@"; do
  case $a in
    --dry-run) dry=1 ;;
    -*) echo "usage: sh start-branch.sh <row ID> <kind> <slug> [--dry-run]" >&2; exit 2 ;;
    *) if [ -z "$id" ]; then id=$a; elif [ -z "$kind" ]; then kind=$a; else slug=$a; fi ;;
  esac
done
[ -n "$slug" ] || { echo "usage: sh start-branch.sh <row ID> <kind> <slug> [--dry-run]" >&2; exit 2; }
case $kind in feat|fix|docs|chore|refactor|release) ;; *) die "kind is feat, fix, docs, chore, refactor or release, not $kind" ;; esac
printf '%s' "$slug" | grep -qE '^[a-z0-9]+(-[a-z0-9]+)*$' || die "the slug is lowercase words joined by hyphens: $slug"
rows | awk -F'\t' -v id="$id" '$1 == id { f = 1 } END { exit !f }' || die "row $id is not in $(list_file)"
if ids_public; then name="$id-$slug"; else name=$slug; fi
b=$(branch)
need_origin
[ "$(visibility)" != public ] || private_names "$kind/$name"
top=$(git rev-parse --show-toplevel)
git show-ref -q --verify "refs/heads/$kind/$name" && die "the branch $kind/$name exists already"
[ ! -e "$(dirname "$top")/wt-$name" ] || die "$(dirname "$top")/wt-$name exists already"
git fetch -q origin
run git worktree add -q -b "$kind/$name" "$(dirname "$top")/wt-$name" "origin/$b"
[ "$dry" = 1 ] || say "branch $kind/$name in $(dirname "$top")/wt-$name, from origin/$b"
