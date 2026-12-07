#!/bin/sh
# land.sh: lands one pull request and keeps the plan in step with it.
# Usage: sh land.sh <pr number> <full head sha> [--dry-run] [--no-main-run]
#   Run it in any checkout of the repository.
# Steps, each one a refusal when it fails:
#   1. The text names a row ("Row: AB12") or an issue ("Closes #12").
#   2. Review: a change of more than products.<name>.review_lines changed lines (default 40), or one that
#      touches a path matching products.<name>.review_paths (default "^\.github/"), needs a review posted on
#      this head (post-review.sh). A smaller change needs that review or a line "No independent read: <why>".
#   3. merge-when-green.sh: every check on the head passed.
#   4. The merge commit is on origin/<default branch>.
#   5. The issues the text closes are closed; the rows it names, and the rows that link those issues, are
#      marked done with the pull request address (mark-row.sh; the list is changed, not committed).
#   6. The default branch's own CI runs on the merge commit are read. A red main is reported (exit 1).
#      --no-main-run skips this, for a repository whose CI does not run on the default branch.
# Last line: "LANDED <pr> <merge commit> main: <runs>" or "NOT LANDED <pr>: <why>".
# It never uses --admin and never force pushes. Exit: 0 landed and main green, 1 not landed or main red,
# 2 usage error, 3 landed but an issue or a row could not be updated.
set -eu
. "$(dirname "$0")/lib.sh"
pr=; sha=; main_run=1
for a in "$@"; do
  case $a in --dry-run) dry=1 ;; --no-main-run) main_run=0 ;;
    -*) echo "usage: sh land.sh <pr number> <full head sha> [--dry-run] [--no-main-run]" >&2; exit 2 ;;
    *) if [ -z "$pr" ]; then pr=$a; else sha=$a; fi ;; esac
done
[ -n "$sha" ] || { echo "usage: sh land.sh <pr number> <full head sha> [--dry-run] [--no-main-run]" >&2; exit 2; }
no() { echo "NOT LANDED $pr: $*"; exit 1; }
R=$(repo); b=$(branch)
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-land.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM

# 1. What the text names.
kit_gh pr view "$pr" -R "$R" --json body -q .body >"$T/body"
ids=$(body_rows "$T/body"); issues=$(body_issues "$T/body" "$R")
[ -n "$ids$issues" ] || no "the text names no row and no issue"

# 2. The review gate.
lines=$(( $(kit_gh pr view "$pr" -R "$R" --json additions -q .additions) + $(kit_gh pr view "$pr" -R "$R" --json deletions -q .deletions) ))
limit=$(pkey review_lines 40); paths=$(pkey review_paths '^\.github/')
touched=$(kit_gh pr view "$pr" -R "$R" --json files -q '.files[].path' | grep -E "$paths" | head -1 || true)
reviewed=$(kit_gh api "repos/$R/pulls/$pr/reviews" -q '.[].commit_id' | grep -cx "$sha" || true)
if [ "$reviewed" = 0 ]; then
  if [ "$lines" -gt "$limit" ]; then no "$lines changed lines, more than $limit: post an independent review on $sha first"; fi
  if [ -n "$touched" ]; then no "it touches $touched: post an independent review on $sha first"; fi
  grep -qiE '^No independent read: *[^ ]' "$T/body" ||
    no "no review on $sha: post one, or for a small fix write 'No independent read: <why>' in the text"
fi

# 3. Merge only on green.
if [ "$dry" = 1 ]; then sh "$kit_dir/merge-when-green.sh" "$pr" "$sha" --dry-run || no "not green"; exit 0; fi
out=$(sh "$kit_dir/merge-when-green.sh" "$pr" "$sha" 2>&1) || no "$(printf '%s\n' "$out" | tail -1 | sed 's/^merge-when-green.sh: //')"
m=$(printf '%s\n' "$out" | tail -1 | sed -n 's/^MERGED //p')

# 4. On the default branch.
git fetch -q origin
git merge-base --is-ancestor "$m" "origin/$b" || no "merged as $m, but that commit is not on origin/$b"

# 5. The plan follows the merge.
rc=0
url=$(kit_gh pr view "$pr" -R "$R" --json url -q .url); short=$(printf %s "$m" | cut -c1-8)
for i in $issues; do
  st=$(kit_gh issue view "${i#*#}" -R "${i%#*}" --json state -q .state 2>/dev/null || echo UNKNOWN)
  case $st in
    CLOSED) echo "issue $i: closed" ;;
    OPEN) if kit_gh issue close "${i#*#}" -R "${i%#*}" -c "Closed by $url ($short)." >/dev/null 2>&1; then echo "issue $i: closed by land"; else echo "issue $i: NOT closed"; rc=3; fi ;;
    *) echo "issue $i: cannot be read"; rc=3 ;;
  esac
  ids="$ids $(rows | awk -F'\t' -v i="$i" '$3 == i { print $1 }')"
done
for id in $(printf '%s\n' "$ids" | tr ' ' '\n' | sed '/^$/d' | sort -u); do
  if sh "$kit_dir/mark-row.sh" "$id" "done" "$url ($short)." >/dev/null; then echo "row $id: done"; else echo "row $id: NOT marked"; rc=3; fi
done

# 6. The default branch's own runs.
if [ "$main_run" = 0 ]; then echo "LANDED $pr $m main: not read"; exit $rc; fi
tries=0
while :; do
  runs=$(kit_gh run list -R "$R" --branch "$b" --commit "$m" --json name,status,conclusion \
    -q '.[] | "\(.name | gsub("[ :]"; "-")):\(.status):\(.conclusion)"' | tr '\n' ' ')
  if [ -n "$runs" ] && ! printf '%s\n' "$runs" | grep -qE ':(queued|in_progress|pending|waiting|requested):'; then break; fi
  tries=$((tries + 1))
  [ "$tries" -lt "${KIT_TRIES:-120}" ] || { echo "LANDED $pr $m main: NO FINISHED RUN after $tries reads: ${runs:-none}"; exit 1; }
  sleep "${KIT_WAIT:-30}"
done
res=$(printf '%s\n' "$runs" | tr ' ' '\n' | awk -F: 'NF { print $1 ":" $3 }' | tr '\n' ' ')
if printf '%s\n' "$runs" | grep -qE ':(failure|cancelled|timed_out|startup_failure|action_required)( |$)'; then
  echo "LANDED $pr $m main: RED: $res: fix main before the next merge"; exit 1
fi
echo "LANDED $pr $m main: $res"
exit $rc
