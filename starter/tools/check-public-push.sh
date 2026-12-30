#!/bin/sh
# check-public-push.sh: the content check of the commits about to be pushed to a public repository. ship.sh runs it
# before its push when the repository is public; it reads every commit of the range, not only the last tree.
# Usage: sh check-public-push.sh <range>   (for example origin/main..HEAD; run it in a clean checkout of HEAD)
# It refuses, and names where, never the matched text:
#   - workspace path: text that names a folder of your own workspace, in a commit message, an added line or a file
#     path: a file under raw-archive/ (the bare folder name passes), org.notes_dir, the folder of each products.<name>.list (with notes/ or work/ in front, the
#     planned-work folder left off), and the extended regular expressions of the rows private.path.*;
#   - row ID: where ids_public says no, a row ID of any product in a commit message or an added line (id_lines);
#   - private text: check-private.sh on the commit messages and on the files the range adds or changes (private.word,
#     private.client and private.competitor rows, tokens, home paths, addresses);
#   - foreign file: a file the range adds or changes whose content (blob hash) or whose path is a file of a private
#     repository of the organization file (rows private.repo.*, owner/name each), at that repository's default branch.
#     Each private tree is read once per run, with gh. A tree that cannot be read, or that GitHub cuts short
#     (truncated), refuses: the check fails closed. Common files every repository has (README, LICENSE, CHANGELOG,
#     .gitignore, go.mod, package.json, index.md, anything under .github/, and the empty file) are not compared. A
#     match by path alone passes with KIT_FOREIGN_OK=<reason>, printed; a match by content never passes.
#     No private.repo row: said on standard error, and that one check is skipped.
# What it cannot see: other branches of the private repositories, a file that was changed before it was copied, and
# private facts that hold no word, path or ID it knows.
# Reads only. Needs: git, gh, awk, grep. Exit: 0 clean, 1 refused or a read failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
[ $# = 1 ] && [ "${1#-}" = "$1" ] || { echo "usage: sh check-public-push.sh <range>" >&2; exit 2; }
range=$1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-pushcheck.XXXXXX") || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
git rev-list "$range" >"$T/commits" || die "cannot read the commits of $range"
[ -s "$T/commits" ] || exit 0
hits=0
hit() { echo "$kit_name: $*" >&2; hits=$((hits + 1)); }

# The commits: their messages, the lines they add ("<path><tab><line>"), the blobs they add or change ("<sha><tab><path>").
git log --format=%B "$range" >"$T/msg"
git log -p --unified=0 --no-renames --no-color --no-ext-diff --format= "$range" |
  awk '/^\+\+\+ / { f = substr($0, 5); sub(/^b\//, "", f); next } /^\+/ && f != "" { print f "\t" substr($0, 2) }' >"$T/added"
git log --raw --no-renames --no-abbrev --format= "$range" |
  awk -F'\t' '/^:/ { split($1, m, " "); if (m[5] != "D" && m[2] != "160000") print m[4] "\t" $2 }' | sort -u >"$T/blobs"
cut -f2 "$T/added" >"$T/addtext"
cut -f2 "$T/blobs" | sort -u >"$T/paths"

# Workspace paths.
: >"$T/fixed"
nd=$(org org.notes_dir "")
# shellcheck disable=SC2088  # "~/" is matched as text on purpose: a value read from the file is not expanded
case $nd in "~/"*) nd="$HOME/${nd#"~/"}" ;; esac
[ -z "$nd" ] || printf '%s\n' "$nd" >>"$T/fixed"
org_all | awk -F'\t' '$1 ~ /^products\.[^.]+\.list$/ && $2 != "" && $2 !~ /^[\/~]/ { d = $2
  sub(/\/[^\/]*$/, "", d); sub(/\/planned-work$/, "", d); if (d != "" && d != $2) { print "notes/" d; print "work/" d } }' >>"$T/fixed"
# raw-archive/ with a name after it: a file kept there, or a line that names one. The bare folder name is the public
# layout of a workspace and passes.
echo 'raw-archive/[A-Za-z0-9_.-]' >"$T/pathre"
org_all | awk -F'\t' '$1 ~ /^private\.path\./ && $2 != "" { print $2 }' >>"$T/pathre"
# wpath <file> <what> <how> [<names>]: says each line of the file that names a workspace path, by its line number
# (how: line), by the line itself (self, a file path) or by the first field of that line of <names> (field).
wpath() {
  { grep -nF -f "$T/fixed" "$1" 2>/dev/null || true; [ ! -s "$T/pathre" ] || grep -nE -f "$T/pathre" "$1" 2>/dev/null || true; } |
    cut -d: -f1 | sort -un >"$T/wl"
  while IFS= read -r n; do
    hit "workspace path in $2 $(awk -F'\t' -v n="$n" -v how="$3" 'NR == n { print (how == "line" ? "line " n : (how == "self" ? $0 : $1)) }' "${4:-$1}")"
  done <"$T/wl"
}
wpath "$T/msg" "the commit messages," line
wpath "$T/addtext" "an added line of" field "$T/added"
wpath "$T/paths" "the file path" self

# Row IDs.
if ! ids_public; then
  l=$(id_lines "$T/msg") || exit 1
  [ -z "$l" ] || hit "row ID in a commit message (line $l of the messages): row IDs stay out of public text here"
  l=$(id_lines "$T/addtext") || exit 1
  for n in $(printf '%s' "$l" | tr ',' ' '); do hit "row ID in an added line of $(awk -F'\t' -v n="$n" 'NR == n { print $1 }' "$T/added")"; done
fi

# Private text: the messages, and the files the range adds or changes as they stand in HEAD.
: >"$T/files"
while IFS= read -r p; do [ ! -f "$p" ] || printf '%s\n' "$p" >>"$T/files"; done <"$T/paths"
set -- --commits "$range"
while IFS= read -r p; do set -- "$@" --file "$p"; done <"$T/files"
sh "$kit_dir/check-private.sh" --no-files "$@" >&2 || hit "private text: see the lines above"

# Foreign files.
common='(^|/)(README|LICENSE|LICENCE|COPYING|CHANGELOG|CONTRIBUTING|SECURITY|CODE_OF_CONDUCT|NOTICE|AUTHORS)(\.[A-Za-z]+)?$|(^|/)\.(gitignore|gitattributes|editorconfig|gitkeep|keep)$|(^|/)(go\.mod|go\.sum|package\.json|package-lock\.json|Makefile|Dockerfile|index\.md)$|^\.github/'
empty=e69de29bb2d1d6434b8b29ae775ad8c2e48c5391
own=$(origin_repo | tr '[:upper:]' '[:lower:]')
org_all | awk -F'\t' '$1 ~ /^private\.repo\./ && $2 != "" { print $2 }' >"$T/private"
if [ ! -s "$T/private" ]; then
  echo "$kit_name: no private.repo row in $(org_file): files are not compared with private repositories" >&2
else
  awk -F'\t' -v c="$common" -v e="$empty" '$1 != e && $2 !~ c' "$T/blobs" >"$T/mine"
  i=0
  while IFS= read -r pr; do
    i=$((i + 1))
    printf '%s\n' "$pr" | grep -qxE '[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+' || { hit "private.repo row \"$pr\" is not owner/name: refused"; continue; }
    [ "$(printf '%s' "$pr" | tr '[:upper:]' '[:lower:]')" != "$own" ] || continue
    if ! kit_gh api "repos/$pr/git/trees/HEAD?recursive=1" \
      -q '(.truncated | tostring), (.tree[] | select(.type == "blob") | "\(.sha)\t\(.path)")' >"$T/tree.$i" 2>"$T/err"; then
      hit "cannot read the files of the private repository $pr ($(head -1 "$T/err")): refused, the check fails closed"; continue
    fi
    [ "$(head -1 "$T/tree.$i")" = false ] || { hit "GitHub cut the file list of $pr short (or gave none): refused, the check fails closed"; continue; }
    awk -F'\t' -v r="$pr" -v ok="${KIT_FOREIGN_OK:-}" 'NR == FNR { if (FNR > 1) { h[$1] = 1; p[$2] = 1 }; next }
      $1 in h { print "C\t" $2 "\t" r; next } $2 in p { print (ok == "" ? "P" : "O") "\t" $2 "\t" r }' "$T/tree.$i" "$T/mine" >>"$T/foreign"
  done <"$T/private"
  if [ -s "$T/foreign" ]; then
    while IFS="$tab" read -r k p r; do
      case $k in
        C) hit "foreign file $p: its content is a file of the private repository $r" ;;
        P) hit "foreign file $p: a file of that path is in the private repository $r (KIT_FOREIGN_OK=<reason> passes a path that only looks alike)" ;;
        O) echo "$kit_name: path $p is also in $r: passed, KIT_FOREIGN_OK=$KIT_FOREIGN_OK" >&2 ;;
      esac
    done <"$T/foreign"
  fi
fi
[ "$hits" = 0 ] || die "$hits finding(s) in what would be pushed to a public repository: nothing pushed. Work that is not ready goes to the private archive: sh $kit_dir/archive-push.sh"
