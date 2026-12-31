#!/bin/sh
# post-review.sh: posts an independent read's verdict on a pull request as a review, so the proof sits on the
# change. A comment review, because the account that opened a pull request cannot approve it.
# Usage: sh post-review.sh <pr number> <review file> [--dry-run]
# The file starts with a line "Verdict: <ready|ready after fixes|not ready>" and then says who read (a session
# or person that did not write the change), each finding with its severity and state, what was checked and
# what was not. land.sh reads that first line: "ready" opens its review gate, "ready after fixes" and "not
# ready" hold the change until the same reader posts "ready" or the head changes. In a public repository it holds the verdict and a summary only, never the detail of an open
# security finding, and it must pass the checks of public text (public_text_check in lib.sh: the privacy gate and the
# neutral words; with products.<name>.public_ids = no also no row ID, on any line, refused by the line, not the ID).
# The live title, branch name and text of the pull request get the same checks, so an edit made after ship.sh is seen.
# A "Verdict: ready" review is held to the lines land.sh asks of it (review_check in lib.sh) before it is posted: with
# products.<name>.require_skills_line = yes a line "Skills read: <names>" of its own (not a list item, not quoted), and
# with products.<name>.ci = none the local gate "Local gate: passed on <head sha>: <commands>". A review land.sh would
# not count is refused with the reason and the fix, so it never sits on the pull request. On a head that releases or
# deploys (walk_needed in lib.sh) a ready review needs a line of its own "Walk: <the flows walked and the edge cases> on
# <head sha>" too: the recorded walk of every real user flow and the edge-case list, with their results.
# When the walk is missing the refusal says why the "Walk:" line does not count and the form that does (walk_reason in
# lib.sh); "#", "##" or "###" and a blank may stand before "Walk:".
# With products.<name>.interface_paths (patterns for grep -E, separated by commas) a ready review of a change to such a
# file needs a line of its own "Interface: <what was looked at, at which widths and themes, and what was measured
# against the design> on <head sha>". A change that shows nothing new says that there: "Interface: nothing visible
# changes, only names of props, on <head sha>". The line stays in the posted review. Without the row nothing is asked.
# land.sh does not ask for it.
# A post that fails or times out is read back first (your reviews on the head, counted before the post): one that took
# place after all is not posted again; otherwise it is posted again, three times in all (write_sure in lib.sh), and then
# the tool prints the command that posts it by hand.
# The reads of the pull request (head, title, branch, text, author) are made again, three reads in all, KIT_READ_WAIT
# seconds apart, so a review posted right after ship.sh waits for GitHub to give the new pull request.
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
# With products.<name>.public_ids = no in a public repository (or when its visibility cannot be read) a row ID of the
# product, or of any other product of the organization file, anywhere in the review is refused; the refusal names
# the line, not the ID (id_lines in lib.sh).
vis=$(visibility)
( public_text_check "" "" "$f" "the review" ) || die "the review fails the checks of public text above: nothing posted"
head -1 "$f" | grep -qiE '^Verdict: *(ready|ready after fixes|not ready)$' ||
  die "the first line of $f is not 'Verdict: ready', 'Verdict: ready after fixes' or 'Verdict: not ready'"
R=$(repo)
# Right after ship.sh GitHub may not give the new pull request yet: each read is made again (gh_read in lib.sh).
sha=$(gh_read pr view "$pr" -R "$R" --json headRefOid -q .headRefOid) || sha=
printf '%s' "$sha" | grep -qE '^[0-9a-f]{40}$' || die "could not read the head of pull request $pr: nothing posted"
# The live title, branch and text of the pull request: an edit after ship.sh (gh pr edit, the web) is checked here.
if [ "$vis" = public ]; then
  T=$(mktemp -d "${TMPDIR:-/tmp}/kit-review.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
  live_title=$(gh_read pr view "$pr" -R "$R" --json title -q .title) || die "could not read the title of pull request $pr: nothing posted"
  live_branch=$(gh_read pr view "$pr" -R "$R" --json headRefName -q .headRefName) || die "could not read the branch of pull request $pr: nothing posted"
  gh_read -e pr view "$pr" -R "$R" --json body -q .body >"$T/body" || die "could not read the text of pull request $pr: nothing posted"
  ( public_text_check "$live_title" "$live_branch" "$T/body" "the text of pull request $pr" ) ||
    die "the title, branch or text of pull request $pr fails the checks of public text above (edited after ship.sh?): reword it with gh pr edit: nothing posted"
fi
why=$(review_check "$f" "$sha") || die "$why: nothing posted"
if head -n 1 "$f" | grep -qiE '^Verdict: *ready$'; then
  walk=$(walk_needed "$pr" "$sha") || die "$walk: nothing posted"
  if [ -n "$walk" ]; then
    code=$(walk_code "$f" "$sha")
    [ "$code" = walk ] ||
      die "land.sh counts a ready review of this head only with a recorded walk, because $walk, and $(walk_reason "$code" "$sha") Nothing posted"
  fi
fi
# interface_file: the first changed file that matches a pattern of products.<name>.interface_paths, or nothing. A read
# that fails or a pattern grep cannot read says so and returns 1.
interface_file() {
  _ip=$(pkey interface_paths "") || return 1
  [ -n "$_ip" ] || return 0
  _it=$(mktemp -d "${TMPDIR:-/tmp}/kit-interface.XXXXXX") || return 1
  # shellcheck disable=SC2016  # the backtick is a code mark of Markdown, not a command
  printf '%s\n' "$_ip" | tr ',' '\n' | sed 's/^[[:blank:]`]*//; s/[[:blank:]`]*$//' | sed '/^$/d' >"$_it/patterns"
  _ir=0
  if _im=$(pr_files "$pr" "$_it/files" .filename); then
    _ig=0; grep -E -f "$_it/patterns" "$_it/files" >"$_it/hit" || _ig=$?
    if [ "$_ig" -ge 2 ]; then echo "products.$(product).interface_paths is not a valid pattern (grep -E): $_ip"; _ir=1; else head -n 1 "$_it/hit"; fi
  else echo "$_im for the interface check"; _ir=1; fi
  rm -rf "${_it:?}"; return "$_ir"
}
if head -n 1 "$f" | grep -qiE '^Verdict: *ready$'; then
  ui=$(interface_file) || die "$ui: nothing posted"
  [ -z "$ui" ] || grep -qiE "^[[:blank:]]*[*_]{0,2}interface[*_]*:[*_[:blank:]]*[[:alnum:]].*[[:blank:]]on[[:blank:]]+$sha" "$f" ||
    die "the change touches $ui (products.$(product).interface_paths), and the review has no line of its own: Interface: <what was looked at, at which widths and themes, and what was measured against the design> on $sha (nothing visible changes: say that there, with the reason). Nothing posted"
fi
author=$(gh_read pr view "$pr" -R "$R" --json author -q .author.login) || die "could not read the author of pull request $pr: nothing posted"
me=$(kit_login)
if [ "$me" = "$author" ]; then
  say "NOTE: you are the author of this pull request: this review records the read, but the kit cannot prove it is independent. GitHub does not let an author approve; with one account the same person wrote and read the change"
fi
if [ "$dry" = 1 ]; then echo "dry-run: would post $(wc -c <"$f" | tr -d ' ') characters on $R#$pr (head $sha)"; exit 0; fi
# mine: how many reviews of yours are on the head. A post that fails is read back: one more than before means it took
# place after all, and it is not posted twice (write_sure in lib.sh).
mine() {
  _o=$(kit_gh api "repos/$R/pulls/$pr/reviews?per_page=100" --paginate -q '.[] | select(.commit_id == "'"$sha"'" and .user.login == "'"$me"'") | .id') || return 1
  printf '%s\n' "$_o" | grep -c '[0-9]' || true
}
before=$(mine) || die "cannot read the reviews of pull request $pr: nothing posted"
posted() { _m=$(mine) || return 1; [ "$_m" -gt "$before" ]; }
write_sure posted kit_gh pr review "$pr" -R "$R" --comment --body-file "$f" >/dev/null ||
  die "the review could not be posted (three tries, each read back): post it by hand: gh pr review $pr -R $R --comment --body-file $f"
last_review() {
  got=$(kit_gh api "repos/$R/pulls/$pr/reviews?per_page=100" --paginate -q '.[] | "\(.commit_id) \(.user.login)"' | tail -1 | cut -d' ' -f1) || got=
  [ "$got" = "$sha" ]
}
read_again last_review || die "GitHub shows the last review on $got, not on the head $sha"
echo "REVIEWED $R#$pr on head $sha"
