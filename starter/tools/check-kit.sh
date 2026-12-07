#!/bin/sh
# check-kit.sh: checks the kit itself. It fails when
#   - a file named ORGANIZATION.md is tracked or staged by git (the real organization file never ships), or
#     the name ORGANIZATION.md is not ignored;
#   - a tool or a template holds a value that belongs in ORGANIZATION.md: an email address, a GitHub address
#     of the form github.com/<owner>/<name>, a home folder path, or any value of the organization file
#     (names, author, repositories, private words);
#   - a markdown file holds a [[wikilink]] or a relative link that points to no file.
# Usage: sh check-kit.sh [<folder> ...]    (default: the tools folder, the *.example.md files and the notes beside it;
#   the markdown links of everything in starter/ and of the docs folder next to it)
# Which organization file is read: lib.sh says. Without a real one, the example file is used, so the check
# also runs in CI, where no real file exists. The test files in tests/ and the example organization file are
# not scanned: they hold made-up sample values on purpose.
# Each hit is printed as "<file>:<line>: <rule>", never with the matched text. Reads only.
# Needs: git, grep, awk. Exit: 0 clean, 1 a hit, 2 usage error.
# shellcheck disable=SC2013  # the loops read line numbers, which hold no spaces
set -eu
. "$(dirname "$0")/lib.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-check.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
if [ $# -gt 0 ]; then scan=$*; else scan="$kit_dir $kit_dir/../AGENTS.example.md $kit_dir/../CLAUDE.example.md $kit_dir/../notes"; fi
hits=0
hit() { echo "$1: $2"; hits=$((hits + 1)); }

top=$(cd "$kit_dir" && git rev-parse --show-toplevel 2>/dev/null || true)
if [ -n "$top" ]; then
  for p in $(cd "$top" && git ls-files --cached | grep -E '(^|/)ORGANIZATION\.md$' || true); do
    hit "$p" "the real organization file is tracked or staged: git rm --cached it"
  done
  probe=$top/.kit-probe/ORGANIZATION.md
  git -C "$top" check-ignore -q "$probe" 2>/dev/null || hit "$top" "the name ORGANIZATION.md is not in .gitignore"
fi

f=$(org_file)
[ -f "$f" ] || f="$kit_dir/../ORGANIZATION.example.md"
org_all >"$T/vals" 2>/dev/null || true
[ -f "$(org_file)" ] || awk -f "$kit_dir/org.awk" "$f" >"$T/vals"
# Values worth hunting: names, author, contact, repositories, private words. Not paths, numbers or patterns.
awk -F'\t' '$1 ~ /^(org\.(name|short_name|author|security_contact)|products\.[^.]+\.repo|private\.word\..*)$/ && length($2) >= 4 { print $1 "\t" $2 }' "$T/vals" >"$T/hunt"

files=$(for d in $scan; do [ -e "$d" ] || continue; if [ -d "$d" ]; then find "$d" -type f ! -path '*/tests/*' ! -name 'ORGANIZATION.example.md'; else echo "$d"; fi; done)
for p in $files; do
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
done

# Notes are plain files: standard relative markdown links only. A [[wikilink]] fails, and so does a relative link
# that points to no file. Fenced code and inline code are skipped; web links, mailto links and links to an anchor of
# the same page are not followed.
if [ $# -gt 0 ]; then mdroots=$*; else
  mdroots="$kit_dir/.."; [ -z "$top" ] || [ ! -d "$top/docs" ] || mdroots="$mdroots $top/docs"
fi
nmd=0
for r in $mdroots; do
  [ -e "$r" ] || continue
  for p in $(find "$r" -type f -name '*.md' | sort); do
    nmd=$((nmd + 1))
    name=$p; [ -z "$top" ] || name=$(cd "$(dirname "$p")" && pwd)/$(basename "$p"); [ -z "$top" ] || name=${name#"$top"/}
    dir=$(dirname "$p")
    awk -v F="$name" '
      /^[ \t]*(```|~~~)/ { fence = !fence; next }
      fence { next }
      { line = $0; gsub(/`[^`]*`/, "", line)
        if (line ~ /\[\[[^]]+\]\]/) print "W\t" NR "\t"
        t = line
        while (match(t, /\]\([^)]*\)/)) { print "L\t" NR "\t" substr(t, RSTART + 2, RLENGTH - 3); t = substr(t, RSTART + RLENGTH) } }' "$p" >"$T/links"
    while IFS="$(printf '\t')" read -r kind n target; do
      if [ "$kind" = W ]; then hit "$name:$n" "a [[wikilink]]: use a relative markdown link"; continue; fi
      target=${target%% *}; target=${target#<}; target=${target%>}
      case $target in ''|http://*|https://*|mailto:*|'#'*|*://*) continue ;; /*) hit "$name:$n" "the link $target is absolute: use a relative link"; continue ;; esac
      path=${target%%#*}; path=${path%%\?*}
      [ -n "$path" ] || continue
      path=$(printf '%s' "$path" | sed 's/%20/ /g')
      [ -e "$dir/$path" ] || hit "$name:$n" "the link $target points to no file"
    done <"$T/links"
  done
done

echo "check-kit: $(printf '%s\n' "$files" | sed '/^$/d' | wc -l | tr -d ' ') files and $nmd markdown files, organization values from $f: $hits hits" >&2
[ "$hits" = 0 ]
