#!/bin/sh
# check-live.test.sh: check-live.sh, the check after a site deploy, against curl-stub.sh: sites built as folders in a
# temporary folder. No request leaves the machine.
# Usage: sh starter/tools/tests/check-live.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: awk, sed. Ends with "check-live: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # the commands run by sh -c and awk hold their own $ in single quotes on purpose
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-check-live-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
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
# absent <name> <text>: the output of the last t does not hold the text.
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }
# present <name> <text>: the output of the last t holds the text.
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) fail "$1 (the output lacks \"$2\")" ;; esac; }
export KIT_CURL="$here/curl-stub.sh" STUB_DIR="$T/stub"
NEW=1111111111111111111111111111111111111111; OLD=2222222222222222222222222222222222222222
S=https://example.com
cl() { sh "$tools/check-live.sh" "$@"; }
# page <path> <release meta, or "" for none> [<header line>...]: a page with that release and a hashed file.
page() {
  d="$STUB_DIR/site/$(printf '%s' "$1" | tr / _)"; mkdir -p "$d"; m=
  [ -z "$2" ] || m="<meta name=\"release\" content=\"$2\"/>"
  printf '<!DOCTYPE html><html><head>%s<script src="/_next/static/chunks/main-abc123.js"></script></head><body>x</body></html>\n' "$m" >"$d/body"
  shift 2; printf '%s\n' "content-type: text/html" "cache-control: public, max-age=0, must-revalidate" 'etag: "p1"' "$@" >"$d/headers"
}
# file <path> <header line>...: a file of the site with these headers.
file() { d="$STUB_DIR/site/$(printf '%s' "$1" | tr / _)"; mkdir -p "$d"; printf 'x\n' >"$d/body"; shift; printf '%s\n' "$@" >"$d/headers"; }
# fresh: a site that passes every check: the new release, short rules for the text files, a year for the hashed file,
# and a 304 with the page rule.
fresh() {
  rm -rf "${STUB_DIR:?}"; mkdir -p "$STUB_DIR"
  page / "$NEW"
  for f in /llms.txt /sitemap.xml /robots.txt /manifest.webmanifest; do file "$f" "cache-control: public, max-age=0, must-revalidate" 'etag: "f1"'; done
  file /_next/static/chunks/main-abc123.js "cache-control: public, max-age=31536000, immutable"
  printf '%s\n' "cache-control: public, max-age=0, must-revalidate" >"$STUB_DIR/site/_/304"
  printf '%s\n' "cache-control: public, max-age=0, must-revalidate" >"$STUB_DIR/site/_llms.txt/304"
}
dir() { printf '%s/site/%s' "$STUB_DIR" "$(printf '%s' "$1" | tr / _)"; }

# ---------------------------------------------------------------- usage
fresh
t "usage: a site and a commit are needed" 2 "usage:" cl "$S"
t "usage: a short commit is refused" 2 "usage:" cl "$S" 1111111
t "usage: a commit in capitals is refused" 2 "usage:" cl "$S" "$(printf '%s' "$NEW" | tr 1 A)"
t "usage: a plain http site is refused" 2 "usage:" cl http://example.com "$NEW"
t "usage: a site with a path is refused" 2 "usage:" cl "$S/en" "$NEW"
t "usage: a site on two lines is refused" 2 "usage:" cl "$S
https://example.org" "$NEW"
t "usage: a page with a query string is refused" 2 "usage:" cl "$S" "$NEW" --page "/?x=1"
t "usage: a page that is no path is refused" 2 "usage:" cl "$S" "$NEW" --page en
t "usage: zero tries are refused" 2 "usage:" cl "$S" "$NEW" --tries 0
t "usage: a wait that is no number is refused" 2 "usage:" cl "$S" "$NEW" --wait 1s
t "usage: a build id with a slash is refused" 2 "usage:" cl "$S" "$NEW" --build-id a/b
t "usage: an unknown flag is refused" 2 "usage:" cl "$S" "$NEW" --fast
t "usage: a usage error reads nothing" 0 - test ! -e "$STUB_DIR/calls"

# ---------------------------------------------------------------- 1. release
fresh
t "release: the release meta of the deployed commit passes" 0 "pass: release /: of release $NEW in the last 1 of 4 reads (0 other answers before)" cl "$S" "$NEW" --tries 4 --wait 0
present "release: every cache check passes" "pass: cache /llms.txt: cache-control: public, max-age=0, must-revalidate"
present "release: the manifest is read" "pass: cache /manifest.webmanifest:"
present "release: the hashed file is read" "pass: cache /_next/static/chunks/main-abc123.js: cache-control: public, max-age=31536000, immutable"
present "release: the 304 of the page passes" "pass: revalidation /: 304, cache-control: public, max-age=0, must-revalidate"
absent "release: no old answer is logged" "old:"
t "release: the page is read the set number of times, then twice to revalidate" 0 6 cat "$(dir /)/n"
t "release: reads send no query string" 1 - grep -q '?' "$STUB_DIR/calls"
t "release: reads ignore ~/.curlrc, follow no redirect, use https only and time out" 0 - awk '$1 != "-q" || /(^| )-L( |$)/ || !/--proto =https/ || !/--max-time 20 / { exit 1 }' "$STUB_DIR/calls"
t "release: only the conditional reads send a header, and only If-None-Match" 0 2 sh -c 'grep -c -- " -H " "$1"' sh "$STUB_DIR/calls"
t "release: the conditional read sends the ETag just received" 0 - grep -q -- '-H If-None-Match: "p1"' "$STUB_DIR/calls"

fresh; page / "$OLD"
t "release: the old page to the end fails" 1 "fail: release /: 1 of the last 1 reads were not of release $NEW; the last is of release $OLD" cl "$S" "$NEW" --tries 3 --wait 0
present "release: each old answer is logged with its time" "read 3 of 3: / is of release $OLD"
t "release: and the time is UTC to the second" 0 - sh -c 'printf "%s\n" "$1" | grep -qE "^old: [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z read 1 of 3: / "' sh "$OUT"

fresh; for n in 1 2 3; do sed "s/$NEW/$OLD/" "$(dir /)/body" >"$(dir /)/body.$n"; done
t "release: old answers early, then the new build to the end, passes" 0 "pass: release /: of release $NEW in the last 2 of 8 reads (3 other answers before)" cl "$S" "$NEW" --tries 8 --wait 0
present "release: and the early old answers are logged" "read 3 of 8: / is of release $OLD"
absent "release: the reads after them are not" "read 4 of 8"
absent "release: old answers before any new one do not warn" "warn: release"

fresh; for n in 1 2 3 4 5 6 7 8; do cp "$(dir /)/body" "$(dir /)/body.$n"; done
for n in 3 5; do sed "s/$NEW/$OLD/" "$(dir /)/body" >"$(dir /)/body.$n"; done
t "release: an old answer after a new one warns, though the page passes" 0 "warn: release /: an old answer came after a new one, so two builds were served side by side" cl "$S" "$NEW" --tries 8 --wait 0
present "release: and the page still passes" "pass: release /: of release $NEW in the last 2 of 8 reads (2 other answers before)"

fresh; for n in 1 2 3 4 5 6 7; do cp "$(dir /)/body" "$(dir /)/body.$n"; done; sed "s/$NEW/$OLD/" "$(dir /)/body" >"$(dir /)/body.7"
t "release: an old answer in the last quarter fails, though the last read is new" 1 "fail: release /: 1 of the last 2 reads were not of release $NEW" cl "$S" "$NEW" --tries 8 --wait 0

fresh; page / ""
t "release: a page that names no release is unknown, never a pass" 1 "fail: release /: unknown, the page names no release: never a pass" cl "$S" "$NEW" --tries 2 --wait 0
absent "release: no pass line for it" "pass: release"

fresh; printf "<!doctype html><html><head><meta content='%s' data-x=1 name='release'></head></html>\n" "$NEW" >"$(dir /)/body"
t "release: the meta in another attribute order, with single quotes, passes" 0 "pass: release /: of release $NEW" cl "$S" "$NEW" --tries 1 --wait 0
fresh; printf '<html><head><meta name="release-notes" content="%s"><meta name="description" content="%s"></head></html>\n' "$NEW" "$NEW" >"$(dir /)/body"
t "release: another meta that holds the commit does not count" 1 "unknown, the page names no release" cl "$S" "$NEW" --tries 1 --wait 0

fresh; page /en "$NEW"; page /id "$OLD"
t "release: each page is judged on its own" 1 "fail: release /id:" cl "$S" "$NEW" --page /en --page /id --tries 2 --wait 0
present "release: the good page passes" "pass: release /en:"
t "release: the first page given is the one revalidated" 0 - grep -q -- "-H If-None-Match: \"p1\" $S/en" "$STUB_DIR/calls"

fresh; echo 503 >"$(dir /)/status"
t "release: a page that answers 503 at the end fails" 1 "the last answered 503" cl "$S" "$NEW" --tries 2 --wait 0
fresh; : >"$(dir /)/fails"
t "release: a page with no answer fails with curl's reason" 1 "had no answer: curl: (7) Failed to connect" cl "$S" "$NEW" --tries 1 --wait 0

# Next.js build id after the doctype.
B=AbC-123_x-yZ0123456789-longer-than-24
fresh; printf '<!DOCTYPE html><!--AbC_123_x_yZ0123456789_l--><html><head><script src="/_next/static/chunks/main-abc123.js"></script></head></html>\n' >"$(dir /)/body"
t "build id: the id of the deployed build after the doctype passes" 0 "pass: release /: of release $NEW or build AbC_123_x_yZ0123456789_l in the last 1 of 2 reads" cl "$S" "$NEW" --build-id "$B" --tries 2 --wait 0
fresh; printf '<!DOCTYPE html><!--OldBuild--><html></html>\n' >"$(dir /)/body"
t "build id: another build fails" 1 "the last is of build OldBuild" cl "$S" "$NEW" --build-id "$B" --tries 1 --wait 0
t "build id: without --build-id a build comment is not read, the page is unknown" 1 "fail: release /: unknown, the page names no release: never a pass" cl "$S" "$NEW" --tries 1 --wait 0
fresh
t "build id: a page with the release meta and no build comment passes on the meta" 0 "pass: release /: of release $NEW or build" cl "$S" "$NEW" --build-id "$B" --tries 1 --wait 0
fresh; printf '<!DOCTYPE html><!--AbC_123_x_yZ0123456789_l--><html><head><meta name="release" content="%s"></head></html>\n' "$OLD" >"$(dir /)/body"
t "build id: the meta comes first, so an old meta fails over a new build comment" 1 "the last is of release $OLD" cl "$S" "$NEW" --build-id "$B" --tries 1 --wait 0
fresh; printf 'x<!DOCTYPE html><!--AbC_123_x_yZ0123456789_l--><html></html>\n' >"$(dir /)/body"
t "build id: the comment counts only right after the doctype at the start" 1 "unknown, the page names no release or build" cl "$S" "$NEW" --build-id "$B" --tries 1 --wait 0

# ---------------------------------------------------------------- 2. cache
fresh; file /llms.txt "cache-control: public, max-age=0, s-maxage=31536000" 'etag: "f1"'
t "cache: a long s-maxage on /llms.txt fails" 1 "fail: cache /llms.txt: a shared cache may keep it for 31536000s (a day or more): cache-control: public, max-age=0, s-maxage=31536000" cl "$S" "$NEW" --tries 1 --wait 0
present "cache: the release still passes" "pass: release /:"
fresh; file /robots.txt "cache-control: public, s-maxage=86400"
t "cache: a day of s-maxage is a fault" 1 "fail: cache /robots.txt: a shared cache may keep it for 86400s" cl "$S" "$NEW" --tries 1 --wait 0
fresh; file /sitemap.xml "cache-control: public, s-maxage=86399"
t "cache: under a day passes" 0 "pass: cache /sitemap.xml: cache-control: public, s-maxage=86399" cl "$S" "$NEW" --tries 1 --wait 0
fresh; file /sitemap.xml "Cache-Control: public, max-age=31536000"
t "cache: a long max-age with no s-maxage fails, in any case of the header name" 1 "fail: cache /sitemap.xml: a shared cache may keep it for 31536000s" cl "$S" "$NEW" --tries 1 --wait 0
fresh; file /sitemap.xml "cache-control: public, max-age=31536000, s-maxage=60"
t "cache: a short s-maxage wins over a long max-age" 0 "pass: cache /sitemap.xml" cl "$S" "$NEW" --tries 1 --wait 0
fresh; file /sitemap.xml "cache-control: private, max-age=31536000"
t "cache: private is no shared lifetime" 0 "pass: cache /sitemap.xml" cl "$S" "$NEW" --tries 1 --wait 0
fresh; file /sitemap.xml "cache-control: s-maxage=99999999999999999999"
t "cache: a huge s-maxage fails, never wraps around" 1 "fail: cache /sitemap.xml: a shared cache may keep it for 999999999s" cl "$S" "$NEW" --tries 1 --wait 0
fresh; rm -rf "$(dir /llms.txt)"
t "cache: a file the site does not serve is skipped" 0 "skip: cache /llms.txt: not served (404)" cl "$S" "$NEW" --tries 1 --wait 0
present "cache: and so is its revalidation" "skip: revalidation /llms.txt: not served (404)"
fresh; echo 500 >"$(dir /robots.txt)/status"
t "cache: a file that answers 500 fails" 1 "fail: cache /robots.txt: answered 500" cl "$S" "$NEW" --tries 1 --wait 0

fresh; sed 's#<head>#<head><link href="/app.webmanifest?v=2" rel="manifest">#' "$(dir /)/body" >"$T/b"; cp "$T/b" "$(dir /)/body"
file /app.webmanifest "cache-control: s-maxage=604800"
t "cache: the manifest the page links is read" 1 "fail: cache /app.webmanifest: a shared cache may keep it for 604800s" cl "$S" "$NEW" --tries 1 --wait 0
absent "cache: and not the default one" "/manifest.webmanifest"
fresh; sed 's#<head>#<head><link rel="manifest" href="https://other.example.net/m.json">#' "$(dir /)/body" >"$T/b"; cp "$T/b" "$(dir /)/body"
t "cache: a manifest on another host is skipped, never read" 0 "skip: cache of the web manifest: its link is no path on this site: https://other.example.net/m.json" cl "$S" "$NEW" --tries 1 --wait 0
t "cache: no read went to the other host" 1 - grep -q other.example "$STUB_DIR/calls"

fresh; file /_next/static/chunks/main-abc123.js "cache-control: public, max-age=0"
t "cache: max-age=0 on a hashed file warns" 0 "warn: cache /_next/static/chunks/main-abc123.js: a hashed file kept for 0s, under a day" cl "$S" "$NEW" --tries 1 --wait 0
absent "cache: a warning is no failure" "fail:"
fresh; file /_next/static/chunks/main-abc123.js "content-type: text/javascript"
t "cache: a hashed file with no cache rule warns" 0 "warn: cache /_next/static/chunks/main-abc123.js: a hashed file kept for 0s" cl "$S" "$NEW" --tries 1 --wait 0
fresh; file /_next/static/chunks/main-abc123.js "cache-control: public, max-age=31536000, no-cache"
t "cache: no-cache on a hashed file warns" 0 "warn: cache /_next/static/chunks/main-abc123.js" cl "$S" "$NEW" --tries 1 --wait 0
fresh; rm -rf "$(dir /_next/static/chunks/main-abc123.js)"
t "cache: a hashed file the page names that is gone fails" 1 "fail: cache /_next/static/chunks/main-abc123.js: answered 404" cl "$S" "$NEW" --tries 1 --wait 0
fresh; printf '<html><head><meta name="release" content="%s"></head></html>\n' "$NEW" >"$(dir /)/body"
t "cache: a site with no hashed file skips that check" 0 "skip: cache of a hashed file: / names no file under /_next/static/" cl "$S" "$NEW" --tries 1 --wait 0
fresh; sed 's#main-abc123.js#main"$(touch x).js#' "$(dir /)/body" >"$T/b"; cp "$T/b" "$(dir /)/body"
t "cache: a hashed file name with other characters is not read as a path" 0 - sh -c '! grep -q "touch" "$1"' sh "$STUB_DIR/calls"
fresh; sed 's#src="/_next/static/chunks/main-abc123.js"#src="https://cdn.example.net/_next/static/chunks/main-abc123.js"#' "$(dir /)/body" >"$T/b"; cp "$T/b" "$(dir /)/body"
t "cache: a hashed file on another host is skipped, never read" 0 "skip: cache of a hashed file: it is on another host, not read: https://cdn.example.net/_next/static/chunks/main-abc123.js" cl "$S" "$NEW" --tries 1 --wait 0
t "cache: no read went to its host nor to the same path on the site" 1 - grep -qE "cdn.example|$S/_next/static" "$STUB_DIR/calls"
fresh; sed 's#src="/_next/static/chunks/main-abc123.js"#src="/docs/_next/static/chunks/main-abc123.js"#' "$(dir /)/body" >"$T/b"; cp "$T/b" "$(dir /)/body"
file /docs/_next/static/chunks/main-abc123.js "cache-control: public, max-age=31536000, immutable"
t "cache: a hashed file under a base path is read with its full path" 0 "pass: cache /docs/_next/static/chunks/main-abc123.js: cache-control: public, max-age=31536000, immutable" cl "$S" "$NEW" --tries 1 --wait 0
fresh; sed "s#src=\"/_next/static/chunks/main-abc123.js\"#src=\"$S/_next/static/chunks/main-abc123.js\"#" "$(dir /)/body" >"$T/b"; cp "$T/b" "$(dir /)/body"
t "cache: a hashed file named with the site's own address is read as its path" 0 "pass: cache /_next/static/chunks/main-abc123.js:" cl "$S" "$NEW" --tries 1 --wait 0
fresh; printf '<html><head><meta name="release" content="%s"></head><body>see /_next/static/chunks/old-1.js in text</body></html>\n' "$NEW" >"$(dir /)/body"
t "cache: a path that starts no attribute value is not taken" 0 "skip: cache of a hashed file: / names no file under /_next/static/" cl "$S" "$NEW" --tries 1 --wait 0

# ---------------------------------------------------------------- 3. revalidation
fresh; printf '%s\n' "cache-control: public, max-age=0, s-maxage=31536000" >"$(dir /llms.txt)/304"
t "revalidation: a 304 with a long s-maxage fails" 1 "fail: revalidation /llms.txt: the 304 lets a shared cache keep it for 31536000s (a day or more): cache-control: public, max-age=0, s-maxage=31536000" cl "$S" "$NEW" --tries 1 --wait 0
present "revalidation: while the 200 of the same file passes" "pass: cache /llms.txt:"
fresh; printf '%s\n' "cache-control: s-maxage=2592000" >"$(dir /)/304"
t "revalidation: a 304 of the page with a long s-maxage fails" 1 "fail: revalidation /: the 304 lets a shared cache keep it for 2592000s" cl "$S" "$NEW" --tries 1 --wait 0
fresh; rm "$(dir /)/304"
t "revalidation: a server that answers 200 passes, with no 304 to check" 0 "pass: revalidation /: answered 200 to If-None-Match, no 304 to check" cl "$S" "$NEW" --tries 1 --wait 0
fresh; page / "$NEW"; sed '/^etag:/d' "$(dir /)/headers" >"$T/h"; cp "$T/h" "$(dir /)/headers"
t "revalidation: a page with no ETag is skipped" 0 "skip: revalidation /: no ETag" cl "$S" "$NEW" --tries 1 --wait 0

echo "check-live: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
