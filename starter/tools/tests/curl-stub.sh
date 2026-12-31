#!/bin/sh
# curl-stub.sh: a small stand-in for curl, used by the kit's tests through KIT_CURL. It understands only the calls
# check-live.sh, check-lang.sh and check-pages.sh make: -D <file> (the headers), -o <file> (the body), -w '%{http_code}' (the status on
# standard output), -A <agent>, -H 'If-None-Match: <etag>', one other -H <header> and one address. It never opens a
# connection. Every call is written as one line of its arguments to STUB_DIR/calls.
# A site is a folder STUB_DIR/site/<path>/, where <path> is the path of the address with every "/" written as "_" ("/"
# is "_", "/llms.txt" is "_llms.txt"). Its files (a path with no folder answers 404 with no body):
#   body: the body; body.<n>: the body of the n-th read of that path (the reads are counted in the file n).
#   headers: the header lines, one per line, without the status line; headers.<n>: those of the n-th read.
#   status: the status (default 200).
#   304: the header lines of the answer to an If-None-Match that equals the ETag of headers: a 304 with no body. Without
#     it the answer is the plain one (a server that never answers 304).
#   fails (any file): no answer: exits 7 with "curl: (7) Failed to connect", as curl does.
#   h.<header>/: the site of that path for a read that sends that header (not If-None-Match), with every character
#     that is no letter, digit, "=" or "-" written as "_" ("Accept-Language: id-ID" is h.Accept-Language__id-ID). It
#     holds the same files; without it the read gets the plain path.
set -eu
D=${STUB_DIR:?}
printf '%s\n' "$*" >>"$D/calls"
head=; body=; inm=; hdr=; url=
while [ $# -gt 0 ]; do
  case $1 in
    -D) head=$2; shift 2 ;;
    -o) body=$2; shift 2 ;;
    -H) case $2 in "If-None-Match: "*) inm=${2#If-None-Match: } ;; *) hdr=$2 ;; esac; shift 2 ;;
    -A|-w|--max-time|--max-filesize|--proto) shift 2 ;;
    -*) shift ;;
    *) url=$1; shift ;;
  esac
done
p=/${url#https://*/}; [ "$url" != "${url#https://*/}" ] || p=/
S="$D/site/$(printf '%s' "$p" | tr / _)"
if [ -n "$hdr" ] && [ -d "$S/h.$(printf '%s' "$hdr" | tr -c 'A-Za-z0-9=-' _)" ]; then S="$S/h.$(printf '%s' "$hdr" | tr -c 'A-Za-z0-9=-' _)"; fi
if [ ! -d "$S" ]; then
  [ -z "$head" ] || printf 'HTTP/2 404\r\ncontent-type: text/plain\r\n\r\n' >"$head"
  [ -z "$body" ] || : >"$body"
  printf 404; exit 0
fi
if [ -e "$S/fails" ]; then echo "curl: (7) Failed to connect to the host port 443 after 3 ms: Could not connect to server" >&2; printf 000; exit 7; fi
n=$(($(cat "$S/n" 2>/dev/null || echo 0) + 1)); echo "$n" >"$S/n"
hf="$S/headers"; [ ! -f "$S/headers.$n" ] || hf="$S/headers.$n"
bf="$S/body"; [ ! -f "$S/body.$n" ] || bf="$S/body.$n"
code=$(cat "$S/status" 2>/dev/null || echo 200)
etag=$(awk 'tolower($0) ~ /^etag:/ { sub(/^[^:]*:[ \t]*/, ""); print; exit }' "$hf" 2>/dev/null || true)
if [ -n "$inm" ] && [ -f "$S/304" ] && [ "$inm" = "$etag" ]; then code=304; hf="$S/304"; bf=/dev/null; fi
if [ -n "$head" ]; then
  { printf 'HTTP/2 %s\r\n' "$code"; [ ! -f "$hf" ] || sed 's/$/\r/' "$hf"; printf '\r\n'; } >"$head"
fi
if [ -n "$body" ]; then if [ -f "$bf" ]; then cat "$bf" >"$body"; else : >"$body"; fi; fi
printf '%s' "$code"
