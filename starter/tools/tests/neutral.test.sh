#!/bin/sh
# neutral.test.sh: check-neutral.sh on short texts, files and commits, and ship.sh with it, against a bare git
# repository as the remote and gh-stub.sh in place of gh. Nothing is published, and the real gh is never called.
# Usage: sh starter/tools/tests/neutral.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: git, awk, sed. Ends with "neutral: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-neutral-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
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
| \`org.merge_author\` | maintainer |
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

# ---- the checks of public text (public_text_check in lib.sh) at every tool that puts text on a public page
# Row IDs stay private here, XY is the prefix of another product, and a client and a competitor are named.
cat >>"$KIT_ORG" <<'EOF'
| `products.app.public_ids` | no |
| `products.other.repo` | demo/other |
| `products.other.prefix` | XY |
| `private.client.1` | `Zentrix Foods` |
| `private.competitor.1` | `Quorvane` |
EOF
printf 'Closes #9\n\nThe reader checks a header.\n\nSkills read: audit-security, secure-code\n' >"$F/pt"
git checkout -q -b fix/XY12-reader origin/main; echo p >p.txt; git add p.txt; git commit -q -m "reader: check a header"
t "public text: ship refuses a row ID in the branch name" 1 "the branch name holds a row ID" sh "$tools/ship.sh" "reader: check a header" "$F/pt" --dry-run
case $OUT in *"start-branch.sh names it fix/reader"*) ok=$((ok + 1)) ;; *) fail "public text: the refusal of the branch name says the name start-branch.sh makes" ;; esac
git checkout -q -b feat/plain-reader
t "public text: ship passes a skill named for an area on the Skills read line" 0 "would push" sh "$tools/ship.sh" "reader: check a header" "$F/pt" --dry-run
t "public text: ship refuses a row ID of another product in the title" 1 "the title holds a row ID" sh "$tools/ship.sh" "reader: XY12 header" "$F/pt" --dry-run
t "public text: ship refuses a client name in the title" 1 "private text" sh "$tools/ship.sh" "reader: header for Zentrix Foods" "$F/pt" --dry-run
printf 'Closes #9\n\nFaster than Quorvane.\n' >"$F/ptc"
t "public text: ship refuses a competitor name in the text" 1 "private text" sh "$tools/ship.sh" "reader: check a header" "$F/ptc" --dry-run
printf 'Closes #9\n\nSkills read: security\n' >"$F/pts"
t "public text: a fault word alone on the Skills read line is still refused" 1 "describes a fault" sh "$tools/ship.sh" "reader: check a header" "$F/pts" --dry-run
printf 'Closes #9\n\nSkills read: review-code, path-traversal-in-upload\n' >"$F/ptp"
t "public text: a hyphenated phrase that names no skill folder on the Skills read line is refused" 1 "path-traversal" sh "$tools/ship.sh" "reader: check a header" "$F/ptp" --dry-run
t "neutral: a skill folder name on the Skills read line passes check-neutral" 0 - sh "$N" --file "$F/pt"
t "public text: ship opens the pull request" 0 SHIPPED sh "$tools/ship.sh" "reader: check a header" "$F/pt"
# shellcheck disable=SC2012  # the stub names its pull requests with plain numbers
pr=$(ls "$STUB_DIR/pr" | sort -n | tail -1); P=$STUB_DIR/pr/$pr; head=$(git rev-parse HEAD)
echo "SUCCESS test" >"$STUB_DIR/checks/$head"
printf 'Verdict: not ready\n\nRead by a second session. The header check needs one more case.\n' >"$F/review"
t "public text: post-review posts a clean review" 0 REVIEWED sh "$tools/post-review.sh" "$pr" "$F/review"
# Right after ship.sh GitHub may not give the new pull request at once: the reads are made again.
mkdir -p "$STUB_DIR/pr-view-fails-once"; : >"$STUB_DIR/pr-view-fails-once/headRefOid"; : >"$STUB_DIR/pr-view-fails-once/title"
t "post-review: a head and a title that are not readable at once are read again" 0 REVIEWED sh "$tools/post-review.sh" "$pr" "$F/review"
# The walk check reads the branch of the pull request again too.
: >"$STUB_DIR/pr-view-fails-once/headRefName"
# shellcheck disable=SC2016  # the sh -c script reads its own arguments
t "walk check: a branch that is not readable at once is read again" 0 - sh -c '. "$1/lib.sh"; walk_needed "$2" x' "$tools/walk" "$tools" "$pr"
rm -f "${STUB_DIR:?}/pr-view-fails-once/headRefName"
# Run from a folder that is no checkout, with KIT_PRODUCT set: the walk check reads the branch from the product's repository.
printf 'Verdict: ready\n\nRead by a second session. No findings.\n' >"$F/reviewr"; mkdir -p "$F/empty"
# shellcheck disable=SC2016  # the sh -c script reads its own arguments
t "post-review: from a folder that is no checkout" 0 "would post" sh -c 'cd "$1" && sh "$2/post-review.sh" "$3" "$4" --dry-run' _ "$F/empty" "$tools" "$pr" "$F/reviewr"
# products.<name>.interface_paths: a ready review of a change to an interface file says what was looked at, on its head.
# The branch of this pull request adds p.txt.
cp "$KIT_ORG" "${F:?}/org-ui"
# shellcheck disable=SC2016  # backticks are code marks of Markdown
printf '| `products.app.interface_paths` | `\\.css$, ^p\\.txt$` |\n' >>"$F/org-ui"
ui() { KIT_ORG="$F/org-ui" sh "$tools/post-review.sh" "$pr" "$1" --dry-run; }
t "interface: a ready review with no evidence is refused, and says the file and the line" 1 "the change touches p.txt" ui "$F/reviewr"
case $OUT in *"on $head"*"Nothing posted"*) ok=$((ok + 1)) ;; *) fail "interface: the refusal gives the line with the head" ;; esac
printf 'Verdict: ready\n\nInterface: home at 390 and 1440 px, light and dark, within 1 px of the picture on %s\n' "$head" >"$F/reviewu"
t "interface: the line on this head passes" 0 "would post" ui "$F/reviewu"
printf 'Verdict: ready\n\nInterface: nothing visible changes, only names of props, on %s\n' "$head" >"$F/reviewu"
t "interface: a reason in its place passes" 0 "would post" ui "$F/reviewu"
printf 'Verdict: ready\n\nInterface: home at 390 px on %s\n' 1111111111111111111111111111111111111111 >"$F/reviewu"
t "interface: the line on another head does not count" 1 "the change touches p.txt" ui "$F/reviewu"
t "interface: a review that is not ready needs no line" 0 "would post" ui "$F/review"
sed 's/, ^p/, ^none/' "$F/org-ui" >"$F/org-ui2"
t "interface: a change of other files needs no line" 0 "would post" env KIT_ORG="$F/org-ui2" sh "$tools/post-review.sh" "$pr" "$F/reviewr" --dry-run
sed 's/, ^p/, (^p/' "$F/org-ui" >"$F/org-ui3"
t "interface: a pattern that cannot be read stops the tool" 1 "is not a valid pattern" env KIT_ORG="$F/org-ui3" sh "$tools/post-review.sh" "$pr" "$F/reviewr" --dry-run
printf 'Verdict: not ready\n\nSlower than Quorvane.\n' >"$F/reviewc"
t "public text: post-review refuses a competitor name in the review" 1 "private text" sh "$tools/post-review.sh" "$pr" "$F/reviewc"
case $OUT in *"nothing posted"*) ok=$((ok + 1)) ;; *) fail "public text: a refusal of the review says nothing was posted" ;; esac
# A private.allow row with ^ and $ allows that exact line, and no longer one.
cp "$KIT_ORG" "${F:?}/org-line"
# shellcheck disable=SC2016  # backticks are code marks of Markdown
printf '| `private.allow.2` | `^Copyright 2026 Quorvane$` |\n' >>"$F/org-line"
printf 'Copyright 2026 Quorvane\n' >"$F/line"; printf 'Copyright 2026 Quorvane and friends\n' >"$F/longer"
t "private.allow: an anchored row passes its exact line" 0 - env KIT_ORG="$F/org-line" sh "$tools/check-private.sh" --no-files --file "$F/line"
t "private.allow: and refuses a longer line" 1 "longer:1: private word" env KIT_ORG="$F/org-line" sh "$tools/check-private.sh" --no-files --file "$F/longer"
t "public text: a refused name says how to word it" 1 "the holder in person" sh "$tools/check-private.sh" --no-files --file "$F/reviewc"
# The comment of --without-check is public text: its names and reasons pass the same checks, before anything is posted.
cp "$STUB_DIR/checks/$head" "${F:?}/checks.keep"; printf 'CANCELLED docs\n' >>"$STUB_DIR/checks/$head"
mkdir -p "$STUB_DIR/jobs"; printf 'docs\thttps://github.com/demo/app/actions/runs/5/job/9\n' >"$STUB_DIR/links"
printf '{"name":"docs","head_sha":"%s","status":"completed","conclusion":"cancelled","runner_id":0,"runner_name":"","steps":[]}\n' "$head" >"$STUB_DIR/jobs/9"
t "without-check: a plain reason passes" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$pr" "$head" --without-check "docs=no runner today" --dry-run
t "without-check: a private name in a reason is refused" 1 "No merge" sh "$tools/merge-when-green.sh" "$pr" "$head" --without-check "docs=the Quorvane runner is away" --dry-run
t "without-check: a row ID in a reason is refused" 1 "holds a row ID" sh "$tools/merge-when-green.sh" "$pr" "$head" --without-check "docs=waits for XY12" --dry-run
cp "$F/checks.keep" "${STUB_DIR:?}/checks/$head"; rm "${STUB_DIR:?}/links"
t "public text: merge-when-green passes the live text as shipped" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$pr" "$head" --dry-run
# The title edited after ship.sh (gh pr edit or the web): every later tool reads the live one.
printf 'reader: XY12 follow-up\n' >"$P/title"
t "public text: post-review refuses a row ID in a live title edited after ship" 1 "the title holds a row ID" sh "$tools/post-review.sh" "$pr" "$F/review"
case $OUT in *"nothing posted"*) ok=$((ok + 1)) ;; *) fail "public text: a refusal of the live title says nothing was posted" ;; esac
t "public text: merge-when-green refuses a row ID in the live title, the squash subject" 1 "No merge" sh "$tools/merge-when-green.sh" "$pr" "$head" --dry-run
t "public text: land refuses a row ID in the live title" 1 "checks of public text" sh "$tools/land.sh" "$pr" "$head" --dry-run
printf 'reader: check a header\n' >"$P/title"
sed '/products.app.visibility/d' "$KIT_ORG" >"$F/org-novis"; : >"$STUB_DIR/repo-view-fails"
t "public text: an unreadable visibility counts as public" 0 "would squash-merge" env KIT_ORG="$F/org-novis" sh "$tools/merge-when-green.sh" "$pr" "$head" --dry-run
c=$(printf '%s\n' "$OUT" | grep -c "could not read the visibility")
if [ "$c" = 1 ]; then ok=$((ok + 1)); else fail "public text: the visibility warning is printed once, not $c times"; fi
rm -f "${STUB_DIR:?}/repo-view-fails"
cp "${P:?}/body" "${F:?}/body.keep"; printf 'Closes #9\n\nBuilt for Zentrix Foods.\n' >"$P/body"
t "public text: merge-when-green refuses a client name in the live text, the squash body" 1 "No merge" sh "$tools/merge-when-green.sh" "$pr" "$head" --dry-run
case $OUT in *"private text"*) ok=$((ok + 1)) ;; *) fail "public text: the refusal of the squash body names private text" ;; esac
cp "${F:?}/body.keep" "${P:?}/body"
# release.sh: the notes.
printf 'The reader checks a header (XY12).\n\nRollback: install the release before.\n' >"$F/notes-id"
t "public text: release refuses a row ID in the notes" 1 "the notes holds a row ID" sh "$tools/release.sh" v0.1.0 "$F/notes-id" --dry-run
printf 'The reader now reads the Quorvane format.\n\nRollback: install the release before.\n' >"$F/notes-c"
t "public text: release refuses a competitor name in the notes" 1 "private text" sh "$tools/release.sh" v0.1.0 "$F/notes-c" --dry-run
printf 'A security fix shipped.\n\nRollback: install the release before.\n' >"$F/notes-w"
t "public text: release notes that say a security fix shipped pass the notes checks (it stops later, at CI)" 1 "no CI run on main" sh "$tools/release.sh" v0.1.0 "$F/notes-w" --dry-run
case $OUT in *"describes a fault"*|*"holds a row ID"*|*"private text"*) fail "public text: the notes that say a security fix shipped get no refusal of public text" ;; *) ok=$((ok + 1)) ;; esac
printf 'A security fix shipped (XY12).\n\nRollback: install the release before.\n' >"$F/notes-wi"
t "public text: a row ID beside a security fix in the notes is still refused" 1 "the notes holds a row ID" sh "$tools/release.sh" v0.1.0 "$F/notes-wi" --dry-run

echo "neutral: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
