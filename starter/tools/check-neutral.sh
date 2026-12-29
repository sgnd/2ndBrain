#!/bin/sh
# check-neutral.sh: the neutral-words gate. Fails when a short text (a branch name, a pull request title), a file (a
# pull request text) or a commit message holds a word that describes a fault. GitHub keeps every old title of a pull
# request in its public timeline, readable without sign-in, so a fix on a public repository is worded neutrally from
# the first push, and the detail goes in the private issue. ship.sh runs it in a public repository only.
# Usage: sh check-neutral.sh [--name <text> ...] [--file <path> ...] [--commits <range>]
# The words (case does not matter; a word starts and ends at a letter or digit that is not part of it; "*" is any
# ending; the words of a two-word entry may be joined by spaces, "-" or "_"). This list is the one place they live:
#   security  vulnerab*  exploit*  CVE-<number>  inject*  XSS  CSRF  SSRF  RCE  bypass*  privilege escalation
#   path traversal  overflow*  leak*  unauthori*  auth bypass  sandbox escape  secret exposed
# Each hit is printed as "<where>:<line>: <word>"; a commit is named by its short hash.
# On a line "Skills read: <names>" the names of skills that exist (a folder with a SKILL.md in the kit's skills/ or in
# org.skills_dir) are skipped, so a skill named for an area passes; every other word there is read.
# A false positive (a CSS "overflow", a "leak" in a test of memory use): set KIT_NEUTRAL_OK=<reason> for that one run.
# The gate then passes, and prints "neutral words allowed: <reason>" with the hits, so the run log says why.
# Reads only. Needs: git, grep, sed, tr. Exit: 0 clean (or allowed), 1 a word found, 2 usage error.
set -eu
words='security|vulnerab[[:alnum:]]*|exploit[[:alnum:]]*|cve-[0-9]+(-[0-9]+)*|inject[[:alnum:]]*|xss|csrf|ssrf|rce|bypass[[:alnum:]]*|privilege[ _-]+escalation|path[ _-]+traversal|overflow[[:alnum:]]*|leak[[:alnum:]]*|unauthori[[:alnum:]]*|auth[ _-]+bypass|sandbox[ _-]+escape|secret[ _-]+exposed'
usage() { echo "usage: sh check-neutral.sh [--name <text> ...] [--file <path> ...] [--commits <range>]" >&2; exit 2; }
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-neutral.XXXXXX") || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
: >"$T/hits"
# skills: the names of the skills that exist: the folders with a SKILL.md in the kit's own skills/ and in
# org.skills_dir of the organization file (when it can be read). Only these names are skipped on a Skills read line.
here=$(cd "$(dirname "$0")" && pwd)
sdirs="$here/../../skills $( (. "$here/lib.sh"; org org.skills_dir "") 2>/dev/null || true)"
skills=
for sd in $sdirs; do
  [ -d "$sd" ] || continue
  for sk in "$sd"/*/SKILL.md; do [ -f "$sk" ] || continue; sk=${sk%/SKILL.md}; skills="$skills ${sk##*/}"; done
done
skills=$(printf '%s' "$skills" | tr "[:upper:]" "[:lower:]")
# scan <where> <file>: one line per hit, in lower case. On a line "Skills read: <names>" a word that names a skill that
# exists (skills above, such as audit-security) is not read: a name is no description of a fault. Any other word is,
# also one joined by "-" that no skill folder holds.
scan() {
  tr '[:upper:]' '[:lower:]' <"$2" | awk -v sk="$skills" 'BEGIN { n = split(sk, a, " "); for (k = 1; k <= n; k++) known[a[k]] = 1 }
    /^[[:blank:]*_]*skills read[*_]*:/ { i = index($0, ":"); r = substr($0, i + 1); o = ""
      while (match(r, /[a-z0-9]+(-[a-z0-9]+)+/)) { w = substr(r, RSTART, RLENGTH)
        o = o substr(r, 1, RSTART - 1) ((w in known) ? "" : w); r = substr(r, RSTART + RLENGTH) }
      $0 = substr($0, 1, i) o r } { print }' | grep -noE "(^|[^[:alnum:]])($words)([^[:alnum:]]|\$)" |
    sed -E "s/^([0-9]+):[^[:alnum:]]?/$1:\\1: /; s/[^[:alnum:]]\$//" >>"$T/hits" || true
}
n=0
while [ $# -gt 0 ]; do
  case $1 in
    --name) [ $# -ge 2 ] || usage; n=$((n + 1)); printf '%s\n' "$2" >"$T/n$n"; scan "name #$n" "$T/n$n"; shift 2 ;;
    --file) [ $# -ge 2 ] || usage; [ -r "$2" ] || { echo "check-neutral.sh: cannot read $2" >&2; exit 1; }
      scan "${2##*/}" "$2"; shift 2 ;;
    --commits) [ $# -ge 2 ] || usage
      git rev-list "$2" >"$T/shas" || { echo "check-neutral.sh: cannot list the commits $2" >&2; exit 1; }
      while read -r c; do git log -1 --format=%B "$c" >"$T/c"; scan "commit $(git rev-parse --short "$c")" "$T/c"; done <"$T/shas"
      shift 2 ;;
    *) usage ;;
  esac
done
[ -s "$T/hits" ] || exit 0
cat "$T/hits"
if [ -n "${KIT_NEUTRAL_OK:-}" ]; then echo "neutral words allowed: $KIT_NEUTRAL_OK"; exit 0; fi
echo "a word above describes a fault: GitHub keeps every old pull request title in its public timeline, so word it neutrally and put the detail in the private issue (a false positive: KIT_NEUTRAL_OK=<reason>)"
exit 1
