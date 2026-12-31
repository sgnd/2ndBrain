#!/bin/sh
# start-branch.sh: makes the branch and worktree for one row, from the newest default branch.
# Usage: sh start-branch.sh <row ID> <kind> <slug> [--dry-run]
#   kind: feat, fix, docs, chore, refactor or release; slug: lowercase words joined by hyphens
# Branch <kind>/<ID>-<slug> in a worktree wt-<ID>-<slug> beside the checkout; wt-<repository folder>-<ID>-<slug> where
# several checkouts share that folder. On a public repository whose row
# IDs are private, the ID is left out of both names, because branch names are public.
# The main checkout stays on the default branch. It refuses when origin is another GitHub repository than the product's.
# It warns, and goes on, when the disk that holds the checkout has less than org.min_free_gb free (df -k; default 15,
# 0 never warns): merged worktrees fill a disk, and sync-check.sh lists them. KIT_FREE_KB stands in for df in tests.
# In a public repository it installs the pre-push hook (install-hooks.sh), and warns, going on, when that fails.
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
# Each read stops the tool at its first failure, with its one line.
list=$(list_file) || exit 1
all=$(rows "$list") || exit 1
printf '%s\n' "$all" | awk -F'\t' -v id="$id" '$1 == id { f = 1 } END { exit !f }' || die "row $id is not in $list"
if ids_public; then name="$id-$slug"; else name=$slug; fi
b=$(branch)
need_origin
vis=$(visibility)
[ "$vis" != public ] || private_names "$kind/$name"
top=$(git rev-parse --show-toplevel)
# free_warn <folder>: the warning about free space on the disk of that folder. A warning only: it never stops the tool.
free_warn() {
  _fg=$(org org.min_free_gb 15)
  case $_fg in ''|*[!0-9]*) echo "$kit_name: warning: org.min_free_gb is a whole number of GB, not $_fg: 15 is used" >&2; _fg=15 ;; esac
  [ "$_fg" -gt 0 ] || return 0
  _fk=${KIT_FREE_KB:-$(df -Pk "$1" 2>/dev/null | awk 'NR == 2 { print $4 }')}
  case $_fk in ''|*[!0-9]*) echo "$kit_name: warning: the free space on the disk of $1 cannot be read (df -k)" >&2; return 0 ;; esac
  awk -v k="$_fk" -v g="$_fg" 'BEGIN { exit !(k < g * 1048576) }' || return 0
  echo "$kit_name: warning: $(awk -v k="$_fk" 'BEGIN { printf "%.1f", k / 1048576 }') GB free on the disk of $1, less than $_fg GB: remove merged worktrees (sync-check.sh lists them)" >&2
}
# A work folder that holds several checkouts (a .git folder, not the .git file of a worktree) names the repository in the
# worktree folder, so that two repositories never make the same one.
main=$(git worktree list --porcelain | sed -n '1s/^worktree //p')
n=0; for d in "$(dirname "$main")"/*/.git; do [ ! -d "$d" ] || n=$((n + 1)); done
folder=wt-$name; [ "$n" -lt 2 ] || folder=wt-$(basename "$main")-$name
wt=$(dirname "$top")/$folder
git show-ref -q --verify "refs/heads/$kind/$name" && die "the branch $kind/$name exists already"
[ ! -e "$wt" ] || die "$wt exists already"
free_warn "$(dirname "$top")"
git fetch -q origin
run git worktree add -q -b "$kind/$name" "$wt" "origin/$b"
[ "$dry" = 1 ] || say "branch $kind/$name in $wt, from origin/$b"
# The pre-push hook of a public repository (install-hooks.sh); one install covers every worktree of the checkout.
if [ "$dry" != 1 ] && [ "$vis" = public ]; then
  sh "$kit_dir/install-hooks.sh" >/dev/null || echo "$kit_name: warning: the pre-push hook is not installed: run sh $kit_dir/install-hooks.sh" >&2
fi
