#!/bin/sh
# land.sh: lands one pull request and keeps the plan in step with it.
# Usage: sh land.sh <pr number> <full head sha> [--dry-run] [--no-main-run]
#   Run it in any checkout of the repository (it refuses when origin is another GitHub repository than the product's).
#   The pull request is given by its number, never by an address.
# What it trusts, and what it does not:
#   - The text of a pull request can be edited by anyone who can edit the pull request, so land.sh does not
#     read rows or issues from it. It reads the ship record that ship.sh posted as a comment, by the logged-in
#     user and for exactly this head ("kit-ship: head=<sha> body=<hash> rows=<IDs> part=<IDs> none=<yes|no>
#     issues=<owner/repo#n ...>").
#     A record written by another login is ignored. If the text changed after ship, land.sh says so.
#   - Whether a review is needed is decided by the size of the change and the paths it touches, never by a line
#     in the text. A person who can write a comment as the logged-in user, or push to the repository, is still
#     trusted: the kit does not protect against its own maintainer.
# Steps, each one a refusal when it fails:
#   1. The ship record for this head, or a review on this head (a pull request opened by hand has no record: it
#      lands only with a review, and then the plan is not updated).
#   2. Review: a change of more than products.<name>.review_lines changed lines (default 40), one that touches a
#      path matching products.<name>.review_paths (default "^\.github/"), one of 100 or more files (the list GitHub
#      returns may be cut short), or any change when products.<name>.require_review is yes, needs a review posted
#      on this head (post-review.sh) by the logged-in user or by a login with write access to the repository
#      (on a public repository any account can post a review, so others do not count). A review by the pull
#      request's author is accepted with a note: the kit
#      records the read but cannot prove it was independent. products.<name>.require_other_reviewer = yes
#      accepts only a review by another login.
#   3. merge-when-green.sh: every check on the head passed. With products.<name>.neutral_squash = yes the squash
#      commit holds the title and the number only, with an empty body (for a public repository whose pull request
#      text should not enter the history).
#   4. The merge commit is on origin/<default branch>.
#   5. The issues of the record (only issues of this repository) are closed; the rows of the record, and the rows
#      that link those issues, are marked done with the pull request address (mark-row.sh; the list is changed,
#      not committed); the rows the record names as "part" are marked part done and stay open.
#   6. The default branch's own CI runs on the merge commit are read. A red main is reported (exit 1).
#      --no-main-run skips this, for a repository whose CI does not run on the default branch. Without it, a
#      repository with no CI run on the default branch makes land.sh wait KIT_TRIES reads of KIT_WAIT seconds.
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
need_number "$pr"
no() { echo "NOT LANDED $pr: $*"; exit 1; }
R=$(repo); b=$(branch)
need_origin
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-land.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM

# 1. The ship record: posted by the logged-in user, for this head.
me=$(kit_login)
kit_gh pr view "$pr" -R "$R" --json comments -q '.comments[] | [.author.login, (.body | gsub("[\r\n\t]+"; " "))] | @tsv' >"$T/comments"
rec=$(awk -F'\t' -v me="$me" -v h="$sha" '$1 == me && index($2, "kit-ship: head=" h " ") == 1 { l = $2 } END { print l }' "$T/comments")
rec_rows=; rec_part=; rec_none=no; rec_issues=; rec_body=
if [ -n "$rec" ]; then
  rec_body=$(printf '%s\n' "$rec" | sed -n 's/.* body=\([^ ]*\).*/\1/p')
  rec_rows=$(printf '%s\n' "$rec" | sed -n 's/.* rows=\([^ ]*\).*/\1/p' | tr ',' ' ')
  rec_part=$(printf '%s\n' "$rec" | sed -n 's/.* part=\([^ ]*\).*/\1/p' | tr ',' ' ')
  rec_none=$(printf '%s\n' "$rec" | sed -n 's/.* none=\([^ ]*\).*/\1/p')
  rec_issues=$(printf '%s\n' "$rec" | sed -n 's/.* issues=\(.*\)$/\1/p')
  now_body=$(printf '%s' "$(kit_gh pr view "$pr" -R "$R" --json body -q .body)" | sha256)
  if [ "$now_body" != "$rec_body" ]; then
    echo "NOTE: the text of the pull request changed after ship: the plan follows the ship record (rows: ${rec_rows:-none}${rec_part:+; part: $rec_part}; issues: ${rec_issues:-none}), not the text"
  fi
fi

# 2. The review gate, decided by size and paths.
lines=$(( $(kit_gh pr view "$pr" -R "$R" --json additions -q .additions) + $(kit_gh pr view "$pr" -R "$R" --json deletions -q .deletions) ))
limit=$(pkey review_lines 40); paths=$(pkey review_paths '^\.github/')
kit_gh pr view "$pr" -R "$R" --json files -q '.files[].path' >"$T/files"
nfiles=$(wc -l <"$T/files" | tr -d ' ')
touched=$(grep -E "$paths" "$T/files" | head -1 || true)
author=$(kit_gh pr view "$pr" -R "$R" --json author -q .author.login)
kit_gh api "repos/$R/pulls/$pr/reviews" -q '.[] | "\(.commit_id) \(.user.login)"' >"$T/reviews"
# Only a review by the logged-in user, or by a login with write access to the repository, counts. On a public
# repository any GitHub account can post a review.
: >"$T/eligible"; outside=0
# shellcheck disable=SC2013  # logins hold no spaces
for l in $(awk -v h="$sha" '$1 == h { print $2 }' "$T/reviews" | sort -u); do
  if [ "$l" = "$me" ]; then echo "$l" >>"$T/eligible"; continue; fi
  perm=$(kit_gh api "repos/$R/collaborators/$l/permission" -q .permission 2>/dev/null || true)
  case $perm in admin|maintain|write) echo "$l" >>"$T/eligible" ;; *) outside=$((outside + 1)) ;; esac
done
[ "$outside" = 0 ] || echo "NOTE: $outside review(s) on this head are by logins without write permission on $R and do not count"
any=$(wc -l <"$T/eligible" | tr -d ' ')
other=$(grep -cvxF "$author" "$T/eligible" || true)
require_other=$(pkey require_other_reviewer no)
if [ "$any" != 0 ] && [ "$other" = 0 ]; then
  echo "NOTE: the only review on this head is by the pull request's author: the kit records the read but cannot prove it was independent"
fi
counted=$any; [ "$require_other" != yes ] || counted=$other
need=
[ "$lines" -le "$limit" ] || need="$lines changed lines, more than $limit"
[ -z "$touched" ] || need="it touches $touched"
[ "$nfiles" -lt 100 ] || need="100 or more files (the list GitHub returns may be cut short)"
[ "$(pkey require_review no)" != yes ] || need="products.$(product).require_review is yes"
if [ "$counted" = 0 ]; then
  if [ -n "$need" ]; then
    if [ "$any" != 0 ]; then no "$need: it needs a review by someone other than the author of the pull request on $sha"; fi
    no "$need: post an independent review on $sha first (reviews by logins without write permission do not count)"
  fi
  [ -n "$rec" ] || no "no ship record and no review on $sha: ship the pull request with ship.sh, or post a review (a review by a login without write permission does not count)"
fi

# 3. Merge only on green.
if [ "$dry" = 1 ]; then sh "$kit_dir/merge-when-green.sh" "$pr" "$sha" --dry-run || no "not green"; exit 0; fi
out=$(sh "$kit_dir/merge-when-green.sh" "$pr" "$sha" 2>&1) || no "$(printf '%s\n' "$out" | tail -1 | sed 's/^merge-when-green.sh: //')"
m=$(printf '%s\n' "$out" | tail -1 | sed -n 's/^MERGED //p')

# 4. On the default branch.
git fetch -q origin
git merge-base --is-ancestor "$m" "origin/$b" || no "merged as $m, but that commit is not on origin/$b"

# 5. The plan follows the merge, as the ship record says.
rc=0
url=$(kit_gh pr view "$pr" -R "$R" --json url -q .url); short=$(printf %s "$m" | cut -c1-8)
ids=$rec_rows
if [ -z "$rec" ]; then
  echo "no ship record: the plan is not updated: close the issues and mark the rows by hand"; rc=3
fi
for i in $rec_issues; do
  if [ "${i%#*}" != "$R" ]; then echo "issue $i: in another repository, not closed"; rc=3; continue; fi
  st=$(kit_gh issue view "${i#*#}" -R "$R" --json state -q .state 2>/dev/null || echo UNKNOWN)
  case $st in
    CLOSED) echo "issue $i: closed" ;;
    OPEN) if kit_gh issue close "${i#*#}" -R "$R" -c "Closed by $url ($short)." >/dev/null 2>&1; then echo "issue $i: closed by land"; else echo "issue $i: NOT closed"; rc=3; fi ;;
    *) echo "issue $i: cannot be read"; rc=3 ;;
  esac
  ids="$ids $(rows | awk -F'\t' -v i="$i" '$3 == i { print $1 }')"
done
# a row the record names as part stays part, even when a closed issue links it
for id in $(printf '%s\n' "$ids" | tr ' ' '\n' | sed '/^$/d' | sort -u | grep -vxF "$(printf '%s\n' "$rec_part" | tr ' ' '\n' | sed '/^$/d')" || true); do
  if sh "$kit_dir/mark-row.sh" "$id" "done" "$url ($short)." >/dev/null; then echo "row $id: done"; else echo "row $id: NOT marked"; rc=3; fi
done

for id in $rec_part; do
  if sh "$kit_dir/mark-row.sh" "$id" part "$url ($short)." >/dev/null; then echo "row $id: part done"; else echo "row $id: NOT marked"; rc=3; fi
done
[ -z "$rec" ] || [ "$rec_none" != yes ] || echo "row none: nothing to mark"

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
