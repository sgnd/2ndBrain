#!/bin/sh
# check-public-push.sh: the content check of the commits about to be pushed to a public repository. ship.sh runs it
# before its push when the repository is public. It reads what the branch adds, commit by commit.
# Usage: sh check-public-push.sh <base>..<head> [--branch <name>]   (for example origin/main..HEAD --branch feat/x)
#   Published already, so never scanned: the commits reachable from <base>, from the default branch of origin
#   (asked with git ls-remote --symref, else GitHub's defaultBranchRef with gh, else the local origin/HEAD when it
#   points under refs/remotes/origin/; not found: refused) and, with --branch, from origin/<name>, the remote
#   copy of the branch being pushed, when it exists. Every other commit of <head> is scanned, one by one: a private
#   word that one unpushed commit adds and a later one removes is still refused.
#   The line base is always the default branch D and the merge base of <head> and D: a line or a blob that is also
#   in the same file there is not new. <base> never moves the line base, so a branch pushed before and then merged
#   with main does not count main's lines as new.
# It refuses, and names where, never the matched text (a row-ID hit names its tokens, already in the added line):
#   - workspace path: text that names a folder of your own workspace, in a commit message, an added line or a file
#     path: a file under raw-archive/ (the bare folder name passes), org.notes_dir, the folder of each products.<name>.list (with notes/ or work/ in front, the
#     planned-work folder left off), and the extended regular expressions of the rows private.path.*;
#   - row ID: where ids_public says no, a row ID of any product in a commit message, an added line or the name of a
#     file the branch adds (id_lines).
#     Not scanned for row IDs: vendored third-party files, that is a path under a folder vendor/ or third_party/, a
#     name ending .min.js or .min.css, or a file the .gitattributes of the merge base marks linguist-vendored or
#     linguist-generated (for example "site/lib/** linguist-vendored"; a mark the branch adds itself counts from the
#     next branch on). In a markup file (.html, .htm, .svg, .xml, .jsx, .tsx, .vue) the value of a d="..." or d='...'
#     attribute of a <path or <glyph element (path data, a command letter and digits, looks like an ID) is left out of
#     this scan, to the end of its line at most; the rest of the file is scanned. In an added line of a .css, .scss,
#     .less, .json, .html, .htm, .svg, .xml, .jsx, .tsx, .vue, .js or .ts file a hex colour (#DBA582) is no ID unless
#     the list of planned work holds it or it is a short form (#EB12) of a row ID of any product in the organization
#     file. In a code, data, style or markup file (.ts, .tsx, .js, .mjs, .cjs, .jsx, .py, .json, .vue, .svelte,
#     .astro, .css, .scss, .less, .html, .htm, .svg, .xml) a string literal ("...", '...', `...` or the escaped
#     \"...\" of JSON) that is wholly SVG path data (it starts with M or m and holds only path command letters, digits,
#     signs, dots, commas, semicolons and spaces) is left out of this scan (blank_s). Paper sizes A0 to A10, B0 to B10 and C0 to C10 are
#     no row IDs unless the list of planned work holds that ID (id_words in lib.sh).
#     A hit names every token of its line, the file, the short commit hash and the line number in that file in that
#     commit; every pushed commit is public, so a token a later commit removes still counts.
#     KIT_ID_OK="<token>:<reason> ..." leaves each listed token out of the added lines for one run, printed with its
#     reason, one word (hyphens join words: path-data); a pair with no reason stops the check. For a known false
#     positive the rules above miss.
#     Commit messages get none of these rules. The other checks still read all of it;
#   - private text: check-private.sh on the commit messages and on the added lines (private.word, private.client and
#     private.competitor rows, tokens, home paths, addresses); the added lines of a file are passed with its repository
#     path (--file-as), so a private.allow_path row allows its names there as in the tracked file;
#   - foreign file: a file the range adds or changes whose content (blob hash) or whose path is a file of a private
#     repository of the organization file (rows private.repo.*, owner/name each), at that repository's default branch.
#     Each private tree is read once per run, with gh; a failed read is made again, three reads in all,
#     KIT_READ_WAIT seconds apart (default 5). An empty repository (HTTP 409) is an empty tree. A tree that still
#     cannot be read, or that GitHub cuts short (truncated), refuses: the check fails closed. Common files every repository has (README, LICENSE, CHANGELOG,
#     .gitignore, go.mod, package.json, index.md, anything under .github/, and the empty file) are not compared.
#     AGENTS.md, CLAUDE.md, CONTRIBUTING.md, SECURITY.md and CODE_OF_CONDUCT.md are compared by content only. A
#     match by path alone counts only for a path that is on neither the line base nor D (a file the public
#     repository has already, such as a lock file, passes); it passes with KIT_FOREIGN_OK=<reason>, printed. A match
#     by content never passes.
#     No private.repo row: said on standard error, and that one check is skipped.
# What it cannot see: other branches of the private repositories, a file that was changed before it was copied, and
# private facts that hold no word, path or ID it knows. An edited copy of a private file placed at a path the public
# base already has is caught only by the private-text check.
# It says how many commit messages it checked (the count check-private.sh prints is of its own --commits only).
# Reads only. Needs: git, gh, awk, grep. Exit: 0 clean, 1 refused or a read failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
usage() { echo "usage: sh check-public-push.sh <base>..<head> [--branch <name>]" >&2; exit 2; }
[ $# = 1 ] || [ $# = 3 ] || usage
[ "${1#-}" = "$1" ] || usage
range=$1; branch=
if [ $# = 3 ]; then [ "$2" = --branch ] && [ -n "$3" ] || usage; branch=$3; fi
# gq: git with file names printed as they are (core.quotePath off), so a name such as café.md is found by its lookups,
# and every path taken literally (GIT_LITERAL_PATHSPECS), so a file named like a pathspec magic cannot hide itself.
# A name git still quotes (a tab, a line break or a double quote in it) is refused below.
gq() { GIT_LITERAL_PATHSPECS=1 git -c core.quotePath=false "$@"; }
case $range in *...*|..*|*..) usage ;; *..*) ;; *) usage ;; esac
base=${range%%..*}; head=${range#*..}
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-pushcheck.XXXXXX") || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
gq rev-parse -q --verify "$base^{commit}" >/dev/null || die "no commit $base"
gq rev-parse -q --verify "$head^{commit}" >/dev/null || die "no commit $head"
# D: the default branch of origin, as origin itself says (git ls-remote --symref), else as GitHub says
# (defaultBranchRef), else the local origin/HEAD, which can point to any branch (set by hand, or a local branch of
# that name) and is taken only when it is a ref under refs/remotes/origin/.
D=$(gq ls-remote --symref origin HEAD 2>/dev/null | awk '$1 == "ref:" && $3 == "HEAD" && $2 ~ /^refs\/heads\/./ { sub(/^refs\/heads\//, "origin/", $2); print $2; exit }') || D=
if [ -z "$D" ]; then
  r=$(origin_repo); [ -z "$r" ] || D=$(kit_gh repo view "$r" --json defaultBranchRef -q .defaultBranchRef.name 2>/dev/null) || D=
  [ -z "$D" ] || D=origin/$D
fi
if [ -z "$D" ]; then
  D=$(gq symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null) || D=
  case $D in refs/remotes/origin/?*) D=origin/${D#refs/remotes/origin/} ;; *) D= ;; esac
fi
if [ -z "$D" ] || ! gq rev-parse -q --verify "refs/remotes/$D^{commit}" >/dev/null; then die "cannot tell the default branch of origin ($D): run git fetch origin"; fi
D=refs/remotes/$D
set -- "$base" "$D"
if [ -n "$branch" ] && gq rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" >/dev/null; then set -- "$@" "refs/remotes/origin/$branch"; fi
gq rev-list "$head" --not "$@" >"$T/commits" || die "cannot read the commits of $range"
[ -s "$T/commits" ] || exit 0
mb=$(gq merge-base "$D" "$head") || die "no merge base of $D and $head"
base=$D
hits=0
hit() { echo "$kit_name: $*" >&2; hits=$((hits + 1)); }

# What the branch adds, read commit by commit (each commit of the range is published, also one whose change a later
# commit takes back): the messages, the blobs each commit adds or changes against its first parent
# ("<sha><tab><path>"), and the lines each commit adds ("<path><tab><line>"). A merge is read against its first parent.
# A blob or a line that is also in the same file on the merge base or on <base> is not new, so a merge of <base>
# brings nothing. Diffs are read as text (--text), so a -diff or binary attribute hides nothing; a file git still
# calls binary is handed whole, as it stands in that commit, to check-private.sh. Each other changed file is written
# with only its new lines kept (the rest blank, so line numbers hold) for check-private.sh.
mkdir "$T/msgs"; : >"$T/msg"
while IFS= read -r c; do
  gq log -1 --format=%B "$c" >"$T/msgs/commit-$c"; cat "$T/msgs/commit-$c" >>"$T/msg"
done <"$T/commits"
echo "$kit_name: $(grep -c . "$T/commits") commit messages checked" >&2
empty_tree=$(gq hash-object -t tree /dev/null)
# blank_d: standard input with the value of each d="..." or d='...' attribute of a <path or <glyph element emptied.
# A value that is not closed on its line is emptied to the end of that line only; the line count stays the same.
blank_d() {
  awk 'function bl(s,   o, m, i, q, e) { o = ""
      while (match(s, /(^|[[:space:]])d=("[^"]*("|$)|\047[^\047]*(\047|$))/)) { m = substr(s, RSTART, RLENGTH); i = index(m, "d=")
        q = substr(m, i + 2, 1); e = (length(m) > i + 2 && substr(m, length(m)) == q) ? q : ""
        o = o substr(s, 1, RSTART - 1) substr(m, 1, i + 2) e; s = substr(s, RSTART + RLENGTH) }
      return o s }
    { l = $0; o = ""
      while (match(l, /<(path|glyph)[[:space:]][^>]*/)) { a = RSTART; n = RLENGTH; o = o substr(l, 1, a - 1) bl(substr(l, a, n)); l = substr(l, a + n) }
      print o l }'
}
# blank_s: standard input with each string literal that is wholly SVG path data emptied: "...", '...', `...` or the
# escaped \"...\" of JSON, whose text starts with M or m, holds only path command letters (MmLlHhVvCcSsQqTtAaZz), digits,
# signs, dots, commas, semicolons (the values of an animation) and spaces, and has a space, a comma or a second command letter. Only these characters, so a
# string with any other word in it is scanned whole. A string that holds a whole word made of a row-ID prefix of two
# or three letters ($idpre: id_prefixes and the list) and digits (SA12, CS12) is kept and scanned too. A one-letter
# prefix (M, L) is path data's own form, so it does not keep a string. The line count stays the same.
blank_s() {
  awk -v pre="$idpre" 'BEGIN { n = split(pre, p, " "); all = ""
      for (i = 1; i <= n; i++) if (length(p[i]) > 1) all = all (all == "" ? "" : "|") p[i]
      idre = (all == "") ? "^$" : "(^|[^A-Za-z0-9])(" all ")[0-9]+([^A-Za-z0-9]|$)"
      re = "(\\\\\"|\"|\047|\140)[Mm][-+0-9MmLlHhVvCcSsQqTtAaZz.,; ]*(\\\\\"|\"|\047|\140)" }
    { l = $0; o = ""
      while (match(l, re)) { m = substr(l, RSTART, RLENGTH); q = (substr(m, 1, 1) == "\\") ? 2 : 1
        b = substr(m, 1, q); e = substr(m, length(m) - q + 1); t = substr(m, q + 1, length(m) - 2 * q)
        if (b == e && length(m) > 2 * q && t ~ /[ ,]|.[MmLlHhVvCcSsQqTtAaZz]/ && (all == "" || t !~ idre)) { o = o substr(l, 1, RSTART - 1) b e; l = substr(l, RSTART + RLENGTH) }
        else { o = o substr(l, 1, RSTART); l = substr(l, RSTART + 1) } }
      print o l }'
}
# unhex: standard input with each hex colour ("#" and 3, 4, 6 or 8 hex digits, a whole word) cut down to its "#",
# unless the token without "#" is an ID of the list of planned work ($T/listids), or is a short form (3 or 4 digits,
# #EB12) with the form of a row ID of any product in the organization file (a prefix of id_prefixes, digits, at most
# one lowercase letter). A full colour (6 or 8 digits, #DBA582) stays a colour where a prefix is made of hex letters.
# Used only on added lines of style, markup, data and token files, never on messages, titles, bodies or Row: lines.
unhex() {
  awk -v pre="$idpre" 'BEGIN { n = split(pre, p, " "); all = ""
      for (i = 1; i <= n; i++) all = all (all == "" ? "" : "|") p[i]
      re = (all == "") ? "^$" : "^(" all ")[0-9]+[a-z]?$" }
    FILENAME == ARGV[1] { id[$0] = 1; next }
    { l = $0; o = ""
      while (match(l, /#[0-9A-Fa-f]+/)) { m = substr(l, RSTART, RLENGTH); k = RLENGTH - 1; t = substr(m, 2)
        if ((k == 3 || k == 4 || k == 6 || k == 8) && substr(l, RSTART + RLENGTH, 1) !~ /[A-Za-z0-9_]/ && !(t in id) && !(k <= 4 && t ~ re)) m = "#"
        o = o substr(l, 1, RSTART - 1) m; l = substr(l, RSTART + RLENGTH) }
      print o l }' "$T/listids" -
}
rows 2>/dev/null | cut -f1 | sed '/^$/d' >"$T/listids" || : >"$T/listids"
# The prefixes matter only where the row-ID scan runs (ids_public says no); there id_prefixes stops on a bad config.
if ids_public; then idpre=""; else idpre=$(id_prefixes) || exit 1; fi
: >"$T/blobs"; : >"$T/added"; : >"$T/idsrc"; : >"$T/files"; i=0
while IFS= read -r c; do
  par=$(gq rev-parse -q --verify "$c^1" 2>/dev/null) || par=$empty_tree
  gq diff --raw --no-renames --no-abbrev "$par" "$c" |
    awk -F'\t' '/^:/ { split($1, m, " "); if (m[5] != "D" && m[2] != "160000") print m[4] "\t" $2 }' >"$T/cb"
  gq diff --numstat --no-renames "$par" "$c" | awk -F'\t' '$1 == "-" { print $3 }' >"$T/cbin"
  while IFS="$tab" read -r sha p; do
    case $p in \"*) hit "a file name git prints in quotes (a tab, a line break or a double quote in it): refused, rename it"; continue ;; esac
    [ "$(gq rev-parse -q --verify "$mb:$p" 2>/dev/null)" != "$sha" ] || continue
    [ "$(gq rev-parse -q --verify "$base:$p" 2>/dev/null)" != "$sha" ] || continue
    printf '%s\t%s\n' "$sha" "$p" >>"$T/blobs"
    i=$((i + 1)); mkdir "$T/new.$i"; f="$T/new.$i/${p##*/}"
    if grep -qxF -- "$p" "$T/cbin"; then
      gq cat-file blob "$sha" >"$f"; printf '%s\t%s\n' "$p" "$f" >>"$T/files"; continue
    fi
    gq diff --text --no-textconv --unified=0 --no-renames --no-color --no-ext-diff "$par" "$c" -- "$p" |
      awk '/^@@ / { n = $3; sub(/^\+/, "", n); sub(/,.*/, "", n); n += 0; next } /^\+\+\+ / { next } /^\+/ { print n "\t" substr($0, 2); n++ }' >"$T/d"
    { gq show "$mb:$p" 2>/dev/null || true; gq show "$base:$p" 2>/dev/null || true; } >"$T/old"
    awk -F'\t' 'FILENAME == ARGV[1] { o[$0] = 1; next } { t = substr($0, length($1) + 2); if (!(t in o)) print }' "$T/old" "$T/d" >"$T/keep"
    [ -s "$T/keep" ] || continue
    awk -F'\t' -v p="$p" '{ print p "\t" substr($0, length($1) + 2) }' "$T/keep" >>"$T/added"
    # The text the row-ID scan reads: the new lines, with path data blanked in markup files (blank_d) and hex colours
    # left out in style, markup, data and token files (unhex).
    case $p in
      *.html|*.htm|*.svg|*.xml|*.jsx|*.tsx|*.vue) gq cat-file blob "$sha" | blank_d >"$T/idf" ;;
      *) gq cat-file blob "$sha" >"$T/idf" ;;
    esac
    case $p in
      *.css|*.scss|*.less|*.json|*.html|*.htm|*.svg|*.xml|*.jsx|*.tsx|*.vue|*.js|*.ts) unhex <"$T/idf" >"$T/idf2"; mv "$T/idf2" "$T/idf" ;;
    esac
    case $p in
      *.ts|*.tsx|*.js|*.mjs|*.cjs|*.jsx|*.py|*.json|*.vue|*.svelte|*.astro|*.css|*.scss|*.less|*.html|*.htm|*.svg|*.xml) blank_s <"$T/idf" >"$T/idf2"; mv "$T/idf2" "$T/idf" ;;
    esac
    awk -F'\t' -v p="$p" -v c="$c" 'FILENAME == ARGV[1] { k[$1] = 1; next } FNR in k { print p "\t" substr(c, 1, 7) "\t" FNR "\t" $0 }' "$T/keep" "$T/idf" >>"$T/idsrc"
    gq cat-file blob "$sha" | awk -F'\t' 'FILENAME == ARGV[1] { k[$1] = 1; next } { print (FNR in k ? $0 : "") }' "$T/keep" - >"$f"
    printf '%s\t%s\n' "$p" "$f" >>"$T/files"
  done <"$T/cb"
done <"$T/commits"
sort -u "$T/blobs" -o "$T/blobs"
cut -f2 "$T/blobs" | sort -u >"$T/paths"
# The name of a file the branch adds (neither on the merge base nor on D) is read for row IDs too: it goes in with the
# added lines, its commit field "name".
while IFS= read -r p; do
  gq cat-file -e "$mb:$p" 2>/dev/null || gq cat-file -e "$base:$p" 2>/dev/null || printf '%s\tname\t0\t%s\n' "$p" "$p" >>"$T/idsrc"
done <"$T/paths"
cut -f2 "$T/added" >"$T/addtext"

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
  # Vendored third-party code (minified code is full of letter and digit tokens) is left out of this scan only.
  cut -f1 "$T/idsrc" | sort -u >"$T/apaths"
  : >"$T/vendored"
  while IFS= read -r p; do
    case /$p in */vendor/*|*/third_party/*|*.min.js|*.min.css) printf '%s\n' "$p" >>"$T/vendored"; continue ;; esac
    gq check-attr --source="$mb" linguist-vendored linguist-generated -- "$p" | grep -qE ': (set|true)$' && printf '%s\n' "$p" >>"$T/vendored"
  done <"$T/apaths"
  awk -F'\t' 'FILENAME == ARGV[1] { v[$0] = 1; next } !($1 in v)' "$T/vendored" "$T/idsrc" >"$T/idadded"
  cut -f4- "$T/idadded" >"$T/idtext"
  # KIT_ID_OK="<token>:<reason> [<token>:<reason> ...]": each listed token, as a whole word, is left out of the added
  # lines for this run (a known false positive such as path data in a JSON string or a paper size in copied text).
  # Commit messages are not touched. Each token is printed with its reason.
  if [ -n "${KIT_ID_OK:-}" ]; then
    set -f
    for pair in $KIT_ID_OK; do
      tok=${pair%%:*}; why=${pair#*:}
      case $tok in ''|*[!A-Za-z0-9_-]*) die "KIT_ID_OK: \"$pair\" is not <token>:<reason> (a token is letters, digits, - or _)" ;; esac
      [ "$why" != "$pair" ] && [ -n "$why" ] || die "KIT_ID_OK: \"$pair\" has no reason: write <token>:<reason> (a reason is one word, hyphens join words: path-data)"
      awk -v t="$tok" '{ o = ""; while (match($0, t)) { b = (RSTART > 1) ? substr($0, RSTART - 1, 1) : substr(o, length(o), 1); a = substr($0, RSTART + RLENGTH, 1); if (b !~ /[A-Za-z0-9_]/ && a !~ /[A-Za-z0-9_]/) o = o substr($0, 1, RSTART - 1) " "; else o = o substr($0, 1, RSTART + RLENGTH - 1); $0 = substr($0, RSTART + RLENGTH) } print o $0 }' "$T/idtext" >"$T/idtext.ok" && mv "$T/idtext.ok" "$T/idtext"
      echo "$kit_name: row-ID token $tok passed in added lines: KIT_ID_OK reason: $why" >&2
    done
    set +f
  fi
  # One hit per line: every token of that line, space-separated, the file, the short commit hash and the line number
  # in that file in that commit.
  id_hits "$T/idtext" >"$T/idhits" || exit 1
  awk -F'\t' 'FILENAME == ARGV[1] { a[FNR] = $1 "\t" $2 "\t" $3; next }
    { if (!($1 in k)) { o[++n] = $1; t[$1] = $2 } else t[$1] = t[$1] " " $2; k[$1]++ }
    END { for (i = 1; i <= n; i++) print (k[o[i]] > 1 ? "row IDs" : "row ID") "\t" t[o[i]] "\t" a[o[i]] }' "$T/idadded" "$T/idhits" >"$T/idwhere"
  while IFS="$tab" read -r w tok p c n; do
    if [ "$c" = name ]; then hit "$w $tok in the name of the new file $p"; else hit "$w $tok in an added line of $p (commit $c, line $n)"; fi
  done <"$T/idwhere"
  [ ! -s "$T/idwhere" ] || echo "$kit_name: every pushed commit is public: a token a later commit removes still counts; fold unpushed commits into one" >&2
fi

# Private text: the messages, and the new lines of each changed file.
set --
for m in "$T"/msgs/*; do set -- "$@" --file "$m"; done
while IFS="$tab" read -r p f; do set -- "$@" --file-as "$p" "$f"; done <"$T/files"
sh "$kit_dir/check-private.sh" --no-files "$@" >&2 || hit "private text: see the lines above"

# Foreign files.
common='(^|/)(README|LICENSE|LICENCE|COPYING|CHANGELOG|NOTICE|AUTHORS)(\.[A-Za-z]+)?$|(^|/)\.(gitignore|gitattributes|editorconfig|gitkeep|keep)$|(^|/)(go\.mod|go\.sum|package\.json|package-lock\.json|Makefile|Dockerfile|index\.md)$|^\.github/'
# Files of agent and policy text many repositories have: a path match there is no finding, a content match is.
pathonly='(^|/)(AGENTS|CLAUDE|CONTRIBUTING|SECURITY|CODE_OF_CONDUCT)\.md$'
empty=e69de29bb2d1d6434b8b29ae775ad8c2e48c5391
own=$(origin_repo | tr '[:upper:]' '[:lower:]')
org_all | awk -F'\t' '$1 ~ /^private\.repo\./ && $2 != "" { print $2 }' >"$T/private"
if [ ! -s "$T/private" ]; then
  echo "$kit_name: no private.repo row in $(org_file): files are not compared with private repositories" >&2
else
  # tree_once <owner/name> <out>: one read of that tree. An empty repository (HTTP 409) is an empty tree.
  tree_once() {
    kit_gh api "repos/$1/git/trees/HEAD?recursive=1" \
      -q '(.truncated | tostring), (.tree[] | select(.type == "blob") | "\(.sha)\t\(.path)")' >"$2" 2>"$T/err" && return 0
    grep -q 'Git Repository is empty' "$T/err" || return 1
    echo false >"$2"
  }
  awk -F'\t' -v c="$common" -v e="$empty" '$1 != e && $2 !~ c' "$T/blobs" >"$T/mine"
  # The paths the public repository has already, on the line base or on D: a path match there is no finding.
  : >"$T/onbase"
  cut -f2 "$T/mine" | sort -u | while IFS= read -r p; do
    if gq cat-file -e "$mb:$p" 2>/dev/null || gq cat-file -e "$D:$p" 2>/dev/null; then printf '%s\n' "$p"; fi
  done >"$T/onbase"
  i=0
  while IFS= read -r pr; do
    i=$((i + 1))
    printf '%s\n' "$pr" | grep -qxE '[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+' || { hit "private.repo row \"$pr\" is not owner/name: refused"; continue; }
    [ "$(printf '%s' "$pr" | tr '[:upper:]' '[:lower:]')" != "$own" ] || continue
    if ! read_again tree_once "$pr" "$T/tree.$i"; then
      hit "cannot read the files of the private repository $pr ($(head -1 "$T/err")): refused, the check fails closed"; continue
    fi
    [ "$(head -1 "$T/tree.$i")" = false ] || { hit "GitHub cut the file list of $pr short (or gave none): refused, the check fails closed"; continue; }
    awk -F'\t' -v r="$pr" -v ok="${KIT_FOREIGN_OK:-}" -v po="$pathonly" 'FILENAME == ARGV[1] { b[$0] = 1; next } FILENAME == ARGV[2] { if (FNR > 1) { h[$1] = 1; p[$2] = 1 }; next }
      $1 in h { print "C\t" $2 "\t" r; next } ($2 in p) && !($2 in b) && $2 !~ po { print (ok == "" ? "P" : "O") "\t" $2 "\t" r }' "$T/onbase" "$T/tree.$i" "$T/mine" >>"$T/foreign"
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
