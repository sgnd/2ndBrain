#!/bin/sh
# merge-when-green.sh: squash-merges a pull request only when every check on the reviewed head passed.
# Usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run] [--no-ci]
# It refuses: a short sha; a base that is not the default branch; a draft; a head that moved away from <sha>;
# no checks, or fewer passing checks than products.<name>.min_checks (default 1), because a pull request whose
# CI has not started yet shows few or none; a check named in products.<name>.required_checks (names separated by
# commas; a name may hold spaces, for example "checks / starter") that has not passed or has not appeared; any check that failed, was cancelled, timed out or needs action;
# every check skipped. Set required_checks to the names of the checks that must pass: with only min_checks, the
# first of several checks to turn green can be enough on a repository without branch protection. While a check runs it waits (KIT_WAIT seconds, at most KIT_TRIES reads).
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
# field <name>: one field of the pull request. A read that fails or answers empty stops the tool and says so.
field() {
  _v=$(kit_gh pr view "$pr" -R "$R" --json "$1" -q ".$1") || _v=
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
# req_names: one required check name per line (names are separated by commas and may hold spaces).
req_names() { printf '%s\n' "$required" | tr ',' '\n' | sed 's/^ *//; s/ *$//; /^$/d'; }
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
  if [ -n "$missing" ] || printf '%s\n' "$states" | grep -qE '^(PENDING|IN_PROGRESS|QUEUED|WAITING|REQUESTED|EXPECTED) '; then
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
  red=$(printf '%s\n' "$states" | grep -vE '^(SUCCESS|SKIPPED|NEUTRAL) ' || true)
  [ -z "$red" ] || { printf '%s\n' "$red" >&2; die "not green: no merge"; }
  pass=$(printf '%s\n' "$states" | grep -c '^SUCCESS ' || true)
  [ "$pass" -ge "$min" ] || die "$pass passing checks, fewer than $min: CI has not really run. No merge"
  notpass=$(req_names | while IFS= read -r c; do printf '%s\n' "$states" | grep -qxF "SUCCESS $c" || { printf '%s\n' "$c"; break; }; done)
  [ -z "$notpass" ] || die "required check $notpass is not passing: no merge"
  [ -n "$required" ] || say "only $pass passing checks are needed (min_checks $min): set products.$(product).required_checks to the names of the checks that must pass"
  passed="$pass checks passed"
fi
if [ "$dry" = 1 ]; then echo "dry-run: would squash-merge $R#$pr at $sha ($passed)"; exit 0; fi
if [ "$neutral" = yes ]; then
  ttl=$(kit_gh pr view "$pr" -R "$R" --json title -q .title)
  kit_gh pr merge "$pr" -R "$R" --squash --match-head-commit "$sha" --subject "$ttl (#$pr)" --body "" >/dev/null 2>&1 || true
else
  kit_gh pr merge "$pr" -R "$R" --squash --match-head-commit "$sha" >/dev/null 2>&1 || true
fi
# read_after <field> <filter>: a field read after the merge call. One that fails or answers empty is read again (GitHub
# may not have it yet), three reads in all; it prints the last answer, empty when none came.
read_after() {
  _n=0
  while :; do
    _v=$(kit_gh pr view "$pr" -R "$R" --json "$1" -q "$2") || _v=
    _n=$((_n + 1))
    if [ -n "$_v" ] || [ "$_n" -ge 3 ]; then printf '%s\n' "$_v"; return 0; fi
    sleep "${KIT_READ_WAIT:-5}"
  done
}
# After the merge call a read that still fails or answers empty is no answer: exit 3, the change may be merged.
state=$(read_after state .state)
[ -n "$state" ] || { echo "$kit_name: could not read the state of pull request $pr after the merge call: check it on GitHub, it may be merged" >&2; exit 3; }
[ "$state" = MERGED ] || die "pull request $pr is $state after the merge call: not merged"
mc=$(read_after mergeCommit .mergeCommit.oid)
[ -n "$mc" ] || { echo "$kit_name: pull request $pr is merged, but could not read the merge commit of pull request $pr: check it on GitHub" >&2; exit 3; }
echo "MERGED $mc"
