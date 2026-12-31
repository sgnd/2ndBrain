#!/bin/sh
# check-kit.sh: checks the kit itself, or a person's own notes. It has four modes.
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
# Layout mode: for a whole workspace, to see whether it has the shape of starter/workspace (the folders and files
# of docs/layout-owners-products.md). Only names are read, never the text of a note. It reports a missing required
# file or folder, a notes folder that holds notes and has no index.md, a kind that a product may not hold, a folder
# at a place the layout does not know, a loose file where only index.md may sit, and a name with a capital, a blank
# or an underscore (the trash is not checked), and a symbolic link, which is never followed. It does not look at a
# loose file at the top, in notes/, in work/ or in work/machine/. Folders inside work/ below the product level are checkouts and are
# never entered; hidden folders are skipped. A workspace may add folders of its own: one line per folder in the file
# .layout-extra at its top, "<folder>: <reason>", and the folder and what is under it are no hit. It runs in seconds.
#   Usage: sh check-kit.sh --layout <workspace folder>
#
# Bundle mode: for a folder of checkouts. A git bundle file (*.bundle) can hold the only copy of a branch. For each one
# below the folder it reports every head that no remote is known to hold: no remote-tracking branch of a checkout below
# the folder contains it (as last fetched), and no ref of origin or of the private archive repository (archive.repo)
# is that commit (git ls-remote, asked only for a head the first test leaves open and a checkout knows). A file that git cannot read as a
# bundle is a hit too; one that is no git bundle is not read. Push such a head (archive-push.sh) or remove the bundle.
#   Usage: sh check-kit.sh --bundles <folder>
#
# A shell character class such as [[:alpha:]] outside a code span is not a wikilink.
# Links: standard relative markdown links, inline ([text](path)) and reference style ([name]: path). Fenced code
# and inline code are skipped; web links, mailto links and links to an anchor of the same page are not followed.
# A link must point to a file or folder that exists and lies inside the repository (kit mode) or the folder
# given (notes mode); the check only tests that the target exists, it never reads it.
# File and folder names may hold spaces; a name with a line break is not supported.
# Each hit is printed as "<file>:<line>: <rule>", never with the matched text. Reads only.
# Needs: git, grep, awk, sed. Exit: 0 clean, 1 a hit, 2 usage error, 75 (full run, no arguments) another test
# run holds the lock of tests/one-run.sh.
# shellcheck disable=SC2013  # the loops read line numbers, which hold no spaces
set -eu
. "$(dirname "$0")/lib.sh"
# The full run takes the lock of one test run at a time. A check of named folders is light and other tools call it.
one_run_end() { :; }   # also for a copy of the tools without tests/
# shellcheck source=tests/one-run.sh
[ $# -gt 0 ] || [ ! -f "$kit_dir/tests/one-run.sh" ] || . "$kit_dir/tests/one-run.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-check.XXXXXX"); trap 'rm -rf "$T"; one_run_end' EXIT; trap 'exit 130' INT TERM
notes_mode=0; layout_mode=0; bundle_mode=0; f=
if [ "${1:-}" = --layout ]; then
  layout_mode=1; shift
  [ $# -eq 1 ] || { echo "usage: sh check-kit.sh --layout <workspace folder>" >&2; exit 2; }
elif [ "${1:-}" = --bundles ]; then
  bundle_mode=1; shift
  [ $# -eq 1 ] || { echo "usage: sh check-kit.sh --bundles <folder>" >&2; exit 2; }
elif [ "${1:-}" = --notes ]; then
  notes_mode=1; shift
  [ $# -gt 0 ] || { echo "usage: sh check-kit.sh --notes <folder> [<folder> ...]" >&2; exit 2; }
fi
# The folders and files to scan, one per line (names may hold spaces).
: >"$T/scan"
if [ $# -gt 0 ]; then for d in "$@"; do printf '%s\n' "$d" >>"$T/scan"; done
else printf '%s\n' "$kit_dir" "$kit_dir/../AGENTS.example.md" "$kit_dir/../CLAUDE.example.md" "$kit_dir/../notes" "$kit_dir/../workspace" >"$T/scan"; fi
hits=0
hit() { echo "$1: $2"; hits=$((hits + 1)); }

# Bundle mode: $T/gits holds the git folder of each checkout, once for all its worktrees.
# on_origin <git folder> <sha>: a ref of origin, or of the archive repository at the same host, is that commit.
on_origin() {
  _o=$(git --git-dir="$1" remote get-url origin 2>/dev/null) || return 1
  [ -z "$A" ] || _o="$_o
$(printf '%s\n' "$_o" | sed -E "s#\\.git\$##; s#(github\\.com[:/]).*#\\1${A}.git#")"
  printf '%s\n' "$_o" | while IFS= read -r _u; do GIT_TERMINAL_PROMPT=0 git ls-remote "$_u" 2>/dev/null </dev/null || :; done >"$T/refs"
  grep -q "^$2" "$T/refs"
}
if [ "$bundle_mode" = 1 ]; then
  [ -d "$1" ] || { hit "$1" "no such folder"; exit 1; }
  A=$(org archive.repo "" 2>/dev/null) || A=
  find "$1" -name node_modules -prune -o -name .git -prune -print | while IFS= read -r g; do
    (cd "${g%/.git}" && git_here rev-parse --path-format=absolute --git-common-dir) 2>/dev/null || :
  done | sort -u >"$T/gits"
  find "$1" \( -name node_modules -o -name .git \) -prune -o -type f -name '*.bundle' -print | sort >"$T/bundles"
  n=0
  while IFS= read -r p; do
    case $(head -c 4 "$p" | tr -d '\0') in '# v2'|'# v3') ;; *) continue ;; esac
    n=$((n + 1))
    git bundle list-heads "$p" >"$T/heads" 2>/dev/null </dev/null || { hit "$p" "git cannot read this bundle"; continue; }
    while read -r s ref; do
      held=; known=
      while IFS= read -r g; do
        c=$(git --git-dir="$g" rev-parse -q --verify "$s^{commit}" 2>/dev/null) || continue
        known="$known$g
"
        [ -z "$(git --git-dir="$g" for-each-ref --count=1 --contains "$c" refs/remotes)" ] || { held=1; break; }
      done <"$T/gits"
      if [ -z "$held" ]; then
        printf '%s' "$known" >"$T/known"
        while IFS= read -r g; do if on_origin "$g" "$s"; then held=1; break; fi; done <"$T/known"
      fi
      if [ -n "$held" ]; then continue; fi
      if [ -n "$known" ]; then hit "$p" "$ref ($(printf %.12s "$s")) is on no remote: push it (archive-push.sh), or remove the bundle"
      else hit "$p" "$ref ($(printf %.12s "$s")) is in no checkout here: fetch the bundle into a clone of its repository, then push it (archive-push.sh)"; fi
    done <"$T/heads"
  done <"$T/bundles"
  echo "check-kit: $n git bundles, $(grep -c . "$T/gits" || true) checkouts: $hits hits" >&2
  [ "$hits" = 0 ]; exit
fi

# Layout mode: the shape of a workspace. The listing is "<type><TAB><path>" lines; layout.awk holds the rules.
if [ "$layout_mode" = 1 ]; then
  [ -d "$1" ] || { hit "$1" "no such folder"; echo "check-kit: layout of $1: $hits hits" >&2; exit 1; }
  ws=$(cd "$1" && pwd -P)
  for p in AGENTS.md README.md notes/index.md notes/trash/index.md work/machine/global-rules.md work/machine/memory/MEMORY.md; do
    [ -f "$ws/$p" ] || hit "$p" "required file missing"
  done
  for p in notes/minutes notes/inbox notes/ideas notes/trash work/inbox work/tools work/machine/rules work/machine/memory work/machine/skills; do
    [ -d "$ws/$p" ] || hit "$p" "required folder missing"
  done
  : >"$T/list"; n=0; nextra=0
  if [ -f "$ws/.layout-extra" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      n=$((n + 1))
      case $line in ''|'#'*) continue ;; esac
      path=$(printf '%s' "${line%%:*}" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s#/*$##; s#^\./##')
      reason=; case $line in *:*) reason=$(printf '%s' "${line#*:}" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//') ;; esac
      if [ -z "$path" ] || [ -z "$reason" ]; then hit ".layout-extra:$n" "no reason: write <folder>: <why this workspace has it>"; continue; fi
      case $path in notes|work|.|..|/*|../*|*/../*|*/..) hit ".layout-extra:$n" "$path cannot be exempt: name a folder inside it"; continue ;; esac
      [ -e "$ws/$path" ] || { hit ".layout-extra:$n" "$path does not exist: remove the line"; continue; }
      nextra=$((nextra + 1))
      printf 'x\t%s\n' "$path" >>"$T/list"
    done <"$ws/.layout-extra"
  fi
  (
    cd "$ws" || exit 1
    find . -mindepth 1 -maxdepth 1 ! -name '.*' -type d | awk '{ sub(/^\.\//, ""); print "d\t" $0 }'
    find . -mindepth 1 -maxdepth 1 ! -name '.*' -type l | awk '{ sub(/^\.\//, ""); print "l\t" $0 }'
    [ ! -d notes ] || { find notes \( -name '.*' -o -path 'notes/trash/?*' \) -prune -o -type d -print | awk '{ print "d\t" $0 }'
                        find notes \( -name '.*' -o -path 'notes/trash/?*' \) -prune -o -type f -print | awk '{ print "f\t" $0 }'
                        find notes \( -name '.*' -o -path 'notes/trash/?*' \) -prune -o -type l -print | awk '{ print "l\t" $0 }'; }
    [ ! -d work ] || { find work \( -name '.*' -o -path 'work/*/*/*/*' \) -prune -o -type d -print | awk '{ print "d\t" $0 }'
                       find work \( -name '.*' -o -path 'work/*/*/*/*' \) -prune -o -type f -print | awk '{ print "f\t" $0 }'
                       find work \( -name '.*' -o -path 'work/*/*/*/*' \) -prune -o -type l -print | awk '{ print "l\t" $0 }'; }
  ) >>"$T/list"
  nfiles=$(wc -l <"$T/list" | tr -d ' ')
  awk -f "$kit_dir/layout.awk" "$T/list" >"$T/raw" || die "the layout rules cannot run ($kit_dir/layout.awk): nothing was checked"
  sort "$T/raw" >"$T/hits"
  cat "$T/hits"
  hits=$((hits + $(wc -l <"$T/hits" | tr -d ' ')))
  echo "check-kit: layout of $ws: $nfiles folders and files read, $nextra exempt: $hits hits" >&2
  [ "$hits" = 0 ]; exit
fi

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
  awk -F'\t' '$1 ~ /^(org\.(name|short_name|author|security_contact)|products\.[^.]+\.repo|private\.(word|client|competitor)\..*)$/ && length($2) >= 4 { print $1 "\t" $2 }' "$T/vals" >"$T/hunt"

  # A private word that grep cannot read as a pattern would match nothing, so it is a hit.
  while IFS="$(printf '\t')" read -r k v; do
    case $k in private.word.*|private.client.*|private.competitor.*) g=0; grep -qE -e "$v" /dev/null 2>/dev/null || g=$?
      [ "$g" -lt 2 ] || hit "ORGANIZATION.md" "$k is not a valid regular expression" ;; esac
  done <"$T/hunt"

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
        private.word.*|private.client.*|private.competitor.*) for n in $(grep -nE -e "$v" "$T/text" | cut -d: -f1 | sort -un); do hit "$name:$n" "the value of $k is hardcoded"; done ;;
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
