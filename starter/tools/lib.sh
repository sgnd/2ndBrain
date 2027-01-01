# lib.sh: helpers shared by the kit tools. Each tool sources it; it is never run by itself.
# Every organization-specific value comes from ORGANIZATION.md (a copy of ../ORGANIZATION.example.md),
# read by org.awk. No tool holds a name, an address or a repository of its own.
# Settings for tests and for one run: KIT_ORG (the organization file), KIT_PRODUCT (the product key),
# KIT_GH (the command that stands in for gh), KIT_VISIBILITY (public or private), KIT_DATE (YYYY-MM-DD),
# KIT_WAIT (seconds between two reads of a check, or of a release a workflow writes, default 30), KIT_TRIES (reads
# before giving up, default 120), KIT_MAIN_TRIES (reads of the runs of main after a merge of land.sh, default 4),
# KIT_READ_WAIT (seconds between two reads of a write GitHub may not show yet, see
# read_again, default 5), KIT_WRITE_WAIT (seconds before a write is made again, see write_sure, default 5),
# KIT_OPEN_PR_LIMIT (open pull requests sync-check.sh reads, default 1000), KIT_GH_PAUSE (seconds before each call to
# GitHub in a tool that loops over repositories or pull requests, default 1; see kit_gh).
# shellcheck shell=sh

kit_name=${0##*/}
kit_dir=$(cd "$(dirname "$0")" && pwd)
dry=0
tab=$(printf '\t')

die() { echo "$kit_name: $*" >&2; exit 1; }
say() { echo "$kit_name: $*"; }
today() { printf '%s\n' "${KIT_DATE:-$(date +%Y-%m-%d)}"; }

# The one function that talks to GitHub. Tests point KIT_GH at a stub.
# A tool that loops over repositories or pull requests sets kit_pause=${KIT_GH_PAUSE:-1} after it sources this file: that
# many seconds pass before each call. When GitHub refuses a call for its secondary rate limit, the wait it asks for
# passes (gh_limit_wait). Then a read (api, view, list, checks, diff) is made again, twice at most. Any other command fails
# after the wait: it may have made a part (gh release create makes a draft, then uploads), so write_sure reads that back
# before it makes the write again. The waits of one read end within 900 seconds, those of read_again and alerts_read
# together (gx_until, a time); a longer wait is said and not waited. The answer goes through files, so what a
# refused call printed never mixes with the answer.
gx_until=
kit_gh() {
  [ "${kit_pause:-0}" = 0 ] || sleep "$kit_pause"
  _gxn=0; _gxu=$gx_until
  case "$1 $2" in "api "*|*" view"|*" list"|*" checks"|*" diff") _gxt=1 ;; *) _gxt= ;; esac
  while :; do
    _gxd=$(mktemp -d "${TMPDIR:-/tmp}/kit-gh.XXXXXX") || return 1
    _gxr=0; "${KIT_GH:-gh}" "$@" >"$_gxd/out" 2>"$_gxd/err" || _gxr=$?
    if [ "$_gxr" != 0 ] && [ "$_gxn" -lt 2 ] && grep -qi 'secondary rate limit' "$_gxd/err"; then
      _gxn=$((_gxn + 1)); _gxw=$(gh_limit_wait); _gxc=$(date +%s); _gxu=${_gxu:-$((_gxc + 900))}
      if [ $((_gxc + _gxw)) -le "$_gxu" ]; then
        echo "$kit_name: GitHub's secondary rate limit: waits $_gxw seconds" >&2
        sleep "$_gxw"
        if [ -n "$_gxt" ]; then rm -rf "${_gxd:?}"; continue; fi
      else echo "$kit_name: GitHub's secondary rate limit asks for a wait of $_gxw seconds: not waited, run this again after it" >&2; fi
    fi
    cat "$_gxd/out"; [ ! -s "$_gxd/err" ] || cat "$_gxd/err" >&2
    rm -rf "${_gxd:?}"; return "$_gxr"
  done
}
# gh_limit_wait: the seconds of GitHub's retry-after header, or 60 without one (what GitHub's docs ask for then). gh does
# not print the headers of a refused call, so one small read with its headers (gh api user -i) asks for it.
gh_limit_wait() {
  { "${KIT_GH:-gh}" api user -i 2>/dev/null </dev/null || :; } | tr -d '\r' |
    awk 'tolower($1) == "retry-after:" && $2 ~ /^[0-9]+$/ && length($2) < 8 && w == "" { w = $2 + 0 } END { print (w == "" ? 60 : w) }'
}

# read_again <command ...>: a read that GitHub may not answer at once (right after a write, or a read that failed or
# answered empty). It runs the command until it returns 0, three reads in all, KIT_READ_WAIT seconds apart (default 5),
# and returns 1 when no read succeeded. The waits for GitHub's secondary limit in the three share one end (kit_gh).
read_again() {
  _ra=0; gx_until=$(($(date +%s) + 900))
  while :; do
    if "$@"; then gx_until=; return 0; fi
    _ra=$((_ra + 1)); [ "$_ra" -lt 3 ] || { gx_until=; return 1; }
    sleep "${KIT_READ_WAIT:-5}"
  done
}

# gh_read [-e] <gh arguments ...>: one read of GitHub, made again (read_again) when gh fails or, without -e, answers empty.
# -e: an empty answer is an answer (a list that may have no line). Prints the last answer; returns 0 on an answer, else 1.
gh_read() {
  _ge=0; [ "$1" != -e ] || { _ge=1; shift; }
  _rc=0; read_again gh_once "$@" || _rc=1
  [ -z "$_go" ] || printf '%s\n' "$_go"
  return "$_rc"
}
gh_once() { _gr=0; _go=$(kit_gh "$@") || _gr=$?; [ "$_gr" = 0 ] && { [ "$_ge" = 1 ] || [ -n "$_go" ]; }; }

# write_sure <done command> <write command ...>: a write (to GitHub, or a push) that may fail or time out after it took
# place. When the write fails, the done command first reads whether it happened after all (read_again: GitHub may not
# show it at once), and only when it did not is the write made again: three writes in all, KIT_WRITE_WAIT seconds
# apart (default 5). Returns 0 when the write took place, 1 when not: the caller then prints the command that finishes
# it by hand. The done command reads only (kit_gh, git ls-remote), never gh_read, which shares the counter of read_again.
write_sure() {
  _wd=$1; shift; _wn=0
  while :; do
    "$@" && return 0
    read_again "$_wd" && return 0
    _wn=$((_wn + 1)); [ "$_wn" -lt 3 ] || return 1
    sleep "${KIT_WRITE_WAIT:-5}"
  done
}

# comment_sure <pr number> <text>: posts a comment of one line on a pull request of $R as write_sure does: a post that
# fails is read back (your comments with exactly this text, counted before the post) before it is made again.
comment_sure() {
  _cp=$1; _ct=$2; _cm=$(kit_login) || return 1
  _cb=$(comments_with "$_cp" "$_cm" "$_ct") || return 1
  write_sure comment_there kit_gh pr comment "$_cp" -R "$R" -b "$_ct"
}
comment_there() { _cn=$(comments_with "$_cp" "$_cm" "$_ct") || return 1; [ "$_cn" -gt "$_cb" ]; }
# comments_with <pr number> <login> <text>: how many comments of that login on the pull request read exactly so.
comments_with() {
  _co=$(kit_gh pr view "$1" -R "$R" --json comments -q '.comments[] | [.author.login, (.body | gsub("[\r\n\t]+"; " "))] | @tsv') || return 1
  printf '%s\n' "$_co" | KIT_TEXT=$3 awk -F'\t' -v me="$2" '$1 == me && $2 == ENVIRON["KIT_TEXT"] { n++ } END { print n + 0 }'
}

# The checks GitHub must see pass. Each read that fails stops the tool, its reason ending in $kit_stop (default "No
# merge"; release.sh says "No tag").
kit_stop="No merge"; kit_mark=kit-page-read; no403=
# gh_names <label> <path> <filter>: the check names one read of GitHub gives, every page of it, one per line, in $names.
# Each page starts with a marker line, so an empty answer is told apart from a page with no name. Branch protection
# that is not there is no failure; the answer 403 of a plan without rules is no rules known, noted in $no403. Any other
# read that fails (also on a later page) or answers nothing stops the tool: a 403 for a rate limit, a 403 for a token
# without the right, and every other answer, each with its reason.
gh_names() {
  _rc=0; _out=$(kit_gh api "$2" --paginate -q "\"$kit_mark\", ($3)" 2>"$T/err") || _rc=$?
  if [ "$_rc" = 0 ] && [ "$(printf '%s\n' "$_out" | head -1)" = "$kit_mark" ]; then
    names=$(printf '%s\n' "$_out" | grep -vxF "$kit_mark" || true); return 0
  fi
  names=
  if grep -q 'Branch not protected' "$T/err"; then return 0; fi
  _e=$(head -1 "$T/err" | cut -c1-120); [ -n "$_e" ] || _e="an empty answer"
  if grep -q '(HTTP 403)' "$T/err"; then
    if grep -qi 'rate limit' "$T/err"; then die "GitHub answered 403 for $1: a rate limit ($_e): try again later. $kit_stop"; fi
    if grep -qiE 'upgrade to github pro|make this repository public' "$T/err"; then no403="${no403:+$no403 and }for $1"; return 0; fi
    die "could not read $1: GitHub answered 403 ($_e): give the token the right to read it. $kit_stop"
  fi
  die "could not read $1 ($_e): try again. $kit_stop"
}
# required_checks <branch> [<no CI: 1>] [tag]: the required checks of the branch in $reqs, one name a line: those GitHub
# names (the rules and the classic branch protection), else products.<name>.required_checks (names separated by commas,
# which may hold spaces), else none. It says where they come from. With a second word 1 (no CI) GitHub is not read. With
# a third word "tag" (release.sh) it leaves out the rule of a merge about min_checks, which a tag does not apply.
required_checks() {
  reqs=$(printf '%s\n' "$(pkey required_checks "")" | tr ',' '\n' | sed 's/^ *//; s/ *$//; /^$/d')
  if [ "${2:-0}" = 0 ]; then
    gh_names "the rules of $1" "repos/$R/rules/branches/$1?per_page=100" '.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]?.context'
    rnames=$names
    gh_names "the branch protection of $1" "repos/$R/branches/$1/protection/required_status_checks" '.contexts[]?, .checks[]?.context'
    pnames=$names
    gnames=$(printf '%s\n%s\n' "$rnames" "$pnames" | sed '/^$/d' | sort -u)
    why="GitHub names no required check for $1"
    [ -z "$no403" ] || why="GitHub answered 403 $no403 (no rules to read on the plan of this repository)"
    if [ -n "$gnames" ]; then
      if [ -n "$rnames" ] && [ -n "$pnames" ]; then from="the rules and the branch protection of $1"
      elif [ -n "$rnames" ]; then from="the rules of $1"; else from="the branch protection of $1"; fi
      reqs=$gnames
      say "required checks from GitHub ($from): $(printf '%s\n' "$reqs" | paste -sd, - | sed 's/,/, /g')"
      [ -z "$no403" ] || say "$why"
    elif [ -n "$reqs" ]; then
      say "required checks from products.$(product).required_checks, because $why: $(printf '%s\n' "$reqs" | paste -sd, - | sed 's/,/, /g')"
    elif [ "${3:-}" = tag ]; then
      say "no check is required, because $why and products.$(product).required_checks is not set"
    else
      say "no check is required, because $why and products.$(product).required_checks is not set: every check decides, and at least $(pkey min_checks 1) must pass"
    fi
  fi
}

# without_add <value>: one --without-check value "<name>=<reason>" added to $wo, one "<name><tab><reason>" a line.
# Returns 1 for a name or reason that is empty or holds a tab or a line break: the caller says how to use it.
wo=
without_add() {
  case $1 in *"$tab"*|*"
"*) return 1 ;; *=*) ;; *) return 1 ;; esac
  _an=${1%%=*}; _ar=${1#*=}
  { [ -n "$_an" ] && [ -n "$_ar" ]; } || return 1
  wo="$wo$_an$tab$_ar
"
}

# without_required: the first check named with --without-check that is a required check ($reqs), or nothing. Such a
# check is never passed without.
without_required() {
  printf '%s' "$wo" | cut -f1 | while IFS= read -r _n; do
    if printf '%s\n' "$reqs" | grep -qxF -e "$_n"; then printf '%s\n' "$_n"; break; fi
  done
}

# job_fields: the jq filter that gives one job of GitHub Actions as the line without_job reads: name, head sha, status,
# conclusion, runner id, runner name and the number of steps, tab separated, "-" for an empty field.
# shellcheck disable=SC2034  # read by the tools that source this file
job_fields='[(.name // "-"), (.head_sha // "-"), (.status // "-"), (.conclusion // "-"), ((.runner_id // 0) | tostring),
  (if (.runner_name // "") == "" then "-" else .runner_name end), ((.steps // []) | length | tostring)] | @tsv'

# without_job <name> <state> <job line> <sha> <job id>: the proof that a check named with --without-check never got a
# runner, for merge-when-green.sh (and so land.sh) and release.sh alike, and with <state> CANCELLED the proof both use
# to run again a job that no runner took. The job (a line of job_fields) is the job of
# that name on that sha, has no runner and no step, and is queued, cancelled, or failed with no runner and no step (as a
# job no runner took does; the code cannot see the cause); <state> is the state of the check (QUEUED, CANCELLED or FAILURE) and must
# agree with it. Prints nothing and returns 0 when it holds, else prints why and returns 1. A job that ran a step and
# failed is never passed.
without_job() {
  IFS=$tab read -r _jn _jh _js _jc _jrid _jrn _jst <<EOF
$3
EOF
  { [ "$_jn" = "$1" ] && [ "$_jh" = "$4" ]; } || { echo "job $5 is not the job of \"$1\" on $4 (it is \"$_jn\" on $_jh)"; return 1; }
  { [ "$_jrid" = 0 ] && [ "$_jrn" = - ] && [ "$_jst" = 0 ]; } || {
    echo "\"$1\" got a runner or ran a step (job $5: runner $_jrn, $_jst steps): --without-check passes only a check that never got a runner"; return 1; }
  case $2/$_js/$_jc in QUEUED/queued/-|CANCELLED/completed/cancelled|FAILURE/completed/failure) return 0 ;; esac
  echo "\"$1\" is $2, but its job $5 is $_js (conclusion $_jc)"; return 1
}

# unacquired_run <run id> <sha>: every job of that run of $R that is not green was cancelled on <sha> with no runner
# and no step (without_job), and it has such a job: prints those jobs ("<name>", ...) and returns 0. A job that failed,
# that got a runner or ran a step, that still runs, or jobs that cannot be read: returns 1. The test of release.sh and
# merge-when-green.sh (and so land.sh) before they run a run again.
unacquired_run() {
  case $1 in ''|*[!0-9]*) return 1 ;; esac
  gh_read -e api "repos/$R/actions/runs/$1/jobs?per_page=100" --paginate -q ".jobs[] | (.id | tostring) + \"\t\" + ($job_fields)" >"$T/runjobs.$1" ||
    return 1
  _un=
  while IFS= read -r _ul; do
    _ujid=${_ul%%"$tab"*}; _uj=${_ul#*"$tab"}; _ujn=${_uj%%"$tab"*}; _ujc=$(printf '%s\n' "$_uj" | cut -f4)
    case $_ujc in success|skipped|neutral) continue ;; esac
    # without_job with CANCELLED refuses any other conclusion (failure, timed out, none while it runs).
    without_job "$_ujn" CANCELLED "$_uj" "$2" "$_ujid" >/dev/null || return 1
    _un="$_un${_un:+, }\"$_ujn\""
  done <"$T/runjobs.$1"
  [ -n "$_un" ] || return 1
  printf '%s\n' "$_un"
}

# whole <what> <value> <pattern>: the value is digits only (grep reads line by line, so a line break is refused first)
# and matches the pattern; else a usage error that says what it must be (--reruns and --rerun-wait of release.sh and
# merge-when-green.sh).
whole() {
  case $2 in ''|*[!0-9]*) ;; *) if printf '%s' "$2" | grep -qE "$3"; then return 0; fi ;; esac
  echo "$kit_name: $1, not $2" >&2; exit 2
}

# run <command ...>: runs a command that changes something; in a dry run it only prints it.
run() { if [ "$dry" = 1 ]; then echo "dry-run: $*"; else "$@"; fi; }

# Whose organization file: the one KIT_ORG names, else your own one at the top of the repository you are in, else the one
# in your configuration folder. A file at the top that Git tracks came with the repository: whoever wrote the repository
# would choose the settings (an allowed word, the visibility, the list that is written), so it is refused, never skipped.
# update.sh is stricter: it takes no file from the repository at all.

# git_here <command ...>: git on the repository this folder is in, whatever GIT_DIR, GIT_INDEX_FILE and the like say.
# A folder of ordinary tracked files can have the shape of a git folder of its own, with an index that tracks nothing:
# safe.bareRepository refuses it (Git 2.38 and later; an older Git ignores the setting).
# shellcheck disable=SC2046  # a list of variable names, one word each
git_here() { (unset $(git rev-parse --local-env-vars); git -c safe.bareRepository=explicit "$@"); }

# org_home: the organization file in your configuration folder. A relative XDG_CONFIG_HOME is ignored, as its standard says.
org_home() {
  case ${XDG_CONFIG_HOME:-} in /*) _c=$XDG_CONFIG_HOME ;; *) _c=$HOME/.config ;; esac
  printf '%s\n' "$_c/2ndbrain/ORGANIZATION.md"
}

# org_here: the organization file at the top of the current repository, or nothing. Your configuration folder may be a
# repository: its file is org_home, not one that came with a repository.
org_here() {
  _top=$(git_here rev-parse --show-toplevel 2>/dev/null || true)
  [ -n "$_top" ] && [ -f "$_top/ORGANIZATION.md" ] || return 0
  _own=$(org_home)
  [ "$(cd "$_top" && pwd -P)" != "$(cd "${_own%/*}" 2>/dev/null && pwd -P)" ] || return 0
  printf '%s\n' "$_top/ORGANIZATION.md"
}

org_file() {
  if [ -n "${KIT_ORG:-}" ]; then printf '%s\n' "$KIT_ORG"; return 0; fi
  _here=$(org_here)
  if [ -z "$_here" ]; then org_home; return 0; fi
  # Without regard to case: a file system that ignores case opens a tracked organization.md under this name.
  _tracked=$(cd "${_here%/*}/" && git_here --icase-pathspecs ls-files -- ORGANIZATION.md) || die "cannot ask Git whether $_here is tracked: not used"
  [ -z "$_tracked" ] || die "Git tracks $_here, so it came with the repository and its settings are not used. Keep your own at $(org_home). If you wrote this file, take it out of Git (git rm --cached) or name it with KIT_ORG"
  printf '%s\n' "$_here"
}

# org_all: every key and value of the organization file, tab separated.
org_all() { _f=$(org_file) || exit 1; [ -f "$_f" ] && awk -f "$kit_dir/org.awk" "$_f"; return 0; }

# org <key> [default]: the value of one key. Without a default, a missing key stops the tool with a sentence
# that names the key and the file.
org() {
  _f=$(org_file) || exit 1; _v=
  [ -f "$_f" ] && _v=$(awk -v want="$1" -f "$kit_dir/org.awk" "$_f")
  if [ -n "$_v" ]; then printf '%s\n' "$_v"; return 0; fi
  if [ $# -ge 2 ]; then printf '%s\n' "$2"; return 0; fi
  [ -f "$_f" ] || die "no organization file at $_f: copy ORGANIZATION.example.md there and fill it in, or set KIT_ORG"
  die "the key $1 is missing in $_f: add a row for it (ORGANIZATION.example.md shows each key)"
}

# word_rows: reads the organization file's "key<tab>value" lines (org.awk) on standard input and prints each row
# private.word.*, private.client.* and private.competitor.* as "<key><tab><pattern>". env_word_rows prints each
# pattern line of PRIVATE_WORDS_TEXT (not a comment, not blank) as "PRIVATE_WORDS_TEXT line <n><tab><pattern>". A hit
# names the word by that key, which stays the same when another row is removed.
word_rows() { awk -F'\t' '$1 ~ /^private\.(word|client|competitor)\./ && $2 != "" { print $1 "\t" $2 }'; }
env_word_rows() {
  [ -z "${PRIVATE_WORDS_TEXT:-}" ] || printf '%s\n' "$PRIVATE_WORDS_TEXT" |
    awk '!/^#/ && !/^[[:space:]]*$/ { print "PRIVATE_WORDS_TEXT line " NR "\t" $0 }'
}

# allow_path_rows: reads the organization file's "key<tab>value" lines (org.awk) on standard input and prints each
# row private.allow_path.* as "<owner/repo, lower case><tab><path glob><tab><name patterns>". A row in another form
# than "<owner/repo>:<path glob> <name> [<name> ...]", or a name pattern allow_name_ok refuses, stops the tool.
allow_path_rows() {
  awk -F'\t' '$1 ~ /^private\.allow_path\./ && $2 != "" { print $1 "\t" $2 }' | while IFS='	' read -r _ak _av; do
    _ar=${_av%%:*}; _rest=${_av#*:}; _ag=${_rest%% *}; _an=${_rest#* }
    printf '%s\n' "$_ar" | grep -qxE '[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+' && [ "$_rest" != "$_av" ] && [ -n "$_ag" ] &&
      [ "$_an" != "$_rest" ] && [ -n "$_an" ] || die "$_ak is not \"<owner/repo>:<path glob> <name> [<name> ...]\""
    set -f
    for _n in $_an; do allow_name_ok "$_n" || die "$_ak: the name pattern $_n is not valid or matches more than one name"; done
    set +f
    printf '%s\t%s\t%s\n' "$(printf '%s' "$_ar" | tr '[:upper:]' '[:lower:]')" "$_ag" "$_an"
  done
}
# allow_name_ok <pattern>: a name pattern names one thing: it is a valid grep -E pattern and matches neither empty
# text nor a long plain string of letters, digits and spaces (as .* and [a-z]+ do).
allow_name_ok() {
  _rc=0; printf '\n' | grep -qiE -e "$1" 2>/dev/null || _rc=$?
  [ "$_rc" = 1 ] || return 1
  ! printf 'abcdefghij klmnop 0123456789\n' | grep -qiE -e "$1"
}
# allow_whole <text> <name patterns>: one of the name patterns matches the whole text, case ignored.
allow_whole() {
  (set -f; for _n in $2; do printf '%s\n' "$1" | grep -qixE -e "$_n" && exit 0; done; exit 1)
}

# origin_repo: owner/name of the GitHub repository that origin points to here, or the address itself when it is not
# a github.com address (a local path, another host).
origin_repo() { git remote get-url origin 2>/dev/null | sed -E 's#^.*github\.com[:/]##; s#\.git$##'; }

# need_origin: a tool that acts on this checkout (push, tag, branch) refuses when origin is a GitHub repository other
# than the product's (KIT_PRODUCT may name a product that is not the one in this folder). An origin that is no github.com
# address cannot be compared and passes.
need_origin() {
  git remote get-url origin >/dev/null 2>&1 || die "no origin remote here: run it in a checkout of $(repo)"
  case $(git remote get-url origin) in *github.com[:/]*) ;; *) return 0 ;; esac
  _g=$(origin_repo | tr '[:upper:]' '[:lower:]'); _w=$(repo | tr '[:upper:]' '[:lower:]')
  [ "$_g" = "$_w" ] || die "origin here is $_g, not $_w (the repository of the product): run it in a checkout of $_w"
}

# product: the product key of the current repository, found by its origin address in products.<name>.repo (GitHub
# names have no letter case, so neither has the match).
# A KIT_PRODUCT with a hyphen that no row knows, while its underscore form has a repo row, is a slip: it stops and
# names that key. It does not read that key instead, so a tool only ever reads the key it was given.
product() {
  if [ -n "${KIT_PRODUCT:-}" ]; then
    case $KIT_PRODUCT in
      *-*)
        _of=$(org_file) || exit 1
        _u=$(printf '%s' "$KIT_PRODUCT" | tr - _)
        org_all | awk -F'\t' -v own="products.$KIT_PRODUCT." -v other="products.$_u.repo" \
          'index($1, own) == 1 { o = 1 } $1 == other && $2 != "" { u = 1 } END { exit !(u && !o) }' &&
          die "no products.$KIT_PRODUCT row is in $_of, but products.$_u.repo is: use KIT_PRODUCT=$_u" ;;
    esac
    printf '%s\n' "$KIT_PRODUCT"; return 0
  fi
  git remote get-url origin >/dev/null 2>&1 || die "no origin remote here: set KIT_PRODUCT"
  org_file >/dev/null || exit 1
  _r=$(origin_repo)
  _p=$(org_all | awk -F'\t' -v want="$_r" '$1 ~ /^products\.[^.]+\.repo$/ && tolower($2) == tolower(want) { split($1, a, "."); print a[2]; exit }')
  [ -n "$_p" ] || die "no products.<name>.repo row says $_r in $(org_file): add it, or set KIT_PRODUCT"
  printf '%s\n' "$_p"
}

# pkey <field> [default]: products.<product>.<field>.
# One product may live in several repositories (an app and its cloud half): give each repository its own product key
# with its own repo row, and let the sibling say products.<name>.shares_list_with = <the key that holds the list>.
# A sibling then takes list, prefix and columns from that key unless it sets its own; every other field stays its own.
pkey() {
  _p=$(product) || exit 1
  _v=$(org "products.$_p.$1" "")
  if [ -z "$_v" ]; then
    case $1 in
      list|prefix|columns)
        _s=$(org "products.$_p.shares_list_with" "")
        if [ -n "$_s" ]; then
          [ -n "$(org "products.$_s.repo" "")" ] || die "products.$_p.shares_list_with names $_s, but no products.$_s.repo row is in $(org_file)"
          _v=$(org "products.$_s.$1" "")
        fi ;;
    esac
  fi
  if [ -n "$_v" ]; then printf '%s\n' "$_v"; return 0; fi
  if [ $# -ge 2 ]; then printf '%s\n' "$2"; return 0; fi
  org "products.$_p.$1"
}

repo() { pkey repo; }
branch() { pkey branch main; }
# notes_path <value>: a path read from the organization file. "~/" is the home folder; a path that is not absolute
# starts at org.notes_dir (when it is set).
notes_path() {
  _l=$1
  # shellcheck disable=SC2088  # "~/" is matched as text on purpose: a value read from the file is not expanded
  case $_l in "~/"*) _l="$HOME/${_l#"~/"}" ;; esac
  case $_l in
    /*) ;;
    *) _n=$(org org.notes_dir "")
       # shellcheck disable=SC2088
       case $_n in "~/"*) _n="$HOME/${_n#"~/"}" ;; esac
       [ -z "$_n" ] || _l="$_n/$_l" ;;
  esac
  printf '%s\n' "$_l"
}
# list_file: products.<name>.list, as a notes path.
list_file() { _lv=$(pkey list) || exit 1; notes_path "$_lv"; }

# product_repos [<key>]: one line a repository, "<product>\t<repository>\t<list file>\t<key>", for every products.<name>.repo
# row of the organization file, or with <key> for the one product that key belongs to (KIT_PRODUCT does not choose it).
# A product is the set of keys that share one list of planned work: a key with products.<name>.shares_list_with, or whose
# products.<name>.list is the same file. It is named by the key that owns the list: the first key in the file with that
# list and no shares_list_with (else the key the others name). A key with no list is a product of its own, with an empty
# list file. Products in the order of the file, each one's repositories together. Returns 2 with a message on stderr
# when no repo row is there, the key has none, or a row cannot be read.
product_repos() {
  _pk=$(org_all | awk -F'\t' '$1 ~ /^products\.[^.]+\.repo$/ && $2 != "" { split($1, a, "."); print a[2] }') || return 2
  [ -n "$_pk" ] || { echo "$kit_name: no products.<name>.repo row is in $(org_file)" >&2; return 2; }
  if [ -n "${1:-}" ]; then
    printf '%s\n' "$_pk" | grep -qxF -- "$1" || { echo "$kit_name: no products.$1.repo row is in $(org_file)" >&2; return 2; }
  fi
  _pt=''
  for _k in $_pk; do
    _r=$(KIT_PRODUCT=$_k; export KIT_PRODUCT; repo) || return 2
    _s=$(KIT_PRODUCT=$_k; export KIT_PRODUCT; org "products.$_k.shares_list_with" "") || return 2
    _l=$(KIT_PRODUCT=$_k; export KIT_PRODUCT; list_file 2>/dev/null) || _l=
    _pt="$_pt$_k$tab$_r$tab$_s$tab$_l
"
  done
  # The owner of a list: the first key with that list and no shares_list_with, else the first key named by one.
  printf '%s' "$_pt" | awk -F'\t' -v only="${1:-}" '
    { k[NR] = $1; r[NR] = $2; s[NR] = $3; l[NR] = $4
      if ($4 != "" && $3 == "" && !($4 in own)) own[$4] = $1
      if ($4 != "" && $3 != "" && !($4 in named)) named[$4] = $3 }
    END {
      for (i = 1; i <= NR; i++) {
        g[i] = l[i] == "" ? (s[i] != "" ? s[i] : k[i]) : (l[i] in own ? own[l[i]] : named[l[i]])
        if (!(g[i] in seen)) { seen[g[i]] = 1; order[++n] = g[i] }
        if (k[i] == only) want = g[i]
      }
      for (j = 1; j <= n; j++) for (i = 1; i <= NR; i++)
        if (g[i] == order[j] && (only == "" || g[i] == want)) printf "%s\t%s\t%s\t%s\n", g[i], r[i], l[i], k[i]
    }'
}

# visibility_raw: public, private, internal or unknown. KIT_VISIBILITY, then products.<name>.visibility, then GitHub.
# Anything else, or a failed call to GitHub, is unknown.
visibility_raw() {
  _v=${KIT_VISIBILITY:-}
  # A setting that cannot be read is unknown, never empty: a caller that asks "is it public" would skip the gate.
  [ -n "$_v" ] || _v=$(pkey visibility "") || _v=unknown
  [ -n "$_v" ] || _v=$(kit_gh repo view "$(repo)" --json visibility -q .visibility 2>/dev/null || true)
  _v=$(printf '%s' "$_v" | tr '[:upper:]' '[:lower:]')
  case $_v in public|private|internal) printf '%s\n' "$_v" ;; *) echo unknown ;; esac
}

# visibility: public, private or internal. When it cannot be read it says so and counts as public, the strict
# side: the privacy gate runs and nothing is skipped.
visibility() {
  _v=$(visibility_raw)
  if [ "$_v" = unknown ]; then
    echo "$kit_name: could not read the visibility of $(repo): treated as public (set products.$(product).visibility to stop this)" >&2
    echo public
  else printf '%s\n' "$_v"; fi
}

# repo_visibility <owner/repo>: public, private or internal, for any repository, as GitHub says it. The organization
# file can only make it stricter: a products.<name>.visibility of public for the product with that repo row counts as
# public whatever GitHub says. When GitHub cannot be read it says so and counts as public. KIT_VISIBILITY plays no part:
# the push guards (pre-push.sh, archive-push.sh, install-hooks.sh) take no word from the environment for it.
repo_visibility() {
  _rl=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  _rk=$(org_all | awk -F'\t' -v want="$_rl" '$1 ~ /^products\.[^.]+\.repo$/ && tolower($2) == want { split($1, a, "."); print a[2]; exit }')
  if [ -n "$_rk" ] && [ "$(org "products.$_rk.visibility" "" | tr '[:upper:]' '[:lower:]')" = public ]; then echo public; return 0; fi
  _rv=$(kit_gh repo view "$1" --json visibility -q .visibility 2>/dev/null | tr '[:upper:]' '[:lower:]') || _rv=
  case $_rv in
    public|private|internal) printf '%s\n' "$_rv" ;;
    *) echo "$kit_name: could not read the visibility of $1 from GitHub: treated as public" >&2; echo public ;;
  esac
}

# remote_where <address>: where a remote address really points, as one line:
#   "github <owner/repo>"   github.com, after url.*.insteadOf (git ls-remote --get-url) and an SSH host alias
#                           (the hostname of `ssh -G <host>`; KIT_SSH stands in for ssh in tests);
#   "local"                 a path or file:// address on this machine (one with a folder github.com in it is "github");
#   "other <host>"          a host that resolves to a known host that is not github.com;
#   "unknown <path>"        a host that cannot be resolved: the push guards treat it as public.
remote_where() {
  _ru=$(git ls-remote --get-url "$1" 2>/dev/null) || _ru=$1
  [ -n "$_ru" ] || _ru=$1
  case $_ru in
    # A folder named github.com stands for GitHub (a mirror kept on disk, and the tests): the strict side.
    */github.com/*) printf 'github %s\n' "$(printf '%s' "${_ru#*/github.com/}" | sed -E 's#\.git$##; s#/$##')"; return 0 ;;
    file://*|/*|./*|../*) echo local; return 0 ;;
    *://*) _rh=${_ru#*://}; _rp=${_rh#*/}; _rh=${_rh%%/*}; _rh=${_rh##*@}; _rh=${_rh%%:*}; _rs=no
           case $_ru in ssh://*|git+ssh://*) _rs=yes ;; esac ;;
    *:*) _rh=${_ru%%:*}; _rp=${_ru#*:}; _rh=${_rh##*@}; _rs=yes ;;
    *) echo local; return 0 ;;
  esac
  _rp=$(printf '%s' "$_rp" | sed -E 's#^/+##; s#\.git$##; s#/$##')
  _rn=$_rh
  if [ "$_rs" = yes ] && [ "$_rh" != github.com ]; then
    _rn=$("${KIT_SSH:-ssh}" -G "$_rh" 2>/dev/null | awk '$1 == "hostname" { print $2; exit }') || _rn=
  fi
  _rn=$(printf '%s' "$_rn" | tr '[:upper:]' '[:lower:]')
  case $_rn in
    github.com|ssh.github.com) echo "github $_rp" ;;
    '') echo "unknown $_rp" ;;
    *) if [ "$_rs" = yes ] && [ "$_rn" = "$(printf '%s' "$_rh" | tr '[:upper:]' '[:lower:]')" ] && ! printf '%s' "$_rn" | grep -q '\.'; then
         echo "unknown $_rp"   # an alias ssh did not map to a real host name
       else echo "other $_rn"; fi ;;
  esac
}

# remote_public <address>: true when the push guards must treat that remote as public: a GitHub repository that
# repo_visibility calls public, or a host that cannot be resolved. A local path and a known other host are not.
remote_public() {
  _rw=$(remote_where "$1")
  case $_rw in
    local|other\ *) return 1 ;;
    github\ *) _rv=$(repo_visibility "${_rw#github }") || return 0
      [ "$_rv" != private ] && [ "$_rv" != internal ] ;;
    *) echo "$kit_name: cannot tell where $1 points: treated as public" >&2; return 0 ;;
  esac
}

# push_marked <sha> <remote ref> <git push arguments ...>: one push by a kit tool. It writes "<sha> <remote ref>" to a
# file in a folder of its own and names it in KIT_PUSH for that one push; pre-push.sh lets through only the ref lines
# that match the file. The folder goes after the push. A bare KIT_PUSH=1 in the shell is no marker.
push_marked() {
  _pm=$(mktemp -d "${TMPDIR:-/tmp}/kit-push.XXXXXX") || return 1
  printf '%s %s\n' "$1" "$2" >"$_pm/marker"; shift 2
  _pr=0; KIT_PUSH="$_pm/marker" git push "$@" || _pr=$?
  rm -rf "${_pm:?}"; return "$_pr"
}

# ids_public: yes when the row IDs of this product may appear on its public pages (products.<name>.public_ids).
# An unreadable visibility counts as public with private IDs: the strict side on both counts.
ids_public() {
  _v=$(visibility_raw)
  case $_v in
    unknown) return 1 ;;
    public) [ "$(pkey public_ids yes)" = yes ] ;;
    *) return 0 ;;
  esac
}

# id_words: the words that look like a row ID but are none (a hash, a curve, a short form, a priority, a paper size
# A0 to A10, B0 to B10 and C0 to C10). id_lines skips them, unless the list of this product holds that very ID. The one
# place for that list.
id_words="A11y K8s MD5 P0 P1 P2 P3 P256 P384 P521 $(for _pz in A B C; do for _pd in 0 1 2 3 4 5 6 7 8 9 10; do printf '%s ' "$_pz$_pd"; done; done)"

# id_org_words: the words of the rows ids.word.<n> = <word> [<owner/repo>] of the organization file that are no row ID
# here: a row with no repository counts everywhere, one with a repository only for the product of that repository (case
# ignored). The word has the form of a row ID and is matched whole: not as the part after a "-" of a longer ID. A row
# in another form stops the check.
id_org_words() {
  _ih=$(pkey repo "") || exit 1
  org_all | KIT_HERE=$_ih awk -F'\t' '$1 ~ /^ids[.]word[.]/ && $2 != "" {
    n = split($2, a, " ")
    if (n > 2 || a[1] !~ /^[A-Z][A-Z]?[A-Z]?(-[A-Z][A-Z]?[A-Z]?)?[0-9]+[a-z]?$/ || (n == 2 && a[2] !~ /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/)) { bad = $1; exit }
    if (n == 1 || tolower(a[2]) == tolower(ENVIRON["KIT_HERE"])) printf "%s ", a[1] }
    END { if (bad != "") { print bad " is not \"<word> [<owner/repo>]\" with a word in the form of a row ID (XY5): the row-ID check cannot run" > "/dev/stderr"; exit 1 } }'
}

# id_prefixes: the row-ID prefixes id_lines looks for, separated by spaces: products.<key>.prefix of every key in the
# organization file and the prefix of every ID in this product's list. It stops on a prefix that is not one to three
# capital letters, on a list that cannot be read, and when it finds none.
id_prefixes() {
  _pre=$(pkey prefix "") || exit 1
  _pre=$(printf '%s' "$_pre" | tr ',' ' ')
  for _x in $_pre; do
    printf '%s\n' "$_x" | grep -qxE '[A-Z]{1,3}' ||
      die "products.$(product).prefix holds \"$_x\", not one to three capital letters: the row-ID check cannot run"
  done
  _all=$(org_all | awk -F'\t' '$1 ~ /^products\.[^.]+\.prefix$/ { print $1 "\t" $2 }') || exit 1
  _oth=$(printf '%s\n' "$_all" | awk -F'\t' '$1 != "" { n = split($2, a, ","); for (i = 1; i <= n; i++) { gsub(/ /, "", a[i]); if (a[i] != "") print $1 "\t" a[i] } }')
  _bad=$(printf '%s\n' "$_oth" | awk -F'\t' '$2 != "" && $2 !~ /^[A-Z][A-Z]?[A-Z]?$/ { print $1 " holds \"" $2 "\""; exit }')
  [ -z "$_bad" ] || die "$_bad, not one to three capital letters: the row-ID check cannot run"
  _pre="$_pre $(printf '%s\n' "$_oth" | cut -f2 | tr '\n' ' ')"
  _ids=$(rows) || die "the list of planned work cannot be read: the row-ID check cannot run"
  _known=$(printf '%s\n' "$_ids" | cut -f1 | sed -n 's/^\([A-Z-]*[A-Z]\)[0-9].*$/\1/p' | tr '\n' ' ')
  [ -n "$(printf '%s' "$_pre$_known" | tr -d ' ')" ] ||
    die "products.$(product).prefix is empty and the list holds no row ID: the row-ID check has nothing to look for"
  printf '%s %s\n' "$_pre" "$_known"
}

# id_lines [file]: the numbers of the lines of a text (standard input without a file) that hold a row ID of this
# product or of any other product in the organization file (id_prefixes), separated by commas; empty when none does.
# ship.sh and public_text_check refuse such a text where ids_public says no, and name the lines, never the ID. An ID
# is a whole word, with no letter, digit, "_" or "-" right before it and no letter or digit right after it, so a part
# of an identifier (xx_f8dd5650, foo-AB12, foo_AB12) is none:
#   - a prefix of one to three letters (of products.<key>.prefix of every key in the organization file, or of an ID in
#     this product's list, as rows.awk reads it), digits, and at most one lowercase letter (AB12, AB977 that no row has
#     yet, ABC7b, A-MV1, W33);
#   - but not a word of id_words (MD5, P1, A11y) or of the rows ids.word.<n> (id_org_words), unless this product's
#     list holds that ID.
# On a line where a word "Row:", "Rows:" or "Part-of:" stands (with no letter, digit, "_" or "-" right before it, so
# not the CSS grid-row: or row-gap:), where ship.sh reads the rows from, the check is stricter: the letter case does
# not matter (ab12), and anything but a digit after the number ends the ID (AB12x9, AB12-x).
# It never runs blind: it stops when the list cannot be read, when any products.<key>.prefix holds a value that is not
# one to three capital letters, and when neither the prefix nor the list names a prefix.
id_lines() {
  _pre=$(id_prefixes) || exit 1
  _lid=$(rows) || die "the list of planned work cannot be read: the row-ID check cannot run"
  _ids=$(printf '%s\n' "$_lid" | cut -f1 | sed '/^$/d' | tr '\n' ' ')
  _ow=$(id_org_words) || exit 1
  { if [ -n "${1:-}" ]; then cat "$1"; else cat; fi; } | tr -d '\r' | awk -v pre="$_pre" -v ids="$_ids" -v words="$id_words $_ow" -v show="${_id_show:-0}" '
    function add(a, x) { return a (a == "" ? "" : "|") x }
    # blank(l, x): l with every whole word x put out of reach of the ID pattern.
    function blank(l, x,   r, s) { r = "(^|[^A-Za-z0-9-])" x "([^A-Za-z0-9]|$)"
      while (match(l, r)) { s = (substr(l, RSTART, length(x)) == x) ? RSTART : RSTART + 1; l = substr(l, 1, s - 1) "#" substr(l, s + length(x)) }
      return l }
    BEGIN { n = split(pre, p, " "); all = ""
      for (i = 1; i <= n; i++) if (!(p[i] in seen)) { seen[p[i]] = 1; all = add(all, p[i]) }
      n = split(ids, d, " "); for (i = 1; i <= n; i++) isid[d[i]] = 1
      nw = 0; n = split(words, x, " "); for (i = 1; i <= n; i++) if (!(x[i] in isid)) wd[++nw] = x[i]
      re = "(^|[^A-Za-z0-9_-])((" all ")[0-9]+[a-z]?)([^A-Za-z0-9]|$)"
      up = "(^|[^A-Z0-9_-])((" all ")[0-9]+)([^0-9]|$)" }
    all != "" { l = $0; for (i = 1; i <= nw; i++) l = blank(l, wd[i])
      if (tolower(l) ~ /(^|[^a-z0-9_-])(rows?|part-of):/) { l = toupper(l); r = up } else r = re
      if (l ~ r) hits = hits (hits == "" ? "" : ",") NR
      # show: every ID of the line, "<line><tab><ID>" (id_hits).
      if (show) { s = l; t = (r == up) ? "(" all ")[0-9]+" : "(" all ")[0-9]+[a-z]?"
        while (match(s, r)) { m = substr(s, RSTART, RLENGTH); a = RSTART + RLENGTH - 1
          match(m, t); print NR "\t" substr(m, RSTART, RLENGTH); s = substr(s, a) } } }
    END { if (!show) print hits }'
}

# id_hits [file]: like id_lines, but one line per ID found, "<line number><tab><ID>". For a tool that reports to a
# private place only (privacy-sweep.sh); a public gate names the line, never the ID (id_lines).
id_hits() { _id_show=1; _ih=0; id_lines "$@" || _ih=$?; _id_show=0; return "$_ih"; }

# sha256: the SHA-256 of standard input.
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi; }

# need_number <value>: a pull request is given by its number. An address would send gh to the repository in it.
need_number() { case $1 in ''|*[!0-9]*) die "$1 is not a pull request number: give the number, not an address" ;; esac; }

# kit_login: the GitHub login the tools act as.
kit_login() { kit_gh api user -q .login; }

# alerts_read <file>: the open Dependabot alerts of $R into <file>, one alert a line, tab separated: severity (critical,
# high, medium, low, another value GitHub gives, or unknown when it gives none or an empty one), scope (runtime,
# development, another value GitHub gives, or unknown when it gives none or an empty one), age in days (from its
# created_at to today, UTC; unknown when GitHub gives no date), package, manifest, number. Two reads, as an empty list of alerts is no proof
# that they are on:
#   1. gh api repos/<repo>/vulnerability-alerts -i: the status line 204 means the alerts are on, 404 that they are off or
#      that the gh login has no admin access to the repository (GitHub answers 404 to it either way);
#   2. only when on, gh api repos/<repo>/dependabot/alerts?state=open, every page.
# Returns 0 when they were read, also when none is open. Returns 1 when they are unknown, and alerts_why says why:
# alerts that are off (404 on the first read, or an answer of HTTP 403 or 404 to the second that says they are disabled,
# or not available as for an archived repository) are not asked again; any other answer or failed read is made three
# times in all, KIT_READ_WAIT seconds apart. Alerts that could not be read are never counted as none.
alerts_read() {
  gx_until=$(($(date +%s) + 900)); _ar=0
  alerts_ask "$1" || _ar=$?
  gx_until=; return "$_ar"
}
alerts_ask() {
  _af=$1; alerts_why=; _ak=0
  while :; do
    _vo=$(kit_gh api "repos/$R/vulnerability-alerts" -i 2>"$_af.err" </dev/null) || :
    _vc=$(printf '%s\n' "$_vo" | tr -d '\r' | awk 'NR == 1 && /^HTTP\// { print $2 } { exit }')
    case $_vc in
      204) kit_gh api "repos/$R/dependabot/alerts?state=open&per_page=100" --paginate -q '.[] | [
          (.security_advisory.severity // .security_vulnerability.severity // "unknown"), (.dependency.scope // "unknown"),
          ((.created_at // "") | .[0:10]), (.dependency.package.name // "unknown"), (.dependency.manifest_path // "unknown"), .number
        ] | @tsv' >"$_af" 2>"$_af.err" </dev/null && break ;;
      404) alerts_why="alerts are off, or the gh login has no admin access to the repository: repos/$R/vulnerability-alerts answers HTTP 404"; rm -f "$_af.err"; : >"$_af"; return 1 ;;
    esac
    _ae=$(grep -m1 . "$_af.err" | tr -d '\r'); _ae=${_ae#gh: }
    if printf '%s\n' "$_ae" | grep -qiE '(disabled|not available).*\(HTTP 40[34]\)'; then
      alerts_why="alerts are off: $_ae"; rm -f "$_af.err"; : >"$_af"; return 1
    fi
    _ak=$((_ak + 1))
    if [ "$_ak" -ge 3 ]; then alerts_why="they cannot be read: ${_ae:-no answer}"; rm -f "$_af.err"; : >"$_af"; return 1; fi
    sleep "${KIT_READ_WAIT:-5}"
  done
  rm -f "$_af.err"
  # Package and manifest names come from the repository's files: control characters are taken out before they are printed.
  awk -F'\t' -v OFS='\t' -v today="${KIT_DATE:-$(date -u +%Y-%m-%d)}" '
    function day(s,   y, m, d, era, yoe, mp) {
      y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0; if (m <= 2) y--
      era = int(y / 400); yoe = y - era * 400; mp = (m + 9) % 12
      return era * 146097 + yoe * 365 + int(yoe / 4) - int(yoe / 100) + int((153 * mp + 2) / 5) + d - 1 }
    NF {
      for (i = 1; i <= 6; i++) gsub(/[[:cntrl:]]/, "", $i)
      $1 = tolower($1); $2 = tolower($2); if ($1 == "") $1 = "unknown"; if ($2 == "") $2 = "unknown"
      $3 = ($3 ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) ? day(today) - day($3) : "unknown"
      print $1, $2, $3, $4, $5, $6 }' "$_af" >"$_af.new" && mv "$_af.new" "$_af"
}

# alerts_count <file>: the alerts of <file> (alerts_read) counted: "<n> open (critical=<n> high=<n> medium=<n> low=<n>)",
# with " other=<n>" for a severity GitHub may add later.
alerts_count() {
  awk -F'\t' '{ c[$1]++; n++ } END { o = n - c["critical"] - c["high"] - c["medium"] - c["low"]
    printf "%d open (critical=%d high=%d medium=%d low=%d%s)\n", n, c["critical"], c["high"], c["medium"], c["low"], (o ? " other=" o : "") }' "$1"
}

# alerts_line <file>: one line for a report, the alerts read with alerts_read into <file>: "Dependabot alerts of
# <repo>: <alerts_count>", or "Dependabot alerts of <repo>: unknown (<why>)". It only reports, and always returns 0.
alerts_line() {
  if alerts_read "$1"; then printf 'Dependabot alerts of %s: %s\n' "$R" "$(alerts_count "$1")"
  else printf 'Dependabot alerts of %s: unknown (%s)\n' "$R" "$alerts_why"; fi
  return 0
}

# columns: "<issue cell> <status cell>" of the list, from products.<name>.columns ("<issue>,<status>", the ID cell
# is 1, an issue of 0 means no issue cell). Default 7,8: | ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |.
columns() {
  _c=$(pkey columns "7,8")
  case $_c in
    [0-9],[1-9]|[0-9],[1-9][0-9]|[1-9][0-9],[1-9]|[1-9][0-9],[1-9][0-9]) ;;
    *) die "products.$(product).columns is \"$_c\": write it as <issue cell>,<status cell>, for example 7,8 (0 for no issue cell)" ;;
  esac
  printf '%s %s\n' "${_c%,*}" "${_c#*,}"
}

# id_holds <list>: the folder of the IDs next-id.sh has reserved for that list, beside it.
id_holds() { printf '%s/.%s.ids\n' "$(dirname "$1")" "$(basename "$1")"; }
# rows: one line per row of the list: ID, state, issue cell, status cell, line number, gap, issue links, marking links
# (tab separated; rows.awk).
rows() { _lf=${1:-$(list_file)} || exit 1; [ -n "$_lf" ] || exit 1; _cols=$(columns) || exit 1; awk -v icol="${_cols% *}" -v scol="${_cols#* }" -f "$kit_dir/rows.awk" "$_lf"; }

# link_awk: the awk functions that read an issue link anywhere in a text, shared by body_issues, part_and_closed and
# sync-check.sh, so all of them read the same. unmark drops the marks of Markdown (bold, italic, code, strike, brackets)
# and makes every run of blanks one space; HTML tags are read both ways (issue_refs). issue_refs(text, words, repo) gives, one a line, the issue after each of the
# words: "#12", "GH-12", "owner/repo#12" or the address, with or without a colon, in any letter case.
# shellcheck disable=SC2016  # an awk program, not a shell text
link_awk='
function unmark(s, tags,   i, n, p, o) {
  # tags: a well formed HTML tag on one line becomes a blank, so its name does not stick to the word beside it.
  if (tags) gsub(/<[\/]?[A-Za-z][A-Za-z0-9-]*([ \t\r][^<>\n]*)?[\/]?>/, " ", s)
  gsub(/[*~`<>]|\[|\]/, "", s)
  # "_" stays only inside a word. Split on it, not a walk over each character, which takes long on a large text.
  if (index(s, "_")) {
    # "[_]", not "_": with a one-character separator the awk of macOS splits at every line end too.
    n = split(s, p, "[_]"); o = p[1]
    for (i = 2; i <= n; i++) o = o ((p[i - 1] ~ /[A-Za-z0-9]$/ && p[i] ~ /^[A-Za-z0-9]/) ? "_" : "") p[i]
    s = o
  }
  gsub(/[ \t\r\n]+/, " ", s); return s
}
function refs_in(s, words, R,   l, t, a, k, out, ref) {
  s = " " s; l = tolower(s)
  ref = "(https?://(www[.])?github[.]com/[a-z0-9_.-]+/[a-z0-9_.-]+/issues/|[a-z0-9_.-]+/[a-z0-9_.-]+#|gh-|#)[0-9]+"
  while (match(l, "[^a-z0-9_](" words ") ?:? ?" ref)) {
    t = substr(s, RSTART, RLENGTH); l = substr(l, RSTART + RLENGTH); s = substr(s, RSTART + RLENGTH)
    match(tolower(t), ref "$"); t = substr(t, RSTART)
    if (tolower(t) ~ /^http/) { k = split(t, a, "/"); t = a[k - 3] "/" a[k - 2] "#" a[k] }
    else if (tolower(t) ~ /^gh-/) t = R "#" substr(t, 4)
    else if (t ~ /^#/) t = R t
    out = out t "\n"
  }
  return out
}
# Read with the tags blanked and as plain text, and take what either finds: text that only looks like a tag
# ("a <b and this fixes #12 -> done") must hide nothing.
function issue_refs(s, words, R,   i, n, p, seen, out) {
  n = split(refs_in(unmark(s, 1), words, R) refs_in(unmark(s, 0), words, R), p, "\n")
  for (i = 1; i <= n; i++) if (p[i] != "" && !(p[i] in seen)) { seen[p[i]] = 1; out = out p[i] "\n" }
  return out
}'

# body_rows <file> and body_issues <file> <owner/repo> [closing|part]: what a pull request text names.
# A row is named on a line "Row: AB12" (several IDs may follow); an issue on a line
# "Closes #12", "Fixes <repository>#12", or "Refs" and the address of an issue, and by "Part of #12" anywhere (link_awk:
# also "Part of: #12", in bold, in a list item, the address or owner/repo#12).
# "Refs" and "Part of" name an issue without closing it: with "closing" only the issues the text closes are printed,
# with "part" only those it takes part in ("Part of": the rows that link them are not done with this pull request),
# without either all, each once.
# A batch closes several issues: one line each, or one line in GitHub's form "Closes #12, closes #14" (the word
# before each issue; "Closes #12, #14" closes #12 only, on GitHub and here).
body_rows() {
  grep -iE '^Row:' "$1" | sed -E 's/^[Rr][Oo][Ww]: *//' | awk '{ gsub(/[,;. ]+/, "\n"); print }' |
    grep -E '^[A-Z][A-Z]?[A-Z]?(-[A-Z][A-Z]?[A-Z]?)?[0-9]+[a-z]?$' || true
}
# line_issues <file> <owner/repo> <words> <first words>: the issues after the words, on lines that start with one of the
# first words.
line_issues() {
  grep -iE "^($4) +" "$1" | awk -v R="$2" -v W="$3" '{
    l = $0
    while (match(tolower(l), "(^|[ ,;])(" W ") +[^ ,;]+")) {
      t = substr(l, RSTART, RLENGTH); l = substr(l, RSTART + RLENGTH); sub(/^[ ,;]*[A-Za-z]+ +/, "", t)
      if (t ~ /^https:\/\/github\.com\/[^\/]+\/[^\/]+\/issues\/[0-9]/) { split(t, a, "/"); t = a[4] "/" a[5] "#" a[7] }
      else if (t ~ /^#[0-9]/) t = R t
      sub(/[^0-9]+$/, "", t)
      if (t ~ /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+#[0-9]+$/) print t
    } }'
}
part_issues() {
  awk -v R="$2" "$link_awk"'{ a = a "\n" $0 } END { printf "%s", issue_refs(a, "part of", R) }' "$1"
}
body_issues() {
  case ${3:-} in
    closing) line_issues "$1" "$2" 'closes|fixes|resolves' 'closes|fixes|resolves|part of' ;;
    part) part_issues "$1" "$2" ;;
    *) { line_issues "$1" "$2" 'closes|fixes|resolves|refs' 'closes|fixes|resolves|refs|part of'; part_issues "$1" "$2"; } | awk '!seen[$0]++' ;;
  esac
}

# part_and_closed <text file> <owner/repo>: prints the first issue that a "Part of" of the text names and that a closing
# word of GitHub closes, in that text or in the texts on stdin (a title, commit messages; a line "." between two keeps
# their words apart). Every form GitHub may act on counts, anywhere in a line or over a line end, and more than those:
# in doubt the merge is refused. Lower case.
part_and_closed() {
  _p=$(part_issues "$1" "$2" | tr '[:upper:]' '[:lower:]')
  [ -n "$_p" ] || return 0
  { cat "$1"; printf '\n.\n'; cat; } | awk -v R="$2" "$link_awk"'{ a = a "\n" $0 } END { printf "%s", issue_refs(a, "close[sd]?|fix(es|ed)?|resolve[sd]?", R) }' |
    tr '[:upper:]' '[:lower:]' | grep -xF -e "$_p" | head -1
}

# skills_line_re: a line "Skills read: <names>", for grep -E and for the jq of gh alike, read without letter case and
# without its start of line (each caller anchors it). Blanks are spaces and tabs ([:blank:]): in jq [:space:] also takes
# a line end, so an empty line would borrow the names of the next one. Before the words only blanks and bold or italic marks, so a list
# item ("- Skills read: x"), a numbered line or a quoted one does not count; after the colon blanks, those marks and code
# marks, then a letter or a digit: a line that names nothing does not count.
# shellcheck disable=SC2016  # the backtick is a code mark of Markdown, not a command
skills_line_re='[[:blank:]*_]*skills read[*_]*:[*_`[:blank:]]*[[:alnum:]]'

# skills_check <file>: the rule products.<name>.require_skills_line puts on a pull request text, for ship.sh and land.sh.
# Prints nothing and returns 0 when the setting is no (the default) or the text has the line; else prints the reason
# (also for a setting other than yes or no) and returns 1.
skills_check() {
  _s=$(pkey require_skills_line no) || return 1
  case $_s in
    no) return 0 ;;
    yes) grep -qiE "^$skills_line_re" "$1" && return 0
      echo "the text of the pull request has no line \"Skills read: <names>\" (products.$(product).require_skills_line is yes): add the skills the work read" ;;
    *) echo "products.$(product).require_skills_line is yes or no, not $_s" ;;
  esac
  return 1
}

# merge_author <pr>: the gate before any merge of the kit (land.sh, land-stack.sh, merge-when-green.sh). Only a pull
# request opened by the one account of org.merge_author may be merged: a change by anyone else, a bot included, is
# redone as that account's own pull request after it was read. Prints the author's login and returns 0; else prints why
# not and returns 1. It fails closed: no row, a row that is no GitHub login (a bot such as dependabot[bot] or
# app/dependabot can never be one), an author that cannot be read, a bot or any other login is a refusal. Logins are
# compared without letter case, as GitHub does. There is no flag that turns it off.
merge_author() {
  _mw=$(org org.merge_author "") || { echo "cannot read org.merge_author in the organization file: no merge"; return 1; }
  [ -n "$_mw" ] || { echo "org.merge_author is not set in $(org_file): add a row with the GitHub login of the one account whose pull requests may be merged (ORGANIZATION.example.md). No merge"; return 1; }
  printf '%s\n' "$_mw" | grep -qxE '[A-Za-z0-9]([A-Za-z0-9-]{0,37}[A-Za-z0-9])?' ||
    { echo "org.merge_author is \"$_mw\", which is no GitHub login of a person: write the login of the one account whose pull requests may be merged. No merge"; return 1; }
  _ma=$(gh_read pr view "$1" -R "$R" --json author -q .author.login) || _ma=
  [ -n "$_ma" ] || { echo "cannot read the author of the pull request $1: try again. No merge"; return 1; }
  case $_ma in
    *'[bot]'|app/*) echo "pull request $1 was opened by the bot $_ma, and only pull requests of $_mw (org.merge_author) are merged: take it as a signal, read it, and redo the change as a pull request of $_mw. No merge"; return 1 ;;
  esac
  [ "$(printf '%s' "$_ma" | tr '[:upper:]' '[:lower:]')" = "$(printf '%s' "$_mw" | tr '[:upper:]' '[:lower:]')" ] ||
    { echo "pull request $1 was opened by $_ma, and only pull requests of $_mw (org.merge_author) are merged: read the change, then redo it as a pull request of $_mw. No merge"; return 1; }
  printf '%s\n' "$_ma"
}

# ci_mode: products.<name>.ci, empty (the default: the product has CI checks) or none (no CI: a ready review records the
# local gate instead). Another value prints the reason and returns 1, and the caller stops: a typing mistake never takes
# a check away.
ci_mode() {
  _c=$(pkey ci "") || return 1
  case $_c in ''|none) printf '%s\n' "$_c" ;; *) echo "products.$(product).ci is none or not set, not $_c"; return 1 ;; esac
}

# gate_line_re <sha>: a line "Local gate: passed on <sha>: <commands>", for grep -E and for the jq of gh alike, read
# without letter case and without its start of line (each caller anchors it), with the same marks as skills_line_re.
# The commands and their result are named after the second colon: a line that names nothing does not count. The sha
# is the full head sha, checked by the caller (40 hex characters), so it holds no character a pattern reads.
gate_line_re() { printf '%s' "[[:blank:]*_]*local gate[*_]*:[*_\`[:blank:]]*passed on[[:blank:]]+$1[[:blank:]]*:[*_\`[:blank:]]*[[:alnum:]]"; }

# review_check <file> <head sha>: the rules land.sh holds a ready review to, for post-review.sh, so a review that land.sh
# would not count is not posted. Prints nothing and returns 0 when the review is no "Verdict: ready" or meets them; else
# prints the reason and the fix and returns 1.
review_check() {
  head -1 "$1" | grep -qiE '^Verdict: *ready$' || return 0
  _s=$(pkey require_skills_line no) || return 1
  case $_s in yes|no) ;; *) echo "products.$(product).require_skills_line is yes or no, not $_s"; return 1 ;; esac
  if [ "$_s" = yes ] && ! grep -qiE "^$skills_line_re" "$1"; then
    _w="it has none"
    if grep -qiE '^[[:blank:]]*([-+*]|[0-9]+[.)])[[:blank:]].*skills read' "$1"; then _w="the one it has is a list item"
    elif grep -qiE '^[[:blank:]]*>.*skills read' "$1"; then _w="the one it has is quoted"; fi
    echo "land.sh counts a ready review only with a line \"Skills read: <names>\" (products.$(product).require_skills_line is yes), and $_w: write it as a line of its own: Skills read: <names>"
    return 1
  fi
  _c=$(ci_mode) || { echo "$_c"; return 1; }
  if [ "$_c" = none ] && ! grep -qiE "^$(gate_line_re "$2")" "$1"; then
    echo "products.$(product).ci is none, so land.sh counts a ready review only with the local gate it records on this head: write the commands run and their result as a line of its own: Local gate: passed on $2: <commands>"
    return 1
  fi
  return 0
}

# walk_line_re <sha>: a line "Walk: <the flows walked and the edge cases> on <sha>", for grep -E and for the jq of gh
# alike, read without letter case and without its start of line (each caller anchors it), with the same marks as
# skills_line_re, except that only one or two "*" or "_" right before "Walk" are bold or italic marks: "* Walk:" is a
# list item. A heading mark of one to three "#" and a blank may stand before it ("## Walk: ..."); a list item or a
# quoted line does not count. It names something before "on <sha>": any character that is no blank and no mark, so a
# line may start with a path ("Walk: /en/privacy at 1440 px ... on <sha>"). The sha is the full head sha, checked by the
# caller.
walk_line_re() { printf '%s' "(#{1,3}[[:blank:]]+)?[[:blank:]]*([*_]{1,2})?walk[*_]*:[*_\`[:blank:]]*[^*_\`[:blank:]].*[[:blank:]]on[[:blank:]]+$1"; }

# Why a review does not record the walk on <sha>, as a code, so that a refusal says why: walk_code <file> <sha> reads a
# file (post-review.sh), walk_code_jq <sha> is the same test in jq on .body of a review (land.sh, release.sh), and
# walk_reason <code> <sha> is the sentence, which ends with the form that counts. The codes: walk (it counts), none (no
# line "Walk:"), list (the line is a list item), quoted (the line is quoted), heading (more than three "#", or no blank after them),
# empty (it names nothing before "on <sha>"), head (it does not end in "on <sha>": another head, a short sha, or none).
walk_label_re='(#{1,3}[[:blank:]]+)?[[:blank:]]*([*_]{1,2})?walk[*_]*:'
walk_code() {
  if grep -qiE "^$(walk_line_re "$2")" "$1"; then echo walk
  elif grep -qiE "^$walk_label_re.*[[:blank:]]on[[:blank:]]+$2" "$1"; then echo empty
  elif grep -qiE "^$walk_label_re" "$1"; then echo head
  elif grep -qiE '^[[:blank:]]*([-+*]|[0-9]+[.)])[[:blank:]].*walk[*_]*:' "$1"; then echo list
  elif grep -qiE '^[[:blank:]]*>.*walk[*_]*:' "$1"; then echo quoted
  elif grep -qiE '^[[:blank:]]*#+[[:blank:]]*[*_]*walk[*_]*:' "$1"; then echo heading
  else echo none; fi
}
# shellcheck disable=SC2016  # a jq filter, not a shell text
walk_code_jq() {
  printf '%s' '((.body // "") | gsub("\r"; "")) as $b | if ($b | test("(^|\n)'"$(walk_line_re "$1")"'"; "i")) then "walk"
    elif ($b | test("(^|\n)'"$walk_label_re"'[^\n]*[[:blank:]]on[[:blank:]]+'"$1"'"; "i")) then "empty"
    elif ($b | test("(^|\n)'"$walk_label_re"'"; "i")) then "head"
    elif ($b | test("(^|\n)[[:blank:]]*([-+*]|[0-9]+[.)])[[:blank:]][^\n]*walk[*_]*:"; "i")) then "list"
    elif ($b | test("(^|\n)[[:blank:]]*>[^\n]*walk[*_]*:"; "i")) then "quoted"
    elif ($b | test("(^|\n)[[:blank:]]*#+[[:blank:]]*[*_]*walk[*_]*:"; "i")) then "heading" else "none" end'
}
walk_reason() {
  case $1 in
    walk) echo "its \"Walk:\" line counts"; return 0 ;;
    none) _wr="it has no line \"Walk:\"" ;;
    list) _wr="its \"Walk:\" line is a list item" ;;
    quoted) _wr="its \"Walk:\" line is quoted" ;;
    heading) _wr="its \"Walk:\" line has a heading mark the walk does not take (more than three \"#\", or no blank after them)" ;;
    empty) _wr="its \"Walk:\" line names nothing before \"on $2\"" ;;
    *) _wr="its \"Walk:\" line does not end in \"on $2\" (another head, a short sha, or none)" ;;
  esac
  echo "$_wr. The form that counts is a line of its own: Walk: <the flows walked and the edge cases> on $2 (the full head sha; \"#\", \"##\" or \"###\" and a blank may stand before it, a list mark or a quote may not)"
}

# pr_files <pr number> <out file> <jq expression>: every changed file of a pull request of $(repo), one line each in
# the out file, made by the jq expression from one entry of GitHub's list (end it in @tsv, so that a name with a
# newline or a tab stays one line). It reads the count GitHub gives (changed_files) and every page of the list, and
# returns 0 only when the two agree. GitHub's list stops at 3000 files, so a pull request of 3000 or more is refused.
# On a refusal it prints the reason and returns 1: the caller stops, never goes on with part of the list.
pr_files() {
  _pr=$(repo) || return 1
  _pn=$(gh_read api "repos/$_pr/pulls/$1" -q .changed_files 2>/dev/null) || _pn=
  case $_pn in ''|*[!0-9]*) echo "cannot read the files of the pull request $1 (no count of changed files)"; return 1 ;; esac
  [ "$_pn" -lt 3000 ] || { echo "the pull request $1 changes $_pn files, and GitHub lists no more than 3000: cannot read the files of the pull request $1"; return 1; }
  gh_read -e api "repos/$_pr/pulls/$1/files?per_page=100" --paginate -q ".[] | $3" >"$2" 2>/dev/null ||
    { echo "cannot read the files of the pull request $1"; return 1; }
  _pl=$(wc -l <"$2" | tr -d ' ')
  [ "$_pl" = "$_pn" ] || { echo "cannot read the files of the pull request $1: GitHub counts $_pn changed files and listed $_pl"; return 1; }
}

# walk_needed <pr number> <head sha>: why a ready review of this head needs a line "Walk: ... on <head sha>", the
# recorded walk of every real user flow and the edge-case list, because the head releases or deploys: a branch
# release/..., a change of a version heading of a CHANGELOG.md (in any letter case: changelog.md, Changelog.md) at any depth (a line "## v1.2.0", "### 1.2.0 - <date>",
# "## [1.2.0]" or "## Version 1.2.0", in any letter case, added or taken away; a CHANGELOG.md whose patch GitHub does
# not give counts as one; a heading only edited, such as its date, counts too), or a path that matches a pattern of
# products.<name>.deploy_paths (patterns for grep -E, separated by commas). Prints the reason, or nothing when the head
# needs no walk or products.<name>.require_walk is no (default yes), and returns 0. A read that fails or a setting that
# cannot be read prints the reason and returns 1: the caller stops, never skips the check.
walk_needed() {
  _w=$(pkey require_walk yes) || return 1
  case $_w in no) return 0 ;; yes) ;; *) echo "products.$(product).require_walk is yes or no, not $_w"; return 1 ;; esac
  _r=$(repo) || return 1
  _hb=$(gh_read pr view "$1" -R "$_r" --json headRefName -q .headRefName 2>/dev/null) || _hb=
  [ -n "$_hb" ] || { echo "cannot read the branch of the pull request $1 for the walk check"; return 1; }
  case $_hb in release/*) echo "its branch $_hb is a release branch"; return 0 ;; esac
  _wt=$(mktemp -d "${TMPDIR:-/tmp}/kit-walk.XXXXXX") || return 1
  # One line per file: its name, then "heading" when its patch adds or takes away a version heading, "nopatch" when
  # GitHub gives no patch (a large or binary diff), "-" else.
  # shellcheck disable=SC2016  # a jq filter, not a shell text
  if ! _pf=$(pr_files "$1" "$_wt/files" '[.filename,
      (if .patch == null then "nopatch" elif (.patch | test("(^|\n)[-+]###?[[:blank:]]+\\[?(version[[:blank:]]+)?v?[0-9]+\\.[0-9]+"; "i")) then "heading" else "-" end)] | @tsv'); then
    rm -rf "$_wt"; echo "$_pf for the walk check"; return 1
  fi
  # The first changelog with a heading, else the first without a patch: "heading <file>" or "nopatch <file>".
  _cl=$(awk -F'\t' 'tolower($1) ~ /(^|\/)changelog\.md$/ { if ($2 == "heading" && h == "") h = $1; if ($2 == "nopatch" && n == "") n = $1 }
    END { if (h != "") print "heading " h; else if (n != "") print "nopatch " n }' "$_wt/files")
  case $_cl in
    heading*) rm -rf "$_wt"; echo "it changes a version heading of ${_cl#heading }"; return 0 ;;
    nopatch*) rm -rf "$_wt"; echo "it changes ${_cl#nopatch } with a patch GitHub does not give, so a version heading may change"; return 0 ;;
  esac
  _dp=$(pkey deploy_paths "") || { rm -rf "$_wt"; return 1; }
  if [ -n "$_dp" ]; then
    # One pattern a line, the blanks and the code marks around it taken off; an empty line would match every path, so
    # it is dropped.
    # shellcheck disable=SC2016  # the backtick is a code mark of Markdown, not a command
    printf '%s\n' "$_dp" | tr ',' '\n' | sed 's/^[[:blank:]`]*//; s/[[:blank:]`]*$//' | sed '/^$/d' >"$_wt/patterns"
    cut -f1 "$_wt/files" >"$_wt/names"
    _g=0; grep -E -f "$_wt/patterns" "$_wt/names" >"$_wt/hit" || _g=$?
    if [ "$_g" -ge 2 ]; then rm -rf "$_wt"; echo "products.$(product).deploy_paths is not a valid pattern (grep -E): $_dp"; return 1; fi
    if [ -s "$_wt/hit" ]; then echo "it touches $(head -1 "$_wt/hit") (products.$(product).deploy_paths)"; rm -rf "$_wt"; return 0; fi
  fi
  rm -rf "$_wt"; return 0
}

# private_names <string> [<string>]: the privacy gate on short texts that go public: a branch name, a title.
private_names() {
  sh "$kit_dir/check-private.sh" --no-files --name "$1" --name "${2:-$1}" >/dev/null 2>&1 || {
    sh "$kit_dir/check-private.sh" --no-files --name "$1" --name "${2:-$1}" >&2 || true
    die "private text in a name that would be public: see the lines above"; }
}

# private_check <file ...>: the privacy gate on text that is about to go to a public page.
private_check() { sh "$kit_dir/check-private.sh" --no-files --file "$@" >/dev/null 2>&1 || {
  sh "$kit_dir/check-private.sh" --no-files --file "$@" >&2 || true
  die "private text in what would be public: see the lines above"; }; }

# public_text_check <title> <branch> <file> [<what>] [--no-neutral]: the checks of public text, in one place, for every tool that puts
# text on a public page: ship.sh (the title, the branch and the text), post-review.sh (the review, and the live title,
# branch and text of the pull request, which may have been edited after the push), merge-when-green.sh (the live title
# and text right before the squash commit is made of them; land.sh merges through it) and release.sh (the notes).
# <what> names the text in a refusal ("the review", "the notes"); an empty title or branch is skipped. --no-neutral
# leaves out check-neutral.sh: release notes say that a security fix shipped, without the way in, so they keep only
# the row-ID and private-text checks.
#   - where ids_public says no (a public repository with public_ids no, or a visibility that cannot be read): a row ID
#     in the title, the branch or the file is refused, by the line, never the ID (id_lines);
#   - where visibility says public (an unreadable one counts as public): the privacy gate on all three (private_check,
#     private_names; the private.word, private.client and private.competitor rows) and check-neutral.sh.
# Prints nothing when the text passes or the repository is not public; else stops the tool with the reason.
public_text_check() {
  _pt=$1; _pb=$2; _pf=$3; _pw=${4:-the text}; _pn=${5:-}
  # visibility_raw, not visibility: the tool that calls this reads visibility once before, so "could not read the
  # visibility" is said once per run.
  case $(visibility_raw) in public|unknown) ;; *) return 0 ;; esac
  if ! ids_public; then
    _why="row IDs stay out of public text here (products.$(product).public_ids is no, or the visibility cannot be read): name the work in words or by its issue"
    if [ -n "$_pt" ]; then _h=$(printf '%s\n' "$_pt" | id_lines) || exit 1; [ -z "$_h" ] || die "the title holds a row ID, and $_why"; fi
    if [ -n "$_pb" ]; then _h=$(printf '%s\n' "$_pb" | id_lines) || exit 1; [ -z "$_h" ] || die "the branch name holds a row ID, and $_why; start-branch.sh names it $(printf '%s\n' "$_pb" | sed -E 's#(^|/)[A-Z]{1,3}(-[A-Z]{1,3})?[0-9]+[a-z]?[-_]#\1#')"; fi
    _h=$(id_lines "$_pf") || exit 1; [ -z "$_h" ] || die "$_pw holds a row ID (line $_h), and $_why"
  fi
  private_check "$_pf"
  set --
  [ -z "$_pt" ] || set -- "$@" --name "$_pt"
  [ -z "$_pb" ] || set -- "$@" --name "$_pb"
  [ $# = 0 ] || private_names "${_pt:-$_pb}" "${_pb:-$_pt}"
  [ "$_pn" != --no-neutral ] || return 0
  sh "$kit_dir/check-neutral.sh" "$@" --file "$_pf" >&2 || die "a word that describes a fault would be public in $_pw or its title or branch: see the lines above"
}

# set_cell <ID> <issue|status> <text> [list]: writes one cell of one row; refuses when the row is not there once
# or the file changed meanwhile. In a dry run it prints the new row instead.
set_cell() {
  _l=${4:-$(list_file)}
  [ -f "$_l" ] || die "no list at $_l"
  _new=$(mktemp "${TMPDIR:-/tmp}/kit-row.XXXXXX")
  _before=$(cksum <"$_l")
  _cols=$(columns) || { rm -f "$_new"; exit 1; }
  if ! KIT_VALUE=$3 awk -v id="$1" -v cell="$2" -v icol="${_cols% *}" -v scol="${_cols#* }" -f "$kit_dir/set-cell.awk" "$_l" >"$_new"; then
    rm -f "$_new"; die "row $1 is not in $_l exactly once, or has no $2 cell (products.$(product).columns): nothing written"
  fi
  if [ "$dry" = 1 ]; then echo "dry-run: row $1 would read:"; grep -E "^\| *\**$1\** *\|" "$_new"; rm -f "$_new"; return 0; fi
  [ "$(cksum <"$_l")" = "$_before" ] || { rm -f "$_new"; die "$_l changed while writing: nothing written, try again"; }
  cat "$_new" >"$_l"; rm -f "$_new"
}
