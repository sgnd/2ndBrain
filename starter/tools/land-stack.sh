#!/bin/sh
# land-stack.sh: lands a stack of pull requests in order, lowest first, each with land.sh.
# Usage: sh land-stack.sh <pr number>... [land.sh options]
#   The numbers come lowest first: the first goes into the default branch, each next one into the branch of the one
#   before it (ship.sh --base). The options after the numbers go to every land.sh as given (--no-main-run, ...).
#   Run it in any checkout of the repository.
# For each pull request, in order:
#   1. The first one goes into the default branch, each next one into the default branch or the branch of the one
#      before it; anything else stops the run.
#   2. Each one after the first: when its branch does not hold origin/<default branch> (the one below just landed),
#      its base moves to the default branch (gh pr edit --base) and the new default branch is merged into its branch
#      (git merge, never a rebase or a force push), in the worktree that holds the branch or in a temporary one. A
#      conflict stops the run and leaves the branch as it was. Then ship.sh runs again there with the pull request's
#      own title and text: it checks the new head, pushes it and posts its ship record. The new head starts CI again.
#   3. The verdict of the reader on exactly that head: the newest review on the head must start with "Verdict: ready".
#      None, or another verdict, stops the run and says so: the reader reads the delta and posts a verdict on the new
#      head (post-review.sh), then land-stack.sh runs again with the pull requests not landed yet.
#   4. land.sh lands it at that head: it waits for green checks, reads every review gate again, merges, closes the
#      issues and marks the rows of its ship record. An exit other than 0 or 3 stops the run; with 5 (it
#      landed, but the default branch is not read to the end) the run says that it landed.
# Before the first step it reads the author of every pull request of the list: one not opened by the account of
# org.merge_author (merge_author in lib.sh) stops the run before any branch is touched or any pull request lands.
# Last line: "STACK LANDED <pr>..." or "STACK STOPPED at <pr>: <why>" (the pull requests before it have landed).
# It never rebases, never force pushes and never uses --admin. Needs: git, gh.
# Exit: 0 all landed, 1 stopped, 2 usage error, 3 all landed but an issue or a row could not be updated.
set -eu
. "$(dirname "$0")/lib.sh"
usage='usage: sh land-stack.sh <pr number>... [land.sh options]'
prs=
while [ $# -gt 0 ]; do
  case $1 in -*) break ;; *) need_number "$1"; prs="$prs $1"; shift ;; esac
done
[ -n "$prs" ] || { echo "$usage" >&2; exit 2; }
R=$(repo); b=$(branch)
need_origin
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-stack.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
stop() { cleanup; echo "STACK STOPPED at $pr: $*"; exit 1; }
view() { gh_read pr view "$pr" -R "$R" --json "$1" -q ".$1"; }
# shellcheck disable=SC2329  # write_sure calls it
base_moved() { [ "$(view baseRefName)" = "$b" ]; }
# tree <branch>: prints the worktree that holds the branch, adding a temporary one when none does.
tree() {
  _w=$(git worktree list --porcelain | awk -v ref="branch refs/heads/$1" 'index($0, "worktree ") == 1 { w = substr($0, 10) } $0 == ref { print w; exit }')
  if [ -z "$_w" ]; then
    _w="$T/wt-$pr"
    if git rev-parse -q --verify "refs/heads/$1" >/dev/null; then git worktree add -q "$_w" "$1" >&2
    else git worktree add -q -b "$1" "$_w" "origin/$1" >&2; fi
    echo "$_w" >>"$T/added"
  fi
  printf '%s\n' "$_w"
}
# Temporary worktrees go at the end; their branches stay (land.sh removes the branch of a pull request that landed).
cleanup() { [ ! -f "$T/added" ] || while read -r w; do [ ! -d "$w" ] || git worktree remove "$w" 2>/dev/null || echo "cleanup: left the worktree $w"; done <"$T/added"; rm -f "$T/added"; }
for pr in $prs; do why=$(merge_author "$pr") || stop "$why"; done
prev=; done_list=; rc=0
for pr in $prs; do
  git fetch -q origin
  base=$(view baseRefName) || stop "cannot read the base of the pull request"
  br=$(view headRefName) || stop "cannot read the branch of the pull request"
  if [ -z "$prev" ]; then
    [ "$base" = "$b" ] || stop "the lowest pull request goes into $base, not $b: start the list with the one below it"
  elif [ "$base" != "$b" ] && [ "$base" != "$prev" ]; then
    stop "it goes into $base, not $b or $prev (the branch of the pull request before it): not one stack"
  fi
  if [ -n "$prev" ] && ! git merge-base --is-ancestor "origin/$b" "origin/$br"; then
    w=$(tree "$br") || stop "no worktree for $br"
    [ -z "$(git -C "$w" status --porcelain)" ] || stop "the worktree $w has changes: commit or move them first"
    git -C "$w" merge -q --ff-only "origin/$br" 2>/dev/null && [ "$(git -C "$w" rev-parse HEAD)" = "$(git rev-parse "origin/$br")" ] ||
      stop "the local branch $br is not origin/$br: push or merge it first"
    if [ "$base" != "$b" ]; then
      write_sure base_moved kit_gh pr edit "$pr" -R "$R" --base "$b" >/dev/null || stop "could not move the base to $b (three tries, each read back): gh pr edit $pr -R $R --base $b"
    fi
    if ! git -C "$w" merge -q --no-edit "origin/$b" >/dev/null 2>&1; then
      git -C "$w" merge --abort 2>/dev/null || true
      stop "merging origin/$b into $br conflicts: merge it by hand in $w, then run ship.sh there and land-stack.sh again"
    fi
    { view title >"$T/title" && view body >"$T/body"; } || stop "cannot read the title and text of the pull request"
    out=$(cd "$w" && sh "$kit_dir/ship.sh" "$(cat "$T/title")" "$T/body" 2>&1) || { printf '%s\n' "$out"; stop "ship.sh refused the head with origin/$b merged in (above)"; }
    echo "moved: $br holds origin/$b at $(git -C "$w" rev-parse --short HEAD), base $b, CI starts on the new head"
  fi
  head=$(view headRefOid) || stop "cannot read the head of the pull request"
  # The newest review on this head, its first line that is not empty (land.sh reads every gate again).
  v=$(gh_read -e api "repos/$R/pulls/$pr/reviews?per_page=100" --paginate -q '.[] | select(.commit_id == "'"$head"'") | [((.body // "") | gsub("\r"; "") | split("\n")[] | select(test("[^ ]"))), ""][0]') ||
    stop "cannot read the reviews"
  v=$(printf '%s\n' "$v" | tail -1)
  [ -n "$v" ] || stop "no verdict of the reader on the head $head: the reader reads the delta and posts it (post-review.sh $pr <file>), then run land-stack.sh again with the pull requests left"
  printf '%s\n' "$v" | grep -qiE '^verdict: *ready *$' || stop "the newest verdict on the head $head is \"$v\", not \"Verdict: ready\""
  lrc=0; sh "$kit_dir/land.sh" "$pr" "$head" "$@" || lrc=$?
  case $lrc in 0) ;; 3) rc=3 ;; 5) stop "it landed, but the default branch is not read to the end (above): read it, then run land-stack.sh again with the pull requests after it" ;; *) stop "land.sh did not land it (exit $lrc, above)" ;; esac
  prev=$br; done_list="$done_list $pr"
done
cleanup
echo "STACK LANDED$done_list"
exit $rc
