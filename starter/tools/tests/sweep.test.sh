#!/bin/sh
# sweep.test.sh: privacy-sweep.sh against a small stand-in for gh that answers `gh api <path> --paginate -q <filter>`
# from JSON files, with jq, as gh does. Nothing is read from GitHub, and the real gh is never called.
# Usage: sh starter/tools/tests/sweep.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
# Needs: jq, awk, sed. Ends with "sweep: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample rows are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-sweep-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
unset PRIVATE_WORDS_TEXT KIT_VISIBILITY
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
S="$tools/privacy-sweep.sh"
F=$T/f; mkdir -p "$F/api/demo/app" "$F/api/demo/clean" "$F/notes"
export KIT_ORG="$F/ORGANIZATION.md" KIT_PRODUCT=app KIT_GH="$F/gh" KIT_READ_WAIT=0 KIT_GH_PAUSE=0
cat >"$KIT_ORG" <<EOF
| Key | Value |
|---|---|
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $F/notes/gaps.md |
| \`products.app.prefix\` | XY |
| \`products.other.prefix\` | QZ |
| \`private.word.1\` | Fabrikam |
| \`private.word.2\` | \\bthe boss said\\b |
EOF
printf '| ID | Status |\n|---|---|\n| XY1 | open |\n' >"$F/notes/gaps.md"
# The stand-in: the answer of a path is the file api/<owner>/<repo>/<kind>.json, run through the -q filter (the
# repository itself: repo.json; issues/comments: issues-comments.json).
cat >"$F/gh" <<'EOF'
#!/bin/sh
case "$1 $2" in "api "*|"release create") ;; *) exit 9 ;; esac
here=$(dirname "$0")
# limit holds how many calls GitHub still refuses for its secondary limit; limit-wait its retry-after header.
if [ "$1 $2" = "api user" ]; then
  printf 'HTTP/2.0 403 Forbidden\r\n'; [ ! -f "$here/limit-wait" ] || printf 'Retry-After: %s\r\n' "$(cat "$here/limit-wait")"; exit 1
fi
echo "$1 $2" >>"$here/asked"
left=$(cat "$here/limit" 2>/dev/null || echo 0)
if [ "$left" -gt 0 ]; then
  echo $((left - 1)) >"$here/limit"; echo '{"message":"half an answer"}'
  echo "gh: You have exceeded a secondary rate limit. (HTTP 403)" >&2; exit 1
fi
[ "$1" = api ] || exit 0
case " $* " in *" --paginate "*) ;; *) echo "gh: the read asked for one page only" >&2; exit 9 ;; esac
p=${2%%\?*}; q=
while [ $# -gt 0 ]; do [ "$1" = -q ] && q=$2; shift; done
case $p in
  repos/*/*/pulls/comments|repos/*/*/pulls/*/reviews|repos/*/*/pulls|repos/*/*/issues|repos/*/*/releases|repos/*/*/branches|repos/*/*/git/matching-refs/archive|repos/*/*/issues/comments) ;;
  repos/*/*) p=$p/repo ;;
  *) exit 9 ;;
esac
r=${p#repos/}; o=${r%%/*}; r=${r#*/}; n=${r%%/*}; k=${r#*/}; k=$(printf '%s' "$k" | tr / -)
f=$(dirname "$0")/api/$o/$n/$k.json
[ -f "$f.fail" ] && { echo "gh: HTTP 502" >&2; exit 1; }
case $k in pulls-*|issues-comments) [ -f "$f" ] || { echo '[]' | jq -r "$q"; exit 0; } ;; esac
[ -f "$f" ] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
jq -r "$q" "$f"
EOF
chmod +x "$F/gh"
A=$F/api/demo/app
cat >"$A/pulls.json" <<'EOF'
[{"number": 7, "title": "XY12: tidy the reader", "head": {"ref": "feat/XY12-reader"}, "body": "Row: none\nFor Fabrikam, see QZ3.\nP1 and MD5 are no IDs."},
 {"number": 8, "title": "docs: plain words", "body": null}]
EOF
cat >"$A/issues.json" <<'EOF'
[{"number": 7, "title": "XY12: tidy the reader", "pull_request": {}, "body": "XY12"},
 {"number": 9, "title": "reader keeps order", "body": "As the boss said yesterday."}]
EOF
echo '[{"tag_name": "v1.0.0", "name": "v1.0.0", "body": "Ships XY40b."}]' >"$A/releases.json"
echo '[{"name": "main"}, {"name": "fix/xy77-order"}, {"name": "fix/XY77-order"}]' >"$A/branches.json"
echo '[{"ref": "refs/archive/2026-12-01/feat/QZ5-x"}]' >"$A/git-matching-refs-archive.json"
C=$F/api/demo/clean
echo '[{"number": 1, "title": "docs: plain words", "body": "P256 and A11y only."}]' >"$C/pulls.json"
echo '[]' >"$C/issues.json"; echo '[]' >"$C/releases.json"; echo '[{"name": "main"}]' >"$C/branches.json"

t "sweep: hits exit 1" 1 - sh "$S" demo/app --no-files
for want in "demo/app	pr-title	#7	row ID	XY12" "demo/app	pr-body	#7	row ID	QZ3" "demo/app	pr-branch	#7	row ID	XY12" "demo/app	pr-body	#7	private word private.word.1	Fabrikam" \
  "demo/app	issue-body	#9	private word private.word.2	the boss said" "demo/app	release-body	v1.0.0	row ID	XY40b" \
  "demo/app	branch	fix/XY77-order	row ID	XY77" "demo/app	archive-ref	refs/archive/2026-12-01/feat/QZ5-x	row ID	QZ5"; do
  case $OUT in *"$want"*) ok=$((ok + 1)) ;; *) fail "sweep: the line \"$want\" is listed"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; esac
done
case $OUT in *"issue-title	#7"*) fail "sweep: a pull request is not counted again as an issue" ;; *) ok=$((ok + 1)) ;; esac
case $OUT in *"P1"*|*"MD5"*|*"xy77"*) fail "sweep: words of id_words and a lower-case branch are no hits"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; *) ok=$((ok + 1)) ;; esac
t "sweep: a clean repository exits 0 with no line" 0 - sh "$S" demo/clean --no-files
if [ -z "$OUT" ]; then ok=$((ok + 1)); else fail "sweep: a clean repository prints nothing"; fi
t "sweep: PRIVATE_WORDS_TEXT adds words" 1 "private word PRIVATE_WORDS_TEXT line 1	A11y" env PRIVATE_WORDS_TEXT="A11y" sh "$S" demo/clean --no-files
: >"$C/issues.json.fail"
t "sweep: a failed read exits 3 and says so" 3 "cannot read issue" sh "$S" demo/clean --no-files
# --unshipped: the branches the kit did not push (no ship record of their head on a pull request of the branch).
U=$F/api/demo/ship; mkdir -p "$U"
echo '{"default_branch": "main"}' >"$U/repo.json"
cat >"$U/branches.json" <<'EOF'
[{"name": "main", "commit": {"sha": "aaa"}}, {"name": "feat/shipped", "commit": {"sha": "bbb"}},
 {"name": "feat/moved", "commit": {"sha": "ccc2"}}, {"name": "archive/old", "commit": {"sha": "ddd"}}]
EOF
cat >"$U/pulls.json" <<'EOF'
[{"number": 3, "head": {"ref": "feat/shipped", "repo": {"full_name": "demo/ship"}}}, {"number": 4, "head": {"ref": "feat/moved", "repo": {"full_name": "Demo/Ship"}}},
 {"number": 9, "head": {"ref": "archive/old", "repo": {"full_name": "someone/fork"}}}]
EOF
cat >"$U/issues-comments.json" <<'EOF'
[{"issue_url": "https://api.github.com/repos/demo/ship/issues/3", "body": "kit-ship: head=bbb body=x rows= part= none=yes partissues= issues="},
 {"issue_url": "https://api.github.com/repos/demo/ship/issues/4", "body": "looks fine\nkit-ship: head=ccc1 body=x rows= part= none=yes partissues= issues="},
 {"issue_url": "https://api.github.com/repos/demo/ship/issues/9", "body": "kit-ship: head=ddd body=x"}]
EOF
t "unshipped: branches the kit did not push exit 1" 1 "demo/ship	unshipped-branch	archive/old	ddd" sh "$S" demo/ship --unshipped
# archive/old has a record of its head, but on a pull request from a fork: still listed (the first case).
case $OUT in *"feat/moved	ccc2"*) ok=$((ok + 1)) ;; *) fail "unshipped: a head pushed after its ship record is listed" ;; esac
case $OUT in *"feat/shipped"*|*"	main	"*) fail "unshipped: a shipped branch and the default branch are not listed"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; *) ok=$((ok + 1)) ;; esac
: >"$U/issues-comments.json.fail"
t "unshipped: a failed read exits 3" 3 "cannot read" sh "$S" demo/ship --unshipped
t "unshipped: with --no-files is a usage error" 2 usage sh "$S" demo/ship --unshipped --no-files
t "sweep: no repository is a usage error" 2 usage sh "$S"
t "sweep: an unknown option is a usage error" 2 usage sh "$S" demo/app --what
t "sweep: an address is a usage error" 2 usage sh "$S" "https://github.com/demo/app"

rm -f "${C:?}/issues.json.fail"

# Client and competitor rows, case ignored, and private.allow_path for file lines only. The files come from a local
# repository that git reads in place of github.com (url.<base>.insteadOf), so nothing is cloned from GitHub.
cat >>"$KIT_ORG" <<'EOF'
| `private.client.1` | `\bcontoso\b` |
| `private.competitor.1` | `\bglobex\b` |
| `private.competitor.2` | `\binitech\b` |
| `private.allow_path.1` | `demo/site:content/compare.*.md \bglobex\b` |
EOF
mkdir -p "$F/api/demo/site"; Sx=$F/api/demo/site
echo '[{"number": 2, "title": "docs: compare", "body": "Now beats Globex."}]' >"$Sx/pulls.json"
echo '[{"number": 3, "title": "reader for CONTOSO data", "body": ""}]' >"$Sx/issues.json"
echo '[]' >"$Sx/releases.json"; echo '[{"name": "main"}, {"name": "content/compare.globex.md"}]' >"$Sx/branches.json"
W=$F/work/site; mkdir -p "$W/content"; git init -q "$W"
printf 'XY beats Globex.\n' >"$W/content/compare.en.md"; printf 'XY lebih cepat dari GLOBEX.\n' >"$W/content/compare.id.md"
printf 'XY beats Initech.\n' >>"$W/content/compare.en.md"; printf 'See Globex.\n' >"$W/content/home.md"
git -C "$W" add -A; git -C "$W" -c user.name=Jane -c user.email=jane@example.com commit -q -m docs
mkdir -p "$F/git/demo"; git clone -q --bare "$W" "$F/git/demo/site.git"
G="GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=url.file://$F/git/.insteadOf GIT_CONFIG_VALUE_0=https://github.com/"
# shellcheck disable=SC2086  # $G is the three assignments for env
t "sweep: a client name in mixed case is a hit" 1 "demo/site	issue-title	#3	private word private.client.1	CONTOSO" env $G sh "$S" demo/site
case $OUT in *"pr-body	#2	private word private.competitor.1	Globex"*) ok=$((ok + 1)) ;; *) fail "sweep: a listed name in a pull request body is still a hit"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; esac
case $OUT in *"branch	content/compare.globex.md	private word private.competitor.1"*) ok=$((ok + 1)) ;; *) fail "sweep: a branch named like the listed file is still a hit" ;; esac
case $OUT in *"content/home.md:1	private word private.competitor.1"*) ok=$((ok + 1)) ;; *) fail "sweep: a listed name in another file is a hit" ;; esac
case $OUT in *"content/compare.en.md:2	private word private.competitor.2	Initech"*) ok=$((ok + 1)) ;; *) fail "sweep: a name not on the row is a hit in the listed file" ;; esac
case $OUT in *"compare.en.md:1	"*|*"compare.id.md:1	"*) fail "sweep: a listed name in the listed file and its translation is no hit"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; *) ok=$((ok + 1)) ;; esac
printf '| `private.allow_path.2` | `demo/site:content/home.md [a-z]+` |\n' >>"$KIT_ORG"
t "sweep: a name pattern that names more than one thing stops the sweep" 1 "matches more than one name" sh "$S" demo/site --no-files
printf '| `private.allow_path.3` | `content/home.md` |\n' >"$F/bad-row.md"
t "sweep: a bad row stops the sweep, with the same words as check-private" 1 "private.allow_path.3 is not" env KIT_ORG="$F/bad-row.md" PRIVATE_WORDS_TEXT=x sh "$S" demo/site --no-files

# Comments and review texts are public text too; a ship record is not listed. A path may hold a colon.
grep -v 'allow_path.2' "$KIT_ORG" >"$F/org" && cat "$F/org" >"$KIT_ORG"
printf '%s\n' '[{"issue_url": "https://api.github.com/repos/demo/site/issues/3", "body": "ask Contoso\nkit-ship: head=abc rows=XY1"}]' >"$Sx/issues-comments.json"
echo '[{"pull_request_url": "https://api.github.com/repos/demo/site/pulls/2", "body": "see QZ8"}]' >"$Sx/pulls-comments.json"
echo '[{"body": "Initech does this."}]' >"$Sx/pulls-2-reviews.json"
printf 'See Initech.\n' >"$W/content/a:b.md"; git -C "$W" add -A; git -C "$W" -c user.name=Jane -c user.email=jane@example.com commit -q -m docs
git -C "$W" push -q "$F/git/demo/site.git" HEAD 2>/dev/null
# shellcheck disable=SC2086
t "sweep: a comment is read" 1 "demo/site	comment	#3	private word private.client.1	Contoso" env $G sh "$S" demo/site
for want in "review-comment	#2	row ID	QZ8" "review	#2	private word private.competitor.2	Initech" "file	content/a:b.md:1	private word private.competitor.2	Initech"; do
  case $OUT in *"$want"*) ok=$((ok + 1)) ;; *) fail "sweep: the line \"$want\" is listed"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; esac
done
case $OUT in *"comment	#3	row ID"*) fail "sweep: a ship record is not listed" ;; *) ok=$((ok + 1)) ;; esac
: >"$Sx/git-matching-refs-archive.json.fail"
# shellcheck disable=SC2086
t "sweep: archive refs that cannot be read exit 3" 3 "cannot read archive-ref" env $G sh "$S" demo/site --no-files
rm -f "${Sx:?}/git-matching-refs-archive.json.fail"
# git stand-in: it says whether a clone may ask for a password, and fails the read of the files.
mkdir -p "$F/bin"; real=$(command -v git)
cat >"$F/bin/git" <<EOF
#!/bin/sh
case " \$* " in *" clone "*) echo "prompt=\${GIT_TERMINAL_PROMPT:-unset}" >"$F/prompt" ;; *" grep "*) echo "fatal: bad object" >&2; exit 128 ;; esac
exec "$real" "\$@"
EOF
chmod +x "$F/bin/git"
# shellcheck disable=SC2086
t "sweep: files that cannot be read exit 3" 3 "cannot read its files (fatal: bad object)" env $G PATH="$F/bin:$PATH" sh "$S" demo/site
t "sweep: the clone never asks for a password" 0 "prompt=0" cat "$F/prompt"

# The pause between calls and GitHub's secondary rate limit (kit_gh in lib.sh). A stand-in for sleep writes each wait down
# and moves the clock that a stand-in for date reads.
printf '#!/bin/sh\necho "$1" >>"%s/slept"; echo $(($(cat "%s/clock") + $1)) >"%s/clock.new"; mv "%s/clock.new" "%s/clock"\n' "$F" "$F" "$F" "$F" "$F" >"$F/bin/sleep"
printf '#!/bin/sh\n[ "$1" = +%%s ] || exec /bin/date "$@"\ncat "%s/clock"\n' "$F" >"$F/bin/date"
echo 1000 >"$F/clock"; chmod +x "$F/bin/sleep" "$F/bin/date"; rm -f "${F:?}/bin/git"
# lib <text>: that shell text with lib.sh read.
lib() { : >"$F/slept"; : >"$F/asked"; PATH="$F/bin:$PATH" sh -c '. "$1/lib.sh"; eval "$2"' sh "$tools" "$1"; }
# one: one call through kit_gh; slept: the waits since the last one, on one line.
one() { lib 'kit_gh api repos/demo/ship --paginate -q .default_branch'; }
slept() { tr '\n' ' ' <"$F/slept"; }
echo 1 >"$F/limit"; echo 7 >"$F/limit-wait"
t "limit: a call refused for the secondary limit is made again" 0 "main" one
case $OUT in *"half an answer"*) fail "limit: the answer of the refused call is dropped" ;; *) ok=$((ok + 1)) ;; esac
t "limit: after the wait of the retry-after header" 0 "7 " slept
echo 1 >"$F/limit"; rm -f "${F:?}/limit-wait"
t "limit: without the header" 0 "main" one
t "limit: it waits a minute" 0 "60 " slept
echo 5 >"$F/limit"; echo 7 >"$F/limit-wait"
t "limit: a limit that stays is given up" 1 "secondary rate limit. (HTTP 403)" one
t "limit: after two waits" 0 "7 7 " slept
echo 1 >"$F/limit"; echo 3600 >"$F/limit-wait"
t "limit: a wait of an hour is said" 1 "asks for a wait of 3600 seconds: not waited" one
if [ -s "$F/slept" ]; then fail "limit: and not waited"; else ok=$((ok + 1)); fi
# A command that makes something is not made again by itself: write_sure reads back first.
echo 1 >"$F/limit"; echo 7 >"$F/limit-wait"
t "limit: a release create that is refused fails after the wait" 1 "waits 7 seconds" lib 'kit_gh release create v1.0.0 app-linux'
t "limit: and was made once" 0 "1" grep -c "^release create" "$F/asked"
echo 1 >"$F/limit"
t "limit: with a read-back that finds it, it is not made again" 0 - lib 'made() { :; }; write_sure made kit_gh release create v1.0.0 app-linux'
t "limit: made once there too" 0 "1" grep -c "^release create" "$F/asked"
# The three reads of read_again share the 15 minutes: two waits of 400 seconds fit, a third does not.
echo 99 >"$F/limit"; echo 400 >"$F/limit-wait"
t "limit: a read made three times ends" 1 "asks for a wait of 400 seconds: not waited" lib 'read_again kit_gh api repos/demo/ship --paginate -q .default_branch'
t "limit: within 15 minutes" 0 "400 400 0 0 " slept
echo 0 >"$F/limit"; : >"$F/slept"
t "pause: the sweep" 0 - env PATH="$F/bin:$PATH" KIT_GH_PAUSE=3 sh "$S" demo/clean --no-files
t "pause: waits before each of its eight calls" 0 "3 3 3 3 3 3 3 3 " slept

echo "sweep: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
