#!/bin/sh
# links.test.sh: convert-links.sh and the wiki-style link rule of check-kit.sh, on small notes folders built in a
# temporary folder. Nothing outside it is read or written.
# Usage: sh starter/tools/tests/links.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: awk, sed. Ends with "links: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample notes are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-links-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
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
# absent <name> <text>: the output of the last t does not hold the text.
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }
# present <name> <text>: the output of the last t holds the text.
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) fail "$1 (the output lacks \"$2\")" ;; esac; }
cv="$tools/convert-links.sh"; ck="$tools/check-kit.sh"

N=$T/notes
mkdir -p "$N/sub dir" "$N/img" "$N/a" "$N/b"
printf 'x\n' >"$N/sub dir/Deep Note.md"
printf 'p' >"$N/img/pic.png"
printf 'x\n' >"$N/a/twin.md"
printf 'x\n' >"$N/b/twin.md"
printf 'x\n' >"$N/Plan (old).md"
printf '%s\n' '# Index' '' \
  'Plain [[Deep Note]], path [[sub dir/Deep Note#Some Heading|the text]], embed ![[pic.png]], missing [[ghost|the ghost]].' \
  'Same page [[#Top Part]], note [[deep note]] in other case, parenthesis [[Plan (old)]].' \
  'A class [[:alpha:]] and `[[inline]]` stay.' '' '```' '[[fenced]]' '```' \
  '| col | [[Deep Note\|cell]] |' >"$N/index.md"
printf 'See [[twin]] and [[b/twin]] and [[Index]].\n' >"$N/a/page.md"
cp -R "${N:?}" "${T:?}/orig"

t "convert: a folder is required" 2 "usage:" sh "$cv"
t "convert: a missing folder is a usage error" 2 "usage:" sh "$cv" "$T/none"
t "convert: dry run reports what would change" 0 "would turn" sh "$cv" --dry-run "$N"
present "convert: dry run names the file" "would change index.md"
t "convert: dry run writes nothing" 0 - diff -r "$T/orig" "$N"

t "convert: the run lists the link with no note" 0 "index.md:3: [[ghost|the ghost]] has no note" sh "$cv" "$N"
present "convert: and the parenthesis name" "the name holds a character that cannot be written in a link"
t "convert: a plain link" 0 "[Deep Note](sub%20dir/Deep%20Note.md)" cat "$N/index.md"
present "convert: a path, an alias and an anchor" "[the text](sub%20dir/Deep%20Note.md#some-heading)"
present "convert: a picture embed" "![pic.png](img/pic.png)"
present "convert: an unresolved link is its alias" "missing the ghost."
present "convert: a same-page link" "[Top Part](#top-part)"
present "convert: a name in other case" "[deep note](sub%20dir/Deep%20Note.md)"
present "convert: a parenthesis name is plain text" "parenthesis Plan (old)."
present "convert: a character class stays" "A class [[:alpha:]] and"
present "convert: inline code stays" '`[[inline]]`'
present "convert: fenced code stays" "[[fenced]]"
present "convert: a table cell with an escaped bar" "| col | [cell](sub%20dir/Deep%20Note.md) |"
t "convert: from a subfolder the nearest twin wins" 0 "[twin](twin.md)" cat "$N/a/page.md"
present "convert: a path names one twin" "[twin](../b/twin.md)"
present "convert: the way up from a subfolder" "[Index](../index.md)"
t "convert: the second run changes nothing" 0 "turned 0 links" sh "$cv" "$N"
t "convert: no temporary file is left" 0 - sh -c 'test -z "$(find "$1" -name "*.convert-links.tmp")"' x "$N"
t "convert: no wiki-style link is left, outside code" 0 "0 hits" sh "$ck" --notes "$N"

W=$T/two
mkdir -p "$W/f" "$W/g"
printf 'x\n' >"$W/f/same.md"
printf 'x\n' >"$W/g/same.md"
printf '[[same]]\n' >"$W/top.md"
t "convert: a name two notes hold equally near is not guessed" 0 "names more than one note" sh "$cv" "$W"
t "convert: and it becomes plain text" 0 "same" cat "$W/top.md"
absent "convert: and it is not a link" "]("

# edge cases: no trailing newline, CRLF, a double-backtick span, a name with # or %, an awk that fails
E=$T/edge
mkdir -p "$E"
printf 'x\n' >"$E/target.md"
printf 'x\n' >"$E/odd#name.md"
printf 'x\n' >"$E/100% done.md"
printf 'no newline [[target]]' >"$E/nonl.md"
printf 'crlf [[target]]\r\nsecond line\r\n' >"$E/crlf.md"
printf '%s\n' 'a ``code [[target]] with ` inside`` then [[target]] and ``[[target]]`` end' >"$E/ticks.md"
mkdir -p "$T/names"; cp "$E/100% done.md" "$E/odd#name.md" "${T:?}/names/"
printf 'hash [[odd#name]] pct [[100%% done]]\n' >"$T/names/names.md"
rm "${E:?}/100% done.md" "${E:?}/odd#name.md"
t "convert: edge cases run" 0 "turned" sh "$cv" "$E"
t "convert: a file with no trailing newline keeps none" 0 "no newline [target](target.md)" cat "$E/nonl.md"
t "convert: and its last byte is not a line break" 0 - sh -c 'test -n "$(tail -c1 "$1")"' x "$E/nonl.md"
t "convert: CRLF line ends stay" 0 "crlf [target](target.md)" cat "$E/crlf.md"
t "convert: the CR is still there" 0 - grep -q "$(printf "\r")" "$E/crlf.md"
t "convert: a double-backtick span with a backtick inside stays" 0 "``code [[target]] with \` inside``" cat "$E/ticks.md"
present "convert: a link after the span is converted" "then [target](target.md) and"
present "convert: a second double-backtick span stays" '``[[target]]``'
t "convert: a % in a name is plain text and listed" 0 "names.md:1: [[100% done]] the name holds a character that cannot be written in a link" sh "$cv" --dry-run "$T/names"
present "convert: a # starts an anchor, so a note named so is not found" "names.md:1: [[odd#name]] has no note"
t "convert: both are left as plain text" 0 "hash odd > name pct 100% done" sh -c 'sh "$1" "$2" >/dev/null; cat "$2/names.md"' x "$cv" "$T/names"

# an awk that fails halfway: nothing is written and the exit is not 0
B=$T/broken
mkdir -p "$B/tools" "$B/notes"
cp -R "${tools:?}"/. "${B:?}/tools/" && rm -rf "${B:?}/tools/tests"
sed 's/^END {.*$/END { exit 3 }/' "$tools/convert-links.awk" >"$B/tools/convert-links.awk"
printf 'x\n' >"$B/notes/a.md"; printf 'see [[a]]\n' >"$B/notes/b.md"
cp -R "${B:?}/notes" "${B:?}/orig"
t "convert: an awk that fails stops the tool with an exit that is not 0" 1 "convert-links.sh:" sh "$B/tools/convert-links.sh" "$B/notes"
t "convert: and no note was written" 0 - diff -r "$B/orig" "$B/notes"
t "convert: no temporary file is left in the notes folder" 0 - sh -c 'test -z "$(find "$1" -name "*.tmp")"' x "$B/notes"
sed 's/^END {.*$/END { printf "N\\t0\\t0\\t0\\n"; exit 3 }/' "$tools/convert-links.awk" >"$B/tools/convert-links.awk"
t "convert: an awk that fails after its total line is refused too" 1 "awk failed" sh "$B/tools/convert-links.sh" "$B/notes"
sed 's/^END {.*$/END { }/' "$tools/convert-links.awk" >"$B/tools/convert-links.awk"
t "convert: an awk that ends without its total line is also refused" 1 "convert-links.sh:" sh "$B/tools/convert-links.sh" "$B/notes"
t "convert: and again no note was written" 0 - diff -r "$B/orig" "$B/notes"

# check-kit: the wiki-style link rule
mkdir -p "$T/ck"
printf '# n\n\nA class [[:alpha:]] and [^[:digit:]] and [[.a.]] and [[=e=]] here.\n' >"$T/ck/index.md"
t "check-kit --notes: a shell character class is not a wikilink" 0 "0 hits" sh "$ck" --notes "$T/ck"
printf '# n\n\nA class [[:alpha:]] and [[real note]] here.\n' >"$T/ck/index.md"
t "check-kit --notes: a wikilink beside a character class is found" 1 "index.md:3: a [[wikilink]]" sh "$ck" --notes "$T/ck"

# check-kit --bundles: a bundle whose head no remote holds
B=$T/work; mkdir -p "$B"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 KIT_ORG="$T/no-org"
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
git init -q --bare -b main "$T/remote.git"; git init -q -b main "$B/app"
git -C "$B/app" remote add origin "$T/remote.git"
git -C "$B/app" commit -q --allow-empty -m one; git -C "$B/app" push -q origin main
git -C "$B/app" bundle create -q "$B/pushed one.bundle" main 2>/dev/null
printf 'a script\n' >"$B/site.bundle"
t "check-kit --bundles: a bundle whose head is on the remote passes, another kind of file is not read" 0 "1 git bundles, 1 checkouts: 0 hits" sh "$ck" --bundles "$B"
git -C "$B/app" checkout -q -b feat/x; git -C "$B/app" commit -q --allow-empty -m two
git -C "$B/app" bundle create -q "$B/only.bundle" feat/x 2>/dev/null
t "check-kit --bundles: a head that no remote holds is a hit" 1 "only.bundle: refs/heads/feat/x (" sh "$ck" --bundles "$B"
present "check-kit --bundles: it says so" "is on no remote"
absent "check-kit --bundles: the pushed one is no hit" "pushed one.bundle"
git -C "$B/app" push -q "$T/remote.git" feat/x:refs/archive/x
t "check-kit --bundles: a head under another ref of the remote passes" 0 "2 git bundles, 1 checkouts: 0 hits" sh "$ck" --bundles "$B"
mkdir "$T/alone"; cp "$B/only.bundle" "${T:?}/alone/"
t "check-kit --bundles: a head no checkout knows is a hit" 1 "is in no checkout here" sh "$ck" --bundles "$T/alone"
printf '# v2 git bundle\nbroken\n' >"$T/alone/only.bundle"
t "check-kit --bundles: a bundle git cannot read is a hit" 1 "git cannot read this bundle" sh "$ck" --bundles "$T/alone"
t "check-kit --bundles: a folder is required" 2 "usage:" sh "$ck" --bundles

echo "links: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
