#!/bin/sh
# land.test.sh: land.sh with products.<name>.require_check, the checks it requires itself on the exact head, and the
# gate on the author of a pull request (org.merge_author) in land.sh, merge-when-green.sh and land-stack.sh, code under
# ci = none, the rows of the issues that land.sh closes, and the runs of main after the merge. Each case
# runs against a local fixture (a bare git repository as the remote, gh-stub.sh in place of gh).
# Usage: sh starter/tools/tests/land.test.sh [<tools folder>]
# shellcheck disable=SC2016  # backticks in the sample rows are text, not command substitution
# Needs: git, awk, sed, jq. Ends with "land: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-land-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
export KIT_GH="$here/gh-stub.sh" STUB_REPO=demo/app STUB_DIR="$T/gh" STUB_BARE="$T/remote.git" KIT_ORG="$T/ORGANIZATION.md"
export KIT_PRODUCT=app KIT_WAIT=0 KIT_READ_WAIT=0 KIT_WRITE_WAIT=0 KIT_TRIES=3 KIT_DATE=2026-12-07
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
export GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
unset PRIVATE_WORDS_TEXT KIT_VISIBILITY

ok=0; bad=0; OUT=
# t <name> <want exit> <want text> <command ...>
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); rc=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$rc" = "$want" ] && [ "$has" = 1 ]; then ok=$((ok + 1))
  else bad=$((bad + 1)); echo "FAIL: $name (exit $rc, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi
}
# org [<require_check value>]: the organization file, with the row only when a value is given.
org() {
  cat >"$KIT_ORG" <<EOF
| Key | Value |
|---|---|
| \`org.author\` | Jane Example <jane@example.com> |
| \`org.merge_author\` | maintainer |
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $T/gaps.md |
| \`products.app.prefix\` | XY |
| \`products.app.visibility\` | private |
EOF
  # shellcheck disable=SC2016  # the backticks are the text of the row
  [ -z "${1:-}" ] || printf '| `products.app.require_check` | %s |\n' "$1" >>"$KIT_ORG"
}
# run_of <head sha of the run> <status> <conclusion or null> [name]: one check run as GitHub gives it.
run_of() { jq -nc --arg h "$1" --arg s "$2" --arg c "$3" --arg n "${4:-secret-scan}" '{head_sha: $h, name: $n, status: $s, conclusion: (if $c == "null" then null else $c end)}'; }
# runs <sha asked> [check run ...]: what GitHub answers for the check runs of that commit.
runs() { s=$1; shift; printf '%s\n' "$@" | jq -sc '{total_count: length, check_runs: .}' >"$STUB_DIR/check-runs/$s"; }
# mkpr <name> [file]: a pull request of one file with a ready review and a green check; sets PR and H.
mkpr() {
  (git checkout -q -b "feat/$1" origin/main && echo "$1" >"${2:-$1.txt}" && git add "${2:-$1.txt}" && git commit -q -m "feat: $1" &&
    git push -q origin "feat/$1" && git checkout -q main) || exit 1
  H=$(git rev-parse "feat/$1")
  PR=$("$KIT_GH" pr create -R demo/app -H "feat/$1" -t "feat: $1" -F "$T/body" | sed 's#.*/##')
  "$KIT_GH" pr review "$PR" -R demo/app --comment --body-file "$T/review"
  echo "SUCCESS test" >"$STUB_DIR/checks/$H"
  "$KIT_GH" pr comment "$PR" -R demo/app -b "kit-ship: head=$H body=x rows= part= none=yes issues="
}
land() { sh "$tools/land.sh" "$PR" "$H" --no-main-run "$@"; }

mkdir -p "$STUB_DIR/checks" "$STUB_DIR/check-runs"
printf '# Planned work\n' >"$T/gaps.md"
echo "Adds one file." >"$T/body"
printf 'Verdict: ready\n\nRead by a session that did not write it.\n' >"$T/review"
org
git init -q --bare -b main "$STUB_BARE"
git clone -q "$STUB_BARE" "$T/app" 2>/dev/null
(cd "$T/app" && echo "# app" >README.md && git add README.md && git commit -q -m "docs: start" && git push -q origin main) || exit 1
cd "$T/app" || exit 1
other=$(git rev-parse main)
mkpr one

refused="NOT LANDED $PR: the check secret-scan (products.app.require_check)"
org secret-scan
t "require_check: no run of the check refuses" 1 "$refused is missing on $H" land
runs "$H" "$(run_of "$H" in_progress null)"
t "require_check: a pending run refuses" 1 "$refused is in_progress on $H" land
runs "$H" "$(run_of "$H" completed failure)"
t "require_check: a failed run refuses" 1 "$refused is failure on $H" land
runs "$H" "$(run_of "$H" completed skipped)"
t "require_check: a skipped run refuses" 1 "$refused is skipped on $H" land
runs "$H" "$(run_of "$H" completed failure)" "$(run_of "$H" completed success)"
t "require_check: one failed run among passed ones of the name refuses" 1 "$refused is failure on $H" land
runs "$H" "$(run_of "$H" completed success lint)"
t "require_check: the success of another check does not count" 1 "$refused is missing on $H" land
runs "$H"; runs "$other" "$(run_of "$other" completed success)"
t "require_check: success on another commit only refuses" 1 "$refused is missing on $H" land
runs "$H" "$(run_of "$other" completed success)"
t "require_check: a run that names another head does not count" 1 "$refused is missing on $H" land
runs "$H" "$(run_of "$H" completed success)"
: >"$STUB_DIR/check-runs-fail"
t "require_check: check runs that cannot be read refuse" 1 "NOT LANDED $PR: cannot read the check runs of $H" land
rm "${STUB_DIR:?}/check-runs-fail"
org "secret-scan, deep scan"
t "require_check: each name of the list is needed" 1 "the check deep scan (products.app.require_check) is missing on $H" land
org " , "
t "require_check: a row that names no check refuses" 1 "require_check names no check" land
org secret-scan
t "require_check: success on the head passes a dry run" 0 "dry-run: would squash-merge" land --dry-run
org "secret-scan, deep scan"
runs "$H" "$(run_of "$H" completed success)" "$(run_of "$H" completed success "deep scan")"
t "require_check: every named check passed, it lands" 0 "LANDED $PR " land

# Not set: no check run is asked for, and a head without any lands.
org
mkpr two
: >"$STUB_DIR/calls"
t "require_check: not set, it lands as before" 0 "LANDED $PR " land
t "require_check: not set, the check runs are not read" 1 "0" grep -c check-runs "$STUB_DIR/calls"

# The author: only a pull request opened by org.merge_author is merged, by each tool that merges, before any other read.
mkpr three
by() { echo "$1" >"$STUB_DIR/pr/$PR/author"; }
green() { sh "$tools/merge-when-green.sh" "$PR" "$H" --dry-run; }
stack() { sh "$tools/land-stack.sh" "$PR" --no-main-run; }
# only_author <name>: the refusal came before any other read of GitHub and before any merge call.
only_author() { t "$1: nothing but the author was read" 1 "" grep -v -e '--json author' "$STUB_DIR/calls"; }
for tool in land green stack; do
  case $tool in land) stop="NOT LANDED $PR: " ;; green) stop="merge-when-green.sh: " ;; stack) stop="STACK STOPPED at $PR: " ;; esac
  org; by other-person; : >"$STUB_DIR/calls"
  t "author ($tool): another person refuses" 1 "${stop}pull request $PR was opened by other-person, and only pull requests of maintainer (org.merge_author) are merged" $tool
  only_author "author ($tool): another person"
  by 'dependabot[bot]'; : >"$STUB_DIR/calls"
  t "author ($tool): a bot refuses" 1 "${stop}pull request $PR was opened by the bot dependabot[bot]" $tool
  only_author "author ($tool): a bot"
  by app/dependabot
  t "author ($tool): a bot named as an app refuses" 1 "${stop}pull request $PR was opened by the bot app/dependabot" $tool
  by maintainer; grep -v merge_author "$KIT_ORG" >"$T/org.unset"; mv "${T:?}/org.unset" "${KIT_ORG:?}"
  t "author ($tool): no org.merge_author row refuses and names the row" 1 "${stop}org.merge_author is not set in $KIT_ORG" $tool
  # shellcheck disable=SC2016  # the backticks are the text of the row
  printf '| `org.merge_author` | dependabot[bot] |\n' >>"$KIT_ORG"
  t "author ($tool): a row that is no login of a person refuses" 1 "${stop}org.merge_author is \"dependabot[bot]\", which is no GitHub login" $tool
  org; mkdir -p "$STUB_DIR/pr-view-fails"; : >"$STUB_DIR/pr-view-fails/author"
  t "author ($tool): an author that cannot be read refuses" 1 "${stop}cannot read the author of the pull request $PR" $tool
  rm "${STUB_DIR:?}/pr-view-fails/author"
  t "author ($tool): no refusal merged it" 0 OPEN cat "$STUB_DIR/pr/$PR/state"
done
by Maintainer
t "author (land): the login of the row passes, letter case ignored" 0 "dry-run: would squash-merge" land --dry-run
by maintainer
t "author (green): the login of the row passes" 0 "dry-run: would squash-merge" green
t "author (stack): the login of the row lands" 0 "STACK LANDED $PR" stack

# A product with ci = none is one without code: a pull request that changes code is refused.
org
printf '| `products.app.ci` | none |\n' >>"$KIT_ORG"
mkpr tool tool.sh
t "ci none: a pull request that changes code is refused" 1 "ci is none and the pull request changes code (tool.sh)" land --dry-run
printf '| `products.app.code_paths` | `\.txt$` |\n' >>"$KIT_ORG"
mkpr notes
t "ci none: code_paths says what counts as code" 1 "changes code (notes.txt)" land --dry-run
printf '| `products.app.code_paths` | `^$` |\n' >>"$KIT_ORG"
t "ci none: code_paths that matches no file refuses nothing" 1 "Local gate: passed on" land --dry-run

# After the merge: the rows, the issues and the runs of main.
# row <ID> <issue address part>: a fresh list of one open row that links the issue.
row() { printf '# Planned work\n\n| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |\n|---|---|---|---|---|---|---|---|\n| %s | A gap. Issue: https://github.com/%s | P1 | S | x | none | none | Open (2026-12-01) |\n' "$1" "$2" >"$T/gaps.md"; }
# closing <name> <issue>: a pull request whose text closes the issue, and whose record says so.
closing() {
  echo "Closes $2" >"$T/body"; mkpr "$1"
  "$KIT_GH" pr comment "$PR" -R demo/app -b "kit-ship: head=$H body=x rows= part= none=yes issues=$2" >/dev/null
  echo "Adds one file." >"$T/body"
}
org
"$KIT_GH" issue create -R demo/app -t web >/dev/null
row XY01 demo/web/issues/1
closing shared demo/web#1
t "shared list: the row of an issue in another repository is marked" 3 "row XY01: part done (state unknown: demo/web#1)" land
row XY01 demo/app/issues/9
closing norow demo/app#1
t "no row: a closed issue that no row links is said, exit 3" 3 "issue demo/app#1: no row of the list links it: mark its row by hand" land

# A link in the status cell marks only an open row whose gap text names no issue.
head_rows() { printf '# Planned work\n\n| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |\n|---|---|---|---|---|---|---|---|\n'; }
# line <ID> <gap> <status>
line() { printf '| %s | %s | P1 | S | x | none | none | %s |\n' "$1" "$2" "$3"; }
u=https://github.com/demo/app/issues
"$KIT_GH" issue create -R demo/app -t status >/dev/null; n=$("$KIT_GH" issue create -R demo/app -t shared); n=${n##*/}
{ head_rows; line XY01 A. "Dropped (2026-12-01). Issue: $u/$n"; line XY02 "B. Issue: $u/$n" "Open (2026-12-01)"
  line XY03 "C. Issue: $u/99" "Open (2026-12-01). Issue: $u/$n"; line XY04 D. "Released (2026-12-01): v1. Issue: $u/$n"
  line XY05 E. "Folded into XY02. Issue: $u/$n"; } >"$T/gaps.md"
closing status "demo/app#$n"
t "status link: the open row the gap text names is done" 0 "row XY02: done" land
t "status link: a dropped row is left as it was" 0 "| none | Dropped (2026-12-01)" grep "^| XY01" "$T/gaps.md"
absent_row() { case $OUT in *"row $1:"*) bad=$((bad + 1)); echo "FAIL: status link: row $1 is not changed" ;; *) ok=$((ok + 1)) ;; esac; }
for r in XY01 XY03 XY04 XY05; do absent_row "$r"; done
# "No row links it" is said only when the list was read.
rm "${T:?}/gaps.md"
"$KIT_GH" issue create -R demo/app -t unread >/dev/null; n=$("$KIT_GH" issue create -R demo/app -t unread2); n=${n##*/}
closing unread "demo/app#$n"
t "no row: a list that cannot be read is said as that" 3 "the list cannot be read" land
case $OUT in *"no row of the list links it"*) bad=$((bad + 1)); echo "FAIL: no row: not said for a list that was not read" ;; *) ok=$((ok + 1)) ;; esac

# The runs of main. gh: the stand-in, and after a merge the jobs of run 9, on the merge commit: "lint" passed and
# "mac build" got no runner.
printf '# Planned work\n' >"$T/gaps.md"
mkdir -p "$STUB_DIR/runjobs"
cat >"$T/gh-wrap" <<EOF
#!/bin/sh
case "\$1 \$2" in "run list")
  [ ! -e "$T/run-list-fails" ] || { echo "gh: HTTP 502" >&2; exit 1; }
  [ ! -e "$T/run-list-fails-once" ] || { rm "${T:?}/run-list-fails-once"; echo "gh: HTTP 502" >&2; exit 1; } ;;
esac
"$here/gh-stub.sh" "\$@"; rc=\$?
[ "\$1 \$2" != "pr merge" ] || jq -nc --arg h "\$(git --git-dir="$STUB_BARE" rev-parse main)" '{jobs: [{id: 1, name: "lint", head_sha: \$h, status: "completed", conclusion: "success", runner_id: 3, runner_name: "r", steps: [{}]}, {id: 2, name: "mac build", head_sha: \$h, status: "completed", conclusion: "cancelled", runner_id: 0, runner_name: "", steps: []}]}' >"$STUB_DIR/runjobs/9"
exit \$rc
EOF
chmod +x "$T/gh-wrap"
main_land() { KIT_GH="$T/gh-wrap" sh "$tools/land.sh" "$PR" "$H" "$@"; }
echo "CI:completed:failure:9" >"$STUB_DIR/main-run"
mkpr cancelled
t "main: with no required check known, a job with no runner leaves main red" 1 "main: RED: CI:failure" main_land
printf '| `products.app.required_checks` | lint |\n' >>"$KIT_ORG"
mkpr cancelled2
printf 'SUCCESS test\nSUCCESS lint\n' >"$STUB_DIR/checks/$H"
t "main: a job that is not required and got no runner is no red main" 0 "not-required job cancelled (no runner): \"mac build\"" main_land
printf '| `products.app.required_checks` | mac build |\n' >>"$KIT_ORG"
mkpr required
printf 'SUCCESS test\nSUCCESS mac build\n' >"$STUB_DIR/checks/$H"
t "main: a required job that got no runner is red" 1 "main: RED: CI:failure" main_land
# A required job that needs the job with no runner is skipped: it never ran, which is no pass.
org
printf '| `products.app.required_checks` | deploy |\n' >>"$KIT_ORG"
sed 's/steps: \[\]}]}/steps: []}, {id: 3, name: "deploy", head_sha: $h, status: "completed", conclusion: "skipped", runner_id: 0, runner_name: "", steps: []}]}/' "$T/gh-wrap" >"$T/gh-skip"; chmod +x "$T/gh-skip"
mkpr skipped
printf 'SUCCESS test\nSUCCESS deploy\n' >"$STUB_DIR/checks/$H"
t "main: a required job skipped for want of a runner is named, and red" 1 "required job did not run: \"deploy\"" env KIT_GH="$T/gh-skip" sh "$tools/land.sh" "$PR" "$H"
org
printf '| `products.app.required_checks` | lint |\n' >>"$KIT_ORG"
printf 'CI:completed:failure:9\nSlow:in_progress:\n' >"$STUB_DIR/main-run"
mkpr both
printf 'SUCCESS test\nSUCCESS lint\n' >"$STUB_DIR/checks/$H"
t "main: a job with no runner while another workflow runs is not a clean ending" 5 "\"mac build\"; still running: CI:completed:failure Slow:in_progress:" main_land
org
echo "CI:in_progress:" >"$STUB_DIR/main-run"
mkpr running
t "main: runs that are not finished are said, and land.sh ends" 5 "main: still running: CI:in_progress:" main_land
mkpr waited
t "main: --wait-main holds an unfinished run as not green" 1 "NO FINISHED RUN after 3 reads" main_land --wait-main
rm "${STUB_DIR:?}/main-run"
# A read of the runs that fails after the merge never ends the tool.
mkpr once; : >"$T/run-list-fails-once"
t "main: a read of the runs that fails once is made again" 0 "main: CI:success" main_land
mkpr unreadable; : >"$T/run-list-fails"
t "main: runs that cannot be read are said, and the merge stands" 5 "main: merged; the runs of the default branch could not be read after 4 reads" main_land
rm "${T:?}/run-list-fails"

echo "land: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
