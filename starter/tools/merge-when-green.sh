#!/bin/sh
# merge-when-green.sh: squash-merges a pull request only when the checks that decide passed on the reviewed head.
# Usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run] [--no-ci]
# The checks that decide, in this order (the tool prints which source it used):
#   1. the required checks GitHub names for the base: the required_status_checks of the rules of the branch
#      (api repos/<owner>/<repo>/rules/branches/<base>, every page) and of classic branch protection, where the
#      repository has it. Required workflows and code scanning rules are not read, nor the app a required check must
#      come from: GitHub still enforces them at the merge call, which then fails and says so;
#   2. when GitHub names none, or a read of it fails (said, never taken for "no rules"), products.<name>.required_checks
#      (names separated by commas; a name may hold spaces, for example "checks / starter");
#   3. with neither, every check, and at least products.<name>.min_checks (default 1) must pass, because a pull request
#      whose CI has not started yet shows few or none.
# With required checks (1 or 2) each must pass; while one runs or has not appeared it waits, and every other check that
# is red or still running is printed as a warning and does not hold the merge.
# It refuses: a short sha; a base that is not the default branch; a draft; a head that moved away from <sha>; no checks;
# a deciding check that failed, was cancelled, timed out, needs action or was skipped where it is required; every check
# skipped. While a deciding check runs it waits (KIT_WAIT seconds, at most KIT_TRIES reads).
# products.<name>.neutral_squash = yes (default no) makes the squash commit neutral, for a public repository whose
# pull request text should not enter the history: the subject is the title and the number ("<title> (#<n>)"), the
# body is empty. Not set: GitHub's own text.
# It reads checks only, never a review: land.sh has the review gate and calls this tool after it. Called by itself it merges
# a change whose reader said "not ready".
# A read of GitHub that fails or answers empty is said as such ("could not read ...: try again"), never taken for a fact:
# the checks are read again, three reads in all, KIT_WAIT seconds apart, before it gives up; "no checks" is said only
# when gh answers that the head has none ("no checks reported", after the same three reads). After the merge call GitHub
# may not have the state or the merge commit yet: a read of either that fails or answers empty is read again, three
# reads in all, KIT_READ_WAIT seconds apart (default 5), before exit 3.
# products.<name>.ci = none (a product without CI): it refuses, because no check is no green. land.sh calls it with
# --no-ci after it has read the local gate a ready review records on this head; the base, draft and head checks still run.
# --no-ci without that setting is a usage error.
# It never uses --admin, never turns a check off, never force pushes.
# The last line is "MERGED <merge commit>" or the reason for no merge. Exit: 0 merged, 1 not, 2 usage error, 3 the merge
# call ran but its state or merge commit could not be read (it may be merged: check it).
set -eu
. "$(dirname "$0")/lib.sh"
pr=; sha=; noci=0
for a in "$@"; do
  case $a in --dry-run) dry=1 ;; --no-ci) noci=1 ;; -*) echo "usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run] [--no-ci]" >&2; exit 2 ;;
    *) if [ -z "$pr" ]; then pr=$a; else sha=$a; fi ;; esac
done
[ -n "$sha" ] || { echo "usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run] [--no-ci]" >&2; exit 2; }
need_number "$pr"
printf '%s' "$sha" | grep -qE '^[0-9a-f]{40}$' || die "give the full 40-character head sha, not $sha"
R=$(repo); b=$(branch); min=$(pkey min_checks 1); required=$(pkey required_checks ""); neutral=$(pkey neutral_squash no)
case $neutral in yes|no) ;; *) die "products.$(product).neutral_squash is \"$neutral\": write yes or no" ;; esac
ci=$(ci_mode) || die "$ci"
if [ "$ci" = none ] && [ "$noci" = 0 ]; then die "products.$(product).ci is none: no check can be green, so land.sh merges it after it has read the local gate of a ready review. No merge"; fi
if [ "$ci" != none ] && [ "$noci" = 1 ]; then echo "--no-ci is for a product whose products.$(product).ci is none" >&2; exit 2; fi
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-green.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
# field <name>: one field of the pull request. A read that fails or answers empty is made again (gh_read); one that
# still has no answer stops the tool and says so.
field() {
  _v=$(gh_read pr view "$pr" -R "$R" --json "$1" -q ".$1") || _v=
  [ -n "$_v" ] || die "could not read the $1 of pull request $pr: try again. No merge"
  printf '%s\n' "$_v"
}
# read_checks: the checks of the head as lines "<state> <name>" in $states, empty when gh says the head has none.
# A failed or empty answer, and "no checks reported", are read again: three reads in all.
read_checks() {
  _n=0
  while :; do
    _rc=0; states=$(kit_gh pr checks "$pr" -R "$R" --json name,state -q '.[] | "\(.state) \(.name)"' 2>"$T/err") || _rc=$?
    # gh exits 8 while a check runs (pending); its answer is still the list.
    if [ -n "$states" ] && { [ "$_rc" = 0 ] || [ "$_rc" = 8 ]; }; then return 0; fi
    _none=0; if [ "$_rc" = 1 ] && [ -z "$states" ] && grep -q 'no checks reported' "$T/err"; then _none=1; fi
    _n=$((_n + 1))
    if [ "$_n" -ge 3 ]; then
      [ "$_none" = 0 ] || { states=; return 0; }
      _why=$(head -1 "$T/err" | cut -c1-120); [ -n "$_why" ] || _why="an empty answer"
      die "could not read the checks of $sha after $_n reads (the last one: $_why): try again. No merge"
    fi
    sleep "${KIT_WAIT:-30}"
  done
}
base=$(field baseRefName)
[ "$base" = "$b" ] || die "the base is $base, not $b: no merge"
draft=$(field isDraft)
[ "$draft" = false ] || die "still a draft: no merge"
# gh_names <label> <path> <filter>: the check names one read of GitHub gives, every page of it, one per line, in $names;
# a read that fails (also on a later page) or answers nothing adds "could not read <label> (<why>)" to $why. Each page
# starts with a marker line, so an empty answer is told apart from a page with no name. Branch protection that is not
# there is no failure.
why=; mark=kit-page-read
gh_names() {
  _rc=0; _out=$(kit_gh api "$2" --paginate -q "\"$mark\", ($3)" 2>"$T/err") || _rc=$?
  if [ "$_rc" = 0 ] && [ "$(printf '%s\n' "$_out" | head -1)" = "$mark" ]; then
    names=$(printf '%s\n' "$_out" | grep -vxF "$mark" || true); return 0
  fi
  names=
  if grep -q 'Branch not protected' "$T/err"; then return 0; fi
  _e=$(head -1 "$T/err" | cut -c1-120); [ -n "$_e" ] || _e="an empty answer"
  why="${why:+$why; }could not read $1 ($_e)"
}
# The required checks: from GitHub, else from products.<name>.required_checks, else none (every check decides).
# reqs: one required check name per line (names in required_checks are separated by commas and may hold spaces).
reqs=$(printf '%s\n' "$required" | tr ',' '\n' | sed 's/^ *//; s/ *$//; /^$/d')
if [ "$noci" = 0 ]; then
  gh_names "the rules of $b" "repos/$R/rules/branches/$b?per_page=100" '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]?.context'
  rnames=$names
  gh_names "the branch protection of $b" "repos/$R/branches/$b/protection/required_status_checks" '.contexts[]?, .checks[]?.context'
  pnames=$names
  gnames=$(printf '%s\n%s\n' "$rnames" "$pnames" | sed '/^$/d' | sort -u)
  if [ -n "$gnames" ]; then
    if [ -n "$rnames" ] && [ -n "$pnames" ]; then from="the rules and the branch protection of $b"
    elif [ -n "$rnames" ]; then from="the rules of $b"; else from="the branch protection of $b"; fi
    [ -z "$why" ] || echo "$kit_name: $why: the checks GitHub did name decide" >&2
    reqs=$gnames
    say "required checks from GitHub ($from): $(printf '%s\n' "$reqs" | paste -sd, - | sed 's/,/, /g')"
  else
    [ -n "$why" ] || why="GitHub names no required check for $b"
    if [ -n "$reqs" ]; then
      say "required checks from products.$(product).required_checks, because $why: $(printf '%s\n' "$reqs" | paste -sd, - | sed 's/,/, /g')"
    else
      say "the checks that decide: every check, because $why and products.$(product).required_checks is not set"
    fi
  fi
fi
req_names() { printf '%s\n' "$reqs" | sed '/^$/d'; }
# deciding: the lines of $states whose check decides (every check when none is required); with "others", the rest.
deciding() {
  if [ -z "$reqs" ]; then [ "${1:-}" = others ] || printf '%s\n' "$states"; return 0; fi
  req_names >"$T/req"
  printf '%s\n' "$states" | awk -v o="${1:-}" 'NR == FNR { r[$0] = 1; next }
    { s = $0; sub(/^[A-Z_]+ /, "", s); if ((s in r) != (o == "others")) print }' "$T/req" -
}
tries=0
while :; do
  head=$(field headRefOid)
  [ "$head" = "$sha" ] || die "the head is $head, not $sha: read the new head, then try again. No merge"
  [ "$noci" = 0 ] || break
  read_checks
  [ -n "$states" ] || die "no checks on $sha: no merge"
  missing=$(req_names | while IFS= read -r c; do
    printf '%s\n' "$states" | awk -v c="$c" '{ s = $0; sub(/^[A-Z_]+ /, "", s); if (s == c) f = 1 } END { exit !f }' || { printf '%s\n' "$c"; break; }
  done)
  if [ -n "$missing" ] || deciding | grep -qE '^(PENDING|IN_PROGRESS|QUEUED|WAITING|REQUESTED|EXPECTED) '; then
    tries=$((tries + 1))
    if [ "$tries" -ge "${KIT_TRIES:-120}" ]; then
      [ -z "$missing" ] || die "required check $missing has not appeared after $tries reads: no merge"
      die "checks still running after $tries reads: no merge"
    fi
    sleep "${KIT_WAIT:-30}"; continue
  fi
  break
done
if [ "$noci" = 1 ]; then
  passed="no CI: the local gate of the review"
else
  red=$(deciding | grep -vE '^(SUCCESS|SKIPPED|NEUTRAL) ' || true)
  [ -z "$red" ] || { printf '%s\n' "$red" >&2; die "not green: no merge"; }
  deciding others | grep -vE '^(SUCCESS|SKIPPED|NEUTRAL) ' | while IFS= read -r l; do
    echo "$kit_name: not required, does not hold the merge: $l" >&2
  done || true
  pass=$(deciding | grep -c '^SUCCESS ' || true)
  [ -n "$reqs" ] || [ "$pass" -ge "$min" ] || die "$pass passing checks, fewer than $min: CI has not really run. No merge"
  notpass=$(req_names | while IFS= read -r c; do printf '%s\n' "$states" | grep -qxF "SUCCESS $c" || { printf '%s\n' "$c"; break; }; done)
  [ -z "$notpass" ] || die "required check $notpass is not passing: no merge"
  [ -n "$reqs" ] || say "only $pass passing checks are needed (min_checks $min): name the required checks on GitHub (rules or branch protection of $b), or set products.$(product).required_checks to the names of the checks that must pass"
  passed="$pass checks passed"
fi
if [ "$dry" = 1 ]; then echo "dry-run: would squash-merge $R#$pr at $sha ($passed)"; exit 0; fi
if [ "$neutral" = yes ]; then
  ttl=$(field title)
  kit_gh pr merge "$pr" -R "$R" --squash --match-head-commit "$sha" --subject "$ttl (#$pr)" --body "" >/dev/null 2>&1 || true
else
  kit_gh pr merge "$pr" -R "$R" --squash --match-head-commit "$sha" >/dev/null 2>&1 || true
fi
# The state and the merge commit after the merge call: GitHub may not have them yet, so a read that fails or answers
# empty is read again (gh_read). One that still has no answer is no answer: exit 3, the change may be merged.
state=$(gh_read pr view "$pr" -R "$R" --json state -q .state) || state=
[ -n "$state" ] || { echo "$kit_name: could not read the state of pull request $pr after the merge call: check it on GitHub, it may be merged" >&2; exit 3; }
[ "$state" = MERGED ] || die "pull request $pr is $state after the merge call: not merged"
mc=$(gh_read pr view "$pr" -R "$R" --json mergeCommit -q .mergeCommit.oid) || mc=
[ -n "$mc" ] || { echo "$kit_name: pull request $pr is merged, but could not read the merge commit of pull request $pr: check it on GitHub" >&2; exit 3; }
echo "MERGED $mc"
