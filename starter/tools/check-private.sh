#!/bin/sh
# check-private.sh: the privacy gate. Fails when a file, a file name, a commit message or a short text (a branch
# name, a pull request title) holds private text.
# Usage: sh check-private.sh [--no-files] [--file <path> ...] [--file-as <repo path> <file> ...] [--commits <range>]
#                            [--name <text> ...]
#                            [--example-words] [--fail-on-binary]
#                            [--allow-binary <regex> ...]
#   no option: every file git tracks or would track (not ignored) in the current repository, and its name; of a
#   symbolic link also the text of its target, which git stores and publishes (also when it points to nothing)
#   --file: these files too (a pull request text, a review, release notes); --commits: these commit messages;
#   --name: a short text to check as it is (a branch name, a title; repeat the option for each)
#   --file-as: the file is the text of this path of the repository (check-public-push.sh passes the added lines of
#     each changed file this way), so the rows private.allow_path.* apply to it as to that tracked file; repeat it
#     for each. The repository path holds no tab and no line break
#   --example-words: CI of a repository that has no organization file and no PRIVATE_WORDS_TEXT (a fork): check
#     the sample words only, and say so loudly
#   --fail-on-binary: a file that cannot be read as text is a hit, not only a count (CI should pass it)
#   --allow-binary: with --fail-on-binary, a regular expression for the paths of binary files the repository
#     really holds (images, for example); repeat the option for each
# Each hit is printed as "<where>:<line>: <rule>", never with the matched text, so a hit in a public CI log does
# not repeat the private word. A file name that holds a private word is printed as "file name #N", not by name.
# Rules:
#   token              the shape of a common API token or a private key ("sk-" not where a letter, digit, "_" or
#                      "-" stands before it, so an anchor such as #ask-for-... is none; it counts after an escape
#                      (\n, \t, \uXXXX, \xXX, %XX) and after a "-" that starts a line, as in a removed line of a diff,
#                      also when that line is indented or quoted)
#   home path          /Users/<name>/ or /home/<name>/, except placeholder names (you, user, runner, ...)
#   email              an address outside example domains and noreply addresses
#   private word <key> the row of that key (private.word.6) or "PRIVATE_WORDS_TEXT line <n>" (case does not matter; a zero-width character or a
#                      line break inside a word does not hide it: "(across a line break)" says so; runs of
#                      spaces, tabs and other space characters count as one space; invisible format characters
#                      are removed)
#   organization file  a file named ORGANIZATION.md is tracked or staged in a public repository
#   not read as text   (with --fail-on-binary, or a UTF-16 file iconv cannot convert) a file the gate cannot read
# The private word list never ships: it is read from the rows private.word.*, private.client.* and
# private.competitor.* of your ORGANIZATION.md (lib.sh says where that file is) and from the environment variable PRIVATE_WORDS_TEXT (one pattern per line, for a CI
# secret). Without both the gate fails: a missing file must not turn the check off. Rows private.allow.* name text
# that is fine (for example your public repository's address); it is removed before the words are checked.
# Rows private.allow_path.* allow listed names in listed files only: "<owner/repo>:<path glob> <name> [<name> ...]",
# for example "acme/site:content/compare.*.md \bglobex\b". In a tracked file of that repository (origin) whose path
# matches the glob (a shell pattern; * matches / too), and in that file's own name, a private word's hit is dropped
# when each text it matches there is a whole match of a name pattern, case ignored; a longer word that holds the name
# is still a hit. A name pattern names one thing and holds no space: write one as [[:space:]]. Everywhere else the
# name is still a hit: --file texts, commit messages, --name texts and the names of other files have no path, so they
# never match a row; a --file-as text has the path it is given. A row that is not in this form, or a name pattern that is not valid, matches empty text or
# matches a long plain string (as .* does), stops the gate.
# Patterns are extended regular expressions (grep -E). A pattern that is not valid is a hit.
# What a text gate cannot see, said plainly:
#   - look-alike letters (a Cyrillic "a" for a Latin one) and other spellings of a word;
#   - words in images, PDFs, compressed files, archives and other binary files (they are counted, not read);
#   - private facts that hold no word you listed.
# The example organization file is not word-checked, because it holds the sample words.
# Reads only. Needs: git, grep, awk, sed, od; iconv for UTF-16 files.
# Exit: 0 clean, 1 private text found or the gate cannot run safely, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
files=1; extra=; fileas=; commits=; names=; example_words=0; fail_bin=0; binallow=
while [ $# -gt 0 ]; do
  case $1 in
    --no-files) files=0; shift ;;
    --file) shift; while [ $# -gt 0 ] && [ "${1#--}" = "$1" ]; do extra="$extra
$1"; shift; done ;;
    --file-as) [ $# -ge 3 ] || { echo "usage: --file-as <repo path> <file>" >&2; exit 2; }
      case $2 in *"$tab"*|*"
"*) echo "check-private: --file-as: a repository path with a tab or a line break" >&2; exit 2 ;; esac
      fileas="$fileas
$2$tab$3"; shift 3 ;;
    --name) names="$names
${2:?}"; shift 2 ;;
    --commits) commits=${2:?}; shift 2 ;;
    --example-words) example_words=1; shift ;;
    --fail-on-binary) fail_bin=1; shift ;;
    --allow-binary) binallow="$binallow
${2:?}"; shift 2 ;;
    *) echo "usage: sh check-private.sh [--no-files] [--file <path> ...] [--file-as <repo path> <file> ...] [--commits <range>] [--name <text> ...] [--example-words] [--fail-on-binary] [--allow-binary <regex> ...]" >&2; exit 2 ;;
  esac
done
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-private.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
printf '%s\n' "$binallow" | sed '/^$/d' >"$T/binallow"; [ -s "$T/binallow" ] || echo '^$^' >"$T/binallow"
mkdir -p "$T/m/f" "$T/m/x" "$T/m/c" "$T/m/l" "$T/e/f" "$T/e/x" "$T/e/c" "$T/e/l" "$T/j/f" "$T/j/x" "$T/j/c" "$T/j/l"
: >"$T/map"; : >"$T/exkeys"
example="$kit_dir/../ORGANIZATION.example.md"

# The word and allow lists. A missing file or an empty list fails closed.
real=$(org_file)
: >"$T/words"; : >"$T/allow"; : >"$T/apath"
source_kind=
if [ -f "$real" ]; then
  awk -f "$kit_dir/org.awk" "$real" | word_rows >"$T/words"
  awk -f "$kit_dir/org.awk" "$real" | awk -F'\t' '$1 ~ /^private\.allow\./ && $2 != "" { print $2 }' >"$T/allow"
  awk -f "$kit_dir/org.awk" "$real" | allow_path_rows >"$T/apath"
  source_kind="organization file"
fi
if [ -n "${PRIVATE_WORDS_TEXT:-}" ]; then
  env_word_rows >>"$T/words"
  source_kind="${source_kind:+$source_kind and }PRIVATE_WORDS_TEXT"
fi
if [ ! -s "$T/words" ]; then
  if [ "$example_words" = 1 ]; then
    awk -f "$kit_dir/org.awk" "$example" | word_rows >"$T/words"
    awk -f "$kit_dir/org.awk" "$example" | awk -F'\t' '$1 ~ /^private\.allow\./ && $2 != "" { print $2 }' >"$T/allow"
    source_kind="EXAMPLE WORDS ONLY"
    echo "check-private: EXAMPLE WORDS ONLY: your own private words were not checked, only the sample words" >&2
  elif [ -f "$real" ]; then
    die "$real has no private.word row and PRIVATE_WORDS_TEXT is empty: the gate would check no word of yours. Add a row, or pass --example-words to check the sample words only"
  else
    die "no organization file at $real and no PRIVATE_WORDS_TEXT: the gate would check no word of yours. Create ORGANIZATION.md, set PRIVATE_WORDS_TEXT, or pass --example-words to check the sample words only (a fork's CI)"
  fi
fi
# Text that is fine for the email and home path rules only (never removed before a private word is checked).
cat >"$T/ballow" <<'EOF'
[A-Za-z0-9._%+-]+@([A-Za-z0-9-]+\.)*example\.(com|org|net)
[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.example
[A-Za-z0-9._%+-]+@users\.noreply\.github\.com
noreply@github\.com
git@github\.com
/(Users|home)/(you|user|me|runner|example|name|alice|bob|ubuntu|jane|someone)([^A-Za-z0-9._-]|$)
EOF

# mirror <source> <key>: copies of the text under $T/{m,e,j}/<key>, with carriage returns and zero-width characters
# removed. m: the allowed text of your file removed too (used for words and tokens); e: the built-in allowed text
# removed as well (email and home path rules); j: the lines joined, once with nothing and once with a space between
# them (a word split by a line break).
mirror() {
  LC_ALL=C awk -v AL="$T/allow" -v BL="$T/ballow" -v OM="$T/m/$2" -v OE="$T/e/$2" -v OJ="$T/j/$2" '
    BEGIN {
      # invisible format characters (Unicode Cf and look-alikes of nothing), removed
      z[1] = "\342\200[\213-\217\252-\256]"; z[2] = "\342\201[\240-\244\246-\257]"; z[3] = "\357\273\277"
      z[4] = "\302\255"; z[5] = "\330\234"; z[6] = "\341\240\216"; z[7] = "\357\277[\271-\273]"; z[8] = "\363\240[\200\201][\200-\277]"
      # spaces of other kinds, each one a plain space
      sp[1] = "\302\240"; sp[2] = "\342\200[\200-\212\250\251\257]"; sp[3] = "\342\201\237"; sp[4] = "\343\200\200"; sp[5] = "\341\232\200"
      while ((getline l < AL) > 0) if (l != "") a[++na] = l
      while ((getline l < BL) > 0) if (l != "") b[++nb] = l
      printf "" > OM; printf "" > OE; printf "" > OJ
    }
    { line = $0; gsub(/\r/, "", line)
      for (k = 1; k <= 8; k++) gsub(z[k], "", line)
      for (k = 1; k <= 5; k++) gsub(sp[k], " ", line)
      gsub(/[ \t]+/, " ", line)
      for (i = 1; i <= na; i++) gsub(a[i], "", line)
      print line > OM
      for (i = 1; i <= nb; i++) gsub(b[i], "", line)
      print line > OE
      j0 = j0 line; j1 = j1 (NR > 1 ? " " : "") line }
    END { print j0 > OJ; print j1 > OJ; close(OM); close(OE); close(OJ) }' "$1"
}

nf=0; nc=0; nbin=0; nlink=0; hits=0; wordhits=0
hit() { printf '%s\n' "$1"; hits=$((hits + 1)); }
# ingest <source> <key> <display>: reads one file as text, or counts it as not readable as text.
ingest() {
  _s=$1
  [ -s "$_s" ] || { nf=$((nf + 1)); return 0; }
  enc=
  # A known binary format (icon, PNG, GIF, JPEG, WebP/RIFF, PDF, zip, gzip, a TrueType font) is binary, never UTF-16: an
  # icon's header (00 00 01 00) looks like UTF-16 without a byte-order mark, and so does the length an AVIF, HEIC or
  # JPEG XL picture starts with (00 00 00 1c): no text starts with a zero character.
  case $(od -An -tx1 -N4 "$_s" | tr -d ' \n') in
    000000*|00000100|00000200|00010000|89504e47|47494638|ffd8ff*|52494646|25504446|504b0304|1f8b*) magic=1 ;;
    *) magic=0 ;;
  esac
  if [ "$magic" = 0 ]; then
  case $(od -An -tx1 -N2 "$_s" | tr -d ' \n') in fffe|feff) enc=UTF-16 ;; esac
  # UTF-16 without a byte-order mark: every other byte is zero
  case $(od -An -tx1 -N4 "$_s" | tr -d ' \n') in
    [0-9a-f][0-9a-f]00[0-9a-f][0-9a-f]00) [ -n "$enc" ] || enc=UTF-16LE ;;
    00[0-9a-f][0-9a-f]00[0-9a-f][0-9a-f]) [ -n "$enc" ] || enc=UTF-16BE ;;
  esac
  fi
  if [ -n "$enc" ]; then
    if command -v iconv >/dev/null 2>&1 && iconv -f "$enc" -t UTF-8 "$_s" >"$T/conv" 2>/dev/null; then _s=$T/conv
    else hit "$3:0: not read as text ($enc, and iconv could not convert it)"; return 0; fi
  fi
  if ! grep -qI '' "$_s" 2>/dev/null; then
    nbin=$((nbin + 1))
    if [ "$fail_bin" = 1 ] && ! printf '%s\n' "$3" | grep -qE -f "$T/binallow"; then hit "$3:0: not read as text (binary)"; fi
    return 0
  fi
  mirror "$_s" "$2"; printf '%s\t%s\n' "$2" "$3" >>"$T/map"; nf=$((nf + 1))
}

top=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
: >"$T/names.txt"
if [ "$files" = 1 ]; then
  mkdir "$T/names"
  (cd "$top" && git ls-files -z -co --exclude-standard) | tr '\0' '\001' |
    awk -v dir="$T/names" 'BEGIN { RS = "\001"; ORS = "" } length($0) { n++; printf "%s", $0 > (dir "/" n); close(dir "/" n) }'
  i=1
  while [ -f "$T/names/$i" ]; do
    p=$(cat "$T/names/$i")
    printf '%s' "$p" | tr '\n\r' '  ' >>"$T/names.txt"; echo >>"$T/names.txt"
    disp=$(printf '%s' "$p" | LC_ALL=C tr -c '[:print:]' '?')
    case $p in ORGANIZATION.example.md|*/ORGANIZATION.example.md) echo "f/$i" >>"$T/exkeys" ;; esac
    if [ -L "$top/$p" ]; then
      readlink "$top/$p" >"$T/link" || die "cannot read the symbolic link $disp"
      nlink=$((nlink + 1)); ingest "$T/link" "l/$i" "$disp (link target)"
    fi
    [ -f "$top/$p" ] && ingest "$top/$p" "f/$i" "$disp"
    i=$((i + 1))
  done
fi
x=0
printf '%s\n' "$extra" | sed '/^$/d' >"$T/extra"
while IFS= read -r p; do
  [ -f "$p" ] || die "no file $p"
  x=$((x + 1)); ingest "$p" "x/$x" "$(basename "$p")"
done <"$T/extra"
# --file-as texts: keyed x/<n> like --file, shown by their repository path, listed in $T/xas for the allow_path rows.
: >"$T/xas"
printf '%s\n' "$fileas" | sed '/^$/d' >"$T/fileas"
while IFS="$tab" read -r rp p; do
  [ -f "$p" ] || die "no file $p"
  x=$((x + 1)); ingest "$p" "x/$x" "$(printf '%s' "$rp" | LC_ALL=C tr -c '[:print:]' '?')"
  printf 'x/%s\t%s\n' "$x" "$rp" >>"$T/xas"
done <"$T/fileas"
if [ -n "$commits" ]; then
  for h in $(git rev-list "$commits"); do
    git log -1 --format=%B "$h" >"$T/msg"; k=c/$(printf %s "$h" | cut -c1-8)
    mirror "$T/msg" "$k"; printf '%s\tcommit-%s\n' "$k" "$(printf %s "$h" | cut -c1-8)" >>"$T/map"; nc=$((nc + 1))
  done
fi
[ ! -s "$T/names.txt" ] || mirror "$T/names.txt" "@name"
printf '%s\n' "$names" | sed '/^$/d' >"$T/str.txt"
[ ! -s "$T/str.txt" ] || mirror "$T/str.txt" "@str"

# report <rule> <pattern> <mirror folder> <case flag: -i or empty> [<suffix>]: prints where the pattern matches.
# A pattern grep cannot compile is a hit.
# shellcheck disable=SC2086  # $4 is empty or the one flag -i
report() {
  _rc=0
  (cd "$T/$3" && grep -rnIE $4 -e "$2" .) >"$T/out" 2>"$T/err" || _rc=$?
  if [ "$_rc" -ge 2 ]; then hit "check-private: $1: not a valid regular expression"; return 0; fi
  [ -s "$T/out" ] || return 0
  sed -E 's#^\./##; s#^([^:]*:[0-9]+):.*#\1#' "$T/out" >"$T/hits"
  if [ -n "${6:-}" ]; then
    # drop places that the plain check of the same word has found already
    sed -E 's#:[0-9]+$##' "$T/hits" | sort -u >"$T/k1"
    grep -vxFf "$6" "$T/k1" >"$T/k2" || true
    sed 's#$#:0#' "$T/k2" >"$T/hits"
  elif [ -s "${T:?}/akeys" ] && [ "${1#private word }" != "$1" ]; then
    # a hit in a file a row allows is dropped only when each text the word matches there is a whole name of the row
    while IFS=: read -r _k _ln; do
      _nm=$(awk -F'\t' -v k="$_k" -v l="$_ln" '$1 == k && ($2 == 0 || $2 == l) { printf "%s ", $3 }' "$T/akeys")
      _keep=1
      if [ -n "$_nm" ]; then
        { sed -n "${_ln}p" "$T/$3/$_k" | grep -oiE -e "$2" || true; } >"$T/mt"
        if [ -s "$T/mt" ]; then
          _keep=0
          while IFS= read -r _t; do allow_whole "$_t" "$_nm" || _keep=1; done <"$T/mt"
        fi
      fi
      [ "$_keep" = 0 ] || printf '%s:%s\n' "$_k" "$_ln"
    done <"$T/hits" >"$T/hits2"
    mv "$T/hits2" "$T/hits"
  fi
  [ -s "$T/hits" ] || return 0
  awk -F: -v MAP="$T/map" -v RULE="$1${5:+ $5}" 'BEGIN { while ((getline l < MAP) > 0) { split(l, a, "\t"); d[a[1]] = a[2] } }
    { k = $1; ln = $2
      if (k == "@name") print "file name #" ln ": " RULE
      else if (k == "@str") print "name string #" ln ": " RULE
      else print ((k in d) ? d[k] : k) ":" ln ": " RULE }' "$T/hits" >"$T/pr"
  cat "$T/pr"
  case $1 in "private word "*) wordhits=$((wordhits + $(wc -l <"$T/pr"))) ;; esac
  hits=$((hits + $(wc -l <"$T/pr")))
}
report token '(gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|AKIA[0-9A-Z]{16}|(^([^A-Za-z0-9_-]*-)?|[^A-Za-z0-9_-]|\\[nrtbf]|\\u[0-9A-Fa-f]{4}|\\x[0-9A-Fa-f]{2}|%[0-9A-Fa-f]{2})sk-[A-Za-z0-9_-]{20,}|xox[abprs]-[A-Za-z0-9-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|AIza[0-9A-Za-z_-]{35}|glpat-[A-Za-z0-9_-]{20,})' m ""
report "home path" '/(Users|home)/[A-Za-z0-9._-]+/' e ""
report email '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z][A-Za-z]+' e ""
while IFS= read -r k; do rm -f "$T/m/$k" "$T/e/$k" "$T/j/$k"; done <"$T/exkeys"

# Rows private.allow_path.* (allow_path_rows in lib.sh): the tracked files of this repository whose path matches a
# row's glob, as "<mirror key><tab><line, 0 for every line><tab><name patterns>": the file's text, and its own line
# of the file-name list; and each --file-as text whose given path matches. report drops a word's hit there only when a name pattern matches the whole matched text.
: >"$T/akeys"
if [ -s "$T/apath" ] && { [ -d "$T/names" ] || [ -s "$T/xas" ]; }; then
  here=$( (cd "$top" && origin_repo) | tr '[:upper:]' '[:lower:]')
  set -f
  while IFS='	' read -r a_repo a_glob a_names; do
    [ "$a_repo" = "$here" ] || continue
    while IFS="$tab" read -r xk xp; do
      # shellcheck disable=SC2254  # the glob of the row is a pattern on purpose
      case $xp in $a_glob) [ ! -f "$T/m/$xk" ] || printf '%s\t0\t%s\n' "$xk" "$a_names" >>"$T/akeys" ;; esac
    done <"$T/xas"
    f=1
    while [ -d "$T/names" ] && [ -f "$T/names/$f" ]; do
      p=$(cat "$T/names/$f")
      # shellcheck disable=SC2254  # the glob of the row is a pattern on purpose
      case $p in $a_glob)
        [ ! -f "$T/m/f/$f" ] || printf 'f/%s\t0\t%s\n' "$f" "$a_names" >>"$T/akeys"
        printf '@name\t%s\t%s\n' "$f" "$a_names" >>"$T/akeys" ;;
      esac
      f=$((f + 1))
    done
  done <"$T/apath"
  set +f
fi
i=0
while IFS="$tab" read -r k w; do
  i=$((i + 1))
  report "private word $k" "$w" m -i
  # the plain hits of this word, as places, so that the joined check reports only what is new
  (cd "$T/m" && grep -rlIiE -e "$w" . 2>/dev/null | sed 's#^\./##' || true) >"$T/plain"
  report "private word $k" "$w" j -i "(across a line break)" "$T/plain"
done <"$T/words"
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
# A text on its way out (files=0): how to word a hit that names a person or another private name.
[ "$files" = 1 ] || [ "$wordhits" = 0 ] ||
  echo "check-private: word a private name out of the text (a person by role: \"the holder in person\"); a name that a published file must hold (a licence, llms.txt, JSON-LD, legal text) is allowed in that one file by a private.allow_path row of the organization file (a private.allow row allows its text everywhere)" >&2
[ "$nlink" = 0 ] || echo "check-private: $nlink of them symbolic links, read as the text of their target" >&2
[ "$nbin" = 0 ] || echo "check-private: $nbin binary files not checked (the gate reads text only; use --fail-on-binary to fail on them)" >&2
[ "$hits" = 0 ]
