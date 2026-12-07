#!/bin/sh
# check-private.sh: the privacy gate. Fails when a file or a commit message holds private text.
# Usage: sh check-private.sh [--no-files] [--file <path> ...] [--commits <range>]
#   no option: every file git tracks or would track (not ignored) in the current repository
#   --file: these files too (a pull request text, a review, release notes); --commits: these commit messages
# Each hit is printed as "<where>:<line>: <rule>", never with the matched text, so a hit in a public CI log
# does not repeat the private word. Rules:
#   token              the shape of a common API token or a private key
#   home path          /Users/<name>/ or /home/<name>/, except placeholder names (you, user, runner, ...)
#   email              an address outside example domains and noreply addresses
#   private word #N    pattern N of the private word list
#   organization file  a file named ORGANIZATION.md is tracked or staged in a public repository
# The private word list never ships: it is read from the rows private.word.* of your ORGANIZATION.md (lib.sh
# says where that file is), or, when there is none, from ORGANIZATION.example.md beside the kit, plus any
# patterns in the environment variable PRIVATE_WORDS_TEXT (one per line, for a CI secret). Rows
# private.allow.* name text that is fine (for example your public repository's address); it is removed
# before every check. Patterns are extended regular expressions (grep -E), matched case-sensitively.
# The example organization file is not word-checked, because it holds the sample words.
# Reads only. Needs: git, grep, awk, sed. Exit: 0 clean, 1 private text found, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
files=1; extra=; commits=
while [ $# -gt 0 ]; do
  case $1 in
    --no-files) files=0; shift ;;
    --file) shift; while [ $# -gt 0 ] && [ "${1#--}" = "$1" ]; do extra="$extra
$1"; shift; done ;;
    --commits) commits=${2:?}; shift 2 ;;
    *) echo "usage: sh check-private.sh [--no-files] [--file <path> ...] [--commits <range>]" >&2; exit 2 ;;
  esac
done
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-private.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
mkdir "$T/m"
example="$kit_dir/../ORGANIZATION.example.md"

# The word and allow lists.
real=$(org_file)
if [ -f "$real" ]; then src=$real; source_kind="organization file"; else src=$example; source_kind="example file (no ORGANIZATION.md found)"; fi
awk -f "$kit_dir/org.awk" "$src" | awk -F'\t' '$1 ~ /^private\.word\./ && $2 != "" { print $2 }' >"$T/words"
if [ -n "${PRIVATE_WORDS_TEXT:-}" ]; then printf '%s\n' "$PRIVATE_WORDS_TEXT" | sed '/^#/d; /^[[:space:]]*$/d' >>"$T/words"; source_kind="$source_kind and PRIVATE_WORDS_TEXT"; fi
awk -f "$kit_dir/org.awk" "$src" | awk -F'\t' '$1 ~ /^private\.allow\./ && $2 != "" { print $2 }' >"$T/allow"
cat >>"$T/allow" <<'EOF'
[A-Za-z0-9._%+-]+@(example\.(com|org|net)|[A-Za-z0-9.-]+\.example|users\.noreply\.github\.com)
noreply@[A-Za-z0-9.-]+
git@github\.com
/(Users|home)/(you|user|me|runner|example|name|alice|bob|ubuntu|jane|someone)([^A-Za-z0-9._-]|$)
EOF

# mirror <source> <name>: a copy with the allowed text removed, under $T/m/<name>.
mirror() {
  mkdir -p "$T/m/$(dirname "$2")"
  awk -v AL="$T/allow" 'BEGIN { while ((getline l < AL) > 0) if (l != "") a[++n] = l }
    { for (i = 1; i <= n; i++) gsub(a[i], "", $0); print }' "$1" >"$T/m/$2"
}
nf=0; nc=0
top=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
if [ "$files" = 1 ]; then
  (cd "$top" && git ls-files -co --exclude-standard) >"$T/list"
  while IFS= read -r p; do
    [ -f "$top/$p" ] || continue
    grep -qI . "$top/$p" 2>/dev/null || continue
    mirror "$top/$p" "$p"; nf=$((nf + 1))
  done <"$T/list"
fi
printf '%s\n' "$extra" | sed '/^$/d' >"$T/extra"
while IFS= read -r p; do
  [ -f "$p" ] || die "no file $p"
  mirror "$p" "file/$(basename "$p")"; nf=$((nf + 1))
done <"$T/extra"
if [ -n "$commits" ]; then
  for h in $(git rev-list "$commits"); do
    git log -1 --format=%B "$h" >"$T/msg"; mirror "$T/msg" "commit-$(printf %s "$h" | cut -c1-8)"; nc=$((nc + 1))
  done
fi

hits=0
# report <rule> <pattern>: prints where the pattern matches in the mirror.
report() {
  out=$(cd "$T/m" && grep -rnIE -e "$2" . 2>/dev/null | sed -E 's#^\./##; s#^([^:]*:[0-9]+):.*#\1#' || true)
  [ -n "$out" ] || return 0
  printf '%s\n' "$out" | sed "s/\$/: $1/"
  hits=$((hits + $(printf '%s\n' "$out" | wc -l)))
}
report token '(gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|AKIA[0-9A-Z]{16}|sk-[A-Za-z0-9_-]{20,}|xox[abprs]-[A-Za-z0-9-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|AIza[0-9A-Za-z_-]{35}|glpat-[A-Za-z0-9_-]{20,})'
report "home path" '/(Users|home)/[A-Za-z0-9._-]+/'
report email '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z][A-Za-z]+'
find "$T/m" -name ORGANIZATION.example.md -exec rm -f {} +
i=0
while IFS= read -r w; do i=$((i + 1)); report "private word #$i" "$w"; done <"$T/words"
nw=$i

# The real organization file must never be in a public repository.
if git rev-parse --git-dir >/dev/null 2>&1; then
  org_tracked=$(cd "$top" && git ls-files --cached | grep -E '(^|/)ORGANIZATION\.md$' || true)
  if [ -n "$org_tracked" ]; then
    vis=${KIT_VISIBILITY:-}
    [ -n "$vis" ] || vis=$( (pkey visibility "") 2>/dev/null || true)
    [ -n "$vis" ] || vis=public
    if [ "$vis" = public ]; then
      printf '%s\n' "$org_tracked" | sed 's/$/:0: organization file (tracked or staged in a public repository)/'
      hits=$((hits + $(printf '%s\n' "$org_tracked" | wc -l)))
    fi
  fi
fi

echo "check-private: $nf files, $nc commit messages, $nw private patterns from the $source_kind: $hits hits" >&2
[ "$hits" = 0 ]
