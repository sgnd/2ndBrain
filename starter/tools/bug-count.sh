#!/bin/sh
# bug-count.sh: counts the bugs of every product, so that "stable" (few bugs open) can be read, not guessed.
# Usage: sh bug-count.sh [--product <key> | --repo <owner/name>]
#   No option: every products.<name>.repo row of the organization file. --product <key>: the one product that key
#   belongs to, all its repositories (KIT_PRODUCT does not choose it). --repo: that repository only, with no list.
# A product is the set of keys that share one list of planned work: a key with products.<name>.shares_list_with, or
# whose products.<name>.list is the same file. It is named by the key that owns the list: the first key in the file
# with that list and no shares_list_with (else the key the others name). A key with no list is a product of its own.
# Prints one table: each product's repositories together, then its total when it has more than one repository;
# products in the order of the file.
#   Open                the issues labelled bug that are open now
#   Opened 7d, 30d      the issues labelled bug opened in the last 7 and 30 days (today counts as one), open or closed now
#   Closed 7d, 30d      the issues labelled bug closed in the last 7 and 30 days
# A bug is an issue with the label bug (bug-label.sh makes it). Days are UTC dates, as GitHub gives them; KIT_DATE
# sets today.
# Then, for each product whose organization file sets products.<key>.bug_bar (on the key that names the product), a
# second table of its open bugs against that bar. Other products get counts only, no verdict.
#   bug_bar     "cli 5, app 5 per platform, site 3, cloud 5": the most open low bugs each deliverable may have. Leave
#               out a deliverable the product does not ship. "app ios 3" only sets the bar of one platform; that
#               platform exists only when platforms names it.
#   deliverables  products.<key>.deliverables, such as "cli, site rc, cloud": the deliverables that exist today, that is
#               a person outside can get them (a published release or a live address). "rc" after a name: it exists
#               only as a release candidate, and its verdict ends in " (rc only)". The app is in platforms.
#   platforms   products.<key>.platforms, such as "macos, ios": the app platforms that exist (have a release).
# Deliverable of a bug: its label "deliverable: cli|app|site|cloud" wins; else the repository: a key ending in _site or
# -site, or a repository name ending in -site, is site; a name ending in -apps is app, in -cloud cloud; else cli.
# Rows: cli, one row for each app platform, site, cloud, as the bar names them ("app 5 per platform" names all five:
# macos, windows, linux, android, ios).
# Cloud: every high or medium bug counts, whatever its area, and so does a bug with no severity label (it could be
# medium, so it makes the row unknown); a low bug counts only when labelled "area: pay", "area: sign-in" or
# "area: plan". Other low cloud bugs, and bugs of a deliverable the bar leaves out, are listed as outside the bar.
#   High, Medium, Low   open bugs by their label "severity: ..."
#   Verdict   over      any high or medium, or more low than the bar
#             not released yet   a deliverable not in deliverables, or a platform not in platforms (deliverables
#                       set), whatever its bugs, high and medium too; its counts are still shown, never "(rc only)"
#             unknown   deliverables is not set: "unknown (deliverables not set)", on every row; a repository of the product that could not be read, or reached the limit: "unknown (repo not
#                       read: <repo>)"; an open bug of that deliverable has no severity label (listed); an app bug has
#                       no "platform:" label (listed, and every platform of the product is unknown); a platform with
#                       bugs and no bar of its own gets a row, bar "-", over or "unknown (no bar for this platform)".
#                       Unknown is never under, and over beats unknown; not released yet beats both.
# A bug with two severity labels counts as the worst; one with two deliverable labels counts for each.
#             under     else
# Severity is labelled by hand (bug-label.sh) and checked by a second reader; never label bugs low in bulk to get under.
# Then, once for each list file, the open rows of the list of planned work whose issue cell says private or whose gap or
# status cell says "issue: private" (a security finding has no public issue; a list with no issue cell, columns 0,<n>,
# writes it in the status cell). The list has no kind cell (docs/planned-work.md), so
# which of these rows are bugs cannot be seen: the line says so.
# Last, one line "Cannot see:" with what the numbers leave out: the repositories that could not be read, a read that
# reached the limit of 1000 issues, the lists that could not be read, the private rows, and pull requests (not counted).
# Reads only: the organization file, the lists, and gh issue list.
# Needs: gh. Exit: 0 every repository and list was read, 2 usage error or something could not be read.
set -eu
. "$(dirname "$0")/lib.sh"
kit_pause=${KIT_GH_PAUSE:-1}
usage() { echo "usage: sh bug-count.sh [--product <key> | --repo <owner/name>]" >&2; exit 2; }
# as_product <key> <command ...>: runs a lib.sh helper for that product (call it in $(...), so the key stays there).
as_product() { KIT_PRODUCT=$1; export KIT_PRODUCT; shift; "$@"; }
only_p='' only_r=''
while [ $# -gt 0 ]; do
  case $1 in
    --product) [ $# -ge 2 ] || usage; only_p=$2; shift 2 ;;
    --repo) [ $# -ge 2 ] || usage; only_r=$2; shift 2 ;;
    *) usage ;;
  esac
done
[ -z "$only_p" ] || [ -z "$only_r" ] || usage
case $only_r in ''|*/*) ;; *) usage ;; esac
limit=1000

T=$(mktemp -d "${TMPDIR:-/tmp}/kit-bugs.XXXXXX") || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
# targets: one line a repository, "<product>\t<repository>\t<list file>", products in the order of the file;
# "-" for no product, an empty list file for none.
if [ -n "$only_r" ]; then targets="-$tab$only_r$tab"
else
  targets=$(product_repos "$only_p") || exit 2
fi

unseen='' rc=0
note() { unseen="$unseen${unseen:+; }$1"; rc=2; }
: >"$T/counts"
: >"$T/all"; : >"$T/outside"; : >"$T/unread"
printf '%s\n' "$targets" | while IFS=$tab read -r h r lf k; do
  if kit_gh issue list -R "$r" --label bug --state all --limit "$limit" --json number,state,createdAt,closedAt,labels \
      -q '.[] | "\(.state)\t\(.createdAt)\t\(.closedAt // "")\t\(.number)\t\([.labels[].name] | join(","))"' \
      >"$T/one" 2>"$T/err"; then
    n=$(grep -c . "$T/one" || true)
    awk -v p="$h$tab$r$tab${k:--}$tab" 'NF { print p $0 }' "$T/one" >>"$T/all"
    [ "$n" -lt "$limit" ] || { echo "$r: the read reached $limit issues, so older bugs are left out" >>"$T/unseen"
      printf '%s\t%s\n' "$h" "$r" >>"$T/unread"; }
    awk -F'\t' -v today="${KIT_DATE:-$(date -u +%Y-%m-%d)}" -v h="$h" -v r="$r" '
      function day(s,   y, m, d) { y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
        if (m <= 2) { y--; m += 12 }
        return 365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) + d }
      BEGIN { t = day(today) }
      { if (toupper($1) == "OPEN") o++
        a = t - day($2); if (a >= 0 && a < 7) o7++; if (a >= 0 && a < 30) o30++
        if ($3 != "") { c = t - day($3); if (c >= 0 && c < 7) c7++; if (c >= 0 && c < 30) c30++ } }
      END { printf "%s\t%s\t%d\t%d\t%d\t%d\t%d\n", h, r, o, o7, c7, o30, c30 }' "$T/one" >>"$T/counts"
  else
    echo "$r: could not be read ($(head -1 "$T/err"))" >>"$T/unseen"
    printf '%s\t%s\n' "$h" "$r" >>"$T/unread"
    printf '%s\t%s\t?\t?\t?\t?\t?\n' "$h" "$r" >>"$T/counts"
  fi
done
[ ! -s "$T/unseen" ] || { while IFS= read -r l; do note "$l"; done <"$T/unseen"; }

echo "| Product | Repository | Open | Opened 7d | Closed 7d | Opened 30d | Closed 30d |"
echo "|---|---|---|---|---|---|---|"
awk -F'\t' '
  { k[NR] = $1; line[NR] = $0; n[$1]++ }
  END {
    for (i = 1; i <= NR; i++) {
      split(line[i], f, "\t"); printf "| %s | %s | %s | %s | %s | %s | %s |\n", f[1], f[2], f[3], f[4], f[5], f[6], f[7]
      for (j = 3; j <= 7; j++) { if (f[j] == "?") bad[f[1]] = 1; else sum[f[1], j] += f[j] }
      last = 1; for (m = i + 1; m <= NR; m++) if (k[m] == f[1]) last = 0
      if (last && n[f[1]] > 1) {
        printf "| %s | total |", f[1]
        for (j = 3; j <= 7; j++) printf " %s%s |", sum[f[1], j], (f[1] in bad ? " or more" : "")
        printf "\n"
      }
    }
  }' "$T/counts"

# The bar: one table for the products that set products.<key>.bug_bar.
printf '%s\n' "$targets" | awk -F'\t' '$1 != "-" && !s[$1]++ { print $1 }' >"$T/products"
head=0
while IFS= read -r h; do
  bar=$(org "products.$h.bug_bar" "") || exit 2
  [ -n "$bar" ] || continue
  plats=$(org "products.$h.platforms" "") || exit 2
  dels=$(org "products.$h.deliverables" "") || exit 2
  if [ "$head" = 0 ]; then
    echo; echo "| Product | Deliverable | High | Medium | Low | Bar | Verdict |"; echo "|---|---|---|---|---|---|---|"; head=1
  fi
  unread=$(awk -F'\t' -v h="$h" '$1 == h { printf "%s%s", (n++ ? ", " : ""), $2 }' "$T/unread")
  awk -F'\t' -v h="$h" -v bar="$bar" -v plats="$plats" -v dels="$dels" -v delset="${dels:+1}" -v unread="$unread" -f "$kit_dir/bug-bar.awk" "$T/all" >"$T/bar" 2>"$T/err" ||
    note "products.$h.bug_bar cannot be read ($(head -1 "$T/err"))"
  grep '^|' "$T/bar" || true
  grep -v '^|' "$T/bar" >>"$T/outside" || true
done <"$T/products"
[ ! -s "$T/outside" ] || cat "$T/outside"

# The private rows, once for each list file (its products are named by their owner).
private=0
printf '%s\n' "$targets" | awk -F'\t' '$1 != "-" && !s[$1]++ { print $1 "\t" $3 }' >"$T/lists"
while IFS=$tab read -r h lf; do
  if ! out=$(as_product "$h" rows ${lf:+"$lf"} 2>"$T/err"); then note "the list of $h could not be read ($(head -1 "$T/err"))"; continue; fi
  c=$(printf '%s\n' "$out" | awk -F'\t' '$2 == "open" || $2 == "deferred" || $2 == "folded-lost" {
        i = tolower($3); s = tolower($4); g = tolower($6)
        if (i ~ /^ *private *$/ || s ~ /issue: *private/ || g ~ /issue: *private/) c++ }
      END { print c + 0 }')
  echo "$h: $c open rows with issue: private; the list has no kind cell, so how many of them are bugs cannot be seen"
  [ "$c" = 0 ] || private=1
done <"$T/lists"
[ "$private" = 0 ] || unseen="$unseen${unseen:+; }the bugs among the rows with issue: private"
echo "Cannot see: ${unseen:+$unseen; }pull requests labelled bug (not counted)"
exit "$rc"
