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
# Then, once for each list file, the open rows of the list of planned work whose issue cell says private or whose text says
# "issue: private" (a security finding has no public issue). The list has no kind cell (docs/planned-work.md), so
# which of these rows are bugs cannot be seen: the line says so.
# Last, one line "Cannot see:" with what the numbers leave out: the repositories that could not be read, a read that
# reached the limit of 1000 issues, the lists that could not be read, the private rows, and pull requests (not counted).
# Reads only: the organization file, the lists, and gh issue list.
# Needs: gh. Exit: 0 every repository and list was read, 2 usage error or something could not be read.
set -eu
. "$(dirname "$0")/lib.sh"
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
  keys=$(org_all | awk -F'\t' '$1 ~ /^products\.[^.]+\.repo$/ && $2 != "" { split($1, a, "."); print a[2] }') || exit 1
  [ -n "$keys" ] || { echo "$kit_name: no products.<name>.repo row is in $(org_file)" >&2; exit 2; }
  if [ -n "$only_p" ]; then
    printf '%s\n' "$keys" | grep -qxF -- "$only_p" || { echo "$kit_name: no products.$only_p.repo row is in $(org_file)" >&2; exit 2; }
  fi
  : >"$T/keys"
  for k in $keys; do
    r=$(as_product "$k" repo) || exit 2
    s=$(as_product "$k" org "products.$k.shares_list_with" "") || exit 2
    lf=$(as_product "$k" list_file 2>/dev/null) || lf=
    printf '%s\t%s\t%s\t%s\n' "$k" "$r" "$s" "$lf" >>"$T/keys"
  done
  # The owner of a list: the first key with that list and no shares_list_with, else the first key named by one.
  targets=$(awk -F'\t' -v only="$only_p" '
    { k[NR] = $1; r[NR] = $2; s[NR] = $3; l[NR] = $4
      if ($4 != "" && $3 == "" && !($4 in own)) own[$4] = $1
      if ($4 != "" && $3 != "" && !($4 in named)) named[$4] = $3 }
    END {
      for (i = 1; i <= NR; i++) {
        g[i] = l[i] == "" ? (s[i] != "" ? s[i] : k[i]) : (l[i] in own ? own[l[i]] : named[l[i]])
        if (!(g[i] in seen)) { seen[g[i]] = 1; order[++n] = g[i] }
        if (k[i] == only) want = g[i]
      }
      for (j = 1; j <= n; j++) for (i = 1; i <= NR; i++)
        if (g[i] == order[j] && (only == "" || g[i] == want)) printf "%s\t%s\t%s\n", g[i], r[i], l[i]
    }' "$T/keys")
fi

unseen='' rc=0
note() { unseen="$unseen${unseen:+; }$1"; rc=2; }
: >"$T/counts"
printf '%s\n' "$targets" | while IFS=$tab read -r h r lf; do
  if kit_gh issue list -R "$r" --label bug --state all --limit "$limit" --json state,createdAt,closedAt \
      -q '.[] | "\(.state)\t\(.createdAt)\t\(.closedAt // "")"' >"$T/one" 2>"$T/err"; then
    n=$(grep -c . "$T/one" || true)
    [ "$n" -lt "$limit" ] || echo "$r: the read reached $limit issues, so older bugs are left out" >>"$T/unseen"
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

# The private rows, once for each list file (its products are named by their owner).
private=0
printf '%s\n' "$targets" | awk -F'\t' '$1 != "-" && !s[$1]++ { print $1 "\t" $3 }' >"$T/lists"
while IFS=$tab read -r h lf; do
  if ! out=$(as_product "$h" rows ${lf:+"$lf"} 2>"$T/err"); then note "the list of $h could not be read ($(head -1 "$T/err"))"; continue; fi
  c=$(printf '%s\n' "$out" | awk -F'\t' '$2 == "open" || $2 == "deferred" {
        i = tolower($3); g = tolower($6)
        if (i ~ /^ *private *$/ || g ~ /issue: *private/) c++ }
      END { print c + 0 }')
  echo "$h: $c open rows with issue: private; the list has no kind cell, so how many of them are bugs cannot be seen"
  [ "$c" = 0 ] || private=1
done <"$T/lists"
[ "$private" = 0 ] || unseen="$unseen${unseen:+; }the bugs among the rows with issue: private"
echo "Cannot see: ${unseen:+$unseen; }pull requests labelled bug (not counted)"
exit "$rc"
