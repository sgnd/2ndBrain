#!/bin/sh
# check-lang.sh: reads the language addresses of a bilingual site (English and Indonesian) and says where they differ
# from the scheme below. It only reads, with curl.
# Usage: sh check-lang.sh <https://host> [--old <path>]...
#   The scheme:
#   - /en and /id answer 200 whatever the visitor's language or country. Each names itself as canonical, and links
#     hreflang en (<site>/en), id (<site>/id) and x-default (<site>/). Neither sends Set-Cookie: the page script sets
#     the cookie lang, through languageCookie(lang).
#   - The root / is only a picker: 307 to /en or /id, with Cache-Control private and no-store, and it follows the
#     cookie lang.
#   - An old English address without a prefix answers 308 to /en<same path>; a 308 to another page or anchor under
#     /en, or to an outside https address such as a docs site, is a note. A 200 or a 307 is a fault.
#   Each case is read four times: with no extra header, with Accept-Language: en-US, with Accept-Language: id-ID and
#   with cf-ipcountry: ID. The root is also read twice with the cookie lang (en, then id). --old names an old address
#   to try, more than once (default /pricing and /docs); one that answers 404 under /en too is skipped.
#   Pages deeper than /en and /id are not read.
#   A host that a row lang_check.skip.<n> of the organization file names is skipped whole (exit 0): a docs site, say.
# Output: one table per check: the header set, what was expected, what was seen, and ok, fault or note. A note is no
#   fault: a page whose HTML does not hold languageCookie ("not seen": the script may set it another way). Last, once: "not seen:
#   requests from outside this machine's country": a CDN may replace the cf-ipcountry this machine sends.
# It makes only GET reads, one a second, with a generic User-Agent; it follows no redirect, sends no token and ignores
# ~/.curlrc. KIT_CURL names another curl and KIT_LANG_WAIT the seconds between reads (both for the tests).
# Needs: curl, awk, sed, tr. Exit: 0 no fault (notes and skips pass), 1 a fault, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
usage() { echo "usage: sh check-lang.sh <https://host> [--old <path>]..." >&2; exit 2; }
# is <regex> <value>: the value is one line and matches the extended regular expression.
is() { printf '%s' "$2" | awk -v re="$1" '{ n++; if ($0 !~ re) bad = 1 } END { exit !(n == 1 && !bad) }'; }
path_re='^/[A-Za-z0-9._~/-]*$'
curl=${KIT_CURL:-curl}
pause=${KIT_LANG_WAIT:-1}
site=; olds=
while [ $# -gt 0 ]; do
  case $1 in
    --old) [ $# -ge 2 ] || usage; is "$path_re" "$2" || usage; olds="$olds $2"; shift 2 ;;
    -*) usage ;;
    *) [ -z "$site" ] || usage; site=$1; shift ;;
  esac
done
is '^https://[A-Za-z0-9.-]+(:[0-9]+)?$' "$site" || usage
is '^[0-9]$' "$pause" || usage
[ -n "$olds" ] || olds="/pricing /docs"
host=${site#https://}; host=${host%%:*}

# The skip list: lang_check.skip.<n> rows of the organization file.
skip=$(org_all | awk -F'\t' -v h="$host" '$1 ~ /^lang_check\.skip\.[A-Za-z0-9_-]+$/ && tolower($2) == tolower(h) { print $1; exit }')
if [ -n "$skip" ]; then echo "skip: $host is on the skip list ($skip)"; exit 0; fi

T=$(mktemp -d "${TMPDIR:-/tmp}/check-lang.XXXXXX") || exit 1
trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
failed=0; reads=0
clean() { tr -cd '[:print:]' | cut -c1-200; }

# get <path> [<header>]: one GET of the site's path, a second after the one before. The body goes to $T/body, the
# header lines of the answer to $T/head; code is the status, 000 when no answer came (the reason in $T/err).
get() {
  [ "$reads" = 0 ] || sleep "$pause"; reads=$((reads + 1))
  _p=$1; _h=${2:-}
  set -- -q -sS --max-time 20 --max-filesize 20000000 --proto =https -A 'Mozilla/5.0 (compatible; site-check)' \
    -D "$T/raw" -o "$T/body" -w '%{http_code}'
  [ -z "$_h" ] || set -- "$@" -H "$_h"
  : >"$T/raw"; : >"$T/body"
  code=$("$curl" "$@" "$site$_p" 2>"$T/err") || code=000
  is '^[0-9][0-9][0-9]$' "$code" || code=000
  tr -d '\r' <"$T/raw" | awk 'tolower($0) ~ /^http\// { h = ""; next } { h = h $0 "\n" } END { printf "%s", h }' >"$T/head"
}
# hdr <name>: the value of that header of the last answer, its lines joined with ", ".
hdr() {
  awk -v n="$1" 'index(tolower($0), n ":") == 1 { sub(/^[^:]*:[ \t]*/, ""); v = v (v == "" ? "" : ", ") $0 } END { print v }' "$T/head" | clean
}
# link_href <attribute> <value>: the href of the first <link> in the body whose attribute has that value (any case,
# any order, quotes " or ' or none).
link_href() {
  awk -v at="$1" -v val="$2" -v q="'" 'BEGIN { RS = "<" }
    tolower(substr($0, 1, 5)) ~ /^link[ \t\n]/ {
      t = $0; sub(/>.*/, "", t); gsub(/[\t\n]/, " ", t); lt = tolower(t)
      if (lt !~ (" " at "=[\"" q "]?" val "([\"" q " /]|$)")) next
      if (!match(lt, " href=[\"" q "]?[^\"" q " ]*")) next
      v = substr(t, RSTART + 6, RLENGTH - 6); sub("^[\"" q "]", "", v); print v; exit }' "$T/body" | clean
}
# local_path <address>: the path of an address on this site; any other address stays as it is.
local_path() { case $1 in "$site"/*|"$site") _l=${1#"$site"}; echo "${_l:-/}" ;; *) echo "$1" ;; esac; }
table() { printf '\n%s\n%-28s %-30s %-30s %s\n' "$1" case expected seen result; }
# row <case> <expected> <seen> <ok|fault|note>
row() { printf '%-28s %-30s %-30s %s\n' "$1" "$2" "${3:-none}" "$4"; [ "$4" != fault ] || failed=1; }
# verdict <seen> <wanted>...: ok when the seen value is one of the wanted ones, else fault.
verdict() { _s=$1; shift; for _w in "$@"; do [ "$_s" != "$_w" ] || { echo ok; return 0; }; done; echo fault; }
lower_cc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -d ' \t'; }

sets="none al-en al-id cc-id"
hset() {
  case $1 in
    none) hv= ;;
    al-en) hv="Accept-Language: en-US" ;;
    al-id) hv="Accept-Language: id-ID" ;;
    cc-id) hv="cf-ipcountry: ID" ;;
  esac
}

# 1. The pages /en and /id.
for lang in en id; do
  table "page /$lang"
  for s in $sets; do
    hset "$s"; get "/$lang" "$hv"
    row "$s status" 200 "$code" "$(verdict "$code" 200)"
    [ "$code" = 200 ] || continue
    c=$(link_href rel canonical)
    row "$s canonical" "$site/$lang" "$c" "$(verdict "$c" "$site/$lang")"
    for h in en id x-default; do
      want=$site/$h; [ "$h" != x-default ] || want=$site/
      v=$(link_href hreflang "$h")
      row "$s hreflang $h" "$want" "$v" "$(verdict "$v" "$want" "${want%/}")"
    done
    ck=$(hdr set-cookie)
    if [ -z "$ck" ]; then row "$s set-cookie" none "" ok
    else row "$s set-cookie" none "$ck" fault; fi
    if grep -q languageCookie "$T/body"; then row "$s script" languageCookie seen ok
    else row "$s script" languageCookie "not seen" note; fi
  done
done

# 2. The root picker.
table "root /"
for s in $sets cookie-en cookie-id; do
  case $s in
    cookie-*) hv="Cookie: lang=${s#cookie-}"; wants="/${s#cookie-}" ;;
    al-en) hset "$s"; wants=/en ;;
    al-id) hset "$s"; wants=/id ;;
    *) hset "$s"; wants="/en or /id" ;;
  esac
  get / "$hv"
  row "$s status" 307 "$code" "$(verdict "$code" 307)"
  [ "$code" = 307 ] || continue
  loc=$(local_path "$(hdr location)")
  if [ "$wants" = "/en or /id" ]; then r=$(verdict "$loc" /en /id); else r=$(verdict "$loc" "$wants"); fi
  row "$s location" "$wants" "$loc" "$r"
  cc=$(lower_cc "$(hdr cache-control)")
  r=fault; case ,$cc, in *,private,*) case ,$cc, in *,no-store,*) r=ok ;; esac ;; esac
  row "$s cache-control" "private, no-store" "$(hdr cache-control)" "$r"
done

# 3. Old addresses without a prefix.
for p in $olds; do
  table "old $p"
  get "/en$p"
  if [ "$code" = 404 ]; then row "skip" "/en$p answers" 404 ok; continue; fi
  for s in $sets; do
    hset "$s"; get "$p" "$hv"
    row "$s status" 308 "$code" "$(verdict "$code" 308)"
    [ "$code" = 308 ] || continue
    loc=$(local_path "$(hdr location)")
    # The same page under /en is ok; another page or anchor under /en, or an https address on another host (a docs site),
    # is a chosen target: a note. Anything else, such as a target on this site outside /en, is a fault.
    case $loc in
      "/en$p") r=ok ;;
      /en|/en/*|/en#*|/en\?*) r=note ;;
      https://*)
        _h=${loc#https://}; _h=${_h%%[/:?#]*}; _sh=${site#https://}; _sh=${_sh%%[/:?#]*}
        if [ "$(printf '%s' "$_h" | tr '[:upper:]' '[:lower:]')" = "$(printf '%s' "$_sh" | tr '[:upper:]' '[:lower:]')" ]; then r=fault; else r=note; fi ;;
      *) r=fault ;;
    esac
    row "$s location" "/en$p" "$loc" "$r"
  done
done

echo
echo "not seen: requests from outside this machine's country"
[ "$failed" = 0 ]
