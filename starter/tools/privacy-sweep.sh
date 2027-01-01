#!/bin/sh
# privacy-sweep.sh: lists the private text that already stands on one public repository. The gates (ship.sh,
# post-review.sh, check-private.sh, check-commits.sh) stop new text; this reads what is there.
# Usage: sh privacy-sweep.sh <owner/repo> [--no-files]
#        sh privacy-sweep.sh <owner/repo> --unshipped
# It reads, with gh api and every page, 100 a page:
#   pr-title, pr-body        every pull request, all states; pr-branch: its head branch name, which the pull request
#                            shows after the branch is deleted
#   issue-title, issue-body  every issue, all states (pull requests left out)
#   branch                   every branch name; archive-ref: every ref under refs/archive/, when GitHub shows them
#   release-title, release-body
#   comment, review-comment, review   every comment of an issue or pull request (but the ship records), every comment
#                            on a changed line, and the text of every review (one read per pull request)
#   file                     every line of every tracked text file at the default branch, from a shallow clone
#                            (--no-files skips it). Left out, and counted on standard error: binary files, lock files,
#                            minified files and SVG pictures (path data such as "M12" looks like a row ID).
# A hit is:
#   - a row ID of any product of the organization file (id_hits in lib.sh, the same rule ship.sh holds titles to);
#   - a private word: a pattern of the rows private.word.*, private.client.* and private.competitor.* of the
#     organization file and of PRIVATE_WORDS_TEXT (one pattern per line), as check-private.sh reads them; case
#     ignored, as there. Quotes of the owner and other private names are private words: add them there, not here.
#   A file line is no hit where a row private.allow_path.* allows it, as in check-private.sh: the row names this
#   repository, the path matches its glob, and one of its name patterns matches the whole matched text. Titles,
#   bodies, branches and release notes have no path, so a row never allows them.
# Output: one line per hit, tab separated: <repo> <kind> <number, name or path:line> <rule> <matched text>.
# The matched text is printed, so run it on your own machine only, never in a public CI log.
# --unshipped: the backstop of the pre-push hook (install-hooks.sh), which `git push --no-verify` skips. It lists every
#   branch of the repository, but the default branch, that the kit did not push: its head commit has no ship record
#   ("kit-ship: head=<that commit>", the comment ship.sh posts after its push) on a pull request of that branch from
#   the repository itself (a fork's pull request with the same branch name does not count). One line
#   each: <repo> unshipped-branch <branch> <head commit>. A record is a comment anyone who can comment may write: it
#   tells a kit push from a slip, it proves nothing against someone who means harm. Read with four calls, every page.
# A read that fails is made again, three reads in all, KIT_READ_WAIT seconds apart (read_again in lib.sh).
# One second passes before each call to GitHub (KIT_GH_PAUSE), and a secondary rate limit is waited out (kit_gh in lib.sh).
# Reads only: it renames, edits and pushes nothing. Needs: gh, git, jq (through gh -q), awk, grep.
# Exit: 0 clean, 1 hits found, 2 usage error, 3 a read failed (the output is then incomplete).
set -eu
. "$(dirname "$0")/lib.sh"
kit_pause=${KIT_GH_PAUSE:-1}
usage() { echo "usage: sh privacy-sweep.sh <owner/repo> [--no-files | --unshipped]" >&2; exit 2; }
repo=; files=1; unshipped=0
for a in "$@"; do
  case $a in --no-files) files=0 ;; --unshipped) unshipped=1 ;; -*) usage ;; *) [ -z "$repo" ] || usage; repo=$a ;; esac
done
printf '%s\n' "$repo" | grep -qxE '[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+' || usage
[ "$unshipped" = 0 ] || [ "$files" = 1 ] || usage
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-sweep.XXXXXX") || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
failed=0
if [ "$unshipped" = 1 ]; then
  # read_to <file> <api path> <jq filter>: every page into the file, three reads in all; a read that fails stops with 3.
  # shellcheck disable=SC2329  # called through read_again
  read_once() { kit_gh api "$2" --paginate -q "$3" >"$1" 2>"$T/err" </dev/null; }
  read_to() { read_again read_once "$@" || { echo "$kit_name: $repo: cannot read $2 ($(head -1 "$T/err"))" >&2; exit 3; }; }
  read_to "$T/default" "repos/$repo" '.default_branch'
  read_to "$T/branches" "repos/$repo/branches?per_page=100" '.[] | [.name, .commit.sha] | @tsv'
  read_to "$T/pulls" "repos/$repo/pulls?state=all&per_page=100" '.[] | [.number, .head.ref, (.head.repo.full_name // "")] | @tsv'
  # shellcheck disable=SC2016  # a jq filter: $n is jq's, not the shell's
  read_to "$T/records" "repos/$repo/issues/comments?per_page=100" \
    '.[] | (.issue_url | split("/") | last) as $n | (.body // "" | split("\n")[] | select(startswith("kit-ship: head=")) | [$n, (split(" ")[1] | ltrimstr("head="))] | @tsv)'
  [ -s "$T/default" ] || { echo "$kit_name: $repo: no default branch read" >&2; exit 3; }
  # A branch is shipped when a pull request of that branch holds a record of its head commit.
  awk -F'\t' -v r="$repo" -v d="$(head -1 "$T/default")" '
    FILENAME ~ /records$/ { rec[$1 "\t" $2] = 1; next }
    FILENAME ~ /pulls$/ { if (tolower($3) == tolower(r)) prs[$2] = prs[$2] " " $1; next }
    $1 != d { n = split(prs[$1], p, " "); s = 0; for (i = 1; i <= n; i++) if ((p[i] "\t" $2) in rec) s = 1
      if (!s) print r "\tunshipped-branch\t" $1 "\t" $2 }' "$T/records" "$T/pulls" "$T/branches" >"$T/hits"
  cat "$T/hits"
  [ -s "$T/hits" ] && exit 1
  exit 0
fi
# The private words, as check-private.sh reads them.
{ org_all | word_rows; env_word_rows; } >"$T/words"
org_all | allow_path_rows >"$T/apath"
[ -s "$T/words" ] || die "no private.word row and no PRIVATE_WORDS_TEXT: the sweep would look for no word"

# fetch_once <api path> <jq filter>: one read of every page into $T/got; read_again makes it three reads in all.
# shellcheck disable=SC2329  # called through read_again
fetch_once() { kit_gh api "$1" --paginate -q "$2 | @tsv" >"$T/got" 2>"$T/err" </dev/null; }
# fetch <kind> <api path> <jq filter>: lines "<kind><tab><ref><tab><text>" into $T/lines; a failed read is said.
# The filter gives [ref, text] pairs, text one line each (@tsv escapes tabs).
fetch() {
  if read_again fetch_once "$2" "$3"; then
    awk -v k="$1" '{ print k "\t" $0 }' "$T/got" >>"$T/lines"
  else echo "$kit_name: $repo: cannot read $1 ($(head -1 "$T/err"))" >&2; failed=1; fi
}
lines='(.body // "") | split("\n")[]'
: >"$T/lines"
fetch pr "repos/$repo/pulls?state=all&per_page=100" \
  ".[] | . as \$p | ([\"#\(.number)\", \"t:\" + (.title // \"\")], [\"#\(.number)\", \"h:\" + (.head.ref // \"\")], ($lines | [\"#\(\$p.number)\", \"b:\" + .]))"
fetch issue "repos/$repo/issues?state=all&per_page=100" \
  ".[] | select(.pull_request | not) | . as \$p | ([\"#\(.number)\", \"t:\" + (.title // \"\")], ($lines | [\"#\(\$p.number)\", \"b:\" + .]))"
fetch release "repos/$repo/releases?per_page=100" \
  ".[] | . as \$p | ([.tag_name, \"t:\" + (.name // \"\")], ($lines | [\$p.tag_name, \"b:\" + .]))"
fetch branch "repos/$repo/branches?per_page=100" '.[] | [.name, "t:" + .name]'
# Comments, but the ship records that ship.sh posts, and the texts of reviews.
words='(.body // "") | split("\n")[] | select(startswith("kit-ship: head=") | not)'
fetch comment "repos/$repo/issues/comments?per_page=100" \
  ".[] | (.issue_url | split(\"/\") | last) as \$n | $words | [\"#\" + \$n, \"b:\" + .]"
fetch review-comment "repos/$repo/pulls/comments?per_page=100" \
  ".[] | (.pull_request_url | split(\"/\") | last) as \$n | $words | [\"#\" + \$n, \"b:\" + .]"
# shellcheck disable=SC2013  # numbers, one word each
for n in $(awk -F'\t' '$1 == "pr" { sub(/^#/, "", $2); print $2 }' "$T/lines" | sort -u); do
  fetch review "repos/$repo/pulls/$n/reviews?per_page=100" ".[] | $words | [\"#$n\", \"b:\" + .]"
done
# refs/archive/ is often absent: GitHub answers 404 then, which is no failure; any other failed read is.
# shellcheck disable=SC2329  # called through read_again
archive_once() {
  fetch_once "repos/$repo/git/matching-refs/archive" '.[] | [.ref, "t:" + .ref]' && return 0
  grep -q 'HTTP 404' "$T/err" && : >"$T/got"
}
if read_again archive_once; then awk '{ print "archive-ref\t" $0 }' "$T/got" >>"$T/lines"
else echo "$kit_name: $repo: cannot read archive-ref ($(head -1 "$T/err"))" >&2; failed=1; fi
# Kinds: pr + "t:" is pr-title, "h:" pr-branch, "b:" pr-body; a branch or ref is one kind.
awk -F'\t' 'BEGIN { OFS = "\t" } { k = $1; x = substr($3, 1, 2); t = substr($3, 3)
  if (k == "pr" || k == "issue" || k == "release") k = k (x == "t:" ? "-title" : x == "h:" ? "-branch" : "-body")
  print k, $2, t }' "$T/lines" >"$T/all"

if [ "$files" = 1 ]; then
  if GIT_TERMINAL_PROMPT=0 git clone -q --depth 1 --no-tags "https://github.com/$repo.git" "$T/src" 2>"$T/err" </dev/null; then
    skip='(^|/)(package-lock\.json|pnpm-lock\.yaml|yarn\.lock|go\.sum|[^/]*\.lock|Package\.resolved)$|\.min\.(js|css)$|\.svg$'
    git -C "$T/src" ls-files | grep -cE "$skip" | awk -v r="$repo" -v k="$kit_name" '$1 > 0 { print k ": " r ": " $1 " lock, minified or SVG files left out" }' >&2 || true
    # -I leaves binary files out; every text line. -z ends the path and the line number with a NUL, as a path may hold
    # a colon; the NULs become tabs. grep exits 1 when it matches no line, more when it could not read.
    g=0; git -C "$T/src" grep -z -I -n -e '' -- . ':(exclude,glob)**/package-lock.json' ':(exclude,glob)**/pnpm-lock.yaml' \
      ':(exclude,glob)**/yarn.lock' ':(exclude,glob)**/go.sum' ':(exclude,glob)**/*.lock' ':(exclude,glob)**/Package.resolved' \
      ':(exclude,glob)**/*.min.js' ':(exclude,glob)**/*.min.css' ':(exclude,glob)**/*.svg' >"$T/grep" 2>"$T/err" || g=$?
    { [ "$g" -le 1 ] && [ ! -s "$T/err" ]; } || { echo "$kit_name: $repo: cannot read its files ($(head -1 "$T/err"))" >&2; failed=1; }
    LC_ALL=C tr '\000' '\t' <"$T/grep" |
      LC_ALL=C awk '{ i = index($0, "\t"); p = substr($0, 1, i - 1); r = substr($0, i + 1); j = index(r, "\t")
        printf "file\t%s:%s\t%s\n", p, substr(r, 1, j - 1), substr(r, j + 1) }' >>"$T/all"
  else echo "$kit_name: $repo: cannot clone it ($(head -1 "$T/err"))" >&2; failed=1; fi
fi

# Scan: the text column, one hit per line out, mapped back to kind and ref by line number.
cut -f3- "$T/all" >"$T/text"
LC_ALL=C; export LC_ALL  # byte-wise: a file in another encoding must not stop awk or grep
id_hits "$T/text" >"$T/ids" || exit 3
awk -F'\t' -v r="$repo" 'NR == FNR { k[FNR] = $1; f[FNR] = $2; next } { print r "\t" k[$1] "\t" f[$1] "\trow ID\t" $2 }' "$T/all" "$T/ids" >"$T/hits"
while IFS="$tab" read -r n w; do
  { grep -noiE -e "$w" "$T/text" 2>/dev/null || true; } >"$T/w"
  awk -v n="$n" -v r="$repo" 'NR == FNR { split($0, a, "\t"); k[FNR] = a[1]; f[FNR] = a[2]; next }
    { i = index($0, ":"); l = substr($0, 1, i - 1); print r "\t" k[l] "\t" f[l] "\tprivate word " n "\t" substr($0, i + 1) }' "$T/all" "$T/w" >>"$T/hits"
done <"$T/words"
# allowed <path> <matched text>: a row private.allow_path.* (allow_path_rows in lib.sh) allows this text in this file.
allowed() {
  while IFS='	' read -r a_repo a_glob a_names; do
    [ "$a_repo" = "$(printf '%s' "$repo" | tr '[:upper:]' '[:lower:]')" ] || continue
    # shellcheck disable=SC2254  # the glob of the row is a pattern on purpose
    case $1 in $a_glob) ;; *) continue ;; esac
    allow_whole "$2" "$a_names" && return 0
  done <"$T/apath"
  return 1
}
if [ -s "$T/apath" ]; then
  set -f
  : >"$T/kept"
  while IFS= read -r h; do
    case $h in *"	file	"*"	private word "*) ;; *) printf '%s\n' "$h" >>"$T/kept"; continue ;; esac
    ref=$(printf '%s\n' "$h" | cut -f3); txt=$(printf '%s\n' "$h" | cut -f5-)
    allowed "${ref%:*}" "$txt" || printf '%s\n' "$h" >>"$T/kept"
  done <"$T/hits"
  set +f
  mv "$T/kept" "$T/hits"
fi
sort -u "$T/hits"
[ "$failed" = 0 ] || exit 3
[ -s "$T/hits" ] && exit 1
exit 0
