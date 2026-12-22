#!/bin/sh
# post-review.sh: posts an independent read's verdict on a pull request as a review, so the proof sits on the
# change. A comment review, because the account that opened a pull request cannot approve it.
# Usage: sh post-review.sh <pr number> <review file> [--dry-run]
# The file starts with a line "Verdict: <ready|ready after fixes|not ready>" and then says who read (a session
# or person that did not write the change), each finding with its severity and state, what was checked and
# what was not. land.sh reads that first line: "ready" opens its review gate, "ready after fixes" and "not
# ready" hold the change until the same reader posts "ready" or the head changes. In a public repository it holds the verdict and a summary only, never the detail of an open
# security finding, and it must pass the privacy gate.
# A "Verdict: ready" review is held to the lines land.sh asks of it (review_check in lib.sh) before it is posted: with
# products.<name>.require_skills_line = yes a line "Skills read: <names>" of its own (not a list item, not quoted), and
# with products.<name>.ci = none the local gate "Local gate: passed on <head sha>: <commands>". A review land.sh would
# not count is refused with the reason and the fix, so it never sits on the pull request. On a head that releases or
# deploys (walk_needed in lib.sh) a ready review needs a line of its own "Walk: <the flows walked and the edge cases> on
# <head sha>" too: the recorded walk of every real user flow and the edge-case list, with their results.
# The review is read back up to three times, KIT_READ_WAIT seconds apart (read_again in lib.sh): GitHub may not show
# it at once. Needs: gh. Exit: 0 posted, 1 refused or failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
pr=; f=
for a in "$@"; do
  case $a in --dry-run) dry=1 ;; -*) echo "usage: sh post-review.sh <pr number> <review file> [--dry-run]" >&2; exit 2 ;;
    *) if [ -z "$pr" ]; then pr=$a; else f=$a; fi ;; esac
done
[ -n "$f" ] || { echo "usage: sh post-review.sh <pr number> <review file> [--dry-run]" >&2; exit 2; }
need_number "$pr"
[ -s "$f" ] || die "no review text in $f"
head -1 "$f" | grep -qiE '^Verdict: *(ready|ready after fixes|not ready)$' ||
  die "the first line of $f is not 'Verdict: ready', 'Verdict: ready after fixes' or 'Verdict: not ready'"
R=$(repo)
[ "$(visibility)" != public ] || private_check "$f"
sha=$(kit_gh pr view "$pr" -R "$R" --json headRefOid -q .headRefOid)
printf '%s' "$sha" | grep -qE '^[0-9a-f]{40}$' || die "could not read the head of pull request $pr: nothing posted"
why=$(review_check "$f" "$sha") || die "$why: nothing posted"
if head -n 1 "$f" | grep -qiE '^Verdict: *ready$'; then
  walk=$(walk_needed "$pr" "$sha") || die "$walk: nothing posted"
  [ -z "$walk" ] || grep -qiE "^$(walk_line_re "$sha")" "$f" ||
    die "land.sh counts a ready review of this head only with a recorded walk, because $walk: write the flows walked and the edge cases, with their results, as a line of its own: Walk: <the flows walked and the edge cases> on $sha: nothing posted"
fi
author=$(kit_gh pr view "$pr" -R "$R" --json author -q .author.login)
if [ "$(kit_login)" = "$author" ]; then
  say "NOTE: you are the author of this pull request: this review records the read, but the kit cannot prove it is independent. GitHub does not let an author approve; with one account the same person wrote and read the change"
fi
if [ "$dry" = 1 ]; then echo "dry-run: would post $(wc -c <"$f" | tr -d ' ') characters on $R#$pr (head $sha)"; exit 0; fi
kit_gh pr review "$pr" -R "$R" --comment --body-file "$f" >/dev/null
last_review() {
  got=$(kit_gh api "repos/$R/pulls/$pr/reviews?per_page=100" --paginate -q '.[] | "\(.commit_id) \(.user.login)"' | tail -1 | cut -d' ' -f1) || got=
  [ "$got" = "$sha" ]
}
read_again last_review || die "GitHub shows the last review on $got, not on the head $sha"
echo "REVIEWED $R#$pr on head $sha"
