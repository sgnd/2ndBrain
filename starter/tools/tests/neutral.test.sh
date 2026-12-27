#!/bin/sh
# neutral.test.sh: check-neutral.sh on short texts, files and commits, and ship.sh with it, against a bare git
# repository as the remote and gh-stub.sh in place of gh. Nothing is published, and the real gh is never called.
# Usage: sh starter/tools/tests/neutral.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: git, awk, sed. Ends with "neutral: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-neutral-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
export KIT_GH="$here/gh-stub.sh" STUB_REPO=demo/app KIT_PRODUCT=app KIT_WAIT=0 KIT_READ_WAIT=0 KIT_WRITE_WAIT=0 KIT_TRIES=3 KIT_DATE=2026-12-07
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
export GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
unset PRIVATE_WORDS_TEXT KIT_VISIBILITY KIT_NEUTRAL_OK
ok=0; bad=0; OUT=
fail() { bad=$((bad + 1)); echo "FAIL: $1"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; }
# t <name> <want exit> <want text or -> <command ...>
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); rc=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$rc" = "$want" ] && { [ "$text" = - ] || [ "$has" = 1 ]; }; then ok=$((ok + 1))
  else fail "$name (exit $rc, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi
}
N="$tools/check-neutral.sh"

# ---- the words, one at a time, as a title
for w in security Vulnerability exploited CVE-2026-1234 injection XSS csrf SSRF RCE bypasses "privilege escalation" \
  "path-traversal" overflow leaks unauthorized unauthorised "auth bypass" "sandbox_escape" "secret exposed"; do
  t "neutral: \"$w\" is refused" 1 "describes a fault" sh "$N" --name "fix: $w in the reader"
done
# ---- whole words only: a word inside another word passes
t "neutral: words that only hold a stem inside them pass" 0 - sh "$N" --name "docs: bleak sources, forced tracer, insecurity, cve list" --name "auth: the authorization page"
t "neutral: a clean title passes" 0 - sh "$N" --name "reader: check the length of a header"
t "neutral: no option is a clean run" 0 - sh "$N"
t "neutral: an unknown option is a usage error" 2 usage sh "$N" --what
t "neutral: --name without a value is a usage error" 2 usage sh "$N" --name
t "neutral: a file that cannot be read fails" 1 "cannot read" sh "$N" --file "$T/none"
# ---- a hit names where and the word, not the whole line
t "neutral: the hit names the place and the word" 1 "name #2:1: xss" sh "$N" --name "docs: plain" --name "fix: XSS in search"
printf 'Closes #4\n\nThe reader no longer leaks a buffer.\n' >"$T/body"
t "neutral: a word in a file names the file and line" 1 "body:3: leaks" sh "$N" --file "$T/body"
t "neutral: a branch name with _ and - between words is read word by word" 1 "path_traversal" sh "$N" --name "fix/path_traversal-in-zip"
# ---- the override: passes, and says why
t "neutral: KIT_NEUTRAL_OK lets it pass" 0 "neutral words allowed: css overflow property" env KIT_NEUTRAL_OK="css overflow property" sh "$N" --name "ui: overflow hidden on cards"
case $OUT in *"name #1:1: overflow"*) ok=$((ok + 1)) ;; *) fail "neutral: the allowed run still prints the hit" ;; esac
t "neutral: an empty KIT_NEUTRAL_OK does not" 1 "describes a fault" env KIT_NEUTRAL_OK= sh "$N" --name "ui: overflow hidden"

# ---- commits, and ship.sh
F=$T/f; mkdir -p "$F/gh/runs" "$F/gh/checks" "$F/notes"
export STUB_DIR="$F/gh" STUB_BARE="$F/remote.git" KIT_ORG="$F/ORGANIZATION.md"
cat >"$KIT_ORG" <<EOF
| Key | Value |
|---|---|
| \`org.author\` | Jane Example <jane@example.com> |
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $F/notes/gaps.md |
| \`products.app.prefix\` | AB |
| \`products.app.visibility\` | public |
| \`products.app.require_review\` | no |
| \`private.word.1\` | \`Secret Project Q\` |
| \`private.allow.1\` | \`github\\.com/demo/app\` |
EOF
cat >"$F/notes/gaps.md" <<'EOF'
# Planned work

| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| AB01 | First gap | P1 | S | not assigned | none | none | Open (2026-12-01) |
EOF
git init -q --bare -b main "$STUB_BARE"
git clone -q "$STUB_BARE" "$F/app" 2>/dev/null
cd "$F/app" || exit 1
echo "# app" >README.md && git add README.md && git commit -q -m "docs: start" && git push -q origin main
printf 'Row: AB01\n' >"$F/text"
git checkout -q -b feat/reader origin/main; echo s >s.txt; git add s.txt
git commit -q -m "reader: check a header" -m "It stopped an injection through the header."
t "neutral: a word in a commit body is found" 1 "injection" sh "$N" --commits origin/main..HEAD
t "ship: a word in a commit body is refused in a public repository" 1 "word that describes a fault" sh "$tools/ship.sh" "reader: check a header" "$F/text" --dry-run
git commit -q --amend -m "reader: check a header"
t "ship: a neutral branch passes" 0 "would push" sh "$tools/ship.sh" "reader: check a header" "$F/text" --dry-run
t "ship: a word in the title is refused" 1 "public timeline" sh "$tools/ship.sh" "reader: fix XSS" "$F/text" --dry-run
printf 'Row: AB01\nA security fix.\n' >"$F/texts"
t "ship: a word in the text is refused" 1 "private issue" sh "$tools/ship.sh" "reader: check a header" "$F/texts" --dry-run
git checkout -q -b fix/rce-in-reader
t "ship: a word in the branch name is refused" 1 "rce" sh "$tools/ship.sh" "reader: check a header" "$F/text" --dry-run
t "ship: KIT_NEUTRAL_OK lets the run pass and records why" 0 "neutral words allowed: remote config editor" env KIT_NEUTRAL_OK="remote config editor" sh "$tools/ship.sh" "reader: check a header" "$F/text" --dry-run
t "ship: in a private repository the words pass" 0 "would push" env KIT_VISIBILITY=private sh "$tools/ship.sh" "reader: fix XSS" "$F/texts" --dry-run

echo "neutral: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
