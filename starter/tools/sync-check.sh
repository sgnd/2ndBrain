#!/bin/sh
# sync-check.sh: walks every link of the chain and prints what does not agree, one line each, then a SUMMARY.
# Usage: sh sync-check.sh [--summary]
#   Run it in a checkout of the repository; the list and the repository come from ORGANIZATION.md.
# Mismatches, in this order:
#   duplicate-id            one ID on two rows
#   done-row-open-issue     the row is done or dropped, its issue is still open
#   open-row-closed-issue   the row is open, every issue it links is closed
#   issue-without-row       an open issue that no row links and whose title names no row
#   open-row-merged-pr      a merged pull request names the row (or its issue), the row is still open and does
#                           not record that pull request
#   merged-pr-without-row   a merged pull request names no row and no issue of a row (only pull requests above
#                           products.<name>.since_pr, the last one before you adopted the kit)
#   done-row-without-pr     a done row that names no pull request ("/pull/<n>") and does not say "no pull request"
#                           (not checked when products.<name>.done_row_needs_pr is no)
#   tag-without-release     a vX.Y.Z tag on origin with no release entry
#   (an issue whose row is in a list named by products.<name>.also_lists is not an issue-without-row)
#   release-without-rollback  a release entry whose notes have no "Rollback:" line (only releases newer than
#                           products.<name>.since_release, the last one before you adopted the kit)
# Reads only: the list, git ls-remote, and gh calls that list or view.
# Exit: 0 in sync, 1 a mismatch, 2 something could not be read (then nothing is called "in sync").
set -u
. "$(dirname "$0")/lib.sh"
summary=0
for a in "$@"; do case $a in --summary) summary=1 ;; *) echo "usage: sh sync-check.sh [--summary]" >&2; exit 2 ;; esac; done
R=$(repo) || exit 2
since=$(pkey since_pr 0) || exit 2
needpr=$(pkey done_row_needs_pr yes) || exit 2
sincerel=$(pkey since_release "") || exit 2
case $sincerel in ''|v[0-9]*.[0-9]*.[0-9]*) ;; *) echo "$kit_name: products.<name>.since_release is \"$sincerel\": write a version such as v1.2.3" >&2; exit 2 ;; esac
# upto <version> <version>: true when the first is not newer than the second (numbers compared part by part).
upto() { awk -v a="$1" -v b="$2" 'BEGIN { sub(/^v/, "", a); sub(/^v/, "", b); split(a, x, "."); split(b, y, "."); for (i = 1; i <= 3; i++) { if (x[i] + 0 < y[i] + 0) exit 0; if (x[i] + 0 > y[i] + 0) exit 1 } exit 0 }'; }
case $needpr in yes|no) ;; *) echo "$kit_name: products.<name>.done_row_needs_pr is \"$needpr\": write yes or no" >&2; exit 2 ;; esac
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-sync.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
cant() { echo "SUMMARY $R: NOT CHECKED ($*)"; exit 2; }
rows >"$T/rows" || cant "cannot read the list"
# Rows kept in another list (products.<name>.also_lists): their IDs and issues, so an issue of this repository
# whose row is there is not reported as having no row. Nothing else is read from those lists.
: >"$T/others"
also=$(pkey also_lists "") || exit 2
for l in $(printf '%s' "$also" | tr ',' ' '); do
  case $l in /*) ;; *) l="$(org org.notes_dir "")/$l" ;; esac
  [ -f "$l" ] || { echo "$kit_name: products.<name>.also_lists names $l, which is not a file" >&2; exit 2; }
  rows "$l" | cut -f1,3 | tr '\t' '\n' >>"$T/others" || cant "cannot read the list $l"
done
kit_gh issue list -R "$R" --state all --limit 1000 --json number,state,title \
  -q '.[] | "\(.number)\t\(.state)\t\(.title)"' >"$T/issues" || cant "cannot read the issues"
kit_gh pr list -R "$R" --state merged --limit 200 --json number,body \
  -q '.[] | "\(.number)\t\(.body | gsub("[\r\n\t]+"; " "))"' >"$T/merged" || cant "cannot read the pull requests"
kit_gh release list -R "$R" --limit 200 --json tagName -q '.[].tagName' >"$T/releases" || cant "cannot read the releases"
git ls-remote --tags origin >"$T/refs" 2>/dev/null || cant "cannot read the tags of origin"
sed -n 's#.*refs/tags/\(v[0-9]*\.[0-9]*\.[0-9]*\)$#\1#p' "$T/refs" | sort -u >"$T/tags"
: >"$T/out"
# shellcheck disable=SC2013  # tag names hold no spaces
for v in $(cat "$T/releases"); do
  if [ -n "$sincerel" ] && upto "$v" "$sincerel"; then continue; fi
  kit_gh release view "$v" -R "$R" --json body -q .body >"$T/rel" || cant "cannot read the release $v"
  grep -qE '^Rollback: *[^ ]' "$T/rel" || printf 'release-without-rollback\t%s\tthe notes have no Rollback: line\n' "$v" >>"$T/out"
done
# shellcheck disable=SC2013
for v in $(cat "$T/tags"); do grep -qx "$v" "$T/releases" || printf 'tag-without-release\t%s\tno release entry\n' "$v" >>"$T/out"; done

awk -F'\t' -v R="$R" -v since="$since" -v needpr="$needpr" -v OUT="$T/out" -v others="$(tr '\n' ' ' <"$T/others")" '
  BEGIN { m0 = split(others, oo, " "); for (q = 1; q <= m0; q++) other[oo[q]] = 1 }
  FILENAME == ARGV[1] { n[$1]++; st[$1] = $2; iss[$1] = $3; stat[$1] = $4; if ($3 ~ /#[0-9]+$/) byissue[$3] = $1; next }
  FILENAME == ARGV[2] { ist[R "#" $1] = $2; ttl[R "#" $1] = $3; next }
  {
    pr = $1; body = $2; named = ""
    t = body
    while (match(t, /[Rr]ow: *[A-Z][A-Z]?[A-Z]?(-[A-Z][A-Z]?[A-Z]?)?[0-9]+/)) { r = substr(t, RSTART, RLENGTH); sub(/^[Rr]ow: */, "", r); named = named " " r; t = substr(t, RSTART + RLENGTH) }
    t = body
    while (match(t, /([Cc]loses|[Ff]ixes|[Rr]esolves|[Rr]efs) +#[0-9]+/)) { r = substr(t, RSTART, RLENGTH); sub(/^[A-Za-z]+ +/, "", r); if ((R r) in byissue) named = named " " byissue[R r]; t = substr(t, RSTART + RLENGTH) }
    m = split(named, ids, " "); hit = 0
    for (k = 1; k <= m; k++) {
      id = ids[k]; if (!(id in st)) continue
      hit = 1
      if (st[id] != "done" && st[id] != "dropped" && stat[id] !~ ("/pull/" pr "([^0-9]|$)"))
        print "open-row-merged-pr\t" id "\tpull request #" pr " merged; the row is still open" >> OUT
    }
    if (!hit && pr + 0 > since + 0) print "merged-pr-without-row\t#" pr "\tnames no row and no issue of a row" >> OUT
  }
  END {
    for (id in n) {
      if (n[id] > 1) print "duplicate-id\t" id "\ton " n[id] " rows" >> OUT
      i = iss[id]; s = (i in ist) ? ist[i] : ""
      if ((st[id] == "done" || st[id] == "dropped") && s == "OPEN") print "done-row-open-issue\t" id "\t" i " is open" >> OUT
      if (st[id] != "done" && st[id] != "dropped" && s == "CLOSED") print "open-row-closed-issue\t" id "\t" i " is closed" >> OUT
      if (needpr == "yes" && st[id] == "done" && stat[id] !~ /\/pull\/[0-9]/ && tolower(stat[id]) !~ /no pull request/) print "done-row-without-pr\t" id "\tthe row names no pull request" >> OUT
    }
    for (k in ist) {
      if (ist[k] != "OPEN" || (k in byissue)) continue
      t = ttl[k]; if (match(t, /^[A-Z][A-Z]?[A-Z]?(-[A-Z][A-Z]?[A-Z]?)?[0-9]+:/) && (substr(t, 1, RLENGTH - 1) in st)) continue
      if ((k in other) || (match(t, /^[^:]+:/) && (substr(t, 1, RLENGTH - 1) in other))) continue
      print "issue-without-row\t" k "\tno row links it" >> OUT
    }
  }' "$T/rows" "$T/issues" "$T/merged"

total=0; line="SUMMARY $R:"
for g in duplicate-id done-row-open-issue open-row-closed-issue issue-without-row open-row-merged-pr merged-pr-without-row done-row-without-pr tag-without-release release-without-rollback; do
  c=$(awk -F'\t' -v g="$g" '$1 == g' "$T/out" | wc -l | tr -d ' ')
  total=$((total + c)); [ "$c" = 0 ] || line="$line $g=$c"
  [ "$summary" = 1 ] || awk -F'\t' -v g="$g" '$1 == g { print g " " $2 ": " $3 }' "$T/out" | sort
done
if [ "$total" = 0 ]; then echo "$line in sync"; exit 0; fi
echo "$line: NOT IN SYNC ($total)"; exit 1
