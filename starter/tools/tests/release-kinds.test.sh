#!/bin/sh
# release-kinds.test.sh: the kind gate of release.sh, alone. With products.<name>.kind_evidence set, release.sh tags
# only a commit that the evidence file covers: each test kind 1 to 8 (and 9 with kind9 yes) on the full commit, with
# its evidence or an allowed exception; the repository's own gate; and the recovery command of an entry that fails. Runs against a local fixture (a bare git repository as the remote, gh-stub.sh
# in place of gh); nothing is published.
# Usage: sh starter/tools/tests/release-kinds.test.sh   Needs: git, awk, sed, jq. Ends with "release-kinds: N cases
# as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample rows are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1; tools=$(dirname "$here")
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-kinds.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
export KIT_GH="$here/gh-stub.sh" STUB_REPO=demo/app KIT_PRODUCT=app KIT_WAIT=0 KIT_READ_WAIT=0 KIT_WRITE_WAIT=0 KIT_TRIES=3 KIT_DATE=2026-12-07
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
export GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
unset PRIVATE_WORDS_TEXT KIT_VISIBILITY

ok=0; bad=0; OUT=
# t <name> <want exit> <want text or -> <command ...>: runs in the current folder.
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); rc=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$rc" = "$want" ] && { [ "$text" = - ] || [ "$has" = 1 ]; }; then ok=$((ok + 1))
  else bad=$((bad + 1)); echo "FAIL: $name (exit $rc, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; fi
}
# absent <name> <text>: the output of the last t does not hold the text.
absent() {
  has=0; case $OUT in *"$2"*) has=1 ;; esac
  if [ "$has" = 1 ]; then bad=$((bad + 1)); echo "FAIL: $1 (the output holds \"$2\")"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; else ok=$((ok + 1)); fi
}
# present <name> <text>: the output of the last t holds the text.
present() {
  has=0; case $OUT in *"$2"*) has=1 ;; esac
  if [ "$has" = 1 ]; then ok=$((ok + 1)); else bad=$((bad + 1)); echo "FAIL: $1 (the output lacks \"$2\")"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; fi
}

F=$T/kinds
mkdir -p "$F/gh/runs" "$F/gh/checks" "$F/notes"
export STUB_DIR="$F/gh" STUB_BARE="$F/remote.git" KIT_ORG="$F/ORGANIZATION.md"
cat >"$KIT_ORG" <<ORG
| Key | Value |
|---|---|
| \`org.author\` | Jane Example <jane@example.com> |
| \`org.notes_dir\` | $F/notes |
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $F/notes/gaps.md |
| \`products.app.prefix\` | XY |
| \`products.app.visibility\` | public |
| \`products.app.require_review\` | no |
| \`products.app.require_walk\` | no |
| \`private.word.1\` | \`Secret Project Q\` |
ORG
printf '# Planned work\n\n| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |\n|---|---|---|---|---|---|---|---|\n' >"$F/notes/gaps.md"
git init -q --bare -b main "$STUB_BARE"
git clone -q "$STUB_BARE" "$F/app" 2>/dev/null
(cd "$F/app" && echo "# app" >README.md && git add README.md && git commit -q -m "docs: start" && git push -q origin main)
echo "CI:completed:success" >"$STUB_DIR/runs/$(git --git-dir="$STUB_BARE" rev-parse main)"
cd "$F/app" || exit 1
printf '## v0.1.0\n\n- A thing.\n\nRollback: install v0.0.0 again.\n' >"$F/notes-ok"
S=$(git rev-parse origin/main); s7=$(printf '%s' "$S" | cut -c1-7); X=0123456789abcdef0123456789abcdef01234567
# shellcheck disable=SC2120  # the extra options are given through t
rel() { sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run "$@"; }
# kinds <rows...>: the evidence file, with its header; a row is "kind|commit|evidence|exception".
kinds() {
  { printf '| Kind | Commit | Evidence | Exception |\n|---|---|---|---|\n'
    for r in "$@"; do printf '%s\n' "$r" | awk -F'|' '{ printf "| %s | `%s` | %s | %s |\n", $1, $2, $3, $4 }'; done; } >"$F/notes/kinds.md"
}
# all <n>: rows for kinds 1 to n, each on the commit to tag with a run address.
all() { i=1; while [ "$i" -le "$1" ]; do printf '%s|%s|https://ci.example/run/%s|\n' "$i" "$S" "$i"; i=$((i + 1)); done; }
# set_rows <n> <replacement rows...>: kinds 1 to n, with the rows of the kinds named in the replacements swapped.
set_rows() {
  n=$1; shift; : >"$T/rows"; all "$n" >"$T/base"
  for r in "$@"; do printf '%s\n' "$r" >>"$T/rows"; done
  awk -F'|' -v rows="$T/rows" 'FILENAME == rows { swap[$1] = $0; next } { print ($1 in swap ? swap[$1] : $0) }' "$T/rows" "$T/base" >"$T/all"
  set --; while IFS= read -r l; do set -- "$@" "$l"; done <"$T/all"; kinds "$@"
}

t "release: no kind_evidence key says the kind gate is off" 0 "kinds: the kind gate is off" rel
printf '| `products.app.kind_evidence` | kinds.md |\n' >>"$KIT_ORG"
t "release: no kind evidence file refuses" 1 "or $F/notes/kinds.md (products.app.kind_evidence)" rel
set_rows 8
t "release: kinds 1 to 8 with run addresses pass" 0 "kinds: 1 to 8 covered on $S in $F/notes/kinds.md" rel
mkdir -p tests; echo log >tests/e2e.log
set_rows 8 "3|$S|tests/e2e.log|" "4|$S|4123|"
t "release: a file that exists and a run id are evidence" 0 "kinds: 1 to 8 covered" rel
set_rows 8 "3|$S|tests/missing.log|"
t "release: a file that is not there is no evidence" 1 "kind 3: evidence \"tests/missing.log\" is no http(s) address" rel
set_rows 8 "3|$S|tests|"
t "release: a directory is no evidence" 1 "kind 3: evidence \"tests\" is no http(s) address" rel
for w in skipped pending n/a failed no; do
  set_rows 8 "3|$S|$w|"
  t "release: the word $w is no evidence" 1 "kind 3: evidence \"$w\" is no http(s) address" rel
done
set_rows 7
t "release: a kind with no row refuses, named" 1 "kind 8: no row" rel
absent "release: a covered kind is not named" "kind 7:"
set_rows 8 "2|$s7|https://ci.example/run/2|"
t "release: a short commit refuses" 1 "kind 2: commit $s7 is not $S" rel
set_rows 8 "2|$X|https://ci.example/run/2|"
t "release: another commit refuses" 1 "kind 2: commit $X is not $S" rel
set_rows 8 "5|$S|not run|"
t "release: evidence not run refuses" 1 "kind 5: evidence \"not run\" is no http(s) address" rel
set_rows 8 "5|$S||"
t "release: empty evidence refuses" 1 "kind 5: no evidence" rel
set_rows 8 "6|$S||not needed for this part" "7|$S|https://ci.example/run/7|security release: mutation after"
t "release: allowed exceptions pass" 0 "kinds: 1 to 8 covered" rel
set_rows 8 "5|$S||not needed for this part" "8|$S||not needed for this part"
t "release: without part, kinds 5 and 8 may be left out" 0 "kinds: 1 to 8 covered" rel
set_rows 8 "7|$S||not needed for this part"
t "release: without part, kind 7 may not be left out" 1 "kind 7: exception \"not needed for this part\" is not allowed for kind 7" rel
set_rows 8 "7|$S||security release: mutation after"
t "release: the mutation exception with no evidence refuses" 1 "kind 7: exception \"security release: mutation after\" still needs evidence" rel
set_rows 8 "3|$S||not needed for this part"
t "release: not needed is refused for kinds 1 to 4" 1 "kind 3: exception \"not needed for this part\" is not allowed for kind 3" rel
set_rows 8 "6|$S||we were busy"
t "release: an exception not on the list refuses" 1 "kind 6: exception \"we were busy\" is not allowed for kind 6" rel
set_rows 8 "5|$S||security release: mutation after"
t "release: the mutation exception holds only for kind 7" 1 "kind 5: exception \"security release: mutation after\" is not allowed" rel
set_rows 8 "1|$S|not run|" "4||https://ci.example/run/4|"
t "release: every failed kind is named" 1 "kind 1: evidence \"not run\" is no http(s) address, run id of digits or file that exists; kind 4: commit empty is not $S" rel
set_rows 8; printf '| 5 | %s | not run | |\n' "$S" >>"$F/notes/kinds.md"
t "release: two rows of one kind that disagree refuse" 1 "kind 5: two rows on $S disagree" rel
set_rows 8; printf '\n| Kind | Commit | Run |\n|---|---|---|\n| 9 | %s | x |\n' "$S" >>"$F/notes/kinds.md"
t "release: a row of another table is not read" 0 "kinds: 1 to 8 covered" rel
{ printf '| Kind | Commit | Run | Exception |\n|---|---|---|---|\n'; all 8 | awk -F'|' '{ printf "| %s | %s | %s | |\n", $1, $2, $3 }'; } >"$F/notes/kinds.md"
t "release: a table with another header is not read" 1 "kind 1: no row" rel
printf '| `products.app.part` | library |\n' >>"$KIT_ORG"
set_rows 8 "5|$S||not needed for this part" "7|$S||not needed for this part"
t "release: part library may leave out kinds 5 and 7" 0 "kinds: 1 to 8 covered" rel
set_rows 8 "6|$S||not needed for this part"
t "release: part library needs kind 6" 1 "kind 6: exception \"not needed for this part\" is not allowed for kind 6" rel
printf '| `products.app.part` | robot |\n' >>"$KIT_ORG"
t "release: an unknown part refuses" 1 "part is cli, cloud, web, app or library, not robot" rel
printf '| `products.app.part` |  |\n| `products.app.kind9` | yes |\n' >>"$KIT_ORG"
set_rows 8
t "release: kind9 yes needs kind 9" 1 "kind 9: no row" rel
set_rows 9
t "release: kind9 yes with kind 9 passes" 0 "kinds: 1 to 9 covered" rel
set_rows 9 "9|$S||not needed for this part"
t "release: kind9 yes refuses not needed for kind 9" 1 "kind 9: exception \"not needed for this part\" is not allowed for kind 9" rel
printf '| `products.app.kind9` | maybe |\n' >>"$KIT_ORG"
t "release: a kind9 that is not yes or no refuses" 1 "kind9 is yes or no, not maybe" rel
printf '| `products.app.kind9` | no |\n' >>"$KIT_ORG"
# shellcheck disable=SC2088  # "~/" is a value to refuse, not a path to expand
for p in /etc/kinds.md "~/kinds.md" ../kinds.md docs/../kinds.md; do
  printf '| `products.app.kind_evidence` | %s |\n' "$p" >>"$KIT_ORG"
  t "release: kind_evidence $p is refused" 1 "kind_evidence is a path inside the repository or the notes" rel
done
printf '| `products.app.kind_evidence` | gone.md |\n' >>"$KIT_ORG"
t "release: a missing file names both places" 1 "no kind evidence file at " rel
present "release: the repository place is named" "/kinds/app/gone.md or "
present "release: the notes place is named" "/kinds/notes/gone.md"
printf '| `products.app.kind9` | no |\n| `products.app.kind_evidence` | docs/kinds.md |\n' >>"$KIT_ORG"
mkdir -p docs; all 8 | awk -F'|' 'BEGIN { print "| Kind | Commit | Evidence | Exception |\n|---|---|---|---|" } { printf "| %s | %s | %s | |\n", $1, $2, $3 }' >docs/kinds.md
t "release: a path in the repository is read there" 0 "kinds: 1 to 8 covered on $S in " rel
present "release: the file named is the one in the repository" "/kinds/app/docs/kinds.md"

# The repository's own release gate and its steps by hand.
absent "release: without the keys no gate is spoken of" "release gate"
printf '| `products.app.release_gate` | `cat README.md; echo "gate of vX.Y.Z"; test -e gate-ok` |\n' >>"$KIT_ORG"
# shellcheck disable=SC2119
mkdir -p sub; subrel() { (cd sub && rel); }
t "release: a gate that fails stops the tag" 1 "the release gate failed (exit 1)" subrel
present "release: the gate got the version, and its output is shown" "gate of v0.1.0"
present "release: it ran in the top folder" "# app"
present "release: the refusal says the way through" "--without-gate \"<reason>\""
t "release: a gate passed without is written down" 0 "Not run: \"release gate\" (its registry is down)" rel --without-gate "its registry is down"
t "release: a private reason is refused" 1 "private" rel --without-gate "Secret Project Q is down"
: >gate-ok
t "release: a gate that passes lets the tag through" 0 "the release gate passed for v0.1.0" rel
t "release: a reason nobody needed is said" 0 "--without-gate was not needed" rel --without-gate "x"
absent "release: and is not written down" "Not run:"
echo changed >>README.md
t "release: files that are not those of the commit are refused" 1 "they are not those of $S" rel
git checkout -q README.md; rm gate-ok
# shellcheck disable=SC3040  # a probe: the cases below run only where the shell has it
if (set -o pipefail) 2>/dev/null; then
  printf '| `products.app.release_gate` | `false \\| cat` |\n' >>"$KIT_ORG"
  t "release: a gate that fails before a pipe fails" 1 "the release gate failed" rel
fi
printf '| `products.app.release_gate` | `git push -q origin HEAD:refs/tags/v0.2.0` |\n' >>"$KIT_ORG"
t "release: a tag that reached origin during the gate stops this one" 1 "the tags on origin changed while the release gate ran" rel
git --git-dir="$STUB_BARE" tag -d v0.2.0 >/dev/null
printf '| `products.app.release_gate` | `git push -q origin $(git commit-tree HEAD^{tree} -p HEAD -m x):refs/heads/main` |\n' >>"$KIT_ORG"
t "release: so does a commit" 1 "it moved while the release gate ran" rel
git push -q -f origin "$S:refs/heads/main"
printf '| `products.app.release_gate` |  |\n| `products.app.release_steps` | Release candidate, Screen reader walk |\n' >>"$KIT_ORG"
cp "$F/notes-ok" "${T:?}/notes-plain"
t "release: a step with no result in the notes is refused, by name" 1 "no result for the release steps \"Release candidate\", \"Screen reader walk\"" rel
printf -- '- [x] **Release candidate**: v0.1.0-rc.1 installed\n- Screen reader walk:\n' >>"$F/notes-ok"
t "release: an empty result is none" 1 "no result for the release steps \"Screen reader walk\" (" rel
printf 'screen reader walk: not run, no device\n' >>"$F/notes-ok"
t "release: a result for each step passes" 0 "release steps: each has a result" rel
cp "$T/notes-plain" "${F:?}/notes-ok"; printf '| `products.app.release_steps` |  |\n' >>"$KIT_ORG"

# The workflows that must have run on the commit: head_ci alone does not see one that never ran.
runs=$STUB_DIR/runs/$S
printf '| `products.app.release_workflows` | CI, Apple-tests |\n' >>"$KIT_ORG"
t "release: a listed workflow with no run is refused, by name" 1 "of the workflow \"Apple-tests\" (no run)" rel
printf 'CI:completed:success:1\nApple-tests:in_progress::2:workflow_dispatch\n' >"$runs"
t "release: one that still runs is refused" 1 "of the workflow \"Apple-tests\" (in_progress)" rel
printf 'CI:completed:success:1\nApple-tests:completed:skipped:2\n' >"$runs"
t "release: one that was skipped did not run" 1 "of the workflow \"Apple-tests\" (skipped)" rel
t "release: a missing workflow passed without is written down" 0 "Not run: \"release gate\" (no runner today)" rel --without-gate "no runner today"
printf 'CI:completed:success:1\nApple-tests:completed:success:2:workflow_dispatch\n' >"$runs"
t "release: a green run of each passes" 0 "release workflows: each ran green on $S" rel
echo "CI:completed:success" >"$runs"; printf '| `products.app.release_workflows` |  |\n' >>"$KIT_ORG"

# An install script whose version pin moved before the release is out: a warning, no refusal.
pin() { printf '%s\n' "$1" >install.sh; git add install.sh; git commit -q -m "chore: install"; git push -q origin HEAD:main; echo "CI:completed:success" >"$STUB_DIR/runs/$(git rev-parse HEAD)"; }
printf '| `products.app.kind_evidence` |  |\n' >>"$KIT_ORG"
pin "NEWEST=v0.1.0"
t "release: an install script that names the new version is a warning" 0 "warning: install.sh names v0.1.0 already" rel
pin "NEWEST=v0.1.01 # not v10.1.0"
t "release: a longer version is another one" 0 "would tag v0.1.0" rel
absent "release: and is no warning" "names v0.1.0 already"

# How to get a missing workflow: the command only for one that can be started by hand, and a word on a file name.
mkdir -p .github/workflows
printf 'name: "Apple-tests"\non:\n  push:\n  workflow_dispatch:\n' >.github/workflows/apple.yml
printf 'name: Audit\non: [push]\n# no workflow_dispatch\n' >.github/workflows/audit.yml
git add .github; pin "NEWEST=v0.0.2"
printf '| `products.app.release_workflows` | CI, Apple-tests, Audit, audit.yml |\n' >>"$KIT_ORG"
t "release: a workflow with workflow_dispatch gets its command" 1 "start it: gh workflow run Apple-tests -R demo/app --ref main" rel
absent "release: one without gets none" "gh workflow run Audit"
present "release: a file name is said to be one" "\"audit.yml\" (no run; a file name: write the name GitHub shows)"
printf '| `products.app.release_workflows` |  |\n' >>"$KIT_ORG"

# Every open Dependabot alert is decided before a tag.
al() { printf '{"number": %s, "dependency": {"package": {"name": "lib-%s"}, "manifest_path": "go.sum", "scope": "%s"}, "security_advisory": {"severity": "%s"}, "created_at": "2026-12-01T00:00:00Z"}' "$1" "$1" "$2" "$3"; }
printf '[%s,%s]\n' "$(al 58 development high)" "$(al 59 runtime low)" >"$STUB_DIR/alerts"
printf '| XY1 | Alerts. | P2 | S | x | none | none | Open (2026-12-01) |\n' >>"$F/notes/gaps.md"
t "release: an open alert without a row stops the tag" 1 "  - alert 59: lib-59, low, go.sum" rel --known-alert 58=XY1
absent "release: a named one is not in that list" "alert 58:"
t "release: a row that is not in the list is refused" 1 "the row XY9 is not in the list" rel --known-alert 58=XY9 --known-alert 59=XY1
printf '| XY2 | Old. | P2 | S | x | none | none | Done (2026-12-01) |\n' >>"$F/notes/gaps.md"
t "release: a row that is done holds no alert" 1 "the row XY2 is done in the list" rel --known-alert 58=XY2 --known-alert 59=XY1
t "release: a name of another form is a usage error" 2 "usage:" rel --known-alert 58
t "release: each alert named lets the tag through, one not open is said" 0 "no open alert has the number 7," rel --known-alert 58=XY1 --known-alert 59=XY1 --known-alert 7=XY1
present "release: a public report holds the numbers" "the report gets the line: known Dependabot alerts: 58, 59"
absent "release: and no row" "XY1"
printf '| `products.app.visibility` | private |\n' >>"$KIT_ORG"
t "release: a private report holds the rows too" 0 "known Dependabot alerts: 58 (XY1), 59 (XY1)" rel --known-alert 58=XY1 --known-alert 59=XY1
printf '| `products.app.visibility` | public |\n' >>"$KIT_ORG"
printf '[%s]\n' "$(al 60 runtime high)" >"$STUB_DIR/alerts"
t "release: a high alert in a package that ships stops the tag, named or not" 1 "stop the tag: critical or high in a package that ships" rel --known-alert 60=XY1
rm "${STUB_DIR:?}/alerts"; echo 404 >"$STUB_DIR/alerts-status"
t "release: a 404 to a login without admin access is unknown" 1 "unknown is not none" rel
echo "Dependabot alerts are not available for archived repositories." >"$STUB_DIR/alerts-off"
t "release: another 403 does not say they are switched off" 1 "unknown is not none" rel
: >"$STUB_DIR/alerts-off"
t "release: alerts GitHub says are switched off are written down, and the tag goes on" 0 'Not run: "Dependabot alerts" (switched off for this repository)' rel
rm "${STUB_DIR:?}/alerts-status" "${STUB_DIR:?}/alerts-off"

# A release entry that fails: the command that finishes it by hand names a checksum file that is still there.
printf '| `products.app.kind_evidence` |  |\n' >>"$KIT_ORG"
echo binary >"$T/app-linux"; mkdir -p "$STUB_DIR/write-fails"; : >"$STUB_DIR/write-fails/release-create"
t "release: an entry that fails every time names the command" 1 "the release entry failed" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" "$T/app-linux"
sums=$(printf '%s\n' "$OUT" | sed -n 's/.* \([^ ]*checksums\.txt\), then .*/\1/p')
t "release: the checksum file the command names is still there" 0 "app-linux" cat "${sums:-$T/none}"
[ -z "$sums" ] || { rm -f "${sums:?}"; rmdir "${sums%/*}"; }

# The site of the tool: a reminder right before the RELEASED line.
rm -r "${STUB_DIR:?}/write-fails"; git push -q origin :refs/tags/v0.1.0; git tag -d v0.1.0 >/dev/null
printf '| `products.app.site` | https://app.example.com |\n' >>"$KIT_ORG"
t "release: a release of a tool with a site reminds of it" 0 "next, the site: https://app.example.com has to offer v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
t "release: right before the RELEASED line" 0 "RELEASED v0.1.0" sh -c 'printf "%s\n" "$1" | grep -A1 "^next, the site:"' sh "$OUT"
t "release: --finish prints the named alerts" 0 "known Dependabot alerts: 58" sh "$tools/release.sh" v0.1.0 --finish --known-alert 58=XY1

echo "release-kinds: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
