#!/bin/sh
# check-pages.test.sh: check-pages.sh, the checks of a site's rendered pages, check-speed.sh, and the site lines of
# sync-check.sh, against curl-stub.sh and small stand-ins written here. No request leaves the machine.
# Usage: sh starter/tools/tests/check-pages.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
# Needs: git, awk, sed, node. Ends with "check-pages: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample rows and README are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-check-pages-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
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
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) fail "$1 (the output lacks \"$2\")"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; esac; }
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; *) ok=$((ok + 1)) ;; esac; }
export KIT_CURL="$here/curl-stub.sh" STUB_DIR="$T/stub" KIT_PAGES_WAIT=0
S=https://example.com
cp_() { sh "$tools/check-pages.sh" "$@"; }
dir() { printf '%s/site/%s' "$STUB_DIR" "$(printf '%s' "$1" | tr / _)"; }
# put <path> <body>: that page or file, answered with 200.
put() { d=$(dir "$1"); mkdir -p "$d"; printf '%s\n' "$2" >"$d/body"; : >"$d/headers"; rm -f "${d:?}/status"; }
move() { d=$(dir "$1"); mkdir -p "$d"; echo 308 >"$d/status"; echo "location: $2" >"$d/headers"; }
doc() { printf '<!doctype html><html lang="%s"><head><title>App</title></head><body>%s</body></html>' "$1" "$2"; }
ext='<a href="https://github.com/acme/app/issues" target="_blank" rel="noopener">Issues <svg></svg><span class="sr-only">(opens in a new tab)</span></a>'
foot='<a href="mailto:hi@example.com">Mail</a> '"$ext"
# fresh: a site with a home page in two languages, a download page and docs, that passes every check.
fresh() {
  rm -rf "${STUB_DIR:?}"; mkdir -p "$STUB_DIR"
  move / "$S/en"
  put /en "$(doc en "<h1>Backup and Restore</h1><pre><code>brew install app</code></pre><a href=\"/id\">ID</a> $foot")"
  put /id "$(doc id "<h1>Cadangan</h1><pre><code>brew install <span>app</span></code></pre><a href=\"#top\">Atas</a> $foot")"
  put /download "$(doc en "<p>Version v1.4.0</p> $foot")"
  put /docs "$(doc en "<p>Docs</p> $foot")"
  put /sitemap.xml "<urlset><url><loc>$S/en</loc></url><url><loc>https://www.example.com/id</loc></url><url><loc>$S/docs</loc></url><url><loc>$S/download</loc></url><url><loc>https://other.example.org/x</loc></url></urlset>"
}

# ---------------------------------------------------------------- usage
fresh
t "usage: a site is needed" 2 "usage:" cp_
t "usage: a plain http site is refused" 2 "usage:" cp_ http://example.com
t "usage: a check that needs its file is refused without it" 2 "usage:" cp_ "$S" --only words
t "usage: an unknown check is refused" 2 "usage:" cp_ "$S" --only speed
t "usage: a missing word file is said" 2 "no file of words" cp_ "$S" --words "$T/none"
printf 'link https://my.example.com/\n' >"$T/noreason"
t "usage: an allow line without a reason stops the tool" 2 "line 1:" cp_ "$S" --allow "$T/noreason"
t "usage: a usage error reads nothing" 0 - test ! -e "$STUB_DIR/calls"

# ---------------------------------------------------------------- a site that passes, and how it is read
t "pass: a right site passes" 0 "pass: links: " cp_ "$S" --newest v1.4.0
present "pass: the redirect of / and the sitemap are followed" "note: pages: 4 read"
present "pass: contact" "pass: newcomer: a contact link"
present "pass: issues" "pass: newcomer: an issues link"
present "pass: one install command, spans in it or not" "pass: newcomer: one install command for each of 1 installer(s)"
present "pass: the version" "pass: version: site offers v1.4.0, newest v1.4.0"
present "pass: docs, counted from the sitemap" "pass: docs: present (/docs answers 200; 1 docs pages in the sitemap)"
absent "pass: nothing fails" "fail:"
t "pass: no other host is read" 1 - grep -q other.example.org "$STUB_DIR/calls"
t "pass: reads ignore ~/.curlrc, use https only and time out" 0 - awk '$1 != "-q" || !/--proto =https/ || !/--max-time 20 / { exit 1 }' "$STUB_DIR/calls"
fresh
t "max: pages over the limit are counted" 0 "addresses of the sitemap were not read (--max 1)" cp_ "$S" --max 1
fresh; put /en/broken x; echo 500 >"$(dir /en/broken)/status"
t "pages: a named page that errs fails" 1 "fail: pages /en/broken: answered 500" cp_ "$S" --page /en/broken

fresh; : >"$(dir /id)/fails"
t "pages: a read with no answer is tried once more, then fails" 1 "fail: pages /id: no answer" cp_ "$S"
t "pages: two tries" 0 2 grep -c "$S/id\$" "$STUB_DIR/calls"

# ---------------------------------------------------------------- words
printf '# forms\nberkas\ncadang\npulih\nunduh berkas\n!suku cadang\n' >"$T/words"
fresh
put /id "$(doc id "<p>Berkasnya dicadangkan. Pencadangan dan memulihkannya.</p><img alt=\"pemulihan\"> $foot")"
t "words: affixed forms fail" 1 'fail: words "berkas": found as berkasnya on 1 page(s), first /id' cp_ "$S" --words "$T/words"
present "words: prefixed forms" 'fail: words "cadang": found as dicadangkan, pencadangan'
present "words: a dropped first letter, also in an alt text" 'fail: words "pulih": found as memulihkannya, pemulihan'
fresh
put /id "$(doc id "<p>Suku cadang, Cadillac</p><script>var berkas = 1</script><!-- berkas --> $foot")"
put /en "$(doc en "<p>berkas</p> $foot")"
t "words: an exception, a script, a comment and another language are no hits" 0 "pass: words: none of 4 banned forms on 1 page(s) in id" cp_ "$S" --words "$T/words"

# ---------------------------------------------------------------- features
mkdir -p "$T/features"; printf '# Backup\n' >"$T/features/a.md"; printf 'x\n# Restore\n' >"$T/features/b.md"; printf '# Not one\n' >"$T/features/index.md"
printf 'Backup\nRestore | Recovery\nDry run\n' >"$T/list"
printf '# why\nfeature Dry run: not out yet\nfeature Gone: old\n' >"$T/allow"
fresh
t "features: a missing one fails" 1 'fail: features: "Dry run" is on none of the home and product pages' cp_ "$S" --features "$T/list"
t "features: an allowed one passes" 0 "pass: features: 2 named, 1 allowed to be left out" cp_ "$S" --features "$T/list" --allow "$T/allow"
present "features: a stale allow line is said" 'note: features: the allow file names "Gone"'
t "features: the headings of a folder" 0 "pass: features: 2 named" cp_ "$S" --features "$T/features"
put /product "$(doc en "<p>Dry-run mode</p> $foot")"
t "features: a product page counts, a hyphen is a blank" 0 "pass: features: 3 named" cp_ "$S" --features "$T/list" --page /product

# ---------------------------------------------------------------- links
fresh
put /en "$(doc en "<a href=\"https://other.example.org/\">Out</a><a href=\"/pricing\" target=\"_blank\">In</a><a href=\"mailto:a@example.com\" target=\"_blank\">M</a><a href=\"https://cdn.example.org/app.dmg\">Get</a><a href=\"https://github.com/acme/app/releases/download/v1.4.0/checksums.txt\">Sums</a><a href=\"https://my.example.com/sign-in\">Sign in</a> $foot")"
put /id "$(doc id "<a href=\"https://other.example.org/\">Out</a> $foot")"
t "links: a link that leaves without the four things fails once for all pages" 1 "fail: links https://other.example.org/: leaves the site: no target=_blank, no rel=noopener, no outside mark, its name does not say it opens a new tab (2 page(s), first /en)" cp_ "$S"
present "links: a same-site link in a new tab fails" "fail: links /pricing: stays on the site"
present "links: mail in a new tab fails" "fail: links mailto:a@example.com: stays on the site"
present "links: without the allow line" "sign-in"
absent "links: a download on another host stays in the tab" "app.dmg"
absent "links: a release asset is a download" "checksums.txt"
printf 'link https://my.example.com/sign-in: sign-in stays in the tab\n' >"$T/allow"
t "links: an allowed link" 1 - cp_ "$S" --allow "$T/allow"
absent "links: is not reported" "sign-in"
fresh
put /en "$(doc en "<a href=\"https://other.example.org/\" target=\"_blank\" rel=\"noopener\" class=\"is-external\" aria-label=\"Other, buka di tab baru\">Out</a><a href=\"https://www.example.com/a\">self</a><a href=\"https://b.example.org\" target=\"_blank\" rel=\"noreferrer\">B &#x2197; (new tab)</a> $foot")"
t "links: a class or an arrow is a mark, aria-label is the name, www is the same host" 0 "pass: links:" cp_ "$S"

# ---------------------------------------------------------------- newcomer
fresh
put /en "$(doc en "<pre><code>brew install app-cli</code></pre><p>brew install or download</p><a href=\"https://github.com/acme/app/blob/main/docs/x.md\" target=\"_blank\" rel=\"noopener\">Guide ↗ new tab</a> $foot")"
printf 'Run `curl -fsSL https://example.com/install.sh | sh`\n' >"$T/readme"
put /download "$(doc en "<code>curl -fsSL https://example.com/get.sh | sh</code> $foot")"
t "newcomer: two commands of one installer warn, never fail" 0 "warn: newcomer: 2 different brew install commands: brew install app" cp_ "$S" --readme "$T/readme"
present "newcomer: the README is read too" "2 different curl install commands"
present "newcomer: links to a branch, one line" "warn: newcomer: 1 link(s) to a branch, not to the released tag, such as https://github.com/acme/app/blob/main/docs/x.md"
absent "newcomer: prose is no command" "brew install or"
fresh; for p in /en /id /download /docs; do put "$p" "$(doc en "<p>x</p>")"; done
t "newcomer: no contact link warns" 0 "warn: newcomer: no contact link" cp_ "$S"
present "newcomer: no issues link warns" "warn: newcomer: no issues link"

# ---------------------------------------------------------------- version and docs
fresh
t "version: an older version fails" 1 "fail: version: site offers v1.4.0, newest v1.10.0" cp_ "$S" --only version --newest v1.10.0
fresh; put /download "$(doc en "<a href=\"/dl/v1.5.0/app.zip\">Get</a><script type=\"application/ld+json\">{\"softwareVersion\": \"1.3.0\"}</script> v2.0.0-rc.1")"
t "version: the highest of text, links and data, a release candidate not counted" 0 "site offers v1.5.0, newest v1.5.0" cp_ "$S" --only version --newest v1.5.0
fresh; rm -rf "$(dir /download)"
t "version: a site without /download and without a number is a note" 0 "note: version: the site names no version" cp_ "$S" --only version --newest v1.5.0
absent "version: the missing /download is no fail" "fail:"
fresh; rm -rf "$(dir /docs)"; put /sitemap.xml "<urlset></urlset>"
t "docs: missing is a note" 0 "note: docs: missing (/docs answers 404" cp_ "$S" --only docs
fresh; rm -rf "$(dir /docs)"; put /sitemap.xml "<urlset><url><loc>$S/en/docs/a</loc></url></urlset>"
t "docs: a sitemap entry is enough" 0 "pass: docs: present (1 docs pages" cp_ "$S" --only docs

# ---------------------------------------------------------------- the site lines of sync-check.sh
F=$T/sync; mkdir -p "$F"
cat >"$F/gh.sh" <<'EOS'
#!/bin/sh
case "$1 $2" in
  "release list") case "$*" in *isDraft*) printf 'v1.4.0\nv1.10.0\nv2.0.0-rc1\n' ;; esac ;;
  "api "*) case $2 in */matching-refs/*) ;; *) echo "gh: HTTP 404" >&2; exit 1 ;; esac ;;
esac
EOS
chmod 755 "$F/gh.sh"
printf '| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |\n|---|---|---|---|---|---|---|---|\n' >"$F/list.md"
org() { printf '%s\n' "| Key | Value |" "|---|---|" "| \`products.app.repo\` | demo/app |" "| \`products.app.list\` | $F/list.md |" "| \`products.app.prefix\` | AB |" "$@" >"$F/org.md"; }
sc() { (cd "$T" && KIT_ORG="$F/org.md" KIT_GH="$F/gh.sh" KIT_PRODUCT=app sh "$tools/sync-check.sh" --summary); }
fresh; org
t "sync: without a site row nothing is read" 0 "SUMMARY demo/app: in sync" sc
absent "sync: no site line" "Site "
org "| \`products.app.site\` | $S |"
t "sync: an old site is said, the exit code stays" 0 "Site $S: site offers v1.4.0, newest v1.10.0" sc
present "sync: docs" "Site $S: docs: present"
present "sync: still in sync" "SUMMARY demo/app: in sync"
org "| \`products.app.site\` | $S |" "| \`products.app.site_hold\` | 2027-01-02 waits for the store |"
t "sync: a held site says since when and why" 0 "newest v1.10.0 (held since 2027-01-02: waits for the store)" sc
org "| \`products.app.site\` | $S |" "| \`products.app.site_hold\` | waits |"
t "sync: a hold without a date is ignored" 0 "site_hold needs a date and a reason" sc
absent "sync: not held" "held since"
fresh; : >"$(dir /)/fails"; : >"$(dir /download)/fails"; org "| \`products.app.site\` | $S |"
t "sync: a site that does not answer is named in what cannot be seen" 0 "a page of $S could not be read" sc

# ---------------------------------------------------------------- check-speed.sh
cat >"$T/lh" <<'EOS'
#!/bin/sh
[ "$1" != --version ] || { echo "${LH_VERSION:-13.8.0}"; exit 0; }
printf '%s\n' "$*" >>"$LH_DIR/calls"
for a in "$@"; do case $a in --output-path=*) o=${a#*=} ;; esac; done
case $(grep -c . "$LH_DIR/calls") in 1) l=3000 ;; 2) l=1000 ;; *) l=2000 ;; esac
printf '{"categories":{"performance":{"score":0.9}},"audits":{"first-contentful-paint":{"numericValue":500},"largest-contentful-paint":{"numericValue":%s},"total-blocking-time":{"numericValue":10},"cumulative-layout-shift":{"numericValue":0}}}\n' "$l" >"$o"
EOS
chmod 755 "$T/lh"
export LH_DIR="$T/lhd" KIT_LIGHTHOUSE="$T/lh" KIT_SPEED_WAIT=0; mkdir -p "$LH_DIR"
sp() { sh "$tools/check-speed.sh" "$@"; }
t "speed: no address is a usage error" 2 "usage:" sp
t "speed: another version is refused" 2 "lighthouse 13.8.0 is needed, found 12.8.2" env LH_VERSION=12.8.2 sh "$tools/check-speed.sh" "$S/"
t "speed: the median run by LCP, with the profile on the line" 0 "speed: $S/: score 90, FCP 0.5 s, LCP 2.0 s, TBT 10 ms, CLS 0.00 (lighthouse 13.8.0, mobile, simulated throttling, performance only, median of 3 runs by LCP)" sp "$S/"
t "speed: three runs, each with the keychain flags and the profile" 0 3 grep -c -- '--throttling-method=simulate.*--use-mock-keychain --password-store=basic' "$LH_DIR/calls"
printf '#!/bin/sh\n[ "$1" != --version ] || { echo 13.8.0; exit 0; }\nexit 1\n' >"$T/lh"
t "speed: a failed run fails" 1 "fail: speed: $S/" sp "$S/"

echo "check-pages: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
