#!/bin/sh
# check-lang.test.sh: check-lang.sh, the check of a site's language addresses, against curl-stub.sh: sites built as
# folders in a temporary folder. No request leaves the machine.
# Usage: sh starter/tools/tests/check-lang.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
# Needs: awk, sed. Ends with "check-lang: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # the commands run by sh -c hold their own $ in single quotes on purpose
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-check-lang-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
ok=0; bad=0; OUT=
fail() { bad=$((bad + 1)); echo "FAIL: $1"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; }
# t <name> <want exit> <want text or -> <command ...>
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); rc=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$rc" = "$want" ] && { [ "$text" = - ] || [ "$has" = 1 ]; }; then ok=$((ok + 1))
  else fail "$name (exit $rc, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi
}
# row <name> <table> <case> <seen> <result>: in the table of that title of the last t, the row of that case saw that
# value and gave that result.
row() {
  if printf '%s\n' "$OUT" | awk -v tb="$2" -v c="$3" -v s="$4" -v r="$5" '
      /^$/ { in_t = 0; next } $0 == tb { in_t = 1; next }
      in_t && substr($0, 1, 29) == sprintf("%-28s ", c) { n = split($0, f, /  +/); if (f[n - 1] == s && $NF == r) hit = 1 }
      END { exit !hit }'; then ok=$((ok + 1))
  else fail "$1 (no row \"$3\" seen \"$4\" $5 in table \"$2\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi
}
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }
export KIT_CURL="$here/curl-stub.sh" STUB_DIR="$T/stub" KIT_ORG="$T/org.md" KIT_LANG_WAIT=0
S=https://example.com
cl() { sh "$tools/check-lang.sh" "$@"; }
dir() { printf '%s/site/%s' "$STUB_DIR" "$(printf '%s' "$1" | tr / _)"; }
# page <lang> [<canonical>] [<x-default>]: a page of that language, with its links and the cookie script.
page() {
  d=$(dir "/$1"); mkdir -p "$d"
  printf '<!doctype html><html><head><link rel="canonical" href="%s"><link rel="alternate" hreflang="en" href="%s/en"><link rel="alternate" hreflang="id" href="%s/id"><link rel="alternate" hreflang="x-default" href="%s"></head><body><script>languageCookie(lang)</script></body></html>\n' \
    "${2:-$S/$1}" "$S" "$S" "${3:-$S/}" >"$d/body"
  printf '%s\n' "content-type: text/html" "cache-control: public, max-age=0, must-revalidate" >"$d/headers"
}
# redirect <folder> <status> <location> [<cache-control>]
redirect() { mkdir -p "$1"; echo "$2" >"$1/status"; printf '%s\n' "location: $3" "cache-control: ${4:-private, no-store}" >"$1/headers"; }
# fresh: a site that follows the scheme: /en, /id, the picker with its variants, /pricing moved, no /en/docs.
fresh() {
  rm -rf "${STUB_DIR:?}"; mkdir -p "$STUB_DIR"; : >"$KIT_ORG"
  page en; page id
  redirect "$(dir /)" 307 /en
  redirect "$(dir /)/h.Accept-Language__id-ID" 307 "$S/id"
  redirect "$(dir /)/h.Cookie__lang=id" 307 /id
  redirect "$(dir /pricing)" 308 /en/pricing ""
  mkdir -p "$(dir /en/pricing)"; printf 'x\n' >"$(dir /en/pricing)/body"
}

# ---------------------------------------------------------------- usage
fresh
t "usage: a site is needed" 2 "usage:" cl
t "usage: a plain http site is refused" 2 "usage:" cl http://example.com
t "usage: a site with a path is refused" 2 "usage:" cl "$S/en"
t "usage: an old address that is no path is refused" 2 "usage:" cl "$S" --old pricing
t "usage: an unknown flag is refused" 2 "usage:" cl "$S" --fast
t "usage: a usage error reads nothing" 0 - test ! -e "$STUB_DIR/calls"

# ---------------------------------------------------------------- a site that follows the scheme
fresh
t "pass: a site that follows the scheme passes" 0 "not seen: requests from outside this machine's country" cl "$S"
row "pass: /en answers 200 to Indonesian visitors" "page /en" "al-id status" 200 ok
row "pass: /id names itself as canonical" "page /id" "cc-id canonical" "$S/id" ok
row "pass: x-default points to /" "page /en" "none hreflang x-default" "$S/" ok
row "pass: no Set-Cookie on /id" "page /id" "al-en set-cookie" none ok
row "pass: the cookie script is seen" "page /en" "none script" seen ok
row "pass: Accept-Language id-ID goes to /id, as an address on the site" "root /" "al-id location" /id ok
row "pass: no header may go to /en" "root /" "none location" /en ok
row "pass: the cookie lang=id goes to /id" "root /" "cookie-id location" /id ok
row "pass: the root is private, no-store" "root /" "cc-id cache-control" "private, no-store" ok
row "pass: an old address moves to /en" "old /pricing" "al-id location" /en/pricing ok
row "skip: an old address that /en does not serve is skipped" "old /docs" skip 404 ok
t "pass: the line on other countries is printed once" 0 1 sh -c 'printf "%s\n" "$1" | grep -c "^not seen: requests from outside"' sh "$OUT"
t "pass: no row is a fault" 1 - sh -c 'printf "%s\n" "$1" | grep -q " fault$"' sh "$OUT"
t "pass: /docs itself is never read" 1 - grep -q "$S/docs\$" "$STUB_DIR/calls"
t "pass: reads ignore ~/.curlrc, follow no redirect, use https only and time out" 0 - awk '$1 != "-q" || /(^| )-L( |$)/ || !/--proto =https/ || !/--max-time 20 / { exit 1 }' "$STUB_DIR/calls"
t "pass: every read sends the generic User-Agent" 0 - awk '!/-A Mozilla\/5.0 \(compatible; site-check\)/ { exit 1 }' "$STUB_DIR/calls"
t "pass: only the four header sets and the cookie are sent" 0 - sh -c '! grep -- " -H " "$1" | grep -vqE -- " -H (Accept-Language: (en-US|id-ID)|cf-ipcountry: ID|Cookie: lang=(en|id)) "' sh "$STUB_DIR/calls"
t "pass: 4 reads of each page, 6 of the root, 1 + 4 of /pricing, 1 of /en/docs" 0 20 sh -c 'grep -c . "$1"' sh "$STUB_DIR/calls"

# ---------------------------------------------------------------- the pages
fresh; mkdir -p "$(dir /en)/h.cf-ipcountry__ID"; echo 302 >"$(dir /en)/h.cf-ipcountry__ID/status"; cp "$(dir /en)/headers" "$(dir /en)/h.cf-ipcountry__ID/headers"
t "status: /en that sends a country elsewhere fails" 1 - cl "$S"
row "status: the row names the header set" "page /en" "cc-id status" 302 fault
fresh; page id "$S/en"
t "canonical: /id naming /en as canonical fails" 1 - cl "$S"
row "canonical: the row" "page /id" "none canonical" "$S/en" fault
fresh; page en "" "$S/en"
t "hreflang: x-default to /en fails" 1 - cl "$S"
row "hreflang: the row" "page /en" "al-en hreflang x-default" "$S/en" fault
fresh; redirect "$(dir /pricing)" 308 /en#pricing ""
t "old: a 308 to an anchor under /en is a note, no fault" 0 - cl "$S"
row "old: the anchor row" "old /pricing" "none location" "/en#pricing" note
fresh; redirect "$(dir /pricing)" 308 https://docs.example.com/x ""
t "old: a 308 to an outside https address is a note, no fault" 0 - cl "$S"
fresh; redirect "$(dir /pricing)" 308 "$S:443/pricing" ""
t "old: a 308 to this site written with a port fails" 1 - cl "$S"
fresh; redirect "$(dir /pricing)" 308 "$S#x" ""
t "old: a 308 to this site with only an anchor fails" 1 - cl "$S"
fresh; redirect "$(dir /pricing)" 308 /id/pricing ""
t "old: a 308 to a page outside /en fails" 1 - cl "$S"
row "old: the outside row" "old /pricing" "none location" "/id/pricing" fault
fresh; redirect "$(dir /pricing)" 307 /en/pricing ""
t "old: a 307 fails" 1 - cl "$S"
fresh; page en "" "$S"; page id "" "$S"
t "hreflang: x-default to the bare site without its last slash passes" 0 - cl "$S"
fresh; echo "set-cookie: session=1; Path=/" >>"$(dir /en)/headers"
t "set-cookie: another cookie on /en fails" 1 - cl "$S"
row "set-cookie: the row" "page /en" "none set-cookie" "session=1; Path=/" fault
fresh; printf '%s\n' "cache-control: public, max-age=0" "set-cookie: lang=id; Path=/" >"$(dir /id)/headers"
t "set-cookie: a cookie lang on a language page fails, also when it answers public, max-age=0" 1 - cl "$S"
row "set-cookie: the row" "page /id" "none set-cookie" "lang=id; Path=/" fault
fresh; printf '%s\n' "cache-control: public, max-age=0" "set-cookie: session=1; Path=/" >"$(dir /id)/headers"
t "set-cookie: another cookie fails, also on a page that answers public, max-age=0" 1 - cl "$S"
row "set-cookie: that row" "page /id" "none set-cookie" "session=1; Path=/" fault
fresh; printf '%s\n' "cache-control: public, s-maxage=3600" "set-cookie: lang=id; Path=/" >"$(dir /id)/headers"
t "set-cookie: a cookie lang on a page a shared cache keeps fails" 1 - cl "$S"
row "set-cookie: that row" "page /id" "none set-cookie" "lang=id; Path=/" fault
fresh; sed 's/languageCookie(lang)/x()/' "$(dir /en)/body" >"$T/b"; cp "$T/b" "$(dir /en)/body"
t "script: a page without languageCookie is a note, no fault" 0 - cl "$S"
row "script: the row says not seen" "page /en" "none script" "not seen" note

# ---------------------------------------------------------------- the root
fresh; redirect "$(dir /)" 200 /en
t "root: a root that answers 200 fails" 1 - cl "$S"
row "root: the row" "root /" "none status" 200 fault
fresh; rm -rf "$(dir /)/h.Accept-Language__id-ID"
t "root: Accept-Language id-ID sent to /en fails" 1 - cl "$S"
row "root: the row" "root /" "al-id location" /en fault
fresh; redirect "$(dir /)" 307 /en "public, max-age=0"
t "root: a root a cache may keep fails" 1 - cl "$S"
row "root: the row" "root /" "none cache-control" "public, max-age=0" fault
fresh; rm -rf "$(dir /)/h.Cookie__lang=id"
t "root: a root that ignores the cookie lang fails" 1 - cl "$S"
row "root: the row" "root /" "cookie-id location" /en fault

# ---------------------------------------------------------------- old addresses
fresh; echo 301 >"$(dir /pricing)/status"
t "old: a 301 fails" 1 - cl "$S"
row "old: the row" "old /pricing" "none status" 301 fault
fresh; redirect "$(dir /pricing)" 308 "$S/en" ""
t "old: a move to another page under /en is a note, no fault" 0 - cl "$S"
row "old: the row, with the address as a path on the site" "old /pricing" "al-en location" /en note
fresh; redirect "$(dir /about)" 308 /en/about ""; mkdir -p "$(dir /en/about)"
t "old: --old names the addresses to try" 0 - cl "$S" --old /about
row "old: the row" "old /about" "cc-id location" /en/about ok
absent "old: and not the default ones" "old /pricing"

# ---------------------------------------------------------------- the skip list
fresh; printf '%s\n' "| Key | Value |" "|---|---|" "| \`lang_check.skip.1\` | docs.example.org |" "| \`lang_check.skip.2\` | Example.com |" >"$KIT_ORG"
t "skip: a host on the skip list is skipped" 0 "skip: example.com is on the skip list (lang_check.skip.2)" cl "$S"
t "skip: and nothing is read" 0 - test ! -e "$STUB_DIR/calls"
fresh; printf '%s\n' "| Key | Value |" "|---|---|" "| \`lang_check.skip.1\` | docs.example.org |" >"$KIT_ORG"
t "skip: another host is checked" 0 "not seen: requests from outside" cl "$S"
absent "skip: with no skip line" "skip: example.com"

echo "check-lang: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
