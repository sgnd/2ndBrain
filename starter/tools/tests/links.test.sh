#!/bin/sh
# links.test.sh: convert-links.sh and the wiki-style link rule of check-kit.sh, on small notes folders built in a
# temporary folder. Nothing outside it is read or written.
# Usage: sh starter/tools/tests/links.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: awk, sed. Ends with "links: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample notes are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd)
tools=$(cd "${1:-$(dirname "$here")}" && pwd)
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-links-test.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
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
cp -R "$N" "$T/orig"

t "convert: a folder is required" 2 "usage:" sh "$cv"
t "convert: a missing folder is a usage error" 2 "usage:" sh "$cv" "$T/none"
t "convert: dry run reports what would change" 0 "would turn" sh "$cv" --dry-run "$N"
present "convert: dry run names the file" "would change index.md"
t "convert: dry run writes nothing" 0 - diff -r "$T/orig" "$N"

t "convert: the run lists the link with no note" 0 "index.md:3: [[ghost|the ghost]] has no note" sh "$cv" "$N"
present "convert: and the parenthesis name" "the name holds a parenthesis"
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

# check-kit: the wiki-style link rule
mkdir -p "$T/ck"
printf '# n\n\nA class [[:alpha:]] and [^[:digit:]] and [[.a.]] and [[=e=]] here.\n' >"$T/ck/index.md"
t "check-kit --notes: a shell character class is not a wikilink" 0 "0 hits" sh "$ck" --notes "$T/ck"
printf '# n\n\nA class [[:alpha:]] and [[real note]] here.\n' >"$T/ck/index.md"
t "check-kit --notes: a wikilink beside a character class is found" 1 "index.md:3: a [[wikilink]]" sh "$ck" --notes "$T/ck"

echo "links: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
