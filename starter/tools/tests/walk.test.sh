#!/bin/sh
# walk.test.sh: the whole chain, from a new row to a released and closed row, run for real against a local
# fixture: a bare git repository as the remote and gh-stub.sh in place of gh. Nothing is published.
# It shows the refusals too: a bad commit subject, private text in a commit, a text that names no row or issue,
# a missing review, a review that says not ready, a red check, notes without a rollback line, a red main after a merge, a tag without a
# release entry. It prints a transcript and ends with "walk: N steps as expected, M not".
# Usage: sh starter/tools/tests/walk.test.sh   Needs: git, awk, sed, jq. Exit 0 when every step went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1; tools=$(dirname "$here")
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-walk.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
export STUB_DIR="$T/gh" STUB_BARE="$T/remote.git" STUB_REPO=demo/app KIT_GH="$here/gh-stub.sh"
export KIT_ORG="$T/ORGANIZATION.md" KIT_PRODUCT=app KIT_WAIT=0 KIT_TRIES=3 KIT_DATE=2026-12-07
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
export GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
mkdir -p "$STUB_DIR/runs" "$STUB_DIR/checks" "$T/notes"
cat >"$KIT_ORG" <<EOF
| Key | Value |
|---|---|
| \`org.author\` | Jane Example <jane@example.com> |
| \`org.merge_author\` | maintainer |
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $T/notes/gaps.md |
| \`products.app.prefix\` | AB |
| \`products.app.visibility\` | public |
| \`products.app.review_lines\` | 40 |
| \`products.app.review_paths\` | \`^(\\.github/\\|scripts/)\` |
| \`products.app.require_review\` | no |
| \`private.word.1\` | \`Secret Project Q\` |
EOF
cat >"$T/notes/gaps.md" <<'EOF'
# Planned work

| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
EOF
git init -q --bare -b main "$STUB_BARE"
git clone -q "$STUB_BARE" "$T/app" 2>/dev/null
(cd "$T/app" && echo "# app" >README.md && git add README.md && git commit -q -m "docs: start" && git push -q origin main)
echo "CI:completed:success" >"$STUB_DIR/runs/$(git --git-dir="$STUB_BARE" rev-parse main)"

ok=0; bad=0
# step <expected exit> <folder> <command ...>: runs it, prints the transcript, compares the exit code.
step() {
  want=$1; dir=$2; shift 2
  echo "\$ $*" | sed "s#$tools/##g; s#$T#<tmp>#g"
  out=$(cd "$dir" && "$@" 2>&1); rc=$?
  printf '%s\n' "$out" | sed "s#$T#<tmp>#g; s/^/    /"
  if [ "$rc" = "$want" ]; then ok=$((ok + 1)); else bad=$((bad + 1)); echo "    UNEXPECTED: exit $rc, wanted $want"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; fi
}
sha() { git -C "$1" rev-parse HEAD; }
row() { grep -E "^\| $1 " "$T/notes/gaps.md"; }

echo "== 1. A new row, its issue, its branch"
step 0 "$T/app" sh "$tools/add-row.sh" "Greet the user by name" --priority P1
step 0 "$T/app" sh "$tools/issue-for-row.sh" AB01
step 0 "$T/app" sh "$tools/start-branch.sh" AB01 feat greet
W="$T/wt-AB01-greet"
mkdir -p "$W/scripts"; i=1; while [ $i -le 12 ]; do echo "echo line $i" >>"$W/scripts/greet.sh"; i=$((i + 1)); done

echo "== 2. Commits: the subject pattern and the privacy gate"
(cd "$W" && git add scripts/greet.sh && git commit -q -m "Added greeting")
step 1 "$W" sh "$tools/check-commits.sh"
(cd "$W" && git commit -q --amend -m "scripts: greet the user for Secret Project Q")
step 1 "$W" sh "$tools/check-commits.sh"
(cd "$W" && git commit -q --amend -m "scripts: greet the user by name")
step 0 "$W" sh "$tools/check-commits.sh"

echo "== 3. Ship: the text must name a row or an issue"
printf 'Greets the user by name.\n' >"$T/body1"
step 1 "$W" sh "$tools/ship.sh" "scripts: greet the user by name" "$T/body1"
printf 'Greets the user by name.\n\nCloses #1\n' >"$T/body1"
step 0 "$W" sh "$tools/ship.sh" "scripts: greet the user by name" "$T/body1"
H=$(sha "$W")

echo "== 4. Land: review first, then green checks"
echo "SUCCESS test" >"$STUB_DIR/checks/$H"
step 1 "$T/app" sh "$tools/land.sh" 2 "$H"
printf 'Verdict: not ready\n\nRead by a session that did not write the change. One finding: the greeting has no name.\n' >"$T/review"
step 0 "$T/app" sh "$tools/post-review.sh" 2 "$T/review"
step 1 "$T/app" sh "$tools/land.sh" 2 "$H"
printf 'Verdict: ready\n\nRead by a session that did not write the change. No findings. Checked: the script and its path.\n\nWalk: install, a first greeting, a second run; edge cases: no name, a long name, a name in Arabic script, all passed on %s\n' "$H" >"$T/review"
step 0 "$T/app" sh "$tools/post-review.sh" 2 "$T/review"
echo "FAILURE test" >"$STUB_DIR/checks/$H"
step 1 "$T/app" sh "$tools/land.sh" 2 "$H"
echo "SUCCESS test" >"$STUB_DIR/checks/$H"
step 0 "$T/app" sh "$tools/land.sh" 2 "$H" --dry-run
step 0 "$T/app" sh "$tools/land.sh" 2 "$H"
step 0 "$T/app" row AB01
step 0 "$T/app" grep -c "Done (2026-12-07): https://github.com/demo/app/pull/2 " "$T/notes/gaps.md"

echo "== 5. Release: notes need a rollback line"
(cd "$T/app" && git pull -q origin main)
printf '## v0.1.0\n\n- Greets the user by name (#2).\n' >"$T/notes1"
step 1 "$T/app" sh "$tools/release.sh" v0.1.0 "$T/notes1"
printf '## v0.1.0\n\n- Greets the user by name (#2).\n\nRollback: install v0.0.0 again; no data changes.\n' >"$T/notes1"
echo "binary" >"$T/app-linux"
step 0 "$T/app" sh "$tools/release.sh" v0.1.0 "$T/notes1" "$T/app-linux" --dry-run
step 0 "$T/app" sh "$tools/release.sh" v0.1.0 "$T/notes1" "$T/app-linux"
step 0 "$T/app" ls "$STUB_DIR/release/v0.1.0"
step 0 "$T/app" row AB01
step 0 "$T/app" grep -c "Released (2026-12-07): v0.1.0. Earlier: Done" "$T/notes/gaps.md"
step 0 "$T/app" sh "$tools/sync-check.sh"

echo "== 6. With require_review no, a small fix needs no review: its size decides, not its text; a red main is reported"
step 0 "$T/app" sh "$tools/add-row.sh" "Fix a typo in the README" --priority P2
step 0 "$T/app" sh "$tools/start-branch.sh" AB02 fix readme-typo
W2="$T/wt-AB02-readme-typo"
(cd "$W2" && echo "# App" >README.md && git commit -q -am "docs: fix the title case")
printf 'Fixes the title.\n\nRow: AB02\n' >"$T/body2"
step 0 "$W2" sh "$tools/ship.sh" "docs: fix the title case" "$T/body2"
P2=$(printf '%s\n' "$out" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p')
H2=$(sha "$W2"); echo "SUCCESS test" >"$STUB_DIR/checks/$H2"
echo "CI:completed:failure" >"$STUB_DIR/main-run"
step 1 "$T/app" sh "$tools/land.sh" "$P2" "$H2"

echo "== 7. Sync check: a tag without a release entry"
(cd "$T/app" && git pull -q origin main && git tag -a v0.1.1 -m v0.1.1 && git push -q origin v0.1.1)
step 1 "$T/app" sh "$tools/sync-check.sh"

echo "walk: $ok steps as expected, $bad not"
[ "$bad" = 0 ]
