#!/bin/sh
# convert-links.sh: turns wiki-style links and embeds in a notes folder into relative Markdown links.
# Usage: sh convert-links.sh [--dry-run] <notes folder>
#   [[note]]  [[note|text]]  [[folder/note#heading|text]]  ![[picture.png]]  [[#heading]]
#   become [note](note.md), [text](folder/note.md#heading), ![picture.png](picture.png), [heading](#heading).
# A note is found by its path from the notes folder, by its path from the folder of the file that names it, or by
# its file name (with or without .md, in any case); a name held by more than one note resolves to the nearest one,
# and to none when two are as near. The path in the link is relative to the file and holds %20 for a space.
# A link whose note does not exist (or is ambiguous, or has a parenthesis in its name) becomes its plain text and is
# listed as "<file>:<line>: [[..]] has no note", so you can write the note or leave the text.
# Skipped: fenced code, inline code, and a character class such as [[:alpha:]]. Relative links are not touched.
# --dry-run writes nothing and prints what would change. Only Markdown files that change are written (in place),
# so keep the folder in git and read the diff. Run it again and it changes nothing.
# Reads and writes only inside the folder given. Needs: awk, find, sort. Exit: 0 done, 2 usage error.
set -u
. "$(dirname "$0")/lib.sh"

if [ "${1:-}" = --dry-run ]; then dry=1; shift; fi
[ $# -eq 1 ] && [ -d "$1" ] || { echo "usage: sh convert-links.sh [--dry-run] <notes folder>" >&2; exit 2; }
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-links.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
cd "$1" || exit 2
find . -type f ! -path './.git/*' ! -name '*.convert-links.tmp' | sed 's#^\./##' | LC_ALL=C sort >"$T/all"
grep -E '\.md$' "$T/all" >"$T/md" || true
[ -s "$T/md" ] || { say "no Markdown file in $1"; exit 0; }
awk -v dry="$dry" -f "$kit_dir/convert-links.awk" "$T/all" "$T/md" >"$T/out"
grep '^U' "$T/out" | cut -f2- | sed 's/\t/: /' >"$T/unlinked" || true
while IFS="$(printf '\t')" read -r k f; do
  [ "$k" = C ] || continue
  if [ "$dry" = 1 ]; then echo "dry-run: would change $f"
  else cat "$f.convert-links.tmp" >"$f" && rm -f "$f.convert-links.tmp"; fi
done <"$T/out"
cat "$T/unlinked"
n=$(grep '^N' "$T/out"); links=$(printf '%s' "$n" | cut -f2); plain=$(printf '%s' "$n" | cut -f3); files=$(printf '%s' "$n" | cut -f4)
if [ "$dry" = 1 ]; then v="would turn"; else v="turned"; fi
say "$v $links links into relative links and $plain into plain text, in $files files"
