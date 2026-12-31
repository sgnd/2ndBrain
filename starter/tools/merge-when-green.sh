#!/bin/sh
# merge-when-green.sh: squash-merges a pull request only when its checks passed on the reviewed head.
# Usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run | --wait] [--no-ci] [--without-check "<name>=<reason>"]...
#          [--reruns <n>] [--rerun-wait <seconds>]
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
# runner: it is cancelled, queued, or failed with no runner and no step, and its link is a GitHub Actions job of this
# repository, for this head and this name, with no runner and no step (without_job in lib.sh). The name must be the check's name exactly; a name that is not a check on the head is
# refused at the first read of the checks. The tool prints each such check, and before the merge call it posts a comment on
# the pull request that names the head, each check and its reason (public on a public repository, where the names and
# reasons must pass the checks of public text as release notes do). Naming a required
# check, a check that is not on the head or a check in any other state is a refusal.
# Runs again: when every check that is not green (and not named with --without-check) is a job of GitHub Actions of this
# repository, for this head and this name, that was cancelled with no runner and no step (without_job in lib.sh, the
# proof release.sh uses for its reruns), whatever the check itself says (GitHub can call such a check failure), the
# runs of those jobs are run again, when every job of those runs that is not green is such a job too (unacquired_run
# in lib.sh; a job named with --without-check that failed is never run again): gh run rerun <run> -R <repo> --failed, said with the count, at most --reruns <n>
# rounds in all (default 6; 0: never), the checks read again --rerun-wait <seconds> later (default 600), and after each
# round the wait for running checks starts again (KIT_TRIES reads). The tool merges when they end green. A job that
# failed, or that got a runner or ran a step before it was cancelled, is not run again: "not green". At the limit it
# refuses with the count, and so it does when GitHub refuses the rerun. A dry run says the rerun and runs nothing.
# --wait does all of it but the merge: it waits for green, runs again what never got a runner, posts nothing and ends
# "green: ..." (land.sh waits so before it reads the reviews).
# Before every other check it refuses a pull request not opened by the account of org.merge_author (merge_author in
# lib.sh): another login, a bot, a row that is not set or is no login, an author that cannot be read. No flag passes it.
# It refuses: a short sha; a base that is not the default branch; a draft; a head that moved away from <sha>; no checks.
# In a public repository the live title, branch name and text are checked as public text right before the merge
# (public_text_check in lib.sh), also on --dry-run and --wait: the squash commit is made of them.
# A live text that says "Part of #<n>" while a closing word closes issue <n>, in the text, the title or a commit message
# (part_and_closed in lib.sh), is refused at the same three places: the squash commit would close the issue.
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
usage='usage: sh merge-when-green.sh <pr number> <full head sha> [--dry-run | --wait] [--no-ci] [--without-check "<name>=<reason>"]... [--reruns <n>] [--rerun-wait <seconds>]'
# wo: the checks named with --without-check (without_add in lib.sh).
pr=; sha=; noci=0; next=; wait_only=0; reruns=6; rerun_wait=600
for a in "$@"; do
  case $next in
    without) next=; without_add "$a" || { echo "$usage" >&2; exit 2; }; continue ;;
    reruns) next=; reruns=$a; continue ;;
    rwait) next=; rerun_wait=$a; continue ;;
  esac
  case $a in --dry-run) dry=1 ;; --wait) wait_only=1 ;; --no-ci) noci=1 ;; --without-check) next=without ;;
    --reruns) next=reruns ;; --rerun-wait) next=rwait ;; -*) echo "$usage" >&2; exit 2 ;;
    *) if [ -z "$pr" ]; then pr=$a; else sha=$a; fi ;; esac
done
{ [ -z "$next" ] && [ -n "$sha" ] && [ "$dry$wait_only" != 11 ]; } || { echo "$usage" >&2; exit 2; }
whole "--reruns is a whole number from 0 to 99" "$reruns" '^(0|[1-9][0-9]?)$'
whole "--rerun-wait is a whole number of seconds from 0 to 99999" "$rerun_wait" '^(0|[1-9][0-9]{0,4})$'
need_number "$pr"
printf '%s' "$sha" | grep -qE '^[0-9a-f]{40}$' || die "give the full 40-character head sha, not $sha"
R=$(repo)
# The author, before every other check: only a pull request of org.merge_author is merged (merge_author in lib.sh).
author=$(merge_author "$pr") || die "$author"
b=$(branch); min=$(pkey min_checks 1); neutral=$(pkey neutral_squash no)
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
[ "$base" = "$b" ] || die "the base is $base, not $b: no merge. In a stack, land the lower one first: sh land-stack.sh <lower> $pr. When the lower one is already on $b, move the base (gh pr edit $pr -R $R --base $b), merge origin/$b into the branch, run ship.sh again, get a verdict on the new head, then land.sh"
draft=$(field isDraft)
[ "$draft" = false ] || die "still a draft: no merge"
# The required checks of the base (required_checks in lib.sh): $reqs, one name a line.
required_checks "$b" "$noci"
req_names() { printf '%s\n' "$reqs" | sed '/^$/d'; }
if [ -s "$T/wo" ]; then
  r=$(without_required)
  [ -z "$r" ] || die "\"$r\" is a required check: --without-check passes only a check that is not required. No merge"
fi
# live: the lines of $states, without the checks named with --without-check (those are proved below).
live() {
  if [ -s "$T/wo" ]; then
    printf '%s\n' "$states" | awk 'NR == FNR { w[$0] = 1; next } { s = $0; sub(/^[A-Z_]+ /, "", s); if (!(s in w)) print }' "$T/wo" -
  else printf '%s\n' "$states"; fi
}
# job_link <link>: "<run id> <job id>" when the link of a check is a job of GitHub Actions in this repository, else
# nothing.
lr=$(printf '%s' "$R" | tr '[:upper:]' '[:lower:]')
job_link() {
  _jl=$(printf '%s\n' "$1" | sed -n 's#^https://github\.com/\([^/]*/[^/]*\)/actions/runs/\([0-9][0-9]*\)/job/\([0-9][0-9]*\)\(?.*\)\{0,1\}$#\1 \2 \3#p')
  [ -n "$_jl" ] && [ "$(printf '%s' "${_jl%% *}" | tr '[:upper:]' '[:lower:]')" = "$lr" ] || return 0
  printf '%s\n' "${_jl#* }"
}
# read_links: the checks of the head as lines "<state><tab><name><tab><link>" in $T/links.
read_links() {
  _rc=0; kit_gh pr checks "$pr" -R "$R" --json name,state,link -q '.[] | "\(.state)\t\(.name)\t\(.link)"' >"$T/links" 2>"$T/err" || _rc=$?
  case $_rc in 0|8) ;; *) die "could not read the links of the checks of $sha ($(head -1 "$T/err" | cut -c1-120)): try again. No merge" ;; esac
}
# unacquired <red lines>: every one of them is a check whose job of this head was cancelled with no runner and no step
# (without_job in lib.sh), whatever state the check shows, and every job of its run that is not green is such a job
# (unacquired_run in lib.sh, as release.sh judges a run). Sets urun (the run ids, one a line) and unames (the checks).
# Any other red check, a link that is no job of this repository, or a job that cannot be read: returns 1, and the
# check stays red.
unacquired() {
  urun=; unames=
  read_links
  printf '%s\n' "$1" >"$T/red"
  while IFS= read -r _l; do
    _st=${_l%% *}; _n=${_l#* }
    _lk=$(S=$_st N=$_n awk -F'\t' '$1 == ENVIRON["S"] && $2 == ENVIRON["N"] { print $3; exit }' "$T/links")
    _ids=$(job_link "$_lk"); [ -n "$_ids" ] || return 1
    _j=$(gh_read api "repos/$R/actions/jobs/${_ids#* }" -q "$job_fields" </dev/null) || return 1
    without_job "$_n" CANCELLED "$_j" "$sha" "${_ids#* }" >/dev/null || return 1
    urun="$urun${_ids% *}
"; unames="$unames${unames:+, }\"$_n\""
  done <"$T/red"
  urun=$(printf '%s' "$urun" | sort -un)
  [ -n "$urun" ] || return 1
  # Every job of each such run, as release.sh judges a run: gh run rerun --failed runs every job that did not pass,
  # also one named with --without-check.
  for _u in $urun; do unacquired_run "$_u" "$sha" >/dev/null || return 1; done
}
never_ran="required check %s never ran on $sha: was the job renamed or removed? No merge"
tries=0; settled=0; rr=0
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
  # A red check whose job never got a runner: its run is run again, and the checks are waited for once more.
  red=$(live | grep -vE '^(SUCCESS|SKIPPED|NEUTRAL) ' || true)
  if [ -n "$red" ] && unacquired "$red"; then
    cmds=$(printf '%s\n' "$urun" | R=$R awk '{ printf "%sgh run rerun %s -R %s --failed", (NR > 1 ? "; " : ""), $0, ENVIRON["R"] }')
    if [ "$dry" = 1 ]; then echo "dry-run: would run again the runs of $unames, which never got a runner ($cmds), then squash-merge $R#$pr at $sha once its checks are green"; exit 0; fi
    [ "$rr" -lt "$reruns" ] || die "the checks $unames never got a runner, and their runs were run again $rr times, the limit (--reruns $reruns). Run them again later ($cmds), or name such a check that is not required with --without-check \"<name>=<reason>\". No merge"
    rr=$((rr + 1))
    say "the checks $unames never got a runner (cancelled with no runner and no step). Run again, $rr of $reruns: $cmds; the checks are read again in $rerun_wait seconds"
    for u in $urun; do
      kit_gh run rerun "$u" -R "$R" --failed >/dev/null || die "the run $u could not be run again: run it again by hand (gh run rerun $u -R $R --failed). No merge"
    done
    sleep "$rerun_wait"; tries=0; settled=0; continue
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
    read_links
    while IFS=$tab read -r n why; do
      N=$n awk -F'\t' '$2 == ENVIRON["N"]' "$T/links" >"$T/one"
      [ -s "$T/one" ] || die "\"$n\" is not a check on $sha: no merge"
      # The link comes last: tab is a blank for read, so an empty first field would shift the others.
      while IFS=$tab read -r st _ link; do
        case $st in CANCELLED|QUEUED|FAILURE) ;;
          *) die "\"$n\" is $st on $sha: --without-check passes only a check that is cancelled, queued or failed and never got a runner. No merge" ;; esac
        job=$(job_link "$link")
        [ -n "$job" ] || die "cannot show that \"$n\" never got a runner: its link is not a job of $R (${link:-no link}). No merge"
        id=${job#* }
        j=$(gh_read api "repos/$R/actions/jobs/$id" -q "$job_fields" </dev/null) ||
          die "could not read the job of \"$n\" (repos/$R/actions/jobs/$id): try again. No merge"
        whynot=$(without_job "$n" "$st" "$j" "$sha" "$id") || die "$whynot: no merge"
        was=$st
      done <"$T/one"
      say "passes without the check \"$n\", which never got a runner: $why"
      without="$without${without:+; }\"$n\" ($was): $why"
    done <"$T/wo.full"
  fi
  # $red: the checks not green at the last read of the wait above.
  [ -z "$red" ] || { printf '%s\n' "$red" >&2; die "not green: no merge"; }
  pass=$(live | grep -c '^SUCCESS ' || true)
  [ -n "$reqs" ] || [ "$pass" -ge "$min" ] || die "$pass passing checks, fewer than $min: CI has not really run. No merge"
  notpass=$(req_names | while IFS= read -r c; do printf '%s\n' "$states" | grep -qxF "SUCCESS $c" || { printf '%s\n' "$c"; break; }; done)
  [ -z "$notpass" ] || die "required check $notpass is not passing: no merge"
  [ -n "$reqs" ] || say "only $pass passing checks are needed (min_checks $min): name the required checks on GitHub (rules or branch protection of $b), or set products.$(product).required_checks to the names of the checks that must pass"
  passed="$pass checks passed${without:+, and without: $without}"
fi
# The squash commit is made of the live title (and the text, unless neutral_squash): it is checked as public text right
# before the merge (public_text_check in lib.sh), so an edit made after ship.sh never reaches main unchecked.
live_title=
gh_read -e pr view "$pr" -R "$R" --json body -q .body >"$T/body" || die "could not read the text of pull request $pr: try again. No merge"
# A "Part of" issue stays open: no closing word for it may reach main, by the text or by the squash commit, which GitHub
# makes of the title, the text or the commit messages.
if [ -n "$(part_issues "$T/body" "$R")" ]; then
  ttl=$(field title)
  gh_read api "repos/$R/pulls/$pr/commits?per_page=100" --paginate -q '.[] | .commit.message | gsub("[\r\n]+"; " ")' >"$T/commits" ||
    die "could not read the commit messages of pull request $pr: try again. No merge"
  [ "$(wc -l <"$T/commits")" -lt 250 ] || die "pull request $pr has 250 commits or more, and GitHub lists no more: a closing word for a 'Part of' issue cannot be ruled out. No merge"
  both=$({ printf '%s\n.\n' "$ttl"; awk '{ print; print "." }' "$T/commits"; } | part_and_closed "$T/body" "$R")
  [ -z "$both" ] || die "the text of pull request $pr says 'Part of' for issue $both, and a closing word closes it (in the text, the title or a commit message): take the closing word out, then land again. No merge"
fi
if [ "$(visibility)" = public ]; then
  live_title=$(field title)
  # The same words as the walk check (walk_needed in lib.sh), so a branch that cannot be read reads alike in land.sh.
  live_branch=$(gh_read pr view "$pr" -R "$R" --json headRefName -q .headRefName) || live_branch=
  [ -n "$live_branch" ] || die "cannot read the branch of the pull request $pr for the checks of public text: try again. No merge"
  ( public_text_check "$live_title" "$live_branch" "$T/body" "the text of pull request $pr" ) ||
    die "the title, branch or text of pull request $pr fails the checks of public text above (edited after ship.sh?): reword it with gh pr edit, then land again. No merge"
  # The comment posted below is public text too: the names of the checks and the reasons given.
  if [ -n "$without" ]; then
    printf '%s\n' "$without" >"$T/without"
    ( public_text_check "" "" "$T/without" "the comment on the checks passed without" --no-neutral ) ||
      die "the names and reasons of --without-check fail the checks of public text above: word the reasons again. No merge"
  fi
fi
if [ "$dry" = 1 ]; then echo "dry-run: would squash-merge $R#$pr at $sha ($passed)"; exit 0; fi
if [ "$wait_only" = 1 ]; then echo "green: $R#$pr at $sha ($passed)"; exit 0; fi
# The record of the checks passed without comes before the merge call, so no merge happens without it.
if [ -n "$without" ]; then
  comment_sure "$pr" "merge-when-green: merging $sha without the checks that are not required and never got a runner: $without" >/dev/null 2>&1 ||
    die "could not post the checks passed without on pull request $pr (three tries, each read back): no merge"
fi
# A merge call that fails is read back (the state) before it is made again, three calls in all (write_sure in lib.sh).
merged() { [ "$(kit_gh pr view "$pr" -R "$R" --json state -q .state 2>/dev/null)" = MERGED ]; }
if [ "$neutral" = yes ]; then
  # The title checked above (a public repository), so the subject is the text that passed; else read it here.
  ttl=${live_title:-$(field title)}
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
