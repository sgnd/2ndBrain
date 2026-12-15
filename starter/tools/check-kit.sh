#!/bin/sh
# check-kit.sh: checks the kit itself, or a person's own notes. It has two modes.
#
# Kit mode (the default): fails when
#   - a file named ORGANIZATION.md is tracked or staged by git (the real organization file never ships), or
#     the name ORGANIZATION.md is not ignored;
#   - a tool or a template holds a value that belongs in ORGANIZATION.md: an email address, a GitHub address
#     of the form github.com/<owner>/<name>, a home folder path, or any value of the organization file
#     (names, author, repositories, private words);
#   - a markdown file holds a [[wikilink]] or a relative link that points to no file or leaves the repository.
#   Usage: sh check-kit.sh [<folder or file> ...]    (default: the tools folder, the *.example.md files and the
#   notes beside it; the links of everything in starter/ and of the docs folder next to it)
#   Which organization file is read: lib.sh says. Without a real one, the example file is used, so the check
#   also runs in CI, where no real file exists. The test files in tests/ and the example organization file are
#   not scanned: they hold made-up sample values on purpose.
#
# Notes mode: for a person's own notes, which name their own repository and words on purpose. Only the links
# are checked, and a link must stay inside the folder given.
#   Usage: sh check-kit.sh --notes <folder> [<folder> ...]
#
# A shell character class such as [[:alpha:]] outside a code span is not a wikilink.
# Links: standard relative markdown links, inline ([text](path)) and reference style ([name]: path). Fenced code
# and inline code are skipped; web links, mailto links and links to an anchor of the same page are not followed.
# A link must point to a file or folder that exists and lies inside the repository (kit mode) or the folder
# given (notes mode); the check only tests that the target exists, it never reads it.
# File and folder names may hold spaces; a name with a line break is not supported.
# Each hit is printed as "<file>:<line>: <rule>", never with the matched text. Reads only.
# Needs: git, grep, awk, sed. Exit: 0 clean, 1 a hit, 2 usage error.
# shellcheck disable=SC2013  # the loops read line numbers, which hold no spaces
set -eu
. "$(dirname "$0")/lib.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-check.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
notes_mode=0; f=
if [ "${1:-}" = --notes ]; then
  notes_mode=1; shift
  [ $# -gt 0 ] || { echo "usage: sh check-kit.sh --notes <folder> [<folder> ...]" >&2; exit 2; }
fi
# The folders and files to scan, one per line (names may hold spaces).
: >"$T/scan"
if [ $# -gt 0 ]; then for d in "$@"; do printf '%s\n' "$d" >>"$T/scan"; done
else printf '%s\n' "$kit_dir" "$kit_dir/../AGENTS.example.md" "$kit_dir/../CLAUDE.example.md" "$kit_dir/../notes" >"$T/scan"; fi
hits=0
hit() { echo "$1: $2"; hits=$((hits + 1)); }
top=$(cd "$kit_dir" && git rev-parse --show-toplevel 2>/dev/null || true)
[ -z "$top" ] || top=$(cd "$top" && pwd -P)
nfiles=0; nmd=0

if [ "$notes_mode" = 0 ]; then
  if [ -n "$top" ]; then
    (cd "$top" && git ls-files --cached | grep -E '(^|/)ORGANIZATION\.md$' || true) >"$T/tracked"
    while IFS= read -r p; do
      [ -z "$p" ] || hit "$p" "the real organization file is tracked or staged: git rm --cached it"
    done <"$T/tracked"
    probe=$top/.kit-probe/ORGANIZATION.md
    git -C "$top" check-ignore -q "$probe" 2>/dev/null || hit "$top" "the name ORGANIZATION.md is not in .gitignore"
  fi

  f=$(org_file)
  [ -f "$f" ] || f="$kit_dir/../ORGANIZATION.example.md"
  org_all >"$T/vals" 2>/dev/null || true
  [ -f "$(org_file)" ] || awk -f "$kit_dir/org.awk" "$f" >"$T/vals"
  # Values worth hunting: names, author, contact, repositories, private words. Not paths, numbers or patterns.
  awk -F'\t' '$1 ~ /^(org\.(name|short_name|author|security_contact)|products\.[^.]+\.repo|private\.word\..*)$/ && length($2) >= 4 { print $1 "\t" $2 }' "$T/vals" >"$T/hunt"

  : >"$T/files"
  while IFS= read -r d; do
    [ -e "$d" ] || continue
    if [ -d "$d" ]; then find "$d" -type f ! -path '*/tests/*' ! -name 'ORGANIZATION.example.md' >>"$T/files"; else printf '%s\n' "$d" >>"$T/files"; fi
  done <"$T/scan"
  nfiles=$(wc -l <"$T/files" | tr -d ' ')
  while IFS= read -r p; do
    grep -qI . "$p" 2>/dev/null || continue
    name=${p#"$kit_dir"/}
    # Constants that are not data about you.
    sed -E 's/GitHub <noreply@github\.com>//g; s/git@github\.com//g' "$p" >"$T/text"
    for pat in 'email|[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z][A-Za-z]+' \
               'GitHub address|github\.com[:/][A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+' \
               'home path|/(Users|home)/[A-Za-z0-9._-]+/'; do
      rule=${pat%%|*}; rx=${pat#*|}
      for n in $(grep -nE "$rx" "$T/text" | grep -vE '@(example\.(com|org|net)|[A-Za-z0-9.-]+\.example)\b' | cut -d: -f1 | sort -un); do hit "$name:$n" "a $rule in a tool or template: it belongs in ORGANIZATION.md"; done
    done
    while IFS="$(printf '\t')" read -r k v; do
      case $k in
        private.word.*) for n in $(grep -nE -e "$v" "$T/text" | cut -d: -f1 | sort -un); do hit "$name:$n" "the value of $k is hardcoded"; done ;;
        *) for n in $(grep -nF -e "$v" "$T/text" | cut -d: -f1 | sort -un); do hit "$name:$n" "the value of $k is hardcoded"; done ;;
      esac
    done <"$T/hunt"
  done <"$T/files"
fi

# Notes are plain files: standard relative markdown links only.
# check_links <root>: reads the markdown files listed in $T/mdlist; a link must resolve inside <root>.
check_links() {
  root=$(cd "$1" && pwd -P)
  while IFS= read -r p; do
    nmd=$((nmd + 1))
    dir=$(dirname "$p")
    name=$p; [ -z "$top" ] || { name=$(cd "$dir" && pwd -P)/$(basename "$p"); name=${name#"$top"/}; }
    awk '
      /^[ \t]*(```|~~~)/ { fence = !fence; next }
      fence { next }
      { line = $0; gsub(/`[^`]*`/, "", line)
        w = line; gsub(/\[\[(:[A-Za-z]+:|\.[A-Za-z]+\.|=[A-Za-z]+=)\]\]/, "", w)
        if (w ~ /\[\[[^]]+\]\]/) print "W\t" NR "\t"
        t = line
        while (match(t, /\]\([^)]*\)/)) { print "L\t" NR "\t" substr(t, RSTART + 2, RLENGTH - 3); t = substr(t, RSTART + RLENGTH) }
        if (match(line, /^ ? ? ?\[[^]]+\]:[ \t]*[^ \t]+/)) { r = substr(line, RSTART, RLENGTH); sub(/^[^:]*:[ \t]*/, "", r); print "L\t" NR "\t" r } }' "$p" >"$T/links"
    while IFS="$(printf '\t')" read -r kind n target; do
      if [ "$kind" = W ]; then hit "$name:$n" "a [[wikilink]]: use a relative markdown link"; continue; fi
      target=${target%% *}; target=${target#<}; target=${target%>}
      case $target in ''|http://*|https://*|mailto:*|'#'*|*://*) continue ;; /*) hit "$name:$n" "the link $target is absolute: use a relative link"; continue ;; esac
      path=${target%%#*}; path=${path%%\?*}
      [ -n "$path" ] || continue
      path=$(printf '%s' "$path" | sed 's/%20/ /g')
      if [ ! -e "$dir/$path" ]; then hit "$name:$n" "the link $target points to no file"; continue; fi
      if [ -d "$dir/$path" ]; then real=$(cd "$dir/$path" && pwd -P); else real=$(cd "$(dirname "$dir/$path")" && pwd -P)/$(basename "$path"); fi
      case $real/ in "$root"/*) ;; *) hit "$name:$n" "the link $target leaves the $2" ;; esac
    done <"$T/links"
  done <"$T/mdlist"
}
if [ "$notes_mode" = 1 ]; then
  while IFS= read -r r; do
    [ -d "$r" ] || { hit "$r" "no such folder"; continue; }
    find "$r" -type f -name '*.md' | sort >"$T/mdlist"
    check_links "$r" "notes folder"
  done <"$T/scan"
else
  # kit mode: the links of everything in starter/ and docs/, or of the folders named
  : >"$T/linkroots"
  if [ $# -eq 0 ]; then
    printf '%s\n' "$kit_dir/.." >"$T/linkroots"
    [ -z "$top" ] || [ ! -d "$top/docs" ] || printf '%s\n' "$top/docs" >>"$T/linkroots"
  else cp "$T/scan" "$T/linkroots"; fi
  while IFS= read -r r; do
    [ -d "$r" ] || continue
    find "$r" -type f -name '*.md' | sort >"$T/mdlist"
    check_links "${top:-$r}" "repository"
  done <"$T/linkroots"
fi

echo "check-kit: $nfiles files and $nmd markdown files${f:+, organization values from $f}: $hits hits" >&2
[ "$hits" = 0 ]
