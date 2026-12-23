#!/bin/sh
# merge-when-green.sh: squash-merges a pull request only when its checks passed on the reviewed head.
# Usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run] [--no-ci] [--without-check "<name>=<reason>"]...
# Every check on the head decides, required or not: one that failed, was cancelled, timed out, needs action, failed to
# start or ended in an error holds the merge, and while one is pending, queued or running the tool waits (KIT_WAIT
# seconds, at most KIT_TRIES reads). Every check skipped is no pass.
# The required checks must also be there and pass (skipped is not a pass). They are, in this order (the tool prints
# which source it used):
#   1. the required checks GitHub names for the base: the required_status_checks of the rules of the branch
#      (api repos/<owner>/<repo>/rules/branches/<base>, every page) and of classic branch protection, where the
#      repository has it. Required workflows and code scanning rules are not read, nor the app a required check must
#      come from: GitHub still enforces them at the merge call, which then fails and says so. The answer 403 that
#      GitHub gives a private repository on a plan without rules ("Upgrade to GitHub Pro or make this repository
#      public") is "no rules known", and the tool says so; any other read that fails stops the merge, a 403 for a rate
#      limit or for a token without the right included, each with its own reason;
#   2. when GitHub names none, products.<name>.required_checks (names separated by commas; a name may hold spaces, for
#      example "checks / starter");
#   3. with neither, no check is required, and at least products.<name>.min_checks (default 1) must pass, because a pull
#      request whose CI has not started yet shows few or none.
# A required check that has not appeared is waited for while another check runs. When no check runs on two reads in a
# row and it is still missing, the tool stops: "required check <name> never ran on <head>: was the job renamed or
# removed?".
# --without-check "<name>=<reason>" (may be given more than once) passes one check that is not required and never got a
# runner: it is cancelled or queued, and its link is a GitHub Actions job of this repository, for this head and this
# name, with no runner and no step. The name must be the check's name exactly; a name that is not a check on the head is
# refused at the first read of the checks. The tool prints each such check, and before the merge call it posts a comment on
# the pull request that names the head, each check and its reason (public on a public repository). Naming a required
# check, a check that is not on the head or a check in any other state is a refusal.
# It refuses: a short sha; a base that is not the default branch; a draft; a head that moved away from <sha>; no checks.
# products.<name>.neutral_squash = yes (default no) makes the squash commit neutral, for a public repository whose
# pull request text should not enter the history: the subject is the title and the number ("<title> (#<n>)"), the
# body is empty. Not set: GitHub's own text.
# It reads checks only, never a review: land.sh has the review gate and calls this tool after it. Called by itself it merges
# a change whose reader said "not ready".
# A read of GitHub that fails or answers empty is said as such ("could not read ...: try again"), never taken for a fact:
# the checks are read again, three reads in all, KIT_WAIT seconds apart, before it gives up; "no checks" is said only
# when gh answers that the head has none ("no checks reported", after the same three reads). After the merge call GitHub
# may not have the state or the merge commit yet: a read of either that fails or answers empty is read again, three
# reads in all, KIT_READ_WAIT seconds apart (default 5), before exit 3. The comment that names the checks passed without,
# and the merge call, are writes: one that fails is read back first and made again only when it did not take place,
# three times in all (write_sure in lib.sh).
# products.<name>.ci = none (a product without CI): it refuses, because no check is no green. land.sh calls it with
# --no-ci after it has read the local gate a ready review records on this head; the base, draft and head checks still run.
# --no-ci without that setting, or with --without-check, is a usage error.
# It never uses --admin, never turns a check off, never force pushes.
# The last line is "MERGED <merge commit>" or the reason for no merge. Exit: 0 merged, 1 not, 2 usage error, 3 the merge
# call ran but its state or merge commit could not be read (it may be merged: check it).
set -eu
. "$(dirname "$0")/lib.sh"
usage='usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run] [--no-ci] [--without-check "<name>=<reason>"]...'
tab=$(printf '\t'); nl='
'
# wo: the checks named with --without-check, one "<name><tab><reason>" a line. A name or reason that is empty or holds a
# tab or a line break is a usage error.
pr=; sha=; noci=0; wo=; next=
for a in "$@"; do
  if [ -n "$next" ]; then
    next=; n=${a%%=*}; r=${a#*=}
    case $a in *"$tab"*|*"$nl"*) n= ;; *=*) ;; *) n= ;; esac
    { [ -n "$n" ] && [ -n "$r" ]; } || { echo "$usage" >&2; exit 2; }
    wo="$wo$n$tab$r$nl"; continue
  fi
  case $a in --dry-run) dry=1 ;; --no-ci) noci=1 ;; --without-check) next=1 ;; -*) echo "$usage" >&2; exit 2 ;;
    *) if [ -z "$pr" ]; then pr=$a; else sha=$a; fi ;; esac
done
{ [ -z "$next" ] && [ -n "$sha" ]; } || { echo "$usage" >&2; exit 2; }
need_number "$pr"
printf '%s' "$sha" | grep -qE '^[0-9a-f]{40}$' || die "give the full 40-character head sha, not $sha"
R=$(repo); b=$(branch); min=$(pkey min_checks 1); required=$(pkey required_checks ""); neutral=$(pkey neutral_squash no)
case $neutral in yes|no) ;; *) die "products.$(product).neutral_squash is \"$neutral\": write yes or no" ;; esac
ci=$(ci_mode) || die "$ci"
if [ "$ci" = none ] && [ "$noci" = 0 ]; then die "products.$(product).ci is none: no check can be green, so land.sh merges it after it has read the local gate of a ready review. No merge"; fi
if [ "$ci" != none ] && [ "$noci" = 1 ]; then echo "--no-ci is for a product whose products.$(product).ci is none" >&2; exit 2; fi
if [ "$noci" = 1 ] && [ -n "$wo" ]; then echo "--without-check passes a check, and --no-ci reads none. $usage" >&2; exit 2; fi
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-green.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
printf '%s' "$wo" >"$T/wo.full"; cut -f1 "$T/wo.full" >"$T/wo"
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
# gh_names <label> <path> <filter>: the check names one read of GitHub gives, every page of it, one per line, in $names.
# Each page starts with a marker line, so an empty answer is told apart from a page with no name. Branch protection
# that is not there is no failure; the answer 403 of a plan without rules is no rules known, noted in $no403. Any other
# read that fails (also on a later page) or answers nothing stops the tool: a 403 for a rate limit, a 403 for a token
# without the right, and every other answer, each with its reason.
no403=; mark=kit-page-read
gh_names() {
  _rc=0; _out=$(kit_gh api "$2" --paginate -q "\"$mark\", ($3)" 2>"$T/err") || _rc=$?
  if [ "$_rc" = 0 ] && [ "$(printf '%s\n' "$_out" | head -1)" = "$mark" ]; then
    names=$(printf '%s\n' "$_out" | grep -vxF "$mark" || true); return 0
  fi
  names=
  if grep -q 'Branch not protected' "$T/err"; then return 0; fi
  _e=$(head -1 "$T/err" | cut -c1-120); [ -n "$_e" ] || _e="an empty answer"
  if grep -q '(HTTP 403)' "$T/err"; then
    if grep -qi 'rate limit' "$T/err"; then die "GitHub answered 403 for $1: a rate limit ($_e): try again later. No merge"; fi
    if grep -qiE 'upgrade to github pro|make this repository public' "$T/err"; then no403="${no403:+$no403 and }for $1"; return 0; fi
    die "could not read $1: GitHub answered 403 ($_e): give the token the right to read it. No merge"
  fi
  die "could not read $1 ($_e): try again. No merge"
}
# The required checks: from GitHub, else from products.<name>.required_checks, else none.
# reqs: one required check name per line (names in required_checks are separated by commas and may hold spaces).
reqs=$(printf '%s\n' "$required" | tr ',' '\n' | sed 's/^ *//; s/ *$//; /^$/d')
if [ "$noci" = 0 ]; then
  gh_names "the rules of $b" "repos/$R/rules/branches/$b?per_page=100" '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]?.context'
  rnames=$names
  gh_names "the branch protection of $b" "repos/$R/branches/$b/protection/required_status_checks" '.contexts[]?, .checks[]?.context'
  pnames=$names
  gnames=$(printf '%s\n%s\n' "$rnames" "$pnames" | sed '/^$/d' | sort -u)
  why="GitHub names no required check for $b"
  [ -z "$no403" ] || why="GitHub answered 403 $no403 (no rules to read on the plan of this repository)"
  if [ -n "$gnames" ]; then
    if [ -n "$rnames" ] && [ -n "$pnames" ]; then from="the rules and the branch protection of $b"
    elif [ -n "$rnames" ]; then from="the rules of $b"; else from="the branch protection of $b"; fi
    reqs=$gnames
    say "required checks from GitHub ($from): $(printf '%s\n' "$reqs" | paste -sd, - | sed 's/,/, /g')"
    [ -z "$no403" ] || say "$why"
  elif [ -n "$reqs" ]; then
    say "required checks from products.$(product).required_checks, because $why: $(printf '%s\n' "$reqs" | paste -sd, - | sed 's/,/, /g')"
  else
    say "no check is required, because $why and products.$(product).required_checks is not set: every check decides, and at least $min must pass"
  fi
fi
req_names() { printf '%s\n' "$reqs" | sed '/^$/d'; }
if [ -s "$T/wo" ]; then
  r=$(req_names | grep -xF -f "$T/wo" | head -1 || true)
  [ -z "$r" ] || die "\"$r\" is a required check: --without-check passes only a check that is not required. No merge"
fi
# live: the lines of $states, without the checks named with --without-check (those are proved below).
live() {
  if [ -s "$T/wo" ]; then
    printf '%s\n' "$states" | awk 'NR == FNR { w[$0] = 1; next } { s = $0; sub(/^[A-Z_]+ /, "", s); if (!(s in w)) print }' "$T/wo" -
  else printf '%s\n' "$states"; fi
}
never_ran="required check %s never ran on $sha: was the job renamed or removed? No merge"
tries=0; settled=0
while :; do
  head=$(field headRefOid)
  [ "$head" = "$sha" ] || die "the head is $head, not $sha: read the new head, then try again. No merge"
  [ "$noci" = 0 ] || break
  read_checks
  [ -n "$states" ] || die "no checks on $sha: no merge"
  if [ -s "$T/wo" ]; then
    absent=$(printf '%s\n' "$states" | awk 'NR == FNR { s = $0; sub(/^[A-Z_]+ /, "", s); h[s] = 1; next } !($0 in h) { print; exit }' - "$T/wo")
    [ -z "$absent" ] || die "\"$absent\" is not a check on $sha: no merge"
  fi
  missing=$(req_names | while IFS= read -r c; do
    printf '%s\n' "$states" | awk -v c="$c" '{ s = $0; sub(/^[A-Z_]+ /, "", s); if (s == c) f = 1 } END { exit !f }' || { printf '%s\n' "$c"; break; }
  done)
  running=0; if live | grep -qE '^(PENDING|IN_PROGRESS|QUEUED|WAITING|REQUESTED|EXPECTED) '; then running=1; fi
  if [ -n "$missing" ] || [ "$running" = 1 ]; then
    tries=$((tries + 1))
    # A required check that is missing while nothing else runs, on two reads in a row: it will not come.
    if [ -n "$missing" ] && [ "$running" = 0 ]; then settled=$((settled + 1)); else settled=0; fi
    # shellcheck disable=SC2059  # the format holds the head sha only
    [ "$settled" -lt 2 ] || die "$(printf "$never_ran" "$missing")"
    if [ "$tries" -ge "${KIT_TRIES:-120}" ]; then
      # shellcheck disable=SC2059
      [ "$settled" = 0 ] || die "$(printf "$never_ran" "$missing")"
      [ -z "$missing" ] || die "required check $missing has not appeared after $tries reads: no merge"
      die "checks still running after $tries reads: no merge"
    fi
    sleep "${KIT_WAIT:-30}"; continue
  fi
  break
done
# without: what the comment on the pull request says of the checks passed without, "<name>" (<state>): <reason>.
without=
if [ "$noci" = 1 ]; then
  passed="no CI: the local gate of the review"
else
  if [ -s "$T/wo" ]; then
    # Each named check, by its exact name: every line of it is cancelled or queued, and its link is a job of GitHub Actions in this
    # repository, for this head and this name, that is queued or was cancelled with no runner and no step.
    _rc=0; kit_gh pr checks "$pr" -R "$R" --json name,state,link -q '.[] | "\(.state)\t\(.name)\t\(.link)"' >"$T/links" 2>"$T/err" || _rc=$?
    case $_rc in 0|8) ;; *) die "could not read the links of the checks of $sha ($(head -1 "$T/err" | cut -c1-120)): try again. No merge" ;; esac
    lr=$(printf '%s' "$R" | tr '[:upper:]' '[:lower:]')
    while IFS=$tab read -r n why; do
      N=$n awk -F'\t' '$2 == ENVIRON["N"]' "$T/links" >"$T/one"
      [ -s "$T/one" ] || die "\"$n\" is not a check on $sha: no merge"
      # The link comes last: tab is a blank for read, so an empty first field would shift the others.
      while IFS=$tab read -r st _ link; do
        case $st in CANCELLED|QUEUED) ;;
          *) die "\"$n\" is $st on $sha: --without-check passes only a check that is cancelled or queued and never got a runner. No merge" ;; esac
        job=$(printf '%s\n' "$link" | sed -n 's#^https://github\.com/\([^/]*/[^/]*\)/actions/runs/[0-9][0-9]*/job/\([0-9][0-9]*\)\(?.*\)\{0,1\}$#\1 \2#p')
        { [ -n "$job" ] && [ "$(printf '%s' "${job% *}" | tr '[:upper:]' '[:lower:]')" = "$lr" ]; } ||
          die "cannot show that \"$n\" never got a runner: its link is not a job of $R (${link:-no link}). No merge"
        id=${job#* }
        j=$(gh_read api "repos/$R/actions/jobs/$id" -q '[(.name // "-"), (.head_sha // "-"), (.status // "-"), (.conclusion // "-"),
          ((.runner_id // 0) | tostring), (if (.runner_name // "") == "" then "-" else .runner_name end), ((.steps // []) | length | tostring)] | @tsv' </dev/null) ||
          die "could not read the job of \"$n\" (repos/$R/actions/jobs/$id): try again. No merge"
        IFS=$tab read -r jn jh js jc jrid jrn jst <<EOF
$j
EOF
        { [ "$jn" = "$n" ] && [ "$jh" = "$sha" ]; } || die "job $id is not the job of \"$n\" on $sha (it is \"$jn\" on $jh): no merge"
        { [ "$jrid" = 0 ] && [ "$jrn" = - ] && [ "$jst" = 0 ]; } ||
          die "\"$n\" got a runner or ran a step (job $id: runner $jrn, $jst steps): --without-check passes only a check that never got a runner. No merge"
        case $st/$js/$jc in QUEUED/queued/-|CANCELLED/completed/cancelled) ;;
          *) die "\"$n\" is $st, but its job $id is $js (conclusion $jc): no merge" ;; esac
        was=$st
      done <"$T/one"
      say "passes without the check \"$n\", which never got a runner: $why"
      without="$without${without:+; }\"$n\" ($was): $why"
    done <"$T/wo.full"
  fi
  red=$(live | grep -vE '^(SUCCESS|SKIPPED|NEUTRAL) ' || true)
  [ -z "$red" ] || { printf '%s\n' "$red" >&2; die "not green: no merge"; }
  pass=$(live | grep -c '^SUCCESS ' || true)
  [ -n "$reqs" ] || [ "$pass" -ge "$min" ] || die "$pass passing checks, fewer than $min: CI has not really run. No merge"
  notpass=$(req_names | while IFS= read -r c; do printf '%s\n' "$states" | grep -qxF "SUCCESS $c" || { printf '%s\n' "$c"; break; }; done)
  [ -z "$notpass" ] || die "required check $notpass is not passing: no merge"
  [ -n "$reqs" ] || say "only $pass passing checks are needed (min_checks $min): name the required checks on GitHub (rules or branch protection of $b), or set products.$(product).required_checks to the names of the checks that must pass"
  passed="$pass checks passed${without:+, and without: $without}"
fi
if [ "$dry" = 1 ]; then echo "dry-run: would squash-merge $R#$pr at $sha ($passed)"; exit 0; fi
# The record of the checks passed without comes before the merge call, so no merge happens without it.
if [ -n "$without" ]; then
  comment_sure "$pr" "merge-when-green: merging $sha without the checks that are not required and never got a runner: $without" >/dev/null 2>&1 ||
    die "could not post the checks passed without on pull request $pr (three tries, each read back): no merge"
fi
# A merge call that fails is read back (the state) before it is made again, three calls in all (write_sure in lib.sh).
merged() { [ "$(kit_gh pr view "$pr" -R "$R" --json state -q .state 2>/dev/null)" = MERGED ]; }
if [ "$neutral" = yes ]; then
  ttl=$(field title)
  write_sure merged kit_gh pr merge "$pr" -R "$R" --squash --match-head-commit "$sha" --subject "$ttl (#$pr)" --body "" >/dev/null 2>&1 || true
else
  write_sure merged kit_gh pr merge "$pr" -R "$R" --squash --match-head-commit "$sha" >/dev/null 2>&1 || true
fi
# The state and the merge commit after the merge call: GitHub may not have them yet, so a read that fails or answers
# empty is read again (gh_read). One that still has no answer is no answer: exit 3, the change may be merged.
state=$(gh_read pr view "$pr" -R "$R" --json state -q .state) || state=
[ -n "$state" ] || { echo "$kit_name: could not read the state of pull request $pr after the merge call: check it on GitHub, it may be merged" >&2; exit 3; }
[ "$state" = MERGED ] || die "pull request $pr is $state after the merge call: not merged"
mc=$(gh_read pr view "$pr" -R "$R" --json mergeCommit -q .mergeCommit.oid) || mc=
[ -n "$mc" ] || { echo "$kit_name: pull request $pr is merged, but could not read the merge commit of pull request $pr: check it on GitHub" >&2; exit 3; }
echo "MERGED $mc"
