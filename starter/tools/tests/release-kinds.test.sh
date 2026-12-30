#!/bin/sh
# release-kinds.test.sh: the kind gate of release.sh, alone. With products.<name>.kind_evidence set, release.sh tags
# only a commit that the evidence file covers: each test kind 1 to 8 (and 9 with kind9 yes) on the full commit, with
# its evidence or an allowed exception. Runs against a local fixture (a bare git repository as the remote, gh-stub.sh
# in place of gh); nothing is published.
# Usage: sh starter/tools/tests/release-kinds.test.sh   Needs: git, awk, sed, jq. Ends with "release-kinds: N cases
# as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample rows are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1; tools=$(dirname "$here")
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-kinds.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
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
rel() { sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run; }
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
t "release: no kind evidence file refuses" 1 "no kind evidence file at $F/notes/kinds.md" rel
set_rows 8
t "release: kinds 1 to 8 with run addresses pass" 0 "kinds: 1 to 8 covered on $S in $F/notes/kinds.md" rel
set_rows 8 "3|$S|tests/e2e.log|" "4|$S|4123|"
t "release: a file path and a run id are evidence" 0 "kinds: 1 to 8 covered" rel
set_rows 7
t "release: a kind with no row refuses, named" 1 "kind 8: no row" rel
absent "release: a covered kind is not named" "kind 7:"
set_rows 8 "2|$s7|https://ci.example/run/2|"
t "release: a short commit refuses" 1 "kind 2: commit $s7 is not $S" rel
set_rows 8 "2|$X|https://ci.example/run/2|"
t "release: another commit refuses" 1 "kind 2: commit $X is not $S" rel
set_rows 8 "5|$S|not run|"
t "release: evidence not run refuses" 1 "kind 5: evidence \"not run\" is no run address" rel
set_rows 8 "5|$S||"
t "release: empty evidence refuses" 1 "kind 5: no evidence" rel
set_rows 8 "6|$S||not needed for this part" "7|$S||security release: mutation after"
t "release: allowed exceptions pass" 0 "kinds: 1 to 8 covered" rel
set_rows 8 "6|$S||we were busy"
t "release: an exception not on the list refuses" 1 "kind 6: exception \"we were busy\" is not allowed for kind 6" rel
set_rows 8 "5|$S||security release: mutation after"
t "release: the mutation exception holds only for kind 7" 1 "kind 5: exception \"security release: mutation after\" is not allowed" rel
set_rows 8 "1|$S|not run|" "4||https://ci.example/run/4|"
t "release: every failed kind is named" 1 "kind 1: evidence \"not run\" is no run address, run id or file path; kind 4: commit empty is not $S" rel
printf '| `products.app.kind9` | yes |\n' >>"$KIT_ORG"
set_rows 8
t "release: kind9 yes needs kind 9" 1 "kind 9: no row" rel
set_rows 9
t "release: kind9 yes with kind 9 passes" 0 "kinds: 1 to 9 covered" rel
printf '| `products.app.kind9` | maybe |\n' >>"$KIT_ORG"
t "release: a kind9 that is not yes or no refuses" 1 "kind9 is yes or no, not maybe" rel
printf '| `products.app.kind9` | no |\n| `products.app.kind_evidence` | docs/kinds.md |\n' >>"$KIT_ORG"
mkdir -p docs; all 8 | awk -F'|' 'BEGIN { print "| Kind | Commit | Evidence | Exception |\n|---|---|---|---|" } { printf "| %s | %s | %s | |\n", $1, $2, $3 }' >docs/kinds.md
t "release: a path in the repository is read there" 0 "kinds: 1 to 8 covered on $S in " rel
present "release: the file named is the one in the repository" "/kinds/app/docs/kinds.md"

echo "release-kinds: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
