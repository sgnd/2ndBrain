#!/bin/sh
# check-pages.sh: checks of a product site's rendered pages (the HTML as served: what a script adds in the browser is
# not seen). It only reads, with curl.
# Usage: sh check-pages.sh <https://host> [--page <path>]... [--max <n>] [--words <file> [--lang <code>]]
#        [--features <file or folder>] [--allow <file>] [--newest <vX.Y.Z> [--name <name>]] [--readme <file>]
#        [--only <check>[,<check>]]
#   The pages: "/" and every --page, then the addresses of /sitemap.xml on this host while the requests made for pages
#   are under --max (default 60; a redirect or a second try of the last page may go over; the line "note: pages:" says
#   how many were not read). A redirect on this host, with or without www, is followed (three at most), and a read
#   with no answer is tried once more. A sitemap that could not be read and the addresses left out are said. When no
#   page was read, words, features, links and newcomer do not run and the check "pages" fails.
#   The checks (--only names some of them; words, features and version also need their option):
#   words     No banned word form on the pages of one language (--lang, default id: <html lang>, else the path /id).
#             --words is the product's file, one entry per line, "#" starts a comment: a word or phrase is banned;
#             "!word or phrase" is an exception, taken out of the text first. With the language id a banned single word
#             also matches its affixed forms (prefixes, suffixes and the nasal forms of a first p, t, k or s).
#   features  Every feature is named on "/" or a --page page. --features is a file, one feature per line ("name" or
#             "name | other name"), or a folder: the first "# " heading of each of its .md files (index, README not).
#   links     A link that leaves the host has target="_blank", rel noopener (or noreferrer), a visible mark (an icon,
#             an arrow, or a class that says external) and an accessible name that says it opens a new tab. A link on
#             the same host, an anchor, mail, tel and a download never open a new tab.
#   newcomer  One install command per installer across the code blocks of the pages (and --readme); a contact link and
#             an issues link somewhere on the site; no link to a file on the branch main or master of a repository.
#             These warn, they never fail.
#   version   The highest vX.Y.Z of the product on "/" and /download against --newest. A version counts only beside
#             the product's name (--name, default the first label of the host: "name v1.2.3", "name version v1.2.3",
#             "name@v1.2.3", "v1.2.3 of name"), in an address of its releases (/name/releases/...) or of a file that
#             starts with its name, or as softwareVersion. None, or one above --newest, is "not known".
#   docs      "present": /docs answers 200 with a page that is not the home page. "missing": it answers 404 or 410
#             and the sitemap, read whole or not there, holds no /docs address. Anything else is "not known". Notes.
#   --allow is the product's file of reasoned exceptions, "#" starts a comment: "feature <name>: <reason>" and
#   "link <start of the address>: <reason>". A line without a reason stops the tool.
# Output: one line per finding, starting "pass:", "note:", "warn:", "fail:" or "skip:". One link or word found on many
# pages is one line. A page that does not answer 200 is a fail of the check "pages".
# It makes only GET reads, one a second (KIT_PAGES_WAIT), each at most 20 seconds, with a generic User-Agent; it sends
# no cookie and no token and ignores ~/.curlrc. KIT_CURL names another curl (the tests). It stands alone (no lib.sh).
# Needs: curl, awk, sed, tr, sort, cmp. Exit: 0 nothing failed, 1 a fail, 2 usage error.
set -eu
# Bytes, not characters: a page with a byte that is no UTF-8 must not stop awk.
export LC_ALL=C
usage() { echo "usage: sh check-pages.sh <https://host> [--page <path>]... [--max <n>] [--words <file> [--lang <code>]] [--features <file or folder>] [--allow <file>] [--newest <vX.Y.Z> [--name <name>]] [--readme <file>] [--only <check>[,<check>]]" >&2; exit 2; }
die() { echo "check-pages: $*" >&2; exit 2; }
# is <regex> <value>: the value is one line and matches the extended regular expression.
is() { printf '%s' "$2" | awk -v re="$1" '{ n++; if ($0 !~ re) bad = 1 } END { exit !(n == 1 && !bad) }'; }
path_re='^/[A-Za-z0-9._~/%-]*$'
curl=${KIT_CURL:-curl}
pause=${KIT_PAGES_WAIT:-1}
site=; more=; max=60; words=; lang=id; features=; allow=; newest=; readme=; only=; name=
while [ $# -gt 0 ]; do
  case $1 in
    --page|--max|--words|--lang|--features|--allow|--newest|--name|--readme|--only)
      [ $# -ge 2 ] || usage
      case $1 in
        --page) is "$path_re" "$2" || usage; more="$more $2" ;;
        --max) max=$2 ;; --words) words=$2 ;; --lang) lang=$2 ;; --features) features=$2 ;;
        --allow) allow=$2 ;; --newest) newest=$2 ;; --name) name=$2 ;; --readme) readme=$2 ;; *) only=$2 ;;
      esac
      shift 2 ;;
    -*) usage ;;
    *) [ -z "$site" ] || usage; site=$1; shift ;;
  esac
done
is '^https://[A-Za-z0-9.-]+(:[0-9]+)?$' "$site" || usage
{ is '^[1-9][0-9]?[0-9]?$' "$max" && is '^[0-9]$' "$pause" && is '^[a-z][a-z]$' "$lang"; } || usage
[ -z "$newest" ] || is '^v[0-9]+\.[0-9]+\.[0-9]+$' "$newest" || usage
[ -z "$words" ] || [ -f "$words" ] || die "no file of words at $words"
[ -z "$features" ] || [ -e "$features" ] || die "no file or folder of features at $features"
[ -z "$allow" ] || [ -f "$allow" ] || die "no allow file at $allow"
[ -z "$readme" ] || [ -f "$readme" ] || die "no README at $readme"
[ -z "$name" ] || is '^[A-Za-z0-9._-]+$' "$name" || usage
# A word file that bans nothing would pass every page.
[ -z "$words" ] || awk '{ sub(/\r$/, "") } /^[ \t]*(#|!|$)/ { next } { if (tolower($0) !~ /[a-z]/) bad = 1; else n++ } END { exit !(n && !bad) }' "$words" ||
  die "$words: it needs a banned word, and each needs a letter a to z"
for c in $(printf '%s' "$only" | tr , ' '); do
  case $c in words) [ -n "$words" ] || usage ;; features) [ -n "$features" ] || usage ;; version) [ -n "$newest" ] || usage ;;
    links|newcomer|docs) ;; *) usage ;; esac
done
# on <check>: the check runs.
none=0
on() {
  [ "$none" = 0 ] || case $1 in words|features|links|newcomer) return 1 ;; esac
  case $1 in words) [ -n "$words" ] || return 1 ;; features) [ -n "$features" ] || return 1 ;; version) [ -n "$newest" ] || return 1 ;; esac
  [ -z "$only" ] && return 0
  case ,$only, in *,"$1",*) return 0 ;; esac
  return 1
}
T=$(mktemp -d "${TMPDIR:-/tmp}/check-pages.XXXXXX") || exit 1
trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
tab=$(printf '\t')
: >"$T/allow"
if [ -n "$allow" ]; then
  awk '{ sub(/\r$/, "") } /^[ \t]*(#|$)/ { next }
    { i = index($0, ": "); k = substr($0, 1, i - 1); r = substr($0, i + 2); gsub(/^[ \t]+|[ \t]+$/, "", r)
      if (i == 0 || r == "" || k !~ /^(feature|link) +[^ ]/) { print NR; exit 1 }
      t = k; sub(/ .*/, "", t); sub(/^[a-z]+ +/, "", k); sub(/[ \t]+$/, "", k); print t "\t" k }' "$allow" >"$T/allow" ||
    die "$allow line $(tail -n 1 "$T/allow"): write \"feature <name>: <reason>\" or \"link <start of the address>: <reason>\""
fi

failed=0; reads=0
# Text of a page goes to a terminal: no control character of it.
line() { printf '%s: %s\n' "$1" "$(printf '%s' "$2" | tr -d '\000-\037\177')"; [ "$1" != fail ] || failed=1; }
# report <file of "level<TAB>text" lines>
report() { while IFS="$tab" read -r _l _t; do line "$_l" "$_t"; done <"$1"; }
clean() { tr -cd '[:print:]' | cut -c1-200; }
bare_host() { _h=${1#https://}; _h=${_h%%[/:?#]*}; _h=$(printf '%s' "$_h" | tr '[:upper:]' '[:lower:]'); printf '%s' "${_h#www.}"; }
host=$(bare_host "$site")

# get <path>: one GET, redirects on this host followed. The body goes to $T/body; code is the last status, 000 when no
# answer came (the reason in $T/err); at is the path that answered.
get() {
  at=$1; hop=0; tried=
  while :; do
    [ "$reads" = 0 ] || sleep "$pause"; reads=$((reads + 1))
    : >"$T/raw"; : >"$T/body"
    code=$("$curl" -q -sS --max-time 20 --max-filesize 5000000 --proto =https -A 'Mozilla/5.0 (compatible; site-check)' \
      -D "$T/raw" -o "$T/body" -w '%{http_code}' "$site$at" 2>"$T/err") || code=000
    is '^[0-9][0-9][0-9]$' "$code" || code=000
    # One more try when no answer came: a dropped connection is no finding.
    if [ "$code" = 000 ] && [ "$tried" != "$at" ]; then tried=$at; continue; fi
    case $code in 30[12378]) ;; *) return 0 ;; esac
    _to=$(tr -d '\r' <"$T/raw" | awk 'tolower($0) ~ /^location:/ { sub(/^[^:]*:[ \t]*/, ""); print; exit }' | clean)
    _to=${_to%%#*}; _to=${_to%%\?*}
    case $_to in
      https://*)
        [ "$(bare_host "$_to")" = "$host" ] || return 0
        # The same site with or without www: go on at the address that answers.
        _to=${_to#https://}; _h=${_to%%/*}
        is '^[A-Za-z0-9.-]+(:[0-9]+)?$' "$_h" || return 0
        site=https://$_h
        case $_to in */*) _to=/${_to#*/} ;; *) _to=/ ;; esac ;;
    esac
    hop=$((hop + 1)); [ "$hop" -le 3 ] && is "$path_re" "$_to" && ! is '^//' "$_to" || return 0
    at=$_to
  done
}

# The HTML of one page as records, tab separated:
#   H <lang of <html>>   T <all text a person can meet, one line>   C <one code block>
#   L <href> <target> <rel> <download 0/1> <mark 0/1> <accessible name>   V <softwareVersion>
# shellcheck disable=SC2016  # an awk program
parse='
function dec(s) { gsub(/&nbsp;|&#160;|&#xA0;/, " ", s); gsub(/&#x27;|&#39;|&apos;/, "\047", s); gsub(/&quot;|&#34;/, "\"", s); gsub(/&#x2F;|&#47;/, "/", s); gsub(/&amp;/, "\\&", s); return s }
function flat(s) { gsub(/[\t\r\n ]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
function add(s) { text = text s; if (inl) { inner = inner s } if (code) block = block s }
function shut() { if (inl) { n = (label != "" ? label : inner); print "L\t" flat(href) "\t" flat(target) "\t" flat(rel) "\t" dl "\t" mark "\t" flat(dec(n)); inl = 0 } }
BEGIN { RS = "<" }
NR == 1 { add($0); next }
{
  r = $0; gsub(/[\t\r\n]/, " ", r)
  if (com) { i = index(r, "-->"); if (!i) next; com = 0; add(substr(r, i + 3)); next }
  if (raw != "") { if (tolower(substr(r, 1, length(raw) + 1)) != "/" raw) next; raw = ""; i = index(r, ">"); add(" " substr(r, i + 1)); next }
  if (substr(r, 1, 3) == "!--") { i = index(substr(r, 4), "-->"); if (i) add(substr(r, i + 6)); else com = 1; next }
  if (!match(r, /^\/?[A-Za-z!][A-Za-z0-9:-]*/)) { add("<" r); next }
  tag = tolower(substr(r, 1, RLENGTH)); rest = substr(r, RLENGTH + 1)
  split("", a)
  while (match(rest, /^[ \/]*[^ =>\/"\047]+/)) {
    k = substr(rest, 1, RLENGTH); sub(/^[ \/]*/, "", k); k = tolower(k); rest = substr(rest, RLENGTH + 1); v = ""
    if (match(rest, /^ *= *("[^"]*"|\047[^\047]*\047|[^ >]+)/)) {
      v = substr(rest, 1, RLENGTH); rest = substr(rest, RLENGTH + 1); sub(/^ *= */, "", v)
      if (v ~ /^["\047]/) v = substr(v, 2, length(v) - 2)
    }
    a[k] = v
  }
  i = index(rest, ">"); after = i ? substr(rest, i + 1) : ""
  if (tag == "script" || tag == "style") {
    if (tolower(a["type"]) == "application/ld+json" && match(after, /"softwareVersion" *: *"v?[0-9.]+"/)) {
      v = substr(after, RSTART, RLENGTH); sub(/^[^:]*: *"v?/, "", v); sub(/"$/, "", v); print "V\tv" v }
    raw = tag; next
  }
  if (tag == "html") print "H\t" tolower(a["lang"])
  if (tag == "code" || tag == "pre") code++
  if ((tag == "/code" || tag == "/pre") && code) { code--; if (!code) { print "C\t" flat(dec(block)); block = "" } }
  if (tag == "a") {
    shut()
    if ("href" in a) { inl = 1; inner = ""; href = dec(a["href"]); target = tolower(a["target"]); rel = tolower(a["rel"])
      dl = ("download" in a) ? 1 : 0; label = a["aria-label"]; mark = (tolower(a["class"]) ~ /external|outside/) ? 1 : 0 }
  }
  if (tag == "/a") shut()
  if (inl && (tag == "svg" || tag == "img" || tolower(a["class"]) ~ /external|outside/)) mark = 1
  if (inl && after ~ /↗|&#x2197;|&#8599;|&nearr;/) mark = 1
  s = " "
  if (tag == "meta" && tolower(a["name"] a["property"]) ~ /description|title/) s = s a["content"] " "
  if ("alt" in a) { s = s a["alt"] " "; if (inl) inner = inner " " a["alt"] " " }
  if ("aria-label" in a) { s = s a["aria-label"] " "; if (inl && tag != "a") inner = inner " " a["aria-label"] " " }
  if ("title" in a) s = s a["title"] " "
  if ("placeholder" in a) s = s a["placeholder"] " "
  text = text s; if (code) block = block " "; if (inl) inner = inner " "
  add(after)
}
END { shut(); if (code) print "C\t" flat(dec(block)); print "T\t" flat(dec(text)) }'

# 1. Which pages.
full=0
for c in words features links newcomer; do ! on "$c" || full=1; done
: >"$T/all"; : >"$T/map"; : >"$T/seen"; : >"$T/pages.out"; npage=0
# The sitemap: the addresses of this host, an index of sitemaps followed (ten files at most). smap: ok, absent (no
# /sitemap.xml at all) or unread (some of it could not be read).
smap=ok; dropped=0
unread() { smap=unread; printf 'warn\tsitemap %s: could not be read (%s)\n' "$1" "$2" >>"$T/pages.out"; }
if [ $full = 1 ] || on docs; then
  echo /sitemap.xml >"$T/maps"; nmap=0
  while [ "$nmap" -lt 10 ]; do
    m=$(sed -n "$((nmap + 1))p" "$T/maps"); [ -n "$m" ] || break
    nmap=$((nmap + 1)); get "$m"
    case $code in
      200) ;;
      404|410)
        if [ "$nmap" = 1 ]; then smap=absent; printf 'note\tsitemap: none: only "/" and the named pages are read\n' >>"$T/pages.out"
        else unread "$m" "answered $code"; fi
        continue ;;
      000) unread "$m" "no answer"; continue ;;
      *) unread "$m" "answered $code"; continue ;;
    esac
    grep -qE '<(urlset|sitemapindex)' "$T/body" || { unread "$m" "it is no sitemap"; continue; }
    tr -d '\r\n' <"$T/body" | awk '{ gsub(/<!\[CDATA\[/, ""); gsub(/\]\]>/, ""); print }' |
      awk 'BEGIN { RS = "<" } /^loc>/ { v = substr($0, 5); gsub(/^[ \t]+|[ \t\n]+$/, "", v); print v }' >"$T/locs"
    while IFS= read -r u; do
      p=
      case $u in https://*) [ "$(bare_host "$u")" != "$host" ] || { p=${u#https://}; case $p in */*) p=/${p#*/} ;; *) p=/ ;; esac; } ;; esac
      { [ -n "$p" ] && is "$path_re" "$p"; } || { dropped=$((dropped + 1)); continue; }
      case $p in *.xml) grep -qxF -e "$p" "$T/maps" || echo "$p" >>"$T/maps" ;; *) echo "$p" >>"$T/map" ;; esac
    done <"$T/locs"
  done
  later=$(awk 'END { print NR - 10 }' "$T/maps")
  [ "$later" -le 0 ] || { smap=unread; printf 'warn\tsitemap: %s sitemap(s) after the tenth were not read\n' "$later" >>"$T/pages.out"; }
  [ "$dropped" = 0 ] || printf 'note\tsitemap: %s address(es) not read (another host, a query, or characters that are not taken)\n' "$dropped" >>"$T/pages.out"
fi
# page <path> <named 0/1>: read it once and add its records as "<path> <named> <record>".
page() {
  ! grep -qxF -e "$1" "$T/seen" || return 0
  get "$1"; echo "$1" >>"$T/seen"
  # A redirect may lead to a page that was read already: once is enough.
  if [ "$at" != "$1" ]; then ! grep -qxF -e "$at" "$T/seen" || return 0; echo "$at" >>"$T/seen"; fi
  if [ "$code" != 200 ]; then
    [ "$2" = opt ] && case $code in 404|410) return 0 ;; esac
    if [ "$code" = 000 ]; then printf 'fail\tpages %s: no answer: %s\n' "$1" "$(head -n 1 "$T/err" | clean)" >>"$T/pages.out"
    else printf 'fail\tpages %s: answered %s\n' "$1" "$code" >>"$T/pages.out"; fi
    return 0
  fi
  # To a file first: the status of a pipe would hide a parser that stopped, and half a page is not a page read.
  awk "$parse" "$T/body" >"$T/rec" 2>/dev/null ||
    { printf 'fail\tpages %s: could not be parsed, so it is not read\n' "$1" >>"$T/pages.out"; return 0; }
  npage=$((npage + 1))
  awk -v p="$at" -v n="$2" '{ print p "\t" n "\t" $0 }' "$T/rec" >>"$T/all"
}
if [ $full = 1 ]; then
  before=$reads
  for p in / $more; do page "$p" 1; done
  left=0
  while IFS= read -r p; do
    if [ $((reads - before)) -lt "$max" ]; then page "$p" 0; else grep -qxF -e "$p" "$T/seen" || left=$((left + 1)); fi
  done <"$T/map"
  [ "$left" = 0 ] || line note "pages: $left addresses of the sitemap were not read (--max $max)"
fi
if on version; then
  [ $full = 1 ] || page / 1
  # /download is read for the version; a site without one is fine.
  page /download opt
fi
report "$T/pages.out"
if [ $full = 1 ]; then
  if [ "$npage" = 0 ]; then none=1; line fail "pages: none was read"; else line note "pages: $npage read"; fi
fi

# Lower case, every other character a blank: the form words and features are compared in.
# shellcheck disable=SC2016  # an awk program
norm='function norm(s) { s = tolower(s); gsub(/[^a-z0-9]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }'

# 2. words
if on words; then
  # shellcheck disable=SC2016
  awk -F'\t' -v want="$lang" "$norm"'
    FILENAME == ARGV[1] { sub(/\r$/, ""); if ($0 ~ /^[ \t]*(#|$)/) next
      if ($0 ~ /^[ \t]*!/) { sub(/^[ \t]*!/, ""); w = norm($0); if (w != "") ex[++ne] = w }
      else { w = norm($0); if (w != "") ban[++nb] = w }
      next }
    $3 == "H" { hl[$1] = substr($4, 1, 2) }
    $3 == "T" {
      l = hl[$1]; if (l == "") { l = ($1 ~ ("^/" want "(/|$)")) ? want : "" }
      if (l != want) next
      np++
      t = " " norm($4) " "
      for (i = 1; i <= ne; i++) while ((j = index(t, " " ex[i] " ")) > 0) t = substr(t, 1, j) substr(t, j + length(ex[i]) + 2)
      n = split(t, tok, " ")
      for (i = 1; i <= nb; i++) {
        r = ban[i]; suf = (want == "id") ? "(kan|an|i|nya|lah|kah|ku|mu)*" : ""
        if (index(r, " ")) {
          if (match(t, " " r suf " ")) hit(i, substr(t, RSTART + 1, RLENGTH - 2), $1)
          continue
        }
        re = "^" r "$"
        if (want == "id") {
          re = "^((di|ke|se|ter|ber|be|per|me|pe|mem|men|meng|meny|menge|pem|pen|peng|peny|penge)*" r
          c = substr(r, 1, 1); nas = c == "p" ? "(mem|pem)" : c == "t" ? "(men|pen)" : c == "k" ? "(meng|peng)" : c == "s" ? "(meny|peny)" : ""
          if (nas != "") re = re "|(di|ke|se|ber|ter)?" nas substr(r, 2)
          re = re ")" suf "$"
        }
        for (k = 1; k <= n; k++) if (tok[k] ~ re) hit(i, tok[k], $1)
      }
    }
    function hit(i, form, p) {
      if (!((i, form) in f)) { f[i, form] = 1; forms[i] = forms[i] (forms[i] == "" ? "" : ", ") form }
      if (!((i, p) in seen)) { seen[i, p] = 1; cnt[i]++; if (cnt[i] == 1) first[i] = p }
    }
    END {
      bad = 0
      for (i = 1; i <= nb; i++) if (cnt[i]) { bad++; printf "fail\twords \"%s\": found as %s on %d page(s), first %s\n", ban[i], forms[i], cnt[i], first[i] }
      if (!np) printf "note\twords: no page in the language %s was read\n", want
      else if (!bad) printf "pass\twords: none of %d banned forms on %d page(s) in %s\n", nb, np, want
    }' "$words" "$T/all" >"$T/words.out"
  report "$T/words.out"
fi

# 3. features
if on features; then
  if [ -d "$features" ]; then
    for f in "$features"/*.md; do
      [ -f "$f" ] || continue
      case ${f##*/} in index.md|README.md) continue ;; esac
      awk '{ sub(/\r$/, "") } /^# / { print substr($0, 3); exit }' "$f"
    done >"$T/features"
  else awk '{ sub(/\r$/, "") } !/^[ \t]*(#|$)/' "$features" >"$T/features"; fi
  [ -s "$T/features" ] || die "no feature in $features"
  # shellcheck disable=SC2016
  awk -F'\t' "$norm"'
    FILENAME == ARGV[1] { if ($1 == "feature") al[norm($2)] = $2; next }
    FILENAME == ARGV[2] { if ($2 == 1 && $3 == "T") text = text " " norm($4) " "; next }
    { n++; m = split($0, alt, "|"); name = alt[1]; sub(/[ \t]+$/, "", name); found = 0; allowed = 0
      for (i = 1; i <= m; i++) { w = norm(alt[i]); if (w == "") continue
        if (index(text, " " w " ")) found = 1
        if (w in al) { allowed = 1; used[w] = 1 } }
      if (allowed) na++
      else if (!found) { bad++; printf "fail\tfeatures: \"%s\" is on none of the home and product pages\n", name } }
    END {
      for (w in al) if (!(w in used)) printf "note\tfeatures: the allow file names \"%s\", which is no feature of the list\n", al[w]
      if (!bad) printf "pass\tfeatures: %d named, %d allowed to be left out\n", n - na, na
    }' "$T/allow" "$T/all" "$T/features" >"$T/features.out"
  report "$T/features.out"
fi

# 4. links
if on links; then
  # shellcheck disable=SC2016
  awk -F'\t' -v host="$host" '
    FILENAME == ARGV[1] { if ($1 == "link") al[++na] = $2; next }
    $3 == "L" {
      href = $4; blank = ($5 == "_blank"); rel = $6; out = 0; l = tolower(href)
      for (i = 1; i <= na; i++) if (index(href, al[i]) == 1) next
      path = l; sub(/[?#].*$/, "", path)
      down = $7 == 1 || path ~ /\/releases\/(latest\/)?download\// || path ~ /[.](zip|gz|tgz|xz|dmg|pkg|exe|msi|deb|rpm|apk|pdf)$/
      if (!down && l ~ /^(https?:)?\/\//) { h = l; sub(/^(https?:)?\/\//, "", h); sub(/[\/?#].*$/, "", h); sub(/:.*/, "", h); sub(/^www[.]/, "", h); out = (h != host) }
      total++; why = ""
      if (out) {
        if (!blank) why = why ", no target=_blank"
        if (rel !~ /noopener|noreferrer/) why = why ", no rel=noopener"
        if ($8 != 1 && $9 !~ /↗/) why = why ", no outside mark"
        if (tolower($9) !~ /new tab|new window|tab baru|jendela baru/) why = why ", its name does not say it opens a new tab"
        if (why != "") why = "leaves the site:" substr(why, 2)
      } else if (blank) why = "stays on the site (or is mail, tel or a download) and opens a new tab"
      if (why == "") next
      k = href "\t" why
      if (!(k in cnt)) { order[++n] = k; first[k] = $1 }
      if (!((k, $1) in seen)) { seen[k, $1] = 1; cnt[k]++ }
    }
    END {
      for (i = 1; i <= n; i++) { k = order[i]; split(k, p, "\t")
        printf "fail\tlinks %s: %s (%d page(s), first %s)\n", substr(p[1], 1, 150), p[2], cnt[k], first[k] }
      if (!n) printf "pass\tlinks: %d links as the rule says\n", total
    }' "$T/allow" "$T/all" >"$T/links.out"
  report "$T/links.out"
fi

# 5. newcomer
if on newcomer; then
  { awk -F'\t' '$3 == "C" { print $1 "\t" $4 }' "$T/all"
    [ -z "$readme" ] || awk '{ sub(/\r$/, ""); gsub(/\t/, " "); print "README\t" $0 }' "$readme"; } >"$T/code"
  # shellcheck disable=SC2016
  awk -F'\t' '
    function take(kind, re,   s, c) {
      s = $2
      while (match(s, re)) {
        c = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH); sub(/[.,;:`"\047)]+$/, "", c); gsub(/ +/, " ", c)
        if (!((kind, c) in seen)) { seen[kind, c] = 1; n[kind]++; all[kind] = all[kind] (n[kind] > 1 ? " | " : "") c " (" $1 ")" }
      }
    }
    { take("curl", "curl [^|;&]*https://[^|;& ]+ *[|] *(sudo )?(ba)?sh")
      take("powershell", "(irm|iwr) [^|;]*[|] *iex")
      take("brew", "brew install (--cask )?[A-Za-z0-9@_./-]+")
      take("scoop", "scoop install [A-Za-z0-9@_./-]+")
      take("winget", "winget install [A-Za-z0-9@_./-]+")
      take("go", "go install [A-Za-z0-9@_./-]+")
      take("npm", "npm (i|install) (-g|--global) [A-Za-z0-9@_./-]+") }
    END {
      for (k in n) { kinds++; if (n[k] > 1) { bad++; printf "warn\tnewcomer: %d different %s install commands: %s\n", n[k], k, all[k] } }
      if (kinds && !bad) printf "pass\tnewcomer: one install command for each of %d installer(s)\n", kinds
    }' "$T/code" >"$T/newcomer.out"
  # shellcheck disable=SC2016
  awk -F'\t' '
    $3 == "L" { l = tolower($4)
      if (l ~ /^mailto:/ || l ~ /\/(contact|kontak)([\/?#-]|$)/) contact = 1
      if (l ~ /\/issues([\/?#]|$)/) issues = 1
      if (l ~ /github[.]com\/[^\/]+\/[^\/]+\/(blob|tree)\/(main|master)(\/|$)/ && !($4 in b)) { b[$4] = 1; if (!nb++) { one = substr($4, 1, 150); on = $1 } } }
    END {
      if (nb) printf "warn\tnewcomer: %d link(s) to a branch, not to the released tag, such as %s (first %s)\n", nb, one, on
      if (contact) print "pass\tnewcomer: a contact link"; else print "warn\tnewcomer: no contact link (mail or a contact page) on the pages read"
      if (issues) print "pass\tnewcomer: an issues link"; else print "warn\tnewcomer: no issues link on the pages read"
    }' "$T/all" >>"$T/newcomer.out"
  report "$T/newcomer.out"
fi

# 6. version
if on version; then
  [ -n "$name" ] || name=${host%%.*}
  lname=$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')
  # shellcheck disable=SC2016
  offered=$(awk -F'\t' -v name="$(printf '%s' "$lname" | sed 's/[.]/[.]/g')" '
    function ver(m) { match(m, /v[0-9]+[.][0-9]+[.][0-9]+/); return substr(m, RSTART + 1, RLENGTH - 1) }
    # beside <text> <expression with one version in it>: print each version, release candidates not counted.
    function beside(s, re,   m) {
      while (match(s, re)) { m = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH); if (s !~ /^-(rc|alpha|beta)/) print ver(m) }
    }
    # address <one address>: a release of the product, or a file that starts with its name.
    function address(u,   f) {
      sub(/[?#].*$/, "", u); f = u; sub(/.*\//, "", f)
      beside(u, "/" name "/releases/(tag/|download/)?" V)
      if (u ~ /\// && u !~ ("/" name "/releases/") && f ~ ("^" name "[._-]")) beside(u, "[/_-]" V)
    }
    BEGIN { V = "v[0-9]+[.][0-9]+[.][0-9]+" }
    !($1 == "/" || $1 ~ /^\/([a-z][a-z]\/?)?$/ || $1 ~ /\/download\/?$/) { next }
    $3 == "V" { print ver($4) }
    $3 == "L" { address(tolower($4)) }
    $3 == "T" {
      s = " " tolower($4)
      beside(s, "[^a-z0-9_-]" name "( cli| version)?[ :@]+" V)
      beside(s, "[^a-z0-9.]" V " of " name)
      n = split(s, w, " "); for (i = 1; i <= n; i++) if (w[i] ~ /\//) address(w[i])
    }' "$T/all" | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)
  if [ -z "$offered" ]; then line note "version: not known (no version beside \"$name\" or in its install or release address; newest $newest)"
  else
    is_to=$(awk -v a="$offered" -v b="${newest#v}" 'BEGIN { split(a, x, "."); split(b, y, "."); for (i = 1; i <= 3; i++) { if (x[i] + 0 < y[i] + 0) { print "older"; exit } if (x[i] + 0 > y[i] + 0) { print "above"; exit } } print "same" }')
    case $is_to in
      older) line fail "version: site offers v$offered, newest $newest" ;;
      above) line note "version: not known (the site names v$offered for \"$name\", above the newest $newest)" ;;
      *) line pass "version: site offers v$offered, newest $newest" ;;
    esac
  fi
fi

# 7. docs
if on docs; then
  n=$(awk '/^(\/[a-z][a-z])?\/docs(\/|$)/' "$T/map" | sort -u | awk 'END { print NR }')
  get /; home=$at; cp "$T/body" "$T/home"
  get /docs
  case $code in
    200)
      if [ "$at" = "$home" ] || is '^/([a-z][a-z]/?)?$' "$at" || cmp -s "$T/body" "$T/home"; then
        line note "docs: not known (/docs answers with the home page)"
      else line pass "docs: present (/docs answers 200; $n docs pages in the sitemap)"; fi ;;
    404|410)
      if [ "$n" = 0 ] && [ "$smap" != unread ]; then line note "docs: missing (/docs answers $code and the sitemap holds no /docs address)"
      else line note "docs: not known (/docs answers $code; sitemap: $smap, $n docs pages in it)"; fi ;;
    000) line note "docs: not known (/docs had no answer)" ;;
    *) line note "docs: not known (/docs answers $code)" ;;
  esac
fi
[ "$failed" = 0 ]
