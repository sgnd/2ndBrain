#!/bin/sh
# merge-when-green.sh: squash-merges a pull request only when every check on the reviewed head passed.
# Usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run]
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
# It never uses --admin, never turns a check off, never force pushes.
# The last line is "MERGED <merge commit>" or the reason for no merge. Exit: 0 merged, 1 not, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
pr=; sha=
for a in "$@"; do
  case $a in --dry-run) dry=1 ;; -*) echo "usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run]" >&2; exit 2 ;;
    *) if [ -z "$pr" ]; then pr=$a; else sha=$a; fi ;; esac
done
[ -n "$sha" ] || { echo "usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run]" >&2; exit 2; }
need_number "$pr"
printf '%s' "$sha" | grep -qE '^[0-9a-f]{40}$' || die "give the full 40-character head sha, not $sha"
R=$(repo); b=$(branch); min=$(pkey min_checks 1); required=$(pkey required_checks ""); neutral=$(pkey neutral_squash no)
case $neutral in yes|no) ;; *) die "products.$(product).neutral_squash is \"$neutral\": write yes or no" ;; esac
base=$(kit_gh pr view "$pr" -R "$R" --json baseRefName -q .baseRefName)
[ "$base" = "$b" ] || die "the base is $base, not $b: no merge"
[ "$(kit_gh pr view "$pr" -R "$R" --json isDraft -q .isDraft)" = false ] || die "still a draft: no merge"
# req_names: one required check name per line (names are separated by commas and may hold spaces).
req_names() { printf '%s\n' "$required" | tr ',' '\n' | sed 's/^ *//; s/ *$//; /^$/d'; }
tries=0
while :; do
  head=$(kit_gh pr view "$pr" -R "$R" --json headRefOid -q .headRefOid)
  [ "$head" = "$sha" ] || die "the head is $head, not $sha: read the new head, then try again. No merge"
  states=$(kit_gh pr checks "$pr" -R "$R" --json name,state -q '.[] | "\(.state) \(.name)"' 2>/dev/null || true)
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
red=$(printf '%s\n' "$states" | grep -vE '^(SUCCESS|SKIPPED|NEUTRAL) ' || true)
[ -z "$red" ] || { printf '%s\n' "$red" >&2; die "not green: no merge"; }
pass=$(printf '%s\n' "$states" | grep -c '^SUCCESS ' || true)
[ "$pass" -ge "$min" ] || die "$pass passing checks, fewer than $min: CI has not really run. No merge"
notpass=$(req_names | while IFS= read -r c; do printf '%s\n' "$states" | grep -qxF "SUCCESS $c" || { printf '%s\n' "$c"; break; }; done)
[ -z "$notpass" ] || die "required check $notpass is not passing: no merge"
[ -n "$required" ] || say "only $pass passing checks are needed (min_checks $min): set products.$(product).required_checks to the names of the checks that must pass"
if [ "$dry" = 1 ]; then echo "dry-run: would squash-merge $R#$pr at $sha ($pass checks passed)"; exit 0; fi
if [ "$neutral" = yes ]; then
  ttl=$(kit_gh pr view "$pr" -R "$R" --json title -q .title)
  kit_gh pr merge "$pr" -R "$R" --squash --match-head-commit "$sha" --subject "$ttl (#$pr)" --body "" >/dev/null 2>&1 || true
else
  kit_gh pr merge "$pr" -R "$R" --squash --match-head-commit "$sha" >/dev/null 2>&1 || true
fi
state=$(kit_gh pr view "$pr" -R "$R" --json state -q .state)
[ "$state" = MERGED ] || die "pull request $pr is $state after the merge call: not merged"
echo "MERGED $(kit_gh pr view "$pr" -R "$R" --json mergeCommit -q .mergeCommit.oid)"
