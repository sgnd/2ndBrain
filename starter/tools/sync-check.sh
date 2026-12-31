#!/bin/sh
# sync-check.sh: walks every link of the chain and prints what does not agree, one line each, then a SUMMARY.
# Usage: sh sync-check.sh [--summary]
#   Run it anywhere: the repository is the product's (KIT_PRODUCT, or the origin of the folder you are in when it is
#   not set), and every read of GitHub names that repository, so the folder does not change what is read.
# Mismatches, in this order:
#   duplicate-id            one ID on two rows
#   bare-issue-address      an issue address right after an "Issue: <address>" of a row's text, with only blanks,
#                           commas or semicolons between, and no "Issue:" word of its own: the row does not link it
#   folded-row-missing      a row "Folded into <ID>" whose named row is not in the list, or is not open or deferred
#   done-row-open-issue     the row is done or dropped, an issue it links is still open (one line for each; a row may
#                           link several issues, see docs/planned-work.md)
#   open-row-closed-issue   the row is open, every issue it links is closed
#   issue-without-row       an open issue that no row links and whose title names no row
#   open-row-merged-pr      a merged pull request names the row (or closes its issue; "Refs #n", "Part of #n" and "Part-of: <ID or #n>" only link
#                           it), the row is still open and does not record that pull request (its address with this owner and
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
# The issues and merged pull requests are read in every repository of the product: this one, and the repository of
# every other key that shares the list (products.<name>.shares_list_with, or the same products.<name>.list), each
# with the since_pr of its own key. A pull request of another repository is printed as owner/repo#n. A repository a
# row links that no key of the product names, or one whose issues or pull requests cannot be read, is named on a
# "not read:" line, and the SUMMARY says NOT CHECKED (exit 2). Releases, tags, open pull requests, worktrees, the
# release age and the alerts are read for this repository only; the "in sync" line says so when there are others.
# Then the worktrees of the checkout you run it in whose branch is merged: one line each with its path, branch and size
# (du -sk), then one line with their number and total size (with --summary that line only). Merged means its head is the
# head of a merged pull request of the repository (land.sh squash-merges, so Git alone cannot tell; the newest 1000 are
# read). A folder that is no checkout of the repository says "not read". It is no mismatch and changes no exit code; an
# unknown one is named in what the "in sync" line cannot see.
# Then one line with the minimum release age of new package versions, as the default branch of the repository holds it
# (14 days). A pnpm repository (pnpm-workspace.yaml or pnpm-lock.yaml) passes only on pnpm's setting: minimumReleaseAge
# in pnpm-workspace.yaml or minimum-release-age in .npmrc, in minutes; npm's setting there reads "set for npm, not for
# pnpm". Where .yarnrc.yml sets npmMinimalAgeGate (yarn: minutes, or a number with a unit such as 14d) or bunfig.toml
# sets minimumReleaseAge (bun: seconds), that setting decides. Another repository passes on min-release-age in .npmrc (days, the last line outside a [section]), on
# npm_config_min_release_age as an env key of a workflow (days, CI only), or, with no package.json at the top of the
# repository or one that has no dependencies, devDependencies, optionalDependencies, peerDependencies or workspaces
# (absent or empty), on a README.md line "Minimum release age: 14 days" (by hand; another unit reads "unknown unit").
# Otherwise too low, missing, or unknown when a file cannot be read. Like the alerts line it is no mismatch, changes no
# exit code, and an unknown one is named in what the "in sync" line cannot see.
# Then one line with the open Dependabot alerts of the repository by severity, or "unknown" when they are off or cannot
# be read (alerts_line in lib.sh), right before the SUMMARY, also with --summary. It is no mismatch and changes no exit
# code; unknown alerts are named in what the "in sync" line cannot see.
# Then, when products.<name>.site holds the address of the product's site, what check-pages.sh reads there, one line
# each, also with --summary: "Site <address>: docs: ..." (present, with the number of docs pages in the sitemap, or
# missing, or not known) and "Site <address>: site offers vX, newest vY", the version the home and download page name against the
# newest published vX.Y.Z release of this repository (set site on the key whose repository releases the tool). A site
# held back on purpose says why in products.<name>.site_hold, "YYYY-MM-DD <reason>", and reads "(held since ...)".
# Like the alerts line these are no mismatch, change no exit code, and what could not be read is named in what the
# "in sync" line cannot see.
# Reads only: the list, the notice folder, git and du on this checkout, the site (curl GET, when set), and gh calls that
# list, view or read (gh api GET).
# Exit: 0 in sync, 1 a mismatch, 2 something could not be read, a linked repository included (then nothing is called
# "in sync").
# The "in sync" line says what the check cannot see.
set -u
. "$(dirname "$0")/lib.sh"
summary=0
for a in "$@"; do case $a in --summary) summary=1 ;; *) echo "usage: sh sync-check.sh [--summary]" >&2; exit 2 ;; esac; done
R=$(repo) || exit 2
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
siteurl=$(pkey site "") || exit 2
sitehold=$(pkey site_hold "") || exit 2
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
# The repositories whose issues and merged pull requests are read: this one first, then every other key that shares the
# list (product_repos), each with its own since_pr. A repository a row links that is none of them is not read, and is
# named on the "not read:" line.
product_repos "$P" >"$T/prepos" || cant "cannot read the repositories of the product"
printf '%s\t%s\n' "$R" "$P" >"$T/repos"
awk -F'\t' -v R="$R" 'tolower($2) != tolower(R) { print $2 "\t" $4 }' "$T/prepos" >>"$T/repos"
: >"$T/issues"; : >"$T/merged"; : >"$T/sinces"; notread=
# A repository listed twice (two keys) is read once.
awk -F'\t' '!seen[tolower($1)]++' "$T/repos" >"$T/repos1"
while IFS="$tab" read -r rr kk; do
  ok=1
  ss=$(KIT_PRODUCT=$kk; export KIT_PRODUCT; pkey since_pr 0) || ok=0
  [ $ok = 0 ] || kit_gh issue list -R "$rr" --state all --limit 1000 --json number,state,title \
    -q '.[] | "\(.number)\t\(.state)\t\(.title)"' >"$T/i1" </dev/null || ok=0
  [ $ok = 0 ] || kit_gh pr list -R "$rr" --state merged --limit 200 --json number,body \
    -q '.[] | "\(.number)\t\(.body | gsub("\r"; "") | gsub("\t"; " ") | gsub("\n"; "\u001f"))"' >"$T/m1" </dev/null || ok=0
  if [ $ok = 0 ]; then
    [ "$rr" != "$R" ] || cant "cannot read the issues or pull requests"
    notread="$notread, $rr (cannot read its issues or pull requests)"; continue
  fi
  awk -v r="$rr" '{ print r "\t" $0 }' "$T/i1" >>"$T/issues"
  awk -v r="$rr" '{ print r "\t" $0 }' "$T/m1" >>"$T/merged"
  printf '%s %s\n' "$(printf '%s' "$rr" | tr '[:upper:]' '[:lower:]')" "$ss" >>"$T/sinces"
done <"$T/repos1"
# Linked repositories that belong to no key of the product.
cut -f7 "$T/rows" | tr ' ' '\n' | sed -n 's/#.*//p' | awk -v known="$(cut -f1 "$T/repos1" | tr '\n' ' ')" '
  BEGIN { n = split(known, k, " "); for (i = 1; i <= n; i++) have[tolower(k[i])] = 1 }
  $0 != "" && !(tolower($0) in have) && !seen[tolower($0)]++ { print }' >"$T/foreign"
while IFS= read -r rr; do notread="$notread, $rr (no key of the product names it)"; done <"$T/foreign"
notread=${notread#, }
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

awk -F'\t' -v MAIN="$R" -v sinces="$(tr '\n' ' ' <"$T/sinces")" -v needpr="$needpr" -v OUT="$T/out" -v others="$(tr '\n' ' ' <"$T/others")" "$link_awk"'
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
  # since[repo]: the since_pr of the key of each repository read, in lower case.
  BEGIN { m1 = split(sinces, sv, " "); for (q = 1; q < m1; q += 2) since[sv[q]] = sv[q + 1] }
  # Issue keys are matched in lower case (GitHub names have no letter case) and printed as written.
  BEGIN { m0 = split(others, oo, " "); for (q = 1; q <= m0; q++) other[tolower(oo[q])] = 1 }
  # $7 holds every issue the row links, separated by spaces.
  FILENAME == ARGV[1] { bare($1, $6); bare($1, $4); n[$1]++; st[$1] = $2; lnk[$1] = $7; stat[$1] = $4; nlk = split($7, ls, " "); for (q = 1; q <= nlk; q++) byissue[tolower(ls[q])] = $1; next }
  FILENAME == ARGV[2] { k = tolower($1 "#" $2); ist[k] = $3; ttl[k] = $4; shown[k] = $1 "#" $2; next }
  # A merged pull request: its repository, number and text. "#n" in the text is an issue of that repository.
  {
    R = $1; pr = $2; body = $3; named = ""; noneok = 0; partok = 0; rr = tolower(R); gsub(/[.]/, "[.]", rr)
    # The pull request as printed: "#n" in this repository, "owner/repo#n" in another one.
    pn = (tolower(R) == tolower(MAIN) ? "" : R) "#" pr
    # The lines of the text are joined with the unit separator (character 31). "Row: none, <reason>" on a line of its
    # own, with a reason on that line, is the statement that the work has no row (the same reading as ship.sh).
    nl = split(body, ln, sprintf("%c", 31)); gsub(sprintf("%c", 31), " ", body)
    for (q = 1; q <= nl; q++) if (match(ln[q], /^[Rr][Oo][Ww]: */)) {
      l = substr(ln[q], RSTART + RLENGTH)
      if (tolower(l) ~ /^none([,;. ]|$)/) { sub(/^[Nn][Oo][Nn][Ee][,;. ]*/, "", l); if (l != "") noneok = 1 }
    }
    # "Part-of: <IDs>" ships part of a row, which stays open: the pull request names the row, and an open row is no finding.
    for (q = 1; q <= nl; q++) if (tolower(ln[q]) ~ /^part-of:/) {
      l = ln[q]; sub(/^[^:]*: */, "", l); gsub(/[,;. ]+/, " ", l); np = split(l, pw, " ")
      for (k = 1; k <= np; k++) if ((pw[k] in st) || (pw[k] ~ /^#[0-9]+$/ && tolower(R pw[k]) in byissue)) partok = 1
    }
    t = body
    # The word after "Row:" runs over every letter, digit and hyphen (the characters of an ID), so "Q42bc" is no row Q42b. It names
    # a row only when it is the ID of one: a word that is not an ID is not in the list.
    while (match(t, /[Rr]ow: *[A-Za-z0-9-]+/)) { r = substr(t, RSTART, RLENGTH); sub(/^[Rr]ow: */, "", r); named = named " " r; t = substr(t, RSTART + RLENGTH) }
    t = body
    while (match(t, /([Cc]loses|[Ff]ixes|[Rr]esolves) +#[0-9]+/)) { r = substr(t, RSTART, RLENGTH); sub(/^[A-Za-z]+ +/, "", r); if (tolower(R r) in byissue) named = named " " byissue[tolower(R r)]; t = substr(t, RSTART + RLENGTH) }
    # "Refs #n" and "Part of #n" (in every form link_awk reads) name the issue without closing it: a link, never a row that should be done.
    t = body; hit = 0
    m = split(issue_refs(body, "part of", R), pl, "\n"); for (k = 1; k <= m; k++) if (tolower(pl[k]) in byissue) hit = 1
    while (match(t, /[Rr]efs +#[0-9]+/)) { r = substr(t, RSTART, RLENGTH); sub(/^[A-Za-z]+ +/, "", r); if (tolower(R r) in byissue) hit = 1; t = substr(t, RSTART + RLENGTH) }
    m = split(named, ids, " ")
    for (k = 1; k <= m; k++) {
      id = ids[k]; if (!(id in st)) continue
      hit = 1
      if (st[id] != "done" && st[id] != "dropped" && tolower(stat[id]) !~ ("github[.]com/" rr "/pull/" pr "([^0-9]|$)"))
        print "open-row-merged-pr\t" id "\tpull request " pn " merged; the row is still open" >> OUT
    }
    if (!hit && !noneok && !partok && pr + 0 > since[tolower(R)] + 0) print "merged-pr-without-row\t" pn "\tnames no row and no issue of a row" >> OUT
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
      if (st[id] == "folded-lost") print "folded-row-missing\t" id "\tits status says Folded into a row that is not in the list, or is not open" >> OUT
      if (st[id] != "done" && st[id] != "dropped" && st[id] != "folded" && cnt > 0 && nclosed == cnt) print "open-row-closed-issue\t" id "\t" names (cnt > 1 ? " are closed" : " is closed") >> OUT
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
for g in duplicate-id bare-issue-address folded-row-missing done-row-open-issue open-row-closed-issue issue-without-row open-row-merged-pr merged-pr-without-row done-row-without-pr tag-without-release release-without-rollback stale-pr release-not-known; do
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
# The other repositories of the product: their issues and merged pull requests are read, the rest only for this one.
nsib=$(($(wc -l <"$T/repos1" | tr -d ' ') - 1))
[ "$nsib" = 0 ] || blind="$blind; for the $nsib other repositories of the product only the issues and merged pull requests are read (their releases, tags, open pull requests, worktrees, release age and alerts: KIT_PRODUCT=<their key>)"
if [ -z "$noticedir" ] && [ ! -s "$T/pins" ]; then blind="$blind; release-not-known is off (no release_notice_dir, no release_pin row)"
else
  reads=; [ -z "$noticedir" ] || reads="$reads, the notice notes in release_notice_dir (only above since_release)"
  [ ! -s "$T/pins" ] || reads="$reads, the release_pin files"
  blind="$blind; release-not-known reads only the newest tag$reads"
fi
# The minimum release age of new package versions, as the repository itself holds it (14 days, the kit default).
# Every value read from a file is printed with printf '%s\n' (say), never echo: sh's echo turns backslashes into
# characters.
age_days=14
say() { printf '%s\n' "$*"; }
# age_read <path> [gh arguments]: that file of the default branch into $T/age, or what a -q filter makes of it. 0 read,
# 1 not there (HTTP 404), 2 any other failure, a filter that fails included (age_why says which).
age_read() {
  _p=$1; shift
  kit_gh api "repos/$R/contents/$_p" -H 'Accept: application/vnd.github.raw+json' "$@" >"$T/age" 2>"$T/age.err" </dev/null && return 0
  grep -q 'HTTP 404' "$T/age.err" && return 1
  age_why="cannot read $_p: $(age_err)"; return 2
}
# age_err: the last line gh printed on standard error, without "gh: ".
age_err() { _e=$(tail -1 "$T/age.err" | sed 's/^gh: //'); printf '%s\n' "${_e:-no answer}"; }
# age_value <file> <ERE of the key and its separator> [ci] [ini]: the value of the line that sets the key, quotes and a
# trailing comment taken off. Every key ERE but the README label starts at the start of the line, so a comment line
# never sets it. ci: without letter case. ini: the last line wins, as npm
# reads .npmrc, and a key under a [section] is not read. Otherwise the first line wins. Exit 1 when no line sets it.
age_value() {
  awk -v re="$2" -v ci="${3:-0}" -v ini="${4:-0}" '{ l = $0; sub(/\r$/, "", l); if (ci) l = tolower(l)
    if (ini && l ~ /^[[:space:]]*\[/) { sec = 1; next }
    if (sec) next
    if (match(l, re)) { v = substr(l, RSTART + RLENGTH); sub(/^[[:space:]]*["'\'']?/, "", v); sub(/["'\''[:space:]#].*$/, "", v); gsub(/[[:cntrl:]]/, "", v); f = 1; if (!ini) exit } }
    END { if (f) print v; exit !f }' "$1"
}
# age_ok <value> <least>: the value is a whole number of at least <least>.
age_ok() { case $1 in ''|*[!0-9]*) return 1 ;; esac; awk -v v="$1" -v m="$2" 'BEGIN { exit !(v + 0 >= m + 0) }'; }
# age_minutes <value>: a yarn duration in whole minutes: a number of minutes, or a number and ms, s, m, h, d or w. Any
# other text gives nothing.
age_minutes() {
  printf '%s\n' "$1" | awk '/^[0-9]+(ms|s|m|h|d|w)?$/ { n = $0; sub(/[a-z]+$/, "", n); u = substr($0, length(n) + 1)
    f["ms"] = 1; f["s"] = 1000; f["m"] = 60000; f[""] = 60000; f["h"] = 3600000; f["d"] = 86400000; f["w"] = 604800000
    printf "%d\n", n * f[u] / 60000 }'
}
# age_npmrc <key>: the value of that key in .npmrc into $v. 0 set, 1 not set, 2 cannot be read (the line is printed).
age_npmrc() {
  age_read .npmrc; _r=$?
  [ $_r != 2 ] || { say "unknown ($age_why)"; return 2; }
  [ $_r = 0 ] && v=$(age_value "$T/age" "^[[:space:]]*$1[[:space:]]*=" 0 1)
}
# age_workflows: the first workflow under .github/workflows that sets npm_config_min_release_age as an env key
# ("<key>:" at the start of a YAML line, any letter case) to 14 days or more, into $wf_ok; else the first that sets it
# lower, into $wf_low (file and value). 2 when something cannot be read (the line is printed).
age_workflows() {
  wf_ok=; wf_low=
  kit_gh api "repos/$R/contents/.github/workflows" -q '.[] | select(.type == "file") | .name' >"$T/wf" 2>"$T/age.err" </dev/null; _r=$?
  if [ $_r != 0 ]; then
    grep -q 'HTTP 404' "$T/age.err" || { say "unknown (cannot read .github/workflows: $(age_err))"; return 2; }
    : >"$T/wf"
  fi
  # A workflow name with other characters than letters, digits, dots, hyphens and underscores is not read.
  while IFS= read -r w; do
    printf '%s\n' "$w" | grep -Eq '^[A-Za-z0-9._-]+\.ya?ml$' || continue
    age_read ".github/workflows/$w"; _r=$?; [ $_r != 2 ] || { say "unknown ($age_why)"; return 2; }
    [ $_r = 0 ] || continue
    _v=$(age_value "$T/age" '^[[:space:]]*(-[[:space:]]+)?npm_config_min_release_age[[:space:]]*:' 1) || continue
    if age_ok "$_v" "$age_days"; then wf_ok=".github/workflows/$w"; v=$_v; return 0; fi
    [ -n "$wf_low" ] || wf_low=".github/workflows/$w sets npm_config_min_release_age to \"$_v\""
  done <"$T/wf"
  return 0
}
# age_deps: the jq filter on package.json: "none" when it has no dependency field and no workspaces (each absent or
# empty; workspaces bring the dependencies of other package.json files), else "some". No JSON object: an error.
# shellcheck disable=SC2016  # a jq filter, not a shell text
age_deps='if type != "object" then error("package.json is no JSON object") else . as $p
  | if all("dependencies", "devDependencies", "optionalDependencies", "peerDependencies", "workspaces";
      . as $k | ($p | has($k) | not) or $p[$k] == {} or ($k == "workspaces" and $p[$k] == []))
    then "none" else "some" end end'
# age_line: what follows "Minimum release age of <repo>: ".
# A pnpm repository (pnpm-workspace.yaml or pnpm-lock.yaml at the top): only pnpm's setting counts, minimumReleaseAge
# in pnpm-workspace.yaml or minimum-release-age in .npmrc, both in minutes; npm's min-release-age and the
# npm_config_min_release_age env are named as set for npm, not for pnpm.
# Then yarn's npmMinimalAgeGate in .yarnrc.yml and bun's minimumReleaseAge in bunfig.toml, each where it is set: neither
# reads npm's setting, so it decides before it.
# Otherwise: min-release-age in .npmrc (days), then npm_config_min_release_age as an env key of a workflow (days, CI
# only). Without package.json at the top of the repository, or with one that installs nothing (age_deps), a README.md
# line "Minimum release age: <N> days" says the rule is kept by hand.
age_line() {
  mins=$((age_days * 1440))
  age_read pnpm-workspace.yaml; rc=$?; [ $rc != 2 ] || { say "unknown ($age_why)"; return; }
  pnpm=0; [ $rc != 0 ] || pnpm=1
  if [ $rc = 0 ] && v=$(age_value "$T/age" '^minimumReleaseAge[[:space:]]*:'); then
    if age_ok "$v" "$mins"; then say "$v minutes in pnpm-workspace.yaml"
    else say "too low (pnpm-workspace.yaml sets minimumReleaseAge to \"$v\"; the least is $mins minutes, $age_days days)"; fi; return
  fi
  if [ $pnpm = 0 ]; then
    age_read pnpm-lock.yaml; rc=$?; [ $rc != 2 ] || { say "unknown ($age_why)"; return; }
    [ $rc != 0 ] || pnpm=1
  fi
  if [ $pnpm = 1 ]; then
    age_npmrc minimum-release-age; rc=$?
    [ $rc != 2 ] || return
    if [ $rc = 0 ]; then
      if age_ok "$v" "$mins"; then say "$v minutes in .npmrc (minimum-release-age)"
      else say "too low (.npmrc sets minimum-release-age to \"$v\"; the least is $mins minutes, $age_days days)"; fi; return
    fi
    age_npmrc min-release-age; rc=$?
    [ $rc != 2 ] || return
    npmonly=; [ $rc != 0 ] || npmonly=".npmrc sets min-release-age"
    if [ -z "$npmonly" ]; then
      age_workflows || return
      if [ -n "$wf_ok" ]; then npmonly="$wf_ok sets npm_config_min_release_age"; elif [ -n "$wf_low" ]; then npmonly=$wf_low; fi
    fi
    if [ -n "$npmonly" ]; then say "set for npm, not for pnpm ($npmonly; pnpm reads minimumReleaseAge in pnpm-workspace.yaml or minimum-release-age in .npmrc, in minutes)"
    else say "missing (a pnpm repository: no minimumReleaseAge in pnpm-workspace.yaml, no minimum-release-age in .npmrc)"; fi
    return
  fi
  age_read .yarnrc.yml; rc=$?; [ $rc != 2 ] || { say "unknown ($age_why)"; return; }
  if [ $rc = 0 ] && v=$(age_value "$T/age" '^npmMinimalAgeGate[[:space:]]*:'); then
    if age_ok "$(age_minutes "$v")" "$mins"; then say "$v in .yarnrc.yml (npmMinimalAgeGate; a number alone is minutes)"
    else say "too low (.yarnrc.yml sets npmMinimalAgeGate to \"$v\"; the least is $mins minutes, ${age_days}d)"; fi; return
  fi
  age_read bunfig.toml; rc=$?; [ $rc != 2 ] || { say "unknown ($age_why)"; return; }
  if [ $rc = 0 ] && v=$(age_value "$T/age" '^[[:space:]]*(install[.])?minimumReleaseAge[[:space:]]*='); then
    if age_ok "$v" $((mins * 60)); then say "$v seconds in bunfig.toml"
    else say "too low (bunfig.toml sets minimumReleaseAge to \"$v\"; the least is $((mins * 60)) seconds, $age_days days)"; fi; return
  fi
  age_npmrc min-release-age; rc=$?
  [ $rc != 2 ] || return
  if [ $rc = 0 ]; then
    if age_ok "$v" "$age_days"; then say "$v days in .npmrc"
    else say "too low (.npmrc sets min-release-age to \"$v\"; the least is $age_days days)"; fi; return
  fi
  age_workflows || return
  [ -z "$wf_ok" ] || { say "$v days in $wf_ok, CI only (a local install does not read it)"; return; }
  [ -z "$wf_low" ] || { say "too low ($wf_low; the least is $age_days days)"; return; }
  age_read package.json -q "$age_deps"; rc=$?; [ $rc != 2 ] || { say "unknown ($age_why)"; return; }
  pkg="no package.json"
  if [ $rc = 0 ]; then
    case $(cat "$T/age") in
      none) pkg="package.json has no dependencies" ;;
      *) say "missing (no min-release-age in .npmrc, no npm_config_min_release_age in a workflow, no pnpm-workspace.yaml, no npmMinimalAgeGate in .yarnrc.yml, no minimumReleaseAge in bunfig.toml)"; return ;;
    esac
  fi
  age_read README.md; rc=$?; [ $rc != 2 ] || { say "unknown ($age_why)"; return; }
  # The README line: the number and the word after it ("days" or "day"); any other unit is not guessed.
  if [ $rc = 0 ] && v=$(age_value "$T/age" 'minimum release age:[*_]*[[:space:]]*' 1); then
    u=$(awk '{ l = tolower($0); if (match(l, /minimum release age:[*_]*[[:space:]]*/)) { r = substr(l, RSTART + RLENGTH); sub(/^["'\'']?[^"'\''[:space:]#]*["'\'']?[[:space:]]*/, "", r); sub(/[^a-z].*$/, "", r); gsub(/[[:cntrl:]]/, "", r); print r; exit } }' "$T/age")
    case $u in
      day|days) ;;
      *) say "unknown unit (README.md says \"$v ${u:-}\"; write it in days: \"Minimum release age: $age_days days\")"; return ;;
    esac
    if age_ok "$v" "$age_days"; then say "$v days by hand ($pkg; README.md says so)"
    else say "too low (README.md says \"$v\" days; the least is $age_days days)"; fi; return
  fi
  say "missing ($pkg, and README.md has no line \"Minimum release age: $age_days days\")"
}
# The worktrees of this checkout whose branch is merged: its head is the head of a merged pull request of $R (land.sh
# squash-merges, so Git alone cannot tell). Each with its size (du -sk), then the total. Read only, as the age line.
# wt_lines: the lines, into stdout; a word in $wt_blind when they cannot be known.
wt_blind=
wt_lines() {
  if ! git rev-parse --git-dir >/dev/null 2>&1 || ! git remote get-url origin >/dev/null 2>&1; then
    say "Merged worktrees of $R: not read (this folder is no checkout of $R)"; return
  fi
  case $(git remote get-url origin) in
    *github.com[:/]*) [ "$(origin_repo | tr '[:upper:]' '[:lower:]')" = "$(printf '%s' "$R" | tr '[:upper:]' '[:lower:]')" ] ||
      { say "Merged worktrees of $R: not read (this folder is a checkout of $(origin_repo))"; return; } ;;
  esac
  git worktree list --porcelain >"$T/wt" 2>/dev/null || { say "Merged worktrees of $R: unknown (git worktree list failed)"; wt_blind=1; return; }
  # path, branch and head of each worktree but the main checkout (the first), tab separated
  awk 'index($0, "worktree ") == 1 { n++; w = substr($0, 10); h = ""; next }
    index($0, "HEAD ") == 1 { h = substr($0, 6); next }
    index($0, "branch refs/heads/") == 1 && n > 1 { print w "\t" substr($0, 19) "\t" h }' "$T/wt" >"$T/wtb"
  [ -s "$T/wtb" ] || { say "Merged worktrees of $R: none"; return; }
  kit_gh pr list -R "$R" --state merged --limit 1000 --json headRefOid -q '.[].headRefOid' >"$T/mheads" 2>/dev/null ||
    { say "Merged worktrees of $R: unknown (cannot read the merged pull requests)"; wt_blind=1; return; }
  _wn=0; _wk=0
  while IFS="$tab" read -r _wp _wb _wh; do
    grep -qxF -e "$_wh" "$T/mheads" || continue
    _ws=$(du -sk "$_wp" 2>/dev/null | cut -f1); case $_ws in ''|*[!0-9]*) _ws=0 ;; esac
    _wn=$((_wn + 1)); _wk=$((_wk + _ws))
    [ "$summary" = 1 ] || say "Merged worktree: $_wp ($_wb, $(awk -v k="$_ws" 'BEGIN { printf "%.1f MB", k / 1024 }'))"
  done <"$T/wtb"
  if [ "$_wn" = 0 ]; then say "Merged worktrees of $R: none"; return; fi
  say "Merged worktrees of $R: $_wn, $(awk -v k="$_wk" 'BEGIN { printf "%.1f MB", k / 1024 }') in all (land.sh removes a clean one when it lands it; by hand: git worktree remove <path>, then git branch -d <branch>)"
}
wt_lines
[ -z "$wt_blind" ] || blind="$blind; the merged worktrees of this checkout are unknown"
age="Minimum release age of $R: $(age_line)"; printf '%s\n' "$age"
case $age in *"$R: unknown ("*) blind="$blind; the minimum release age of $R is unknown" ;; esac
alerts=$(alerts_line "$T/alerts"); echo "$alerts"
case $alerts in *": unknown ("*) blind="$blind; the Dependabot alerts of $R are unknown" ;; esac
# The product's site: the docs section and the version it offers (check-pages.sh holds the reading rules).
site_lines() {
  siteurl=${siteurl%/}
  listed=1
  kit_gh release list -R "$R" --limit 200 --json tagName,isDraft,isPrerelease \
    -q '.[] | select((.isDraft or .isPrerelease) | not) | .tagName' >"$T/published" 2>/dev/null </dev/null || { listed=0; : >"$T/published"; }
  newest=$(grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' "$T/published" | sort -t. -k1.2,1n -k2,2n -k3,3n | tail -n 1)
  if [ -n "$newest" ]; then sh "$kit_dir/check-pages.sh" "$siteurl" --only docs,version --newest "$newest" --name "${R#*/}" >"$T/site" 2>"$T/site.err" </dev/null
  else sh "$kit_dir/check-pages.sh" "$siteurl" --only docs >"$T/site" 2>"$T/site.err" </dev/null; fi
  if [ $? = 2 ] || [ ! -s "$T/site" ]; then
    say "Site $siteurl: unknown ($(tail -n 1 "$T/site.err"))"; blind="$blind; the site $siteurl is unknown"; return 0
  fi
  if [ $listed = 0 ]; then say "Site $siteurl: version not known (the releases of $R could not be read)"; blind="$blind; the version $siteurl offers is unknown"
  elif [ -z "$newest" ]; then say "Site $siteurl: version not compared (no published vX.Y.Z release of $R)"; fi
  while IFS= read -r l; do
    rest=${l#*: }
    case $l in
      *": pages: "*) ;;
      *": pages "*) say "Site $siteurl: $rest"; blind="$blind; a page of $siteurl could not be read" ;;
      *": docs: not known"*) say "Site $siteurl: $rest"; blind="$blind; the docs of $siteurl are unknown" ;;
      *": docs: "*) say "Site $siteurl: $rest" ;;
      *": version: not known"*) say "Site $siteurl: $rest"; blind="$blind; the version $siteurl offers is unknown" ;;
      "pass: version: "*) say "Site $siteurl: ${rest#version: }"
        [ -z "$sitehold" ] || say "Site $siteurl: products.<name>.site_hold is set and the site is not behind: remove the row" ;;
      "fail: version: "*)
        held=
        if printf '%s\n' "$sitehold" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2} +[^ ]'; then held=" (held since ${sitehold%% *}: ${sitehold#* })"
        elif [ -n "$sitehold" ]; then say "Site $siteurl: products.<name>.site_hold needs a date and a reason (\"YYYY-MM-DD <reason>\"): ignored"; fi
        say "Site $siteurl: ${rest#version: }$held" ;;
    esac
  done <"$T/site"
}
[ -z "$siteurl" ] || site_lines
# A repository that was not read: never "in sync", exit 2 (a mismatch found in what was read is still counted).
if [ -n "$notread" ]; then
  printf 'not read: %s\n' "$notread"
  if [ "$total" = 0 ]; then echo "$line NOT CHECKED (not read: $notread)"; else echo "$line: NOT IN SYNC ($total), NOT CHECKED (not read: $notread)"; fi
  exit 2
fi
if [ "$total" = 0 ]; then echo "$line in sync (cannot see: $blind)"; exit 0; fi
echo "$line: NOT IN SYNC ($total)"; exit 1
