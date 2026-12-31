#!/bin/sh
# land.sh: lands one pull request and keeps the plan in step with it.
# Usage: sh land.sh <pr number> <full head sha> [--dry-run] [--no-main-run | --wait-main] [--without-check "<name>=<reason>"]...
#          [--reruns <n>] [--rerun-wait <seconds>]
#   Run it in any checkout of the repository (it refuses when origin is another GitHub repository than the product's).
#   The pull request is given by its number, never by an address.
# What it trusts, and what it does not:
#   - The text of a pull request can be edited by anyone who can edit the pull request, so land.sh does not
#     read rows or issues from it. It reads the ship record that ship.sh posted as a comment, by the logged-in
#     user and for exactly this head ("kit-ship: head=<sha> body=<hash> rows=<IDs> part=<IDs> none=<yes|no>
#     issues=<owner/repo#n ...>").
#     A record written by another login is ignored. If the text changed after ship, land.sh says so.
#   - Every change needs a ready review on its head; with require_review = no the size of the change and the paths it
#     touches decide, never a line in the text. A person who can write a comment as the logged-in user, or push to the
#     repository, is still trusted: the kit does not protect against its own maintainer.
# Steps, each one a refusal when it fails (an answer of GitHub that cannot be read is a refusal too):
#   0. The author, before every other check: only a pull request opened by the account of org.merge_author is merged
#      (merge_author in lib.sh). Another login, a bot (dependabot[bot], app/dependabot), a row that is not set or is no
#      login, and an author that cannot be read are refusals, with no flag past them. A wanted change of anyone else is
#      read and redone as that account's own pull request; a bot's pull request is a signal only.
#   1. The ship record for this head, or a review on this head (a pull request opened by hand has no record: it
#      lands only with a review, and then the plan is not updated). A record for an earlier head only (a commit
#      pushed after ship) is a refusal that says to run ship.sh again on the branch: it posts a record for the new head.
#      When ship.sh refuses that head, docs/adopt.md, "When ship.sh refuses a new head", says the way past.
#   2. Review: every change needs a review posted on this head (post-review.sh) that opens the gate, by the logged-in
#      user or by a login with write access to the repository (on a public repository any account can post a review,
#      so others do not count), whatever the reason none is there: a review that was never posted, a post that was
#      refused, reviews that answer empty. With products.<name>.require_review = no (default yes) only a change of
#      more than products.<name>.review_lines changed lines (default 40), one that touches a path matching
#      products.<name>.review_paths (default "^\.github/") or one of 100 or more files needs one; a value other than
#      yes or no stops the tool. The files are read from every page of GitHub's list and counted against the
#      pull request's changed_files (pr_files in lib.sh): a count that differs, a list that cannot be read, or 3000
#      or more files (where GitHub's list stops) is a refusal. What a review says decides:
#      of each such login the newest word on this head counts (by time, then by review id, which rises with
#      time; when neither gives an order, a hold).
#        "Verdict: ready", or an approval that says no more         opens the gate
#        "Verdict: not ready" or "Verdict: ready after fixes",      holds the change, whatever its size and whatever
#        changes requested, a dismissed or pending review, a state  another reader said
#        land.sh does not know, and a text that speaks of a
#        verdict or "not ready" and has no verdict line it can read
#        any other comment                                          is no word: it opens nothing, and the verdict
#                                                                   the same login gave before it stays
#      The verdict line is the first line of the review that is not empty; a quoted one ("> Verdict: ready") is not
#      read as the reader's own. A reader takes a word back with a new review on the same head that starts with a
#      verdict line. The reviews are read after the checks are green, right before the merge. A review_paths that is no valid pattern stops the tool. A review by the pull request's
#      author is accepted with a note: the kit records the read but cannot prove it was independent.
#      products.<name>.require_other_reviewer = yes
#      accepts only a review by another login. With products.<name>.require_skills_line = yes the text (skills_check in
#      lib.sh, the check ship.sh runs too) and every ready review need a line "Skills read: <names>".
#      With products.<name>.ci = none (a product without CI) a pull request that changes code (a path matching
#      products.<name>.code_paths, grep -E without letter case; default: source and build files) is refused: it brings
#      CI and removes the setting. Every other change needs a ready review, and that review needs
#      the local gate it records on exactly this head, a line of its own "Local gate: passed on <full head sha>: <the
#      commands run>". post-review.sh refuses to post a ready review without the lines this step asks for (review_check
#      in lib.sh). Another value of ci than none stops the tool.
#      A head that releases or deploys (walk_needed in lib.sh: a branch release/..., a change of a version heading of
#      CHANGELOG.md, a path of products.<name>.deploy_paths) needs, in every ready review, a line of its own
#      "Walk: <the flows walked and the edge cases> on <full head sha>": the recorded walk of every real user flow and
#      the edge-case list, with their results. products.<name>.require_walk = no (default yes) turns this off; another
#      value, a deploy_paths that is no valid pattern, or files or a branch that cannot be read stop the tool. Such a
#      head needs a ready review whatever require_review says. A ready review held for its walk says why its "Walk:"
#      line does not count, and the form that does (walk_reason in lib.sh): none, a list item, quoted, a heading mark of
#      more than three "#" or with no blank after it, nothing named, or not on this head. "#", "##" or "###" and a blank may stand before "Walk:".
#   3. merge-when-green.sh: every check on the head passed, and every required check is there; with ci = none no check is
#      read (--no-ci, after step 2). --without-check goes to it as given: it passes a check that is not required and never
#      got a runner, posts that on the pull request before the merge, and the LANDED line names each such check and its
#      reason ("without: "<name>" (<reason>)").
#      The wait for them comes before the reviews are read (merge-when-green.sh --wait). In that wait a check whose job
#      was cancelled with no runner and no step is run again, as merge-when-green.sh says: --reruns <n> rounds at most
#      (default 6), --rerun-wait <seconds> apart (default 600), both given to it as they are. A check that runs again
#      after the reviews are read is a refusal, not a second wait, and the merge step runs nothing again (--reruns 0).
#      land.sh prints each rerun of the wait ("... Run again, <k> of <n>: gh run rerun ...") when the wait ends.
#      With products.<name>.neutral_squash = yes the squash commit holds the title and the number only, with an empty
#      body (for a public repository whose pull request text should not enter the history).
#      In a public repository merge-when-green.sh checks the live title, branch name and text as public text (public_text_check
#      in lib.sh) in the wait and again right before the merge: an edit made after ship.sh is refused, not merged.
#      With products.<name>.require_check (check names separated by commas; default none) each named check also needs a
#      check run on exactly this head, read from the commit's check runs: at least one, and every one of that name
#      completed with success. A missing, pending, skipped or failed one is a refusal, also with ci = none and with
#      --without-check. It is for a repository whose plan cannot make a check required. A commit status is no check run.
#   4. The merge commit is on origin/<default branch>. Then the worktree that holds the branch of the pull request is
#      removed (git worktree remove, never --force) and the local branch deleted (git branch -d, never -D), each line
#      starting "cleanup:", only when nothing can be lost: the branch is at the head that landed, the worktree is not the
#      main checkout nor the one land.sh runs in, git status --porcelain --untracked-files=all --ignore-submodules=none
#      there is empty, no file there is marked assume-unchanged or skip-worktree, and no stash entry names the branch.
#      Files Git ignores (build output, installed packages) go with the worktree. Otherwise it says what it left and
#      why. It never touches a worktree of another branch, and it never changes the exit.
#   5. The issues of the record (only issues of this repository) are closed while the text still closes them: a text
#      changed to "Refs #n" after ship takes the issue out, a text never adds one. A close that fails is read back
#      first and made again, three times in all (write_sure in lib.sh); then land.sh prints the command. The rows of the record, and the
#      rows that link those issues (by any of the issues in their links), are marked done with the pull request
#      address (mark-row.sh; the list is changed, not committed) when every issue they link is closed, also those of
#      other repositories; while one is open or its state cannot be read the row is marked part done and names it.
#      The rows of an issue in another repository of the list are marked too. A closed issue that no row links, with a
#      record that names no row, is said ("mark its row by hand") and exit 3.
#      The rows the record names as "part" ("Row: AB12 part" or "Part-of: AB12") are marked part done with the pull
#      request address and stay open, and so do the rows that link an issue on a "Part-of: #<n>" or "Part of #<n>" line
#      (for a Part-of: row ship.sh refuses a text that closes one of its issues).
#      A live text that says "Part of #<n>" while the text, the title or a commit message closes issue <n> is a refusal of
#      merge-when-green.sh, in the wait and again right before the merge, with a ship record or without one.
#   After the merge it prints one line with the open Dependabot alerts of the repository by severity, or "unknown" when
#   they are off or cannot be read (alerts_line in lib.sh). It only reports: it never holds a merge or changes the exit.
#   6. The default branch's own CI runs on the merge commit are read, KIT_MAIN_TRIES times (default 4), KIT_WAIT
#      seconds apart (default 30), so land.sh ends soon after the merge. A red main is reported (exit 1). Runs that are
#      not finished then are said ("main: still running: ..."): read them before the next
#      merge; exit 5. A list of runs that cannot be read is read again, and after the last read said (exit 5).
#      --wait-main waits for them, KIT_TRIES reads (default 120); unfinished then is exit 1. No run at all is
#      exit 1. A run that is not green only because jobs that are not required got no runner (cancelled, no runner, no
#      step) is no red main, where required checks are known and each one in that run succeeded: the line names them ("not-required job cancelled (no runner): ..."). --no-main-run skips
#      this step, for a repository whose CI does not run on the default branch; with ci = none it is skipped too
#      ("main: no CI").
# Last line: "LANDED <pr> <merge commit> main: <runs>", "NOT LANDED <pr>: <why>" or "NOT KNOWN <pr>: <why>" (the merge
# call ran but its result could not be read: check the pull request, then run land.sh again to update the plan).
# It never uses --admin and never force pushes. Exit: 0 landed and main green (or not read by choice: --no-main-run,
# ci = none; or red only for want of a runner), 1 not landed or main red, 2 usage error, 3 landed but an issue or a row
# could not be updated, 4 not known whether it merged, 5 landed but main is not read to the end (runs still running, or
# a list of runs that cannot be read).
set -eu
. "$(dirname "$0")/lib.sh"
usage='usage: sh land.sh <pr number> <full head sha> [--dry-run] [--no-main-run | --wait-main] [--without-check "<name>=<reason>"]... [--reruns <n>] [--rerun-wait <seconds>]'
# After the loop "$@" holds only the --without-check pairs and --reruns and --rerun-wait, which go to merge-when-green.sh
# as given (it checks them); wol is what the LANDED line says of the checks passed without.
pr=; sha=; main_run=1; wait_main=0; next=; wol=
for a in "$@"; do
  shift
  case $next in
    without) next=; set -- "$@" --without-check "$a"; wol="$wol${wol:+, }\"${a%%=*}\" (${a#*=})"; continue ;;
    reruns) next=; set -- "$@" --reruns "$a"; continue ;;
    rwait) next=; set -- "$@" --rerun-wait "$a"; continue ;;
  esac
  case $a in --dry-run) dry=1 ;; --no-main-run) main_run=0 ;; --wait-main) wait_main=1 ;; --without-check) next=without ;;
    --reruns) next=reruns ;; --rerun-wait) next=rwait ;;
    -*) echo "$usage" >&2; exit 2 ;;
    *) if [ -z "$pr" ]; then pr=$a; else sha=$a; fi ;; esac
done
{ [ -z "$next" ] && [ -n "$sha" ]; } || { echo "$usage" >&2; exit 2; }
wol=${wol:+; without: $wol}
need_number "$pr"
no() { echo "NOT LANDED $pr: $*"; exit 1; }
R=$(repo); b=$(branch)
need_origin
# 0. The author, before every other check: only a pull request of org.merge_author is merged (merge_author in lib.sh).
author=$(merge_author "$pr") || no "$author"
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-land.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
ci=$(ci_mode) || no "$ci"
noci=; [ "$ci" != none ] || noci=--no-ci

# 1. The ship record: posted by the logged-in user, for this head.
me=$(kit_login)
gh_read -e pr view "$pr" -R "$R" --json comments -q '.comments[] | [.author.login, (.body | gsub("[\r\n\t]+"; " "))] | @tsv' >"$T/comments" ||
  no "cannot read the comments of the pull request"
rec=$(awk -F'\t' -v me="$me" -v h="$sha" '$1 == me && index($2, "kit-ship: head=" h " ") == 1 { l = $2 } END { print l }' "$T/comments")
gh_read -e pr view "$pr" -R "$R" --json body -q .body >"$T/prbody" || no "cannot read the text of the pull request"
# A record for an earlier head only: a commit was pushed after ship. Landing now would leave the plan by hand, so ship.sh
# runs again (all its checks on the new head) and posts a record for this head on the same pull request.
if [ -z "$rec" ]; then
  prev=$(awk -F'\t' -v me="$me" 'me == $1 && index($2, "kit-ship: head=") == 1 { l = $2 } END { print l }' "$T/comments" | sed -n 's/^kit-ship: head=\([0-9a-f]*\) .*/\1/p')
  [ -z "$prev" ] || no "the ship record is for an earlier head ($prev), not $sha: run ship.sh again on the branch of the pull request (it checks the new head and posts a record for it, without a second pull request), then land.sh; when ship.sh refuses that head, see docs/adopt.md, \"When ship.sh refuses a new head\""
fi
rec_rows=; rec_part=; rec_pi=; rec_none=no; rec_issues=; rec_body=
if [ -n "$rec" ]; then
  rec_body=$(printf '%s\n' "$rec" | sed -n 's/.* body=\([^ ]*\).*/\1/p')
  rec_rows=$(printf '%s\n' "$rec" | sed -n 's/.* rows=\([^ ]*\).*/\1/p' | tr ',' ' ')
  rec_part=$(printf '%s\n' "$rec" | sed -n 's/.* part=\([^ ]*\).*/\1/p' | tr ',' ' ')
  rec_none=$(printf '%s\n' "$rec" | sed -n 's/.* none=\([^ ]*\).*/\1/p')
  rec_issues=$(printf '%s\n' "$rec" | sed -n 's/.* issues=\(.*\)$/\1/p')
  rec_pi=$(printf '%s\n' "$rec" | sed -n 's/.* partissues=\([^ ]*\).*/\1/p' | tr ',' ' ')
  now_body=$(printf '%s' "$(cat "$T/prbody")" | sha256)
  if [ "$now_body" != "$rec_body" ]; then
    echo "NOTE: the text of the pull request changed after ship: the plan follows the ship record (rows: ${rec_rows:-none}${rec_part:+; part: $rec_part}; issues: ${rec_issues:-none}), not the text; an issue the text no longer closes stays open"
  fi
fi

# 2. The review gate: a ready review on this head (with require_review no, only where size or paths ask for one).
lines=0
for k in additions deletions; do
  c=$(gh_read pr view "$pr" -R "$R" --json "$k" -q ".$k") || c=
  case $c in ''|*[!0-9]*) no "cannot read the $k of the pull request" ;; esac
  lines=$((lines + c))
done
limit=$(pkey review_lines 40); paths=$(pkey review_paths '^\.github/'); require=$(pkey require_review yes)
case $require in yes|no) ;; *) no "products.$(product).require_review is yes or no, not $require" ;; esac
why=$(pr_files "$pr" "$T/files" '[.filename] | @tsv') || no "$why"
nfiles=$(wc -l <"$T/files" | tr -d ' ')
# grep exits 1 for "no match" and 2 or more for a pattern it cannot read: only the first means that no path matches.
g=0; grep -E -e "$paths" "$T/files" >"$T/touched" || g=$?
[ "$g" -lt 2 ] || no "products.$(product).review_paths is not a valid pattern (grep -E): $paths"
touched=$(head -1 "$T/touched")
# A product with ci = none is one without code: a pull request that brings code brings its CI and removes the setting.
if [ "$ci" = none ]; then
  code=$(pkey code_paths '\.(go|rs|py|js|jsx|ts|tsx|mjs|cjs|sh|bash|swift|kt|java|c|h|cc|cpp|rb|php|cs|sql)$|(^|/)(Makefile|Dockerfile|package\.json|go\.mod|Cargo\.toml)$')
  cg=0; grep -iE -e "$code" "$T/files" >"$T/code" || cg=$?
  [ "$cg" -lt 2 ] || no "products.$(product).code_paths is not a valid pattern (grep -E): $code"
  [ ! -s "$T/code" ] || no "products.$(product).ci is none and the pull request changes code ($(head -1 "$T/code")): the pull request that brings code brings its CI workflow and removes the ci setting (products.$(product).code_paths says what counts as code)"
fi
# The wait for green comes first, so that a verdict posted during it is read.
# Without --dry-run the wait runs again a check that never got a runner (--wait); a dry run runs nothing.
wmode=--wait; [ "$dry" = 0 ] || wmode=--dry-run
# shellcheck disable=SC2086  # $noci is empty or one flag
green=$(sh "$kit_dir/merge-when-green.sh" "$pr" "$sha" $wmode $noci "$@" 2>&1) || no "$(printf '%s\n' "$green" | tail -1 | sed 's/^merge-when-green.sh: //')"
# The reruns of the wait, each "Run again, <k> of <n>: ...", are said (a dry run prints all of $green below).
[ "$dry" = 1 ] || printf '%s\n' "$green" | sed -n 's/^merge-when-green\.sh: \(.*never got a runner (cancelled with no runner.*\)/\1/p'
# products.<name>.require_check: checks this tool requires itself, on this head (step 3 in the header).
require_check=$(pkey require_check "")
if [ -n "$require_check" ]; then
  printf '%s\n' "$require_check" | tr ',' '\n' | sed 's/^ *//; s/ *$//; /^$/d' >"$T/require"
  [ -s "$T/require" ] || no "products.$(product).require_check names no check: $require_check"
  gh_read -e api "repos/$R/commits/$sha/check-runs?per_page=100&filter=latest" --paginate \
    -q '.check_runs[] | [.head_sha, .status, (.conclusion // "-"), .name] | @tsv' >"$T/runs" || no "cannot read the check runs of $sha"
  while IFS= read -r c; do
    state=$(C=$c awk -F'\t' -v h="$sha" '$1 == h && $4 == ENVIRON["C"] { n++; if ($2 != "completed") bad = $2; else if ($3 != "success") bad = $3 }
      END { print (bad != "" ? bad : n ? "success" : "missing") }' "$T/runs")
    [ "$state" = success ] || no "the check $c (products.$(product).require_check) is $state on $sha, not success: it must run and pass on this head"
  done <"$T/require"
fi
# One line per review: commit, state, time (none yet for a pending one: the newest), login, verdict line, "speaks"
# when the text has the word verdict or "not ready" anywhere, the review id, and "skills" when a line of the text
# starts with "Skills read:" and names something, and "gate" when one starts with "Local gate: passed on <this head>:" and
# names something, and the walk code: "walk" when a line starts with "Walk:", names something and then "on <this head>"
# (the sha is a full one: merge-when-green.sh refused any other above), else why not (walk_code_jq in lib.sh).
# shellcheck disable=SC2016  # a jq filter, not a shell text
gh_read -e api "repos/$R/pulls/$pr/reviews?per_page=100" --paginate -q '.[] | [(.commit_id // "-"), (.state // "-"), (.submitted_at // "~"), (.user.login // "ghost"),
  ([((.body // "") | gsub("[\r\t]"; " ") | split("\n")[] | select(test("[^ ]"))), ""][0]),
  (if (.body // "") | ascii_downcase | test("verdict|not[^a-z]+ready([^a-z]|$)") then "speaks" else "-" end),
  (.id // "-" | tostring),
  (if (.body // "") | test("(^|\n)'"$skills_line_re"'"; "i") then "skills" else "-" end),
  (if (.body // "") | test("(^|\n)'"$(gate_line_re "$sha")"'"; "i") then "gate" else "-" end),
  ('"$(walk_code_jq "$sha")"')] | @tsv' >"$T/reviews" || no "cannot read the reviews of the pull request"
awk -F'\t' 'NF != 10 || $7 !~ /^([0-9]+|-)$/ || $1 !~ /^([0-9a-f]+|-)$/ || $2 !~ /^[A-Z_]+$/ || $4 !~ /^[^ ]+$/ { exit 1 }' "$T/reviews" || no "cannot read the reviews of the pull request: an answer of another form"
# The newest word of each login on this head: login, word (ready or hold), the reason. "none" lines only count
# the comments that are no word.
skills_line=$(pkey require_skills_line no)
case $skills_line in yes|no) ;; *) no "products.$(product).require_skills_line is yes or no, not $skills_line" ;; esac
if [ "$skills_line" = yes ]; then
  why=$(skills_check "$T/prbody") || no "$why"
fi
# A head that releases or deploys needs a recorded walk in every ready review (walk_needed in lib.sh, post-review.sh too).
walk=$(walk_needed "$pr" "$sha") || no "$walk"
LC_ALL=C awk -F'\t' -v h="$sha" -v sk="$skills_line" -v ci="$ci" -v pk="$(product)" -v wk="$walk" \
  -v wnone="$(walk_reason none "$sha")" -v wlist="$(walk_reason list "$sha")" -v wquoted="$(walk_reason quoted "$sha")" \
  -v wempty="$(walk_reason empty "$sha")" -v whead="$(walk_reason head "$sha")" -v wheading="$(walk_reason heading "$sha")" '
  function verdict(l, speaks,   quoted) {
    l = tolower(l); quoted = (l ~ /^[^a-z]*>/); sub(/^[^a-z]+/, "", l); gsub(/[*_`#]/, "", l); gsub(/ +/, " ", l); sub(/^ /, "", l); sub(/ $/, "", l)
    if (quoted || l !~ /^verdict ?:/) return speaks == "speaks" ? "hold\ta text that speaks of a verdict or \"not ready\" without a verdict line land.sh can read" : ""
    sub(/^verdict ?: ?/, "", l)
    if (l == "ready") return "ready\tready"
    if (l == "ready after fixes") return "hold\tready after fixes"
    if (l == "not ready") return "hold\tnot ready"
    return "hold\ta verdict that is not ready, ready after fixes or not ready"
  }
  $1 == h {
    v = verdict($5, $6)
    if ($2 == "COMMENTED" || $2 == "APPROVED") w = (v == "" && $2 == "APPROVED") ? "ready\tapproved" : v
    else if ($2 == "CHANGES_REQUESTED") w = "hold\tchanges requested"
    else if ($2 == "DISMISSED") w = "hold\ta dismissed review"
    else if ($2 == "PENDING") w = "hold\ta pending review"
    else w = "hold\ta review in the state " $2
    if (w == "") { none++; next }
    if (sk == "yes" && w ~ /^ready/ && $8 != "skills") w = "hold\ta ready verdict without a line \"Skills read: <names>\""
    if (ci == "none" && w ~ /^ready/ && $9 != "gate") w = "hold\ta ready verdict without a line \"Local gate: passed on <head sha>: <commands>\" (products." pk ".ci is none)"
    if (wk != "" && w ~ /^ready/ && $10 != "walk") {
      wy = ($10 == "list") ? wlist : ($10 == "quoted") ? wquoted : ($10 == "heading") ? wheading : ($10 == "empty") ? wempty : ($10 == "head") ? whead : wnone
      w = "hold\ta ready verdict without a line \"Walk: <the flows walked and the edge cases> on <head sha>\" (" wk "): " wy
    }
    # Newest by time, then by review id (GitHub ids rise with time). With no id there is no sure order: the hold wins.
    tie = ($4 in word) && $3 == at[$4] && ($7 == "-" || id[$4] == "-")
    if (!($4 in word) || $3 > at[$4] || ($3 == at[$4] && !tie && $7 + 0 > id[$4] + 0) || (tie && w ~ /^hold/)) { word[$4] = w; at[$4] = $3; id[$4] = $7 }
  }
  END { for (l in word) print l "\t" word[l]; if (none) print "-\tnone\t" none }' "$T/reviews" >"$T/words.raw"
sort "$T/words.raw" >"$T/words"
# Only a word of the logged-in user, or of a login with write access to the repository, counts. On a public
# repository any GitHub account can post a review.
: >"$T/eligible"; outside=0; held=
while IFS=$(printf '\t') read -r l word why; do
  if [ "$word" = none ]; then echo "NOTE: $why review(s) on this head have no verdict line (\"Verdict: ready\") and do not count"; continue; fi
  if [ "$l" != "$me" ]; then
    perm=$(gh_read api "repos/$R/collaborators/$l/permission" -q .permission </dev/null) || perm=
    case $perm in admin|maintain|write) ;; read|triage|none) outside=$((outside + 1)); continue ;;
      *) no "cannot read the permission of $l, who reviewed $sha" ;; esac
  fi
  case $word in
    ready) echo "$l" >>"$T/eligible" ;;
    *) held="$held${held:+; }$l: $why" ;;
  esac
done <"$T/words"
[ -z "$held" ] || no "a reader holds $sha ($held): fix it and have the new head read, or have the same reader post a new review on this head that starts with the line \"Verdict: ready\" (post-review.sh)"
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
[ "$nfiles" -lt 100 ] || need="100 or more files"
[ "$require" != yes ] || need="products.$(product).require_review is yes"
[ "$ci" != none ] || need="products.$(product).ci is none: a ready review records the local gate"
[ -z "$walk" ] || need="$walk: a ready review records the walk"
if [ "$counted" = 0 ]; then
  if [ -n "$need" ]; then
    if [ "$any" != 0 ]; then no "$need: it needs a review by someone other than the author of the pull request on $sha"; fi
    no "no ready review on $sha ($need): post an independent review on $sha first, one that starts with \"Verdict: ready\" (post-review.sh; reviews by logins without write permission do not count)"
  fi
  [ -n "$rec" ] || no "no ship record and no review on $sha: ship the pull request with ship.sh, or post a review (a review by a login without write permission does not count)"
fi

# 3. Merge at this exact head. One read of the checks: they were green above, and a new wait would miss a new verdict.
if [ "$dry" = 1 ]; then printf '%s\n' "$green"; exit 0; fi
# shellcheck disable=SC2086
mrc=0; out=$(KIT_TRIES=1 sh "$kit_dir/merge-when-green.sh" "$pr" "$sha" $noci "$@" --reruns 0 2>&1) || mrc=$?
why=$(printf '%s\n' "$out" | tail -1 | sed 's/^merge-when-green.sh: //')
# 3 from merge-when-green.sh: the merge call ran, but what it did cannot be read. The change may be merged.
if [ "$mrc" = 3 ]; then echo "NOT KNOWN $pr: $why"; exit 4; fi
[ "$mrc" = 0 ] || no "$why"
m=$(printf '%s\n' "$out" | tail -1 | sed -n 's/^MERGED //p')

# 4. On the default branch.
git fetch -q origin
git merge-base --is-ancestor "$m" "origin/$b" || no "merged as $m, but that commit is not on origin/$b"

# The worktree of the branch that landed goes, and then the branch, when nothing in them can be lost. A report only.
# kept <what> <why>: says what stays. tidy <branch>: the steps (step 4 in the header).
kept() { echo "cleanup: left $1: $2"; }
tidy() {
  _tb=$1
  [ -n "$_tb" ] || { kept "the worktree and the branch" "the branch of the pull request cannot be read"; return 0; }
  _th=$(git rev-parse -q --verify "refs/heads/$_tb^{commit}" 2>/dev/null) || { echo "cleanup: no local branch $_tb"; return 0; }
  # A branch of the same name at another commit (more work, or the branch of a fork) is not the one that landed.
  [ "$_th" = "$sha" ] || { kept "the branch $_tb" "it is at $(printf %s "$_th" | cut -c1-8), not at the head that landed"; return 0; }
  git worktree list --porcelain >"$T/worktrees" 2>/dev/null || { kept "the branch $_tb" "git worktree list failed"; return 0; }
  _tw=$(awk -v ref="branch refs/heads/$_tb" 'index($0, "worktree ") == 1 { w = substr($0, 10) } $0 == ref { print w; exit }' "$T/worktrees")
  if [ -n "$_tw" ]; then
    _tp=$(cd "$_tw" 2>/dev/null && pwd -P) || { kept "the worktree $_tw" "its folder cannot be read"; return 0; }
    _tm=$(sed -n '1s/^worktree //p' "$T/worktrees")
    [ "$_tp" != "$(cd "$_tm" 2>/dev/null && pwd -P)" ] || { kept "the branch $_tb" "the main checkout holds it"; return 0; }
    [ "$_tp" != "$(cd "$(git rev-parse --show-toplevel)" && pwd -P)" ] || { kept "the worktree $_tw" "land.sh runs in it"; return 0; }
    # The flags keep a config (status.showUntrackedFiles, submodule.<name>.ignore) from hiding a file.
    _ts=$(git -C "$_tw" status --porcelain --untracked-files=all --ignore-submodules=none 2>/dev/null) ||
      { kept "the worktree $_tw" "git status cannot read it"; return 0; }
    [ -z "$_ts" ] || { kept "the worktree $_tw" "it has changes (git status --porcelain is not empty)"; return 0; }
    # A file marked assume-unchanged (a lower-case tag) or skip-worktree (S) hides its edits from git status.
    _tv=$(git -C "$_tw" ls-files -v 2>/dev/null) || { kept "the worktree $_tw" "git ls-files cannot read it"; return 0; }
    if printf '%s\n' "$_tv" | grep -q '^[a-zS] '; then
      kept "the worktree $_tw" "a file is marked assume-unchanged or skip-worktree (git ls-files -v), so git status may hide its edits"
      return 0
    fi
    if git stash list --format=%gs 2>/dev/null | awk -v b="$_tb" 'index($0, "WIP on " b ":") == 1 || index($0, "On " b ":") == 1 { f = 1 } END { exit !f }'; then
      kept "the worktree $_tw" "a stash entry names $_tb (git stash list)"; return 0
    fi
    _te=$(git worktree remove "$_tw" 2>&1) || { kept "the worktree $_tw" "git worktree remove refused: $(printf '%s\n' "$_te" | head -1)"; return 0; }
    echo "cleanup: removed the worktree $_tw"
  fi
  _te=$(git branch -d "$_tb" 2>&1) || { kept "the branch $_tb" "git branch -d refused: $(printf '%s\n' "$_te" | head -1)"; return 0; }
  echo "cleanup: deleted the branch $_tb"
}
tidy "$(gh_read pr view "$pr" -R "$R" --json headRefName -q .headRefName)" || true

# 5. The plan follows the merge, as the ship record says.
rc=0
url="https://github.com/$R/pull/$pr"; short=$(printf %s "$m" | cut -c1-8)
ids=$rec_rows
if [ -z "$rec" ]; then
  echo "no ship record: the plan is not updated: close the issues and mark the rows by hand"; rc=3
fi
# The issues the text closes now: the record bounds what is closed, the text can only take an issue out.
body_issues "$T/prbody" "$R" closing >"$T/closes"
: >"$T/rows"; listread=1
if [ -n "$rec_issues$rec_rows$rec_pi" ]; then ( rows ) >"$T/rows" || { echo "the list cannot be read: no row is marked"; rc=3; listread=0; : >"$T/rows"; }; fi
# "Part-of: #<n>" and "Part of #<n>": the rows that link a part issue of the record are part rows; the issue is not closed.
for i in $rec_pi; do
  rec_part="$rec_part $(awk -F'\t' -v i="$i" '{ n = split(tolower($8), p, " "); for (k = 1; k <= n; k++) if (p[k] == tolower(i)) { print $1; break } }' "$T/rows" | tr '\n' ' ')"
done
# closed: the issue $i is closed, the read back of a close that failed (write_sure in lib.sh).
# shellcheck disable=SC2329  # write_sure calls it
closed() { [ "$(kit_gh issue view "${i#*#}" -R "$R" --json state -q .state 2>/dev/null)" = CLOSED ]; }
for i in $rec_issues; do
  # the rows that link the issue, among all the issues of their links (rows.awk prints them in its last field), also
  # for an issue of another repository that shares the list: the state of each link decides done or part done.
  # $8: the links that may mark a row (rows.awk).
  found=$(awk -F'\t' -v i="$i" '{ n = split(tolower($8), l, " "); for (k = 1; k <= n; k++) if (l[k] == tolower(i)) { print $1; break } }' "$T/rows")
  if [ "$(printf '%s' "${i%#*}" | tr '[:upper:]' '[:lower:]')" != "$(printf '%s' "$R" | tr '[:upper:]' '[:lower:]')" ]; then echo "issue $i: in another repository, not closed"; rc=3; ! grep -qxiF -e "$i" "$T/closes" || ids="$ids $found"; continue; fi
  grep -qixF -e "$i" "$T/closes" || { echo "issue $i: the text no longer closes it, not closed"; continue; }
  st=$(kit_gh issue view "${i#*#}" -R "$R" --json state -q .state 2>/dev/null || echo UNKNOWN)
  case $st in
    CLOSED) echo "issue $i: closed" ;;
    OPEN) if write_sure closed kit_gh issue close "${i#*#}" -R "$R" -c "Closed by $url ($short)." >/dev/null 2>&1; then echo "issue $i: closed by land"
      else echo "issue $i: NOT closed (three tries, each read back): close it by hand: gh issue close ${i#*#} -R $R -c \"Closed by $url ($short).\""; rc=3; fi ;;
    *) echo "issue $i: cannot be read"; rc=3 ;;
  esac
  if [ "$listread" = 1 ] && [ -z "$found$rec_rows$rec_part" ]; then echo "issue $i: no row of the list links it: mark its row by hand"; rc=3; fi
  ids="$ids $found"
done
# a row the record names as part stays part, even when a closed issue links it; a row is done only when every issue
# it links is closed, in this repository or another one
marked=0
for id in $(printf '%s\n' "$ids" | tr ' ' '\n' | sed '/^$/d' | sort -u | grep -vxF "$(printf '%s\n' "$rec_part" | tr ' ' '\n' | sed '/^$/d')" || true); do
  marked=1; open=; unknown=
  links=$(awk -F'\t' -v id="$id" '$1 == id { print ($8 != "" ? $8 : $7); exit }' "$T/rows")
  for l in $links; do
    case $(gh_read issue view "${l#*#}" -R "${l%#*}" --json state -q .state 2>/dev/null || true) in
      CLOSED) ;;
      OPEN) open="$open${open:+, }$l" ;;
      *) unknown="$unknown${unknown:+, }$l"; rc=3 ;;
    esac
  done
  if [ -z "$open$unknown" ]; then
    if sh "$kit_dir/mark-row.sh" "$id" "done" "$url ($short)." >/dev/null; then echo "row $id: done"; else echo "row $id: NOT marked"; rc=3; fi
  else
    left="${open:+still open: $open}${open:+${unknown:+; }}${unknown:+state unknown: $unknown}"
    if sh "$kit_dir/mark-row.sh" "$id" "part" "$url ($short).${open:+ Still open: $open.}${unknown:+ State unknown: $unknown.}" >/dev/null; then
      echo "row $id: part done ($left)"
    else echo "row $id: NOT marked"; rc=3; fi
  fi
done

for id in $(printf '%s\n' "$rec_part" | tr ' ' '\n' | sed '/^$/d' | sort -u); do
  marked=1
  # A finished row stays as it is: "Part done" would read as open again.
  case $(awk -F'\t' -v id="$id" '$1 == id { print $2; exit }' "$T/rows") in
    done|dropped) echo "row $id: finished already, left as it is"; continue ;;
  esac
  if sh "$kit_dir/mark-row.sh" "$id" part "$url ($short)." >/dev/null; then echo "row $id: part done"; else echo "row $id: NOT marked"; rc=3; fi
done
# a row that a closed issue links is marked also when the text says "none" (row IDs that stay out of public text)
[ -z "$rec" ] || [ "$rec_none" != yes ] || [ "$marked" = 1 ] || echo "row none: nothing to mark"

# The open Dependabot alerts after the merge, as a report only.
alerts_line "$T/alerts"

# 6. The default branch's own runs.
if [ "$main_run" = 0 ]; then echo "LANDED $pr $m main: not read$wol"; exit $rc; fi
if [ "$ci" = none ]; then echo "LANDED $pr $m main: no CI (products.$(product).ci is none)$wol"; exit $rc; fi
# A short wait by default, so that land.sh ends soon after the merge; --wait-main waits for the runs to finish.
most=${KIT_MAIN_TRIES:-4}; [ "$wait_main" = 0 ] || most=${KIT_TRIES:-120}
bad=':(failure|cancelled|timed_out|startup_failure|action_required)( |$)'
# no_runner: every run of main that is not green holds only jobs that no runner took (unacquired_run), none of them a
# required check: prints those jobs. A required job of such a run that did not succeed (skipped, as it needs one of them)
# is no pass: prints it and returns 2. Else, and where no required check is known, returns 1.
no_runner() {
  _req=$(required_checks "$b" >/dev/null 2>&1; printf '%s\n' "$reqs") || return 1
  [ -n "$_req" ] || return 1
  _nr=; _ns=
  for _id in $(printf '%s\n' "$all" | awk -F: '$3 ~ /^(failure|cancelled|timed_out|startup_failure|action_required)$/ { print ($4 == "" ? "none" : $4) }'); do
    _n=$(unacquired_run "$_id" "$m") || return 1
    _nr="$_nr${_nr:+, }$_n"
  done
  [ -n "$_nr" ] || return 1
  while IFS= read -r _r; do
    [ -n "$_r" ] || continue
    case $_nr in *"\"$_r\""*) return 1 ;; esac
    # The jobs of those runs, as unacquired_run read them: id, name, head, status, conclusion.
    ! cat "$T"/runjobs.* | awk -F'\t' -v r="$_r" '$2 == r && $5 != "success" { f = 1 } END { exit !f }' || _ns="$_ns${_ns:+, }\"$_r\""
  done <<EOF
$_req
EOF
  [ -z "$_ns" ] || { printf 'required job did not run: %s\n' "$_ns"; return 2; }
  printf '%s\n' "$_nr"
}
tries=0; late=
while :; do
  # A read that fails is made again like a run not there yet: the merge is done, so nothing here may end the tool.
  listed=1
  all=$(kit_gh run list -R "$R" --branch "$b" --commit "$m" --json name,status,conclusion,databaseId \
    -q '.[] | "\(.name | gsub("[ :]"; "-")):\(.status):\(.conclusion):\(.databaseId)"') || { all=; listed=0; }
  runs=$(printf '%s\n' "$all" | awk -F: 'NF { printf "%s:%s:%s ", $1, $2, $3 }')
  if [ -n "$runs" ] && ! printf '%s\n' "$runs" | grep -qE ':(queued|in_progress|pending|waiting|requested):'; then break; fi
  tries=$((tries + 1))
  if [ "$tries" -ge "$most" ]; then
    [ "$listed" = 1 ] || { echo "LANDED $pr $m main: merged; the runs of the default branch could not be read after $tries reads: read them before the next merge (gh run list -R $R --commit $m)$wol"; exit 5; }
    { [ "$wait_main" = 0 ] && [ -n "$runs" ]; } || { echo "LANDED $pr $m main: NO FINISHED RUN after $tries reads: ${runs:-none}$wol"; exit 1; }
    late=1; break
  fi
  sleep "${KIT_WAIT:-30}"
done
res=$(printf '%s\n' "$runs" | tr ' ' '\n' | awk -F: 'NF { print $1 ":" $3 }' | tr '\n' ' ')
still=
[ -z "$late" ] || still="still running: $runs: not read to the end; read it before the next merge (gh run list -R $R --commit $m), or land with --wait-main"
if printf '%s\n' "$runs" | grep -qE "$bad"; then
  nr=0; skipped=$(no_runner) || nr=$?
  if [ "$nr" = 0 ]; then
    echo "LANDED $pr $m main: $res: not-required job cancelled (no runner): $skipped${still:+; $still}$wol"
    [ -z "$still" ] || exit 5
    exit $rc
  fi
  echo "LANDED $pr $m main: RED: $res: ${skipped:+$skipped: }fix main before the next merge$wol"; exit 1
fi
if [ -n "$still" ]; then echo "LANDED $pr $m main: $still$wol"; exit 5; fi
echo "LANDED $pr $m main: $res$wol"
exit $rc
