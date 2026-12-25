#!/bin/sh
# sync-check.sh: walks every link of the chain and prints what does not agree, one line each, then a SUMMARY.
# Usage: sh sync-check.sh [--summary]
#   Run it anywhere: the repository is the product's (KIT_PRODUCT, or the origin of the folder you are in when it is
#   not set), and every read of GitHub names that repository, so the folder does not change what is read.
# Mismatches, in this order:
#   duplicate-id            one ID on two rows
#   bare-issue-address      an issue address right after an "Issue: <address>" of a row's text, with only blanks,
#                           commas or semicolons between, and no "Issue:" word of its own: the row does not link it
#   done-row-open-issue     the row is done or dropped, an issue it links is still open (one line for each; a row may
#                           link several issues, see docs/planned-work.md)
#   open-row-closed-issue   the row is open, every issue it links is closed
#                           (only the issues of this repository are read: an issue of another repository is never
#                           known as closed or open, and the "in sync" line says how many rows link one)
#   issue-without-row       an open issue that no row links and whose title names no row
#   open-row-merged-pr      a merged pull request names the row (or closes its issue; "Refs #n" only links it), the
#                           row is still open and does not record that pull request (its address with this owner and
#                           repository, in any letter case: the same number in another repository is another one)
#   merged-pr-without-row   a merged pull request names no row, no issue of a row and no "Row: none, <reason>" line, as
#                           ship.sh reads it (only pull requests above products.<name>.since_pr, the last one before you
#                           adopted the kit)
#   done-row-without-pr     a done row that names no pull request ("/pull/<n>") and does not say "no pull request"
#                           (not checked when products.<name>.done_row_needs_pr is no)
#   tag-without-release     a vX.Y.Z tag of the repository with no release entry (only tags above
#                           products.<name>.since_release)
#   (an issue whose row is in a list named by products.<name>.also_lists is not an issue-without-row; the names are
#   separated by commas only, so a path may hold a space; a list that cannot be read is NOT CHECKED)
#   release-without-rollback  a release entry whose notes have no "Rollback:" line (only releases newer than
#                           products.<name>.since_release, the last one before you adopted the kit, written exactly
#                           vX.Y.Z; a release whose own tag is not vX.Y.Z is always asked)
#   stale-pr                an open pull request opened more than products.<name>.stale_pr_days days ago (default 7)
#                           with no commit in those days; off with stale_pr_days off (a whole number, leading zeros
#                           allowed). Only commits count as an update: a comment or a review does not. A draft
#                           counts like any other pull request. Days are UTC dates. The last commit is the newest one
#                           of the pull request, however many it has. At most KIT_OPEN_PR_LIMIT (default 1000)
#                           open pull requests are read; the "cannot see" text says so when that is reached
#   release-not-known       the newest vX.Y.Z tag has no notice note in products.<name>.release_notice_dir (a note
#                           whose file name holds the version and the word "notice"; not asked for a tag up to
#                           since_release), or a file named by a products.<name>.release_pin.<n> row still says another
#                           version (asked whatever since_release says). Not set: not checked
# Then one line with the open Dependabot alerts of the repository by severity, or "unknown" when they are off or cannot
# be read (alerts_line in lib.sh), right before the SUMMARY, also with --summary. It is no mismatch and changes no exit
# code; unknown alerts are named in what the "in sync" line cannot see.
# Reads only: the list, the notice folder, and gh calls that list, view or read (gh api GET).
# Exit: 0 in sync, 1 a mismatch, 2 something could not be read (then nothing is called "in sync").
# The "in sync" line says what the check cannot see.
set -u
. "$(dirname "$0")/lib.sh"
summary=0
for a in "$@"; do case $a in --summary) summary=1 ;; *) echo "usage: sh sync-check.sh [--summary]" >&2; exit 2 ;; esac; done
R=$(repo) || exit 2
since=$(pkey since_pr 0) || exit 2
needpr=$(pkey done_row_needs_pr yes) || exit 2
sincerel=$(pkey since_release "") || exit 2
# is_version <text>: exactly vX.Y.Z, digits only (v1.2.3-rc1 and v1.2.3.4 are not).
is_version() { printf '%s\n' "$1" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$'; }
if [ -n "$sincerel" ] && ! is_version "$sincerel"; then
  echo "$kit_name: products.<name>.since_release is \"$sincerel\": write a version such as v1.2.3 (digits only, nothing after the third number)" >&2; exit 2
fi
# upto <version> <version>: true when the first is not newer than the second (numbers compared part by part).
upto() { awk -v a="$1" -v b="$2" 'BEGIN { sub(/^v/, "", a); sub(/^v/, "", b); split(a, x, "."); split(b, y, "."); for (i = 1; i <= 3; i++) { if (x[i] + 0 < y[i] + 0) exit 0; if (x[i] + 0 > y[i] + 0) exit 1 } exit 0 }'; }
case $needpr in yes|no) ;; *) echo "$kit_name: products.<name>.done_row_needs_pr is \"$needpr\": write yes or no" >&2; exit 2 ;; esac
staledays=$(pkey stale_pr_days 7) || exit 2
# A whole number of days above 0, or off; leading zeros are allowed (07 is 7, 00 is not above 0).
case $staledays in
  off) ;;
  ''|*[!0-9]*) badstale=1 ;;
  *[1-9]*) ;;
  *) badstale=1 ;;
esac
[ -z "${badstale:-}" ] || { echo "$kit_name: products.<name>.stale_pr_days is \"$staledays\": write a whole number of days above 0, or off" >&2; exit 2; }
openlimit=${KIT_OPEN_PR_LIMIT:-1000}
case $openlimit in ''|*[!0-9]*|0*) echo "$kit_name: KIT_OPEN_PR_LIMIT is \"$openlimit\": write a whole number above 0" >&2; exit 2 ;; esac
# days_back <YYYY-MM-DD> <days>: the date that many days earlier (civil calendar, no date(1) options that differ by system).
days_back() {
  awk -v d="$1" -v n="$2" 'BEGIN {
    split(d, a, "-"); y = a[1] + 0; m = a[2] + 0; dd = a[3] + 0
    if (m <= 2) y--
    era = int(y / 400); yoe = y - era * 400; mp = (m + 9) % 12; doy = int((153 * mp + 2) / 5) + dd - 1
    z = era * 146097 + yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy - n
    era = int(z / 146097); doe = z - era * 146097
    yoe = int((doe - int(doe / 1460) + int(doe / 36524) - int(doe / 146096)) / 365)
    y = yoe + era * 400; doy = doe - (365 * yoe + int(yoe / 4) - int(yoe / 100)); mp = int((5 * doy + 2) / 153)
    dd = doy - int((153 * mp + 2) / 5) + 1; m = (mp < 10) ? mp + 3 : mp - 9; if (m <= 2) y++
    printf "%04d-%02d-%02d\n", y, m, dd }'
}
# notes_path <path>: "~/" is the home folder; a path that is not absolute starts at org.notes_dir.
notes_path() {
  # shellcheck disable=SC2088  # "~/" is matched as text on purpose: a value read from the file is not expanded
  case $1 in "~/"*) printf '%s\n' "$HOME/${1#"~/"}"; return 0 ;; /*) printf '%s\n' "$1"; return 0 ;; esac
  _n=$(org org.notes_dir "")
  # shellcheck disable=SC2088
  case $_n in "~/"*) _n="$HOME/${_n#"~/"}" ;; esac
  if [ -n "$_n" ]; then printf '%s\n' "$_n/$1"; else printf '%s\n' "$1"; fi
}
noticedir=$(pkey release_notice_dir "") || exit 2
if [ -n "$noticedir" ]; then
  noticedir=$(notes_path "$noticedir")
  [ -d "$noticedir" ] || { echo "$kit_name: products.<name>.release_notice_dir names $noticedir, which is not a folder" >&2; exit 2; }
fi
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-sync.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
# products.<name>.release_pin.<n>: owner/repo|path|pattern. The first line of that file that matches the pattern
# (grep -E) holds the version the consumer pins. In the organization file a pipe is written \|.
P=$(product) || exit 2
org_all | awk -F'\t' -v pre="products.$P.release_pin." 'index($1, pre) == 1 && substr($1, length(pre) + 1) ~ /^[0-9]+$/ { print $1 "\t" $2 }' >"$T/pins"
badpin=$(awk -F'\t' '{ n = split($2, a, "|"); if (n != 3 || a[1] !~ /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/ || a[2] == "" || a[3] == "") { print $1; exit } }' "$T/pins")
[ -z "$badpin" ] || { echo "$kit_name: $badpin must read owner/repo|path|pattern (a pipe is written \\| in the organization file; the pattern holds no pipe)" >&2; exit 2; }
cant() { echo "SUMMARY $R: NOT CHECKED ($*)"; exit 2; }
rows >"$T/rows" || cant "cannot read the list"
# Rows kept in another list (products.<name>.also_lists): their IDs and every issue they link (the last field of
# rows.awk), so an issue of this repository whose row is there is not reported as having no row. Nothing else is read
# from those lists.
: >"$T/others"
also=$(pkey also_lists "") || exit 2
# The names are separated by commas only (a path may hold a space); blanks around a name are trimmed.
printf '%s\n' "$also" | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' >"$T/alsolists"
while IFS= read -r l; do
  [ -n "$l" ] || continue
  case $l in /*) ;; *) l="$(org org.notes_dir "")/$l" ;; esac
  [ -f "$l" ] || { echo "$kit_name: products.<name>.also_lists names $l, which is not a file" >&2; exit 2; }
  # The rows go to a file first: the status of a pipeline is that of its last command, and would hide a failed read.
  ( rows "$l" ) >"$T/alsorows" || cant "cannot read the list $l"
  cut -f1,7 "$T/alsorows" | tr -s '\t ' '\n' >>"$T/others"
done <"$T/alsolists"
kit_gh issue list -R "$R" --state all --limit 1000 --json number,state,title \
  -q '.[] | "\(.number)\t\(.state)\t\(.title)"' >"$T/issues" || cant "cannot read the issues"
kit_gh pr list -R "$R" --state merged --limit 200 --json number,body \
  -q '.[] | "\(.number)\t\(.body | gsub("\r"; "") | gsub("\t"; " ") | gsub("\n"; "\u001f"))"' >"$T/merged" || cant "cannot read the pull requests"
kit_gh release list -R "$R" --limit 200 --json tagName -q '.[].tagName' >"$T/releases" || cant "cannot read the releases"
# The tags of the repository itself, not of the folder: a repository with no tag gives an empty list. A repository
# with no commit at all answers "Git Repository is empty. (HTTP 409)": it has no tags, so that answer alone is an empty
# list. Every other failure is NOT CHECKED.
if ! kit_gh api "repos/$R/git/matching-refs/tags/v" --paginate -q '.[].ref' >"$T/refs" 2>"$T/referr"; then
  if grep -q 'Git Repository is empty\. (HTTP 409)' "$T/referr"; then : >"$T/refs"
  else cat "$T/referr" >&2; cant "cannot read the tags of $R"; fi
fi
sed -n 's#.*refs/tags/\(v[0-9]*\.[0-9]*\.[0-9]*\)$#\1#p' "$T/refs" | sort -u >"$T/tags"
: >"$T/out"
# shellcheck disable=SC2013  # tag names hold no spaces
for v in $(cat "$T/releases"); do
  if [ -n "$sincerel" ] && is_version "$v" && upto "$v" "$sincerel"; then continue; fi
  kit_gh release view "$v" -R "$R" --json body -q .body >"$T/rel" || cant "cannot read the release $v"
  grep -qE '^Rollback: *[^ ]' "$T/rel" || printf 'release-without-rollback\t%s\tthe notes have no Rollback: line\n' "$v" >>"$T/out"
done
# shellcheck disable=SC2013
for v in $(cat "$T/tags"); do
  if [ -n "$sincerel" ] && upto "$v" "$sincerel"; then continue; fi
  grep -qx "$v" "$T/releases" || printf 'tag-without-release\t%s\tno release entry\n' "$v" >>"$T/out"; done

# stale-pr: an open pull request opened before the cutoff day with no commit since then. Commits are asked for one pull
# request at a time, and only for the old ones (asking for the commits of all of them at once exceeds GitHub's node limit).
cutnote=
if [ "$staledays" != off ]; then
  # The dates of the host are UTC, so today is the UTC date.
  cutoff=$(days_back "${KIT_DATE:-$(date -u +%Y-%m-%d)}" "$staledays")
  kit_gh pr list -R "$R" --state open --limit "$openlimit" --json number,createdAt,title \
    -q '.[] | "\(.number)\t\(.createdAt)\t\(.title)"' >"$T/open" || cant "cannot read the open pull requests"
  if [ "$(wc -l <"$T/open" | tr -d ' ')" -ge "$openlimit" ]; then
    cutnote="only the newest $openlimit open pull requests were read (KIT_OPEN_PR_LIMIT), so an older one is not checked"
    echo "$kit_name: $cutnote" >&2
  fi
  while IFS=$(printf '\t') read -r n created title; do
    [ -n "$n" ] || continue
    awk -v a="${created%%T*}" -v b="$cutoff" 'BEGIN { exit !(a < b) }' || continue
    case $n in *[!0-9]*) cant "the open pull request list gave \"$n\" for a number" ;; esac
    # The last commit of the pull request, whatever its length: `gh pr view --json commits` stops at the first 100.
    last=$(kit_gh api graphql -f owner="${R%/*}" -f name="${R#*/}" \
      -f query="query(\$owner: String!, \$name: String!) { repository(owner: \$owner, name: \$name) { pullRequest(number: $n) { commits(last: 1) { nodes { commit { committedDate } } } } } }" \
      -q '.data.repository.pullRequest.commits.nodes[0].commit.committedDate // ""' </dev/null) || cant "cannot read the commits of pull request #$n"
    last=${last%%T*}
    if [ -z "$last" ]; then d="no commit"; elif awk -v a="$last" -v b="$cutoff" 'BEGIN { exit !(a < b) }'; then d="last commit $last"; else continue; fi
    printf 'stale-pr\t#%s\topened %s, %s: %s\n' "$n" "${created%%T*}" "$d" "$title" >>"$T/out"
  done <"$T/open"
fi

# release-not-known: the newest vX.Y.Z tag against its notice note and the pinned versions of the consumers.
# The notice note is asked for only above since_release (a release from before the kit needs none). The pins are read
# against the newest tag whatever since_release says: a consumer that pins an older version is a fact of today.
tag=$(sort -t. -k1.2,1n -k2,2n -k3,3n "$T/tags" | tail -1)
if { [ -n "$noticedir" ] || [ -s "$T/pins" ]; } && [ -n "$tag" ]; then
  ver=${tag#v}; hy=$(printf '%s' "$ver" | tr . -)
  if [ -n "$noticedir" ] && ! { [ -n "$sincerel" ] && upto "$tag" "$sincerel"; }; then
    found=0
    for f in "$noticedir"/*-"$hy"-*notice*.md "$noticedir"/*-v"$hy"-*notice*.md; do [ -f "$f" ] && found=1; done
    [ $found = 1 ] || printf 'release-not-known\t%s\tno notice note for %s in %s\n' "$tag" "$tag" "$noticedir" >>"$T/out"
  fi
  while IFS=$(printf '\t') read -r _ spec; do
    r=${spec%%|*}; rest=${spec#*|}; path=${rest%%|*}; pat=${rest#*|}
    if kit_gh api "repos/$r/contents/$path" -H 'Accept: application/vnd.github.raw+json' >"$T/pin" </dev/null 2>/dev/null; then
      have=$(grep -E -- "$pat" "$T/pin" | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
      [ "$have" = "$ver" ] || printf 'release-not-known\t%s\t%s %s pins %s\n' "$tag" "$r" "$path" "${have:-no version}" >>"$T/out"
    else
      printf 'release-not-known\t%s\t%s %s could not be read\n' "$tag" "$r" "$path" >>"$T/out"
    fi
  done <"$T/pins"
fi

awk -F'\t' -v R="$R" -v since="$since" -v needpr="$needpr" -v OUT="$T/out" -v others="$(tr '\n' ' ' <"$T/others")" '
  # bare: each issue address that follows an "Issue: <address>" of a text with only blanks, commas or semicolons
  # between and no "Issue:" word of its own. rows.awk reads an address only after the word, so the row does not link it.
  function bare(id, g,   a) {
    while (match(g, /[Ii]ssue: *https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/issues\/[0-9]+/)) {
      g = substr(g, RSTART + RLENGTH)
      while (match(g, /^[ ,;]+https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/issues\/[0-9]+/)) {
        a = substr(g, RSTART, RLENGTH); sub(/^[ ,;]+/, "", a); g = substr(g, RSTART + RLENGTH)
        print "bare-issue-address\t" id "\t" a " follows an Issue: address without its own Issue: word, so the row does not link it" >> OUT
      }
    }
  }
  BEGIN { rr = tolower(R); gsub(/[.]/, "[.]", rr) }
  # Issue keys are matched in lower case (GitHub names have no letter case) and printed as written.
  BEGIN { m0 = split(others, oo, " "); for (q = 1; q <= m0; q++) other[tolower(oo[q])] = 1 }
  # $7 holds every issue the row links, separated by spaces.
  FILENAME == ARGV[1] { bare($1, $6); bare($1, $4); n[$1]++; st[$1] = $2; lnk[$1] = $7; stat[$1] = $4; nlk = split($7, ls, " "); for (q = 1; q <= nlk; q++) byissue[tolower(ls[q])] = $1; next }
  FILENAME == ARGV[2] { k = tolower(R "#" $1); ist[k] = $2; ttl[k] = $3; shown[k] = R "#" $1; next }
  {
    pr = $1; body = $2; named = ""; noneok = 0
    # The lines of the text are joined with the unit separator (character 31). "Row: none, <reason>" on a line of its
    # own, with a reason on that line, is the statement that the work has no row (the same reading as ship.sh).
    nl = split(body, ln, sprintf("%c", 31)); gsub(sprintf("%c", 31), " ", body)
    for (q = 1; q <= nl; q++) if (match(ln[q], /^[Rr][Oo][Ww]: */)) {
      l = substr(ln[q], RSTART + RLENGTH)
      if (tolower(l) ~ /^none([,;. ]|$)/) { sub(/^[Nn][Oo][Nn][Ee][,;. ]*/, "", l); if (l != "") noneok = 1 }
    }
    t = body
    # The word after "Row:" runs over every letter, digit and hyphen (the characters of an ID), so "Q42bc" is no row Q42b. It names
    # a row only when it is the ID of one: a word that is not an ID is not in the list.
    while (match(t, /[Rr]ow: *[A-Za-z0-9-]+/)) { r = substr(t, RSTART, RLENGTH); sub(/^[Rr]ow: */, "", r); named = named " " r; t = substr(t, RSTART + RLENGTH) }
    t = body
    while (match(t, /([Cc]loses|[Ff]ixes|[Rr]esolves) +#[0-9]+/)) { r = substr(t, RSTART, RLENGTH); sub(/^[A-Za-z]+ +/, "", r); if (tolower(R r) in byissue) named = named " " byissue[tolower(R r)]; t = substr(t, RSTART + RLENGTH) }
    # "Refs #n" names the issue without closing it: a link, never a row that should be done.
    t = body; hit = 0
    while (match(t, /[Rr]efs +#[0-9]+/)) { r = substr(t, RSTART, RLENGTH); sub(/^[A-Za-z]+ +/, "", r); if (tolower(R r) in byissue) hit = 1; t = substr(t, RSTART + RLENGTH) }
    m = split(named, ids, " ")
    for (k = 1; k <= m; k++) {
      id = ids[k]; if (!(id in st)) continue
      hit = 1
      if (st[id] != "done" && st[id] != "dropped" && tolower(stat[id]) !~ ("github[.]com/" rr "/pull/" pr "([^0-9]|$)"))
        print "open-row-merged-pr\t" id "\tpull request #" pr " merged; the row is still open" >> OUT
    }
    if (!hit && !noneok && pr + 0 > since + 0) print "merged-pr-without-row\t#" pr "\tnames no row and no issue of a row" >> OUT
  }
  END {
    for (id in n) {
      if (n[id] > 1) print "duplicate-id\t" id "\ton " n[id] " rows" >> OUT
      # Each issue the row links: a done row is reported for every one still open; an open row only when all are closed.
      cnt = split(lnk[id], li, " "); nclosed = 0; names = ""
      for (q = 1; q <= cnt; q++) {
        s = (tolower(li[q]) in ist) ? ist[tolower(li[q])] : ""
        if ((st[id] == "done" || st[id] == "dropped") && s == "OPEN") print "done-row-open-issue\t" id "\t" li[q] " is open" >> OUT
        if (s == "CLOSED") nclosed++
        names = names (q > 1 ? ", " : "") li[q]
      }
      if (st[id] != "done" && st[id] != "dropped" && cnt > 0 && nclosed == cnt) print "open-row-closed-issue\t" id "\t" names (cnt > 1 ? " are closed" : " is closed") >> OUT
      if (needpr == "yes" && st[id] == "done" && stat[id] !~ /\/pull\/[0-9]/ && tolower(stat[id]) !~ /no pull request/) print "done-row-without-pr\t" id "\tthe row names no pull request" >> OUT
    }
    for (k in ist) {
      if (ist[k] != "OPEN" || (k in byissue)) continue
      t = ttl[k]; if (match(t, /^[A-Z][A-Z]?[A-Z]?(-[A-Z][A-Z]?[A-Z]?)?[0-9]+[a-z]?:/) && (substr(t, 1, RLENGTH - 1) in st)) continue
      if ((k in other) || (match(t, /^[^:]+:/) && (tolower(substr(t, 1, RLENGTH - 1)) in other))) continue
      print "issue-without-row\t" shown[k] "\tno row links it" >> OUT
    }
  }' "$T/rows" "$T/issues" "$T/merged"

total=0; line="SUMMARY $R:"
for g in duplicate-id bare-issue-address done-row-open-issue open-row-closed-issue issue-without-row open-row-merged-pr merged-pr-without-row done-row-without-pr tag-without-release release-without-rollback stale-pr release-not-known; do
  c=$(awk -F'\t' -v g="$g" '$1 == g' "$T/out" | wc -l | tr -d ' ')
  total=$((total + c)); [ "$c" = 0 ] || line="$line $g=$c"
  [ "$summary" = 1 ] || awk -F'\t' -v g="$g" '$1 == g { print g " " $2 ": " $3 }' "$T/out" | sort
done
# What an "in sync" cannot see, said every time.
if [ "$staledays" = off ]; then blind="stale-pr is off (stale_pr_days)"
else
  blind="stale-pr counts commits only, so a comment or a review does not keep a pull request fresh"
  [ -z "$cutnote" ] || blind="$blind; $cutnote"
fi
# The issues of other repositories are not read: a row that links one is never called closed, and a done one is not
# checked against it.
nother=$(awk -F'\t' -v R="$R" '{ n = split($7, l, " "); for (k = 1; k <= n; k++) { r = l[k]; sub(/#.*/, "", r); if (tolower(r) != tolower(R)) { c++; break } } } END { print c + 0 }' "$T/rows")
[ "$nother" = 0 ] || blind="$blind; $nother row(s) link issues of other repositories, which are not read: such a row is never called closed, and a done one is not checked against them"
if [ -z "$noticedir" ] && [ ! -s "$T/pins" ]; then blind="$blind; release-not-known is off (no release_notice_dir, no release_pin row)"
else
  reads=; [ -z "$noticedir" ] || reads="$reads, the notice notes in release_notice_dir (only above since_release)"
  [ ! -s "$T/pins" ] || reads="$reads, the release_pin files"
  blind="$blind; release-not-known reads only the newest tag$reads"
fi
alerts=$(alerts_line "$T/alerts"); echo "$alerts"
case $alerts in *": unknown ("*) blind="$blind; the Dependabot alerts of $R are unknown" ;; esac
if [ "$total" = 0 ]; then echo "$line in sync (cannot see: $blind)"; exit 0; fi
echo "$line: NOT IN SYNC ($total)"; exit 1
