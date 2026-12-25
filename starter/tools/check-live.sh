#!/bin/sh
# check-live.sh: the check after a site deploy: the pages answer with the build just deployed, and the files that change
# with a release are not kept long by a shared cache. It only reads, with curl.
# Usage: sh check-live.sh <https://host> <commit> [--build-id <id>] [--page <path>]... [--tries <n>] [--wait <seconds>]
#   <commit> is the full 40-character sha that was deployed. --page may be given more than once (default "/").
#   1. Release. Reads every page <tries> times (default 20), <wait> seconds apart (default 9: about three minutes), as
#      plain reads without a query string. A new deployment takes a while to reach every location of a CDN, and until
#      then a read may still get the build before. A page names its build in <meta name="release" content="<commit>">
#      (any framework, static pages too), or, with --build-id (the .next/BUILD_ID of the deployed build), in the comment
#      a Next.js build writes right after the doctype: the first 24 characters of the id, "-" written as "_". The meta
#      comes first; the build id is read on a page without it. Every other answer is logged with its time as an "old:"
#      line. Any other answer in the last quarter of the reads fails the page: the old build is still served at the
#      end. An old answer after a new one warns: two builds side by side, and the reads are only samples. A page that
#      names no build is "unknown", never a pass.
#   2. Cache. Reads Cache-Control of /llms.txt, /sitemap.xml, /robots.txt and the web manifest (the <link rel="manifest">
#      of the first page, else /manifest.webmanifest). These change with a release, so a shared cache lifetime of a day
#      or more fails: s-maxage, or max-age when there is no s-maxage (private, no-store and no-cache count as none). Then
#      one hashed file under /_next/static/ that the first page names in an attribute, on this site (a file on another
#      host is skipped): a max-age under a day warns, because a file whose name is its content may be kept for a year.
#   3. Revalidation. One conditional read (If-None-Match with the ETag just received) of the first page and of
#      /llms.txt. A 304 that carries a shared cache lifetime of a day or more fails: a cache rule that skips the 304
#      can leave a year-long lifetime on it.
# Output: one line per check, starting "pass:", "warn:", "fail:" or "skip:" (a check that does not apply, such as a file
# the site does not serve, or a page with no ETag). It makes only GET reads, sends no cookie, no token and no header but
# If-None-Match, follows no redirect and ignores ~/.curlrc. It stands alone (no lib.sh, no organization file), so a
# product may copy it, as check-deploy.sh: docs/adopt.md, "A deploy is live". KIT_CURL names another curl (the tests).
# Needs: curl, awk, sed, tr, date. Exit: 0 nothing failed (warnings and skips pass), 1 a check failed, 2 usage error.
set -eu
usage() { echo "usage: sh check-live.sh <https://host> <commit> [--build-id <id>] [--page <path>]... [--tries <n>] [--wait <seconds>]" >&2; exit 2; }
# is <regex> <value>: the value is one line and matches the extended regular expression.
is() { printf '%s' "$2" | awk -v re="$1" '{ n++; if ($0 !~ re) bad = 1 } END { exit !(n == 1 && !bad) }'; }
path_re='^/[A-Za-z0-9._~/-]*$'
curl=${KIT_CURL:-curl}
site=; sha=; build=; pages=; tries=20; wait=9
while [ $# -gt 0 ]; do
  case $1 in
    --build-id|--page|--tries|--wait)
      [ $# -ge 2 ] || usage
      case $1 in --build-id) build=$2 ;; --page) pages="$pages $2" ;; --tries) tries=$2 ;; *) wait=$2 ;; esac
      is "$path_re" "$2" || [ "$1" != --page ] || usage
      shift 2 ;;
    -*) usage ;;
    *) if [ -z "$site" ]; then site=$1; elif [ -z "$sha" ]; then sha=$1; else usage; fi; shift ;;
  esac
done
is '^https://[A-Za-z0-9.-]+(:[0-9]+)?$' "$site" || usage
{ is '^[0-9a-f]+$' "$sha" && [ ${#sha} = 40 ]; } || usage
[ -z "$build" ] || is '^[A-Za-z0-9_-]+$' "$build" || usage
{ is '^[1-9][0-9]?[0-9]?$' "$tries" && is '^[0-9][0-9]?[0-9]?$' "$wait"; } || usage
[ -n "$pages" ] || pages=/
T=$(mktemp -d "${TMPDIR:-/tmp}/check-live.XXXXXX") || exit 1
trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
failed=0; day=86400
line() { printf '%s: %s\n' "$1" "$2"; [ "$1" != fail ] || failed=1; }
clean() { tr -cd '[:print:]' | cut -c1-200; }

# get <path> [<etag>]: one GET of the site's path. The body goes to $T/body, the header lines of the answer to $T/head;
# code is the status, 000 when no answer came (the reason in $T/err).
get() {
  _p=$1; _tag=${2:-}
  set -- -q -sS --max-time 20 --max-filesize 20000000 --proto =https -D "$T/raw" -o "$T/body" -w '%{http_code}'
  [ -z "$_tag" ] || set -- "$@" -H "If-None-Match: $_tag"
  : >"$T/raw"; : >"$T/body"
  code=$("$curl" "$@" "$site$_p" 2>"$T/err") || code=000
  is '^[0-9][0-9][0-9]$' "$code" || code=000
  tr -d '\r' <"$T/raw" | awk 'tolower($0) ~ /^http\// { h = ""; next } { h = h $0 "\n" } END { printf "%s", h }' >"$T/head"
}
# hdr <name>: the value of that header of the last answer, its lines joined with ", ".
hdr() {
  awk -v n="$1" 'index(tolower($0), n ":") == 1 { sub(/^[^:]*:[ \t]*/, ""); v = v (v == "" ? "" : ", ") $0 } END { print v }' "$T/head" | clean
}
# lifetime <shared|own> <cache-control>: the seconds a cache may keep the answer, empty when the header names none.
# shared: s-maxage, else max-age; own: max-age. private (shared only), no-store and no-cache are 0.
lifetime() {
  printf '%s\n' "$2" | tr '[:upper:]' '[:lower:]' | awk -F, -v k="$1" '{ for (i = 1; i <= NF; i++) { d = $i; gsub(/[ \t"]/, "", d)
      if (d == "no-store" || d == "no-cache" || (d == "private" && k == "shared")) z = 1
      else if (d ~ /^s-maxage=[0-9]+$/) s = substr(d, 10)
      else if (d ~ /^max-age=[0-9]+$/) m = substr(d, 9) } }
    END { v = (k == "shared" && s != "") ? s : m; if (z) v = 0; if (v != "") { v += 0; if (v > 999999999) v = 999999999; print v } }'
}
# build_of: what the page in $T/body names, as "release <commit>" or "build <id>", empty when it names neither. The
# release meta comes first; with --build-id, a page without it is read for the build id after the doctype.
build_of() {
  _m=$(tag_attr meta name release content <"$T/body" | clean)
  if [ -n "$_m" ]; then echo "release $_m"; return 0; fi
  [ -n "$build" ] || return 0
  _b=$(awk 'NR == 1 { if (match($0, /^<![Dd][Oo][Cc][Tt][Yy][Pp][Ee] [Hh][Tt][Mm][Ll]><!--[A-Za-z0-9_-]+-->/)) {
      s = substr($0, 1, RLENGTH); sub(/^[^>]*><!--/, "", s); sub(/-->$/, "", s); print s }; exit }' "$T/body" | clean)
  [ -z "$_b" ] || echo "build $_b"
}
# tag_attr <tag> <attribute> <value> <wanted attribute>: the wanted attribute of the first <tag> on standard input whose
# attribute has that value (any case, any order, quotes " or ' or none).
tag_attr() {
  awk -v tag="$1" -v at="$2" -v val="$3" -v want="$4" -v q="'" 'BEGIN { RS = "<" }
    tolower(substr($0, 1, length(tag) + 1)) ~ ("^" tag "[ \t\n]") {
      t = $0; sub(/>.*/, "", t); gsub(/[\t\n]/, " ", t); lt = tolower(t)
      if (lt !~ (" " at "=[\"" q "]?" val "([\"" q " /]|$)")) next
      if (!match(lt, " " want "=[\"" q "]?[^\"" q " ]*")) next
      v = substr(t, RSTART + length(want) + 2, RLENGTH - length(want) - 2); sub("^[\"" q "]", "", v); print v; exit }'
}

# 1. Release.
what=release; wants="release $sha"
if [ -n "$build" ]; then
  bwant=$(printf '%s' "$build" | cut -c1-24 | tr - _); what="release or build"; wants="release $sha or build $bwant"
fi
settled=$(((tries + 3) / 4))
r=1
while [ "$r" -le "$tries" ]; do
  i=0
  for p in $pages; do
    i=$((i + 1)); problem=
    get "$p"
    if [ "$code" = 000 ]; then problem="had no answer: $(head -n 1 "$T/err" | clean)"
    elif [ "$code" != 200 ]; then problem="answered $code"
    else
      got=$(build_of)
      if [ -z "$got" ]; then problem="names no $what (unknown)"
      elif [ "$got" != "release $sha" ] && { [ -z "$build" ] || [ "$got" != "build $bwant" ]; }; then problem="is of $got"
      else : >"$T/new.$i"; fi
      [ "$r" != "$tries" ] || [ "$i" != 1 ] || cp "$T/body" "$T/first"
    fi
    if [ -n "$problem" ]; then
      echo "old: $(date -u +%Y-%m-%dT%H:%M:%SZ) read $r of $tries: $p $problem"
      [ ! -f "$T/new.$i" ] || : >"$T/back.$i"
      if [ "$r" -gt $((tries - settled)) ]; then echo "$problem" >>"$T/late.$i"; else echo x >>"$T/early.$i"; fi
    fi
  done
  [ "$r" = "$tries" ] || sleep "$wait"
  r=$((r + 1))
done
i=0
for p in $pages; do
  i=$((i + 1))
  early=0; [ ! -f "$T/early.$i" ] || early=$(awk 'END { print NR }' "$T/early.$i")
  [ ! -f "$T/back.$i" ] || line warn "release $p: an old answer came after a new one, so two builds were served side by side; the reads are samples, and a pass is no proof that every location serves the new build"
  if [ ! -f "$T/late.$i" ]; then line pass "release $p: of $wants in the last $settled of $tries reads ($early other answers before)"
  else
    last=$(tail -n 1 "$T/late.$i")
    case $last in
      *"(unknown)") line fail "release $p: unknown, the page names no $what: never a pass" ;;
      *) line fail "release $p: $(awk 'END { print NR }' "$T/late.$i") of the last $settled reads were not of $wants; the last $last" ;;
    esac
  fi
done

# 2. Cache.
for p in $pages; do first=$p; break; done
manifest=/manifest.webmanifest
if [ -f "$T/first" ]; then
  href=$(tag_attr link rel manifest href <"$T/first" | clean)
  href=${href%%\?*}; href=${href#"$site"}
  if [ -n "$href" ]; then
    if is "$path_re" "$href" && ! is '^//' "$href"; then manifest=$href; else manifest=; line skip "cache of the web manifest: its link is no path on this site: $href"; fi
  fi
fi
for p in /llms.txt /sitemap.xml /robots.txt $manifest; do
  get "$p"; cc=$(hdr cache-control)
  case $code in
    200)
      s=$(lifetime shared "$cc")
      if [ -n "$s" ] && [ "$s" -ge "$day" ]; then line fail "cache $p: a shared cache may keep it for ${s}s (a day or more): cache-control: $cc"
      else line pass "cache $p: cache-control: ${cc:-none}"; fi ;;
    404|410) line skip "cache $p: not served ($code)" ;;
    000) line fail "cache $p: no answer: $(head -n 1 "$T/err" | clean)" ;;
    *) line fail "cache $p: answered $code" ;;
  esac
done
# The first hashed file the page names where an attribute value starts: a path on this site (a base path included), the
# site's own address, or an address on another host, which is skipped and never read.
static=
[ ! -f "$T/first" ] || static=$(awk -v q="'" 'BEGIN { re = "[\"" q "=](https?:)?(//[A-Za-z0-9.:-]+)?/([A-Za-z0-9._~-]+/)*_next/static/[A-Za-z0-9._~/-]+[.](js|css)" }
  match($0, re) { print substr($0, RSTART + 1, RLENGTH - 1); exit }' "$T/first" | clean)
case $static in "$site"/*) static=${static#"$site"} ;; esac
if [ -z "$static" ]; then
  if [ -f "$T/first" ]; then line skip "cache of a hashed file: $first names no file under /_next/static/"
  else line skip "cache of a hashed file: $first did not answer with its page on the last read"; fi
elif ! is "$path_re" "$static" || is '^//' "$static"; then line skip "cache of a hashed file: it is on another host, not read: $static"
else
  get "$static"; cc=$(hdr cache-control)
  if [ "$code" != 200 ]; then line fail "cache $static: answered $code"
  else
    s=$(lifetime own "$cc")
    if [ -z "$s" ] || [ "$s" -lt "$day" ]; then line warn "cache $static: a hashed file kept for ${s:-0}s, under a day (a year is safe for a file whose name is its content): cache-control: ${cc:-none}"
    else line pass "cache $static: cache-control: $cc"; fi
  fi
fi

# 3. Revalidation.
for p in "$first" /llms.txt; do
  get "$p"
  case $code in
    200) ;;
    404|410) line skip "revalidation $p: not served ($code)"; continue ;;
    *) line skip "revalidation $p: answered $code, no ETag to send"; continue ;;
  esac
  tag=$(hdr etag)
  if [ -z "$tag" ]; then line skip "revalidation $p: no ETag"; continue; fi
  get "$p" "$tag"; cc=$(hdr cache-control)
  case $code in
    304)
      s=$(lifetime shared "$cc")
      if [ -n "$s" ] && [ "$s" -ge "$day" ]; then line fail "revalidation $p: the 304 lets a shared cache keep it for ${s}s (a day or more): cache-control: $cc"
      else line pass "revalidation $p: 304, cache-control: ${cc:-none}"; fi ;;
    200) line pass "revalidation $p: answered 200 to If-None-Match, no 304 to check" ;;
    *) line fail "revalidation $p: answered $code to If-None-Match" ;;
  esac
done
[ "$failed" = 0 ]
