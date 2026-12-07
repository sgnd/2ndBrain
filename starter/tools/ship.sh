#!/bin/sh
# ship.sh: pushes the current branch and opens its pull request. It does not merge: land.sh does.
# Usage: sh ship.sh "<title>" <text file> [--draft] [--dry-run]
#   Run it inside the branch's worktree.
# It refuses:
#   - uncommitted changes, the default branch itself, a branch that does not hold origin/<default branch>;
#   - a commit that fails check-commits.sh (author, subject pattern, private text in a public repository);
#   - a title that does not match org.subject_pattern;
#   - a text that names no row ("Row: AB12", the row must be in the list) and no issue ("Closes #12");
#   - in a public repository, a text that holds private text (the privacy gate).
# It never force pushes. Needs: git, gh. Exit: 0 pushed and opened, 1 refused or failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
title=; body=; draft=
for a in "$@"; do
  case $a in
    --draft) draft=-d ;;
    --dry-run) dry=1 ;;
    -*) echo "usage: sh ship.sh \"<title>\" <text file> [--draft] [--dry-run]" >&2; exit 2 ;;
    *) if [ -z "$title" ]; then title=$a; else body=$a; fi ;;
  esac
done
[ -n "$body" ] || { echo "usage: sh ship.sh \"<title>\" <text file> [--draft] [--dry-run]" >&2; exit 2; }
[ -s "$body" ] || die "the text file $body is empty"
R=$(repo); b=$(branch)
[ -z "$(git status --porcelain)" ] || die "uncommitted changes: commit or move them first"
cur=$(git rev-parse --abbrev-ref HEAD)
[ "$cur" != "$b" ] && [ "$cur" != HEAD ] || die "on $cur: work on a branch (start-branch.sh)"
git fetch -q origin
git merge-base --is-ancestor "origin/$b" HEAD || die "$cur does not hold origin/$b: merge it in first"
sh "$kit_dir/check-commits.sh" "origin/$b..HEAD" >/dev/null || die "a commit fails the checks above"
pattern=$(org org.subject_pattern '^[a-z][a-z0-9/-]*: [^ ]')
printf '%s\n' "$title" | grep -qE "$pattern" || die "the title does not match $pattern: $title"
known=$(rows | cut -f1)
named=
for id in $(body_rows "$body"); do
  printf '%s\n' "$known" | grep -qx "$id" || die "the text names row $id, which is not in $(list_file)"
  named="$named row $id"
done
for i in $(body_issues "$body" "$R"); do named="$named issue $i"; done
[ -n "$named" ] || die "the text names no row and no issue: add a line 'Row: <ID>' or 'Closes #<n>'"
[ "$(visibility)" != public ] || private_check "$body"
sha=$(git rev-parse HEAD)
if [ "$dry" = 1 ]; then echo "dry-run: would push $cur ($sha) and open a pull request in $R for:$named"; exit 0; fi
git push -q -u origin "$cur"
pr=$(kit_gh pr list -R "$R" --head "$cur" --state open --json number -q '.[0].number')
if [ -z "$pr" ]; then
  # shellcheck disable=SC2086  # $draft is empty or one flag
  kit_gh pr create -R "$R" -H "$cur" -B "$b" -t "$title" -F "$body" $draft >/dev/null
  pr=$(kit_gh pr list -R "$R" --head "$cur" --state open --json number -q '.[0].number')
fi
echo "SHIPPED $R#$pr at $sha for:$named"
