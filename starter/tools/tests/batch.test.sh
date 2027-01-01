#!/bin/sh
# batch.test.sh: batches and stacks. One pull request that closes two issues marks both rows; a stack of two pull
# requests lands in order, with the new default branch merged into the upper one in between, and stops while the new
# head has no ready verdict; plan-batch.sh groups rows by the files they name and keeps a security row alone;
# start-branch.sh names its worktree and stops at a key it cannot read. Each case
# runs against a local fixture (a bare git repository as the remote, gh-stub.sh in place of gh).
# Usage: sh starter/tools/tests/batch.test.sh [<tools folder>]
# shellcheck disable=SC2016  # single quotes keep $1 for the inner shell
# Needs: git, awk, sed, jq. Ends with "batch: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-batch.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
export KIT_GH="$here/gh-stub.sh" STUB_REPO=demo/app KIT_PRODUCT=app KIT_WAIT=0 KIT_READ_WAIT=0 KIT_WRITE_WAIT=0 KIT_TRIES=3 KIT_DATE=2026-12-07
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
export GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
unset PRIVATE_WORDS_TEXT KIT_VISIBILITY

ok=0; bad=0; OUT=
# t <name> <want exit> <want text or -> <command ...>
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); rc=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$rc" = "$want" ] && { [ "$text" = - ] || [ "$has" = 1 ]; }; then ok=$((ok + 1))
  else bad=$((bad + 1)); echo "FAIL: $name (exit $rc, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi
}
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) bad=$((bad + 1)); echo "FAIL: $1 (the output lacks \"$2\")" ;; esac; }
absent() { case $OUT in *"$2"*) bad=$((bad + 1)); echo "FAIL: $1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }

# fx <name>: a fresh remote, clone, organization file, two issues and a list whose rows XY01 and XY02 link them.
fx() {
  F=$T/$1; mkdir -p "$F/gh/runs" "$F/gh/checks" "$F/notes"
  export STUB_DIR="$F/gh" STUB_BARE="$F/remote.git" KIT_ORG="$F/ORGANIZATION.md"
  cat >"$KIT_ORG" <<EOF
| Key | Value |
|---|---|
| \`org.author\` | Jane Example <jane@example.com> |
| \`org.merge_author\` | maintainer |
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $F/notes/gaps.md |
| \`products.app.prefix\` | XY |
| \`products.app.visibility\` | private |
| \`products.app.require_review\` | no |
EOF
  "$KIT_GH" issue create -R demo/app -t one >/dev/null; "$KIT_GH" issue create -R demo/app -t two >/dev/null
  cat >"$F/notes/gaps.md" <<'EOF'
# Planned work

| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| XY01 | First gap. Issue: https://github.com/demo/app/issues/1 | P1 | S | not assigned | none | none | Open (2026-12-01) |
| XY02 | Second gap. Issue: https://github.com/demo/app/issues/2 | P2 | S | not assigned | none | none | Open (2026-12-01) |
EOF
  git init -q --bare -b main "$STUB_BARE"
  git clone -q "$STUB_BARE" "$F/app" 2>/dev/null
  (cd "$F/app" && echo "# app" >README.md && git add README.md && git commit -q -m "docs: start" && git push -q origin main)
  cd "$F/app" || exit 1
}
# mkpr <branch> <from> <title> <body text> [ship.sh options]: a branch from <from> with one file, shipped; sets PR and H.
mkpr() {
  br=$1; from=$2; ti=$3; slug=${1#*/}; printf '%s\n' "$4" >"$F/body-$slug"; shift 4
  git checkout -q -b "$br" "$from"
  echo "$br" >"file-$slug.txt"; git add "file-$slug.txt"; git commit -q -m "$ti"
  shipout=$(sh "$tools/ship.sh" "$ti" "$F/body-$slug" "$@" 2>&1)
  PR=$(printf '%s\n' "$shipout" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p'); H=$(git rev-parse HEAD)
  [ -n "$PR" ] || printf '%s\n' "$shipout"
  git checkout -q main
}
mark() { echo "SUCCESS test" >"$STUB_DIR/checks/$1"; }
ready() { printf 'Verdict: ready\n\nRead by a session that did not write it.\n' >"$F/review"; "$KIT_GH" pr review "$1" -R demo/app --comment --body-file "$F/review"; }

# ---------------------------------------------------------------- one pull request closes two issues
fx two
mkpr feat/both origin/main "feat: both" "$(printf 'Row: XY01, XY02\n\nCloses #1, closes #2\n')"
mark "$H"
t "batch: one pull request that closes two issues lands" 0 "LANDED $PR" sh "$tools/land.sh" "$PR" "$H" --no-main-run
present "batch: the first issue is closed" "issue demo/app#1: closed by land"
present "batch: the second issue on the same line is closed" "issue demo/app#2: closed by land"
present "batch: the first row is done" "row XY01: done"
present "batch: the second row is done" "row XY02: done"

# ---------------------------------------------------------------- a stack of two
fx stack
mkpr feat/low origin/main "feat: low" "$(printf 'Row: XY01\n\nCloses #1\n')"; P1=$PR; H1=$H
mkpr feat/high feat/low "feat: high" "$(printf 'Row: XY02\n\nCloses #2\n')" --base feat/low; P2=$PR; H2=$H
t "stack: ship.sh --base opens the upper pull request on the lower branch" 0 "feat/low" cat "$STUB_DIR/pr/$P2/base"
mark "$H1"; mark "$H2"; ready "$P1"; ready "$P2"
t "stack: land.sh alone refuses the upper pull request" 1 "land the lower one first: sh land-stack.sh <lower> $P2" sh "$tools/land.sh" "$P2" "$H2" --no-main-run
present "stack: the refusal says how to move the base" "move the base (gh pr edit $P2 -R demo/app --base main), merge origin/main into the branch, run ship.sh again, get a verdict on the new head, then land.sh"
t "stack: the run stops when the moved head has no verdict" 1 "STACK STOPPED at $P2: no verdict of the reader on the head" sh "$tools/land-stack.sh" "$P1" "$P2" --no-main-run
present "stack: the lower one landed first" "LANDED $P1"
present "stack: its row is done" "row XY01: done"
absent "stack: the upper row is not marked yet" "row XY02"
t "stack: the upper pull request now goes into main" 0 "main" cat "$STUB_DIR/pr/$P2/base"
N2=$(git --git-dir="$STUB_BARE" rev-parse refs/heads/feat/high)
t "stack: the upper branch moved by a merge, its old head kept" 0 - git --git-dir="$STUB_BARE" merge-base --is-ancestor "$H2" "$N2"
t "stack: the merge holds the new main" 0 - git --git-dir="$STUB_BARE" merge-base --is-ancestor refs/heads/main "$N2"
t "stack: the move is a merge commit" 0 "3" sh -c "git --git-dir='$STUB_BARE' rev-list --parents -n 1 '$N2' | wc -w | tr -d ' '"
t "stack: the old verdict does not count for the new head" 1 "no verdict of the reader" sh "$tools/land-stack.sh" "$P2" --no-main-run
mark "$N2"; ready "$P2"
t "stack: with the reader's verdict on the new head the rest lands" 0 "STACK LANDED $P2" sh "$tools/land-stack.sh" "$P2" --no-main-run
present "stack: the upper row is done as it lands" "row XY02: done"
present "stack: its issue is closed" "issue demo/app#2: closed by land"

# ---------------------------------------------------------------- ship.sh again, and the forms of a subject
fx again
mkpr feat/again origin/main "feat: again" "$(printf 'Row: XY01\n\nThe first text.\n')"; git checkout -q feat/again
printf 'Row: XY01\n\nThe second text.\n' >"$F/body2"
t "ship: run again with another title and text" 0 "its title and text are the ones given" sh "$tools/ship.sh" "feat: again, reworded" "$F/body2"
t "ship: the open pull request has the new title" 0 "feat: again, reworded" cat "$STUB_DIR/pr/$PR/title"
t "ship: the open pull request has the new text" 0 "The second text." cat "$STUB_DIR/pr/$PR/body"
mkdir -p "$STUB_DIR/write-fails"; : >"$STUB_DIR/write-fails/pr-edit"
t "ship: nothing to change makes no edit" 0 SHIPPED sh "$tools/ship.sh" "feat: again, reworded" "$F/body2"
t "ship: an update that fails every time names the way to finish" 1 "could not be updated" sh "$tools/ship.sh" "feat: third" "$F/body2"
rm "${STUB_DIR:?}/write-fails/pr-edit"
# A pull request of a fork, or of another login, on a branch of the same name is not ours: its text stays.
: >"$STUB_DIR/pr/$PR/cross"
t "ship: a fork's pull request of the same branch name is left alone" 0 SHIPPED sh "$tools/ship.sh" "feat: ours" "$F/body2"
t "ship: the fork's title stays" 0 "feat: again, reworded" cat "$STUB_DIR/pr/$PR/title"
t "ship: and a new pull request of ours is opened" 0 2 sh -c "ls -d '$STUB_DIR'/pr/* | grep -c ."
# shellcheck disable=SC2012  # the stub names its pull requests with plain numbers
ours=$(ls "$STUB_DIR/pr" | sort -n | tail -1); echo someone >"$STUB_DIR/pr/$ours/author"
t "ship: another login's pull request of the same branch and base is named, and none is opened" 1 "pull request #$ours of someone is open for it on main" sh "$tools/ship.sh" "feat: mine" "$F/body2"
t "ship: no third pull request" 0 2 sh -c "ls -d '$STUB_DIR'/pr/* | grep -c ."
t "ship: that one keeps its title" 0 "feat: ours" cat "$STUB_DIR/pr/$ours/title"
t "subject: a release passes" 0 "would push" sh "$tools/ship.sh" "Release v1.2.0" "$F/body2" --dry-run
t "subject: a scope passes" 0 "would push" sh "$tools/ship.sh" "feat(site): add a page" "$F/body2" --dry-run
t "subject: another capital start is refused" 1 "does not match" sh "$tools/ship.sh" "Release notes" "$F/body2" --dry-run
git commit -q --allow-empty -m "Release v1.2.0"; git commit -q --allow-empty -m "chore(site): tidy"
t "subject: check-commits passes a release and a scope" 0 "commits pass" sh "$tools/check-commits.sh" origin/main..HEAD
# shellcheck disable=SC2016  # backticks are code marks of Markdown
printf '| `products.app.subject_pattern` | `^app: ` |\n' >>"$KIT_ORG"
t "subject: the pattern of the product replaces the common one" 1 "does not match ^app: " sh "$tools/ship.sh" "feat: again" "$F/body2" --dry-run
t "subject: and check-commits reads it too" 1 "the subject does not match ^app: " sh "$tools/check-commits.sh" origin/main..HEAD
git checkout -q main

# ---------------------------------------------------------------- a stack and a default branch that still runs
fx stackrun
mkpr feat/one origin/main "feat: one" "$(printf 'Row: XY01\n\nCloses #1\n')"
mark "$H"; ready "$PR"; echo "CI:in_progress:" >"$STUB_DIR/main-run"
t "stack: a default branch not read to the end stops the run, and says it landed" 1 "STACK STOPPED at $PR: it landed, but the default branch is not read to the end" sh "$tools/land-stack.sh" "$PR"

# ---------------------------------------------------------------- plan-batch.sh
fx plan
cat >"$F/notes/gaps.md" <<'EOF'
# Planned work

| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| XY01 | `starter/tools/land.sh` exits early | P1 | S | not assigned | none | none | Open (2026-12-01) |
| XY02 | land.sh prints a line twice | P2 | S | not assigned | none | none | Open (2026-12-01) |
| XY03 | Security: a token reaches the log of land.sh | P1 | S | not assigned | none | none | Open (2026-12-01) |
| XY04 | A page on the docs site | P3 | S | not assigned | none | none | Open (2026-12-01) |
| XY05 | land.sh old work | P3 | S | not assigned | none | none | Done (2026-12-02) |
| XY06 | vpn: up race | P2 | S | not assigned | none | none | Open (2026-12-01) |
| XY07 | vpn: down hangs | P2 | S | not assigned | none | none | Open (2026-12-01) |
| XY08 | Refactor the merge step of land.sh | P3 | M | not assigned | none | none | Open (2026-12-01) |
EOF
t "plan-batch: rows that name the same file are one batch" 0 "batch: XY01 XY02 (shared: land.sh)" sh "$tools/plan-batch.sh" app
present "plan-batch: rows of the same part word are one batch" "batch: XY06 XY07 (shared: part:vpn)"
present "plan-batch: a security row stays alone" "alone: XY03 (security: never batched)"
present "plan-batch: a refactor stays alone" "alone: XY08 (refactor: never batched)"
present "plan-batch: a row that shares nothing is single" "single: XY04"
absent "plan-batch: a done row is not planned" "XY05"
t "plan-batch: no product is a usage error" 2 "usage:" sh "$tools/plan-batch.sh"
t "plan-batch: it changed nothing" 0 "Open (2026-12-01) |" grep "XY02" "$F/notes/gaps.md"

# ---------------------------------------------------------------- start-branch.sh
fx branch
t "start-branch: one checkout in the folder, the plain worktree name" 0 "branch/wt-XY01-one," sh "$tools/start-branch.sh" XY01 fix one
git init -q "$F/cloud"
t "start-branch: a folder of several checkouts puts the repository first" 0 "branch/wt-app-XY01-two," sh "$tools/start-branch.sh" XY01 fix two
# A key that cannot be read stops the tool with one line, before anything waits for input.
t "start-branch: a key that cannot be read stops it" 1 "the key products.gone.list is missing" env KIT_PRODUCT=gone sh "$tools/start-branch.sh" XY01 fix three </dev/null
t "start-branch: and says it in one line" 0 "1" sh -c 'printf "%s\n" "$1" | grep -c .' sh "$OUT"
printf '| `products.app_x.repo` |  |\n' >>"$KIT_ORG"
t "start-branch: an underscore form with an empty repo cell is no slip" 1 "the key products.app-x.list is missing" env KIT_PRODUCT=app-x sh "$tools/start-branch.sh" XY01 fix four </dev/null

# Open work on the same files: a warning, never a refusal.
fx openwork
mkpr feat/first origin/main "feat: first" "$(printf 'Row: XY02\n\nCloses #2\n')"
t "start-branch: an open pull request on the file named is a warning" 0 "warning: open pull request #$PR (feat: first) touches file-first.txt: land it first" sh "$tools/start-branch.sh" XY01 fix five file-first.txt
present "start-branch: and the branch is made" "branch fix/XY01-five"
t "start-branch: another file is none" 0 "branch fix/XY01-six" sh "$tools/start-branch.sh" XY01 fix six first.txt docs/
absent "start-branch: and says nothing" "warning: open pull request"
sed 's#First gap[.]#First gap of `file-first.txt`.#' "$F/notes/gaps.md" >"$F/gaps.new"; mv "${F:?}/gaps.new" "${F:?}/notes/gaps.md"
t "start-branch: without a name the files of the row count" 0 "touches file-first.txt" sh "$tools/start-branch.sh" XY01 fix seven
: >"$STUB_DIR/open-pr-list-fails"
t "start-branch: a list that cannot be read is said, and the branch is made" 0 "branch fix/XY01-eight" sh "$tools/start-branch.sh" XY01 fix eight
present "start-branch: with a warning" "the open pull requests cannot be read"

# ---------------------------------------------------------------- the issue links of a row
fx links
cat >"$F/notes/gaps.md" <<'EOF'
| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| XY01 | One. Issue: https://github.com/demo/app/issues/1 | P1 | S | x | none | none | Open. Issue: https://github.com/demo/web/issues/7 Issue: https://github.com/demo/app/issues/1 |
EOF
t "rows: the links of the gap text and of the status cell together, each once" 0 "demo/app#1 demo/web#7" awk -f "$tools/rows.awk" "$F/notes/gaps.md"
absent "rows: a link named twice is listed once" "demo/web#7 demo/app#1"

# A row whose work lives on in another row.
cat >"$F/notes/gaps.md" <<'EOF'
| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| XY01 | One. | P1 | S | x | none | demo/app#1 | Folded into XY02 (2026-12-07) |
| XY02 | Two. | P1 | S | x | none | demo/app#2 | Open (2026-12-01) |
| XY03 | Three. | P1 | S | x | none | demo/app#3 | Folded into XY09 |
EOF
t "rows: a row folded into an open row is folded" 0 "XY01	folded	" awk -f "$tools/rows.awk" "$F/notes/gaps.md"
present "rows: a row folded into a row that is not there is folded-lost" "XY03	folded-lost	"
for i in 1 2 3; do "$KIT_GH" issue create -R demo/app -t "i$i" >/dev/null; done
"$KIT_GH" issue close 1 -R demo/app >/dev/null
t "sync-check: a folded row whose named row is not there is reported" 1 "folded-row-missing XY03" sh "$tools/sync-check.sh"
absent "sync-check: a folded row needs no open issue of its own" "open-row-closed-issue XY01"

echo "batch: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
