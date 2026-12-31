#!/bin/sh
# check-pages.test.sh: check-pages.sh, the checks of a site's rendered pages, check-speed.sh, and the site lines of
# sync-check.sh, against curl-stub.sh and small stand-ins written here. No request leaves the machine.
# Usage: sh starter/tools/tests/check-pages.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
# Needs: git, awk, sed, node. Ends with "check-pages: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample rows and README are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-check-pages-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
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
v_() { cp_ "$S" --only version --name app --newest "$@"; }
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
  put /download "$(doc en "<p>app version v1.4.0</p> $foot")"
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
t "pass: a right site passes" 0 "pass: links: " cp_ "$S" --newest v1.4.0 --name app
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
t "version: an older version fails" 1 "fail: version: site offers v1.4.0, newest v1.10.0" v_ v1.10.0
fresh; put /download "$(doc en "<a href=\"/dl/v1.5.0/app.zip\">Get</a><script type=\"application/ld+json\">{\"softwareVersion\": \"1.3.0\"}</script> app v2.0.0-rc.1")"
t "version: the highest of text, links and data, a release candidate not counted" 0 "site offers v1.5.0, newest v1.5.0" v_ v1.5.0
fresh; rm -rf "$(dir /download)"
t "version: a site without /download and without a number is a note" 0 "note: version: not known" v_ v1.5.0
absent "version: the missing /download is no fail" "fail:"
fresh; rm -rf "$(dir /docs)"; put /sitemap.xml "<urlset></urlset>"
t "docs: missing is a note" 0 "note: docs: missing (/docs answers 404" cp_ "$S" --only docs
fresh; rm -rf "$(dir /docs)"; put /sitemap.xml "<urlset><url><loc>$S/en/docs/a</loc></url></urlset>"
t "docs: a sitemap entry without /docs itself is not known" 0 "note: docs: not known (/docs answers 404" cp_ "$S" --only docs

# ---------------------------------------------------------------- what was not read is said, and is never a pass
bad_link='<a href="https://other.example.org/">Out</a>'
# A parser that stops: an awk that gives half a page and fails.
mkdir -p "$T/bin"; real=$(command -v awk)
printf '#!/bin/sh\ncase "$*" in *softwareVersion*) echo half; exit 2 ;; esac\nexec %s "$@"\n' "$real" >"$T/bin/awk"; chmod 755 "$T/bin/awk"
fresh
t "parse: a page the parser stops on is not read, and fails" 1 "fail: pages /: could not be parsed" env PATH="$T/bin:$PATH" sh "$tools/check-pages.sh" "$S"
present "parse: no page read" "fail: pages: none was read"
absent "parse: and no pass of the links" "pass: links"
fresh; put /en "$(doc en "<p>$(printf '\377') caf</p> $bad_link $foot")"
t "parse: a byte that is no UTF-8 does not hide the rest of the page" 1 "fail: links https://other.example.org/" env LC_ALL=en_US.UTF-8 sh "$tools/check-pages.sh" "$S"
fresh; echo 503 >"$(dir /sitemap.xml)/status"
t "sitemap: one that cannot be read is said" 0 "warn: sitemap /sitemap.xml: could not be read (answered 503)" cp_ "$S"
fresh; put /sitemap.xml "<urlset><url><loc><![CDATA[$S/id]]></loc></url><url><loc>$S/en?x=1</loc></url></urlset>"
t "sitemap: an address in CDATA is read" 0 "note: pages: 2 read" cp_ "$S"
present "sitemap: a dropped address is counted" "note: sitemap: 1 address(es) not read"
fresh; maps=; for i in 1 2 3 4 5 6 7 8 9 10 11; do maps="$maps<sitemap><loc>$S/s$i.xml</loc></sitemap>"; put "/s$i.xml" "<urlset></urlset>"; done
put /sitemap.xml "<sitemapindex>$maps</sitemapindex>"
t "sitemap: those after the tenth are counted" 0 "warn: sitemap: 2 sitemap(s) after the tenth were not read" cp_ "$S"
fresh; rm -rf "$(dir /)" "$(dir /sitemap.xml)"
t "pages: none read is never a pass" 1 "fail: pages: none was read" cp_ "$S"
absent "pages: no pass line of the links" "pass: links"
fresh; urls=; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do urls="$urls<url><loc>$S/gone$i</loc></url>"; done
put /sitemap.xml "<urlset>$urls</urlset>"
t "max: a page that errs counts too" 1 "addresses of the sitemap were not read (--max 5)" cp_ "$S" --max 5 --only links
t "max: five requests for pages, one for the sitemap" 0 6 grep -c . "$STUB_DIR/calls"
fresh; put /en "$(doc en "<a href=\"https://other.example.org/$(printf '\033')x\">Out</a> $foot")"
t "output: no control character of a page" 1 - cp_ "$S"
absent "output: the escape byte is gone" "$(printf '\033')"
fresh; move / "https://www.example.com/en"
t "www: the address that answers is followed" 0 "pass: links" cp_ "$S"
t "www: and it is asked" 0 - grep -q "https://www.example.com/en\$" "$STUB_DIR/calls"
printf '# nothing yet\n!suku cadang\n' >"$T/empty"
t "words: a file that bans nothing is an error" 2 "it needs a banned word" cp_ "$S" --words "$T/empty"
printf 'berkas\n123\n' >"$T/digits"
t "words: an entry without a letter is an error" 2 "it needs a banned word" cp_ "$S" --words "$T/digits"

# ---------------------------------------------------------------- docs that are not known
fresh; echo 503 >"$(dir /docs)/status"
t "docs: a server error is not known" 0 "note: docs: not known (/docs answers 503)" cp_ "$S" --only docs
fresh; move /docs "https://docs.example.org/"
t "docs: another host is not known" 0 "note: docs: not known (/docs answers 308)" cp_ "$S" --only docs
fresh; move /docs "$S/en"
t "docs: a redirect to the home page is not presence" 0 "note: docs: not known (/docs answers with the home page)" cp_ "$S" --only docs
fresh; rm -rf "$(dir /docs)"; echo 503 >"$(dir /sitemap.xml)/status"
t "docs: 404 with an unread sitemap is not known" 0 "note: docs: not known" cp_ "$S" --only docs

# ---------------------------------------------------------------- whose version
fresh; put /en "$(doc en "<p>app v1.0.0, needs Node v22.1.0</p> $foot")"; rm -rf "$(dir /download)"
t "version: another tool's version is not taken" 1 "fail: version: site offers v1.0.0, newest v1.4.0" v_ v1.4.0
fresh; put /download "$(doc en "<p>Node v22.1.0</p><a href=\"https://github.com/acme/node/releases/tag/v22.1.0\">n</a> $foot")"
t "version: no version of the product is not known" 0 "note: version: not known" v_ v1.4.0
fresh; put /download "$(doc en "<pre><code>curl -fsSL https://github.com/acme/app/releases/download/v1.4.0/install.sh | sh</code></pre> $foot")"
t "version: the install address counts" 0 "pass: version: site offers v1.4.0" v_ v1.4.0
fresh; put /download "$(doc en "<p>app v9.0.0</p> $foot")"
t "version: above the newest is never a pass" 0 "note: version: not known (the site names v9.0.0" v_ v1.4.0

# ---------------------------------------------------------------- the site lines of sync-check.sh
F=$T/sync; mkdir -p "$F"
cat >"$F/gh.sh" <<'EOS'
#!/bin/sh
case "$1 $2" in
  "release list") case "$*" in *isDraft*) [ ! -e "${0%/*}/rel-fails" ] || exit 1; printf 'v1.4.0\nv1.10.0\nv2.0.0-rc1\n' ;; esac ;;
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
fresh; : >"$F/rel-fails"; org "| \`products.app.site\` | $S |"
t "sync: releases that cannot be read are said and not seen" 0 "version not known (the releases of demo/app could not be read)" sc
present "sync: in what cannot be seen" "the version $S offers is unknown"
rm -f "${F:?}/rel-fails"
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
printf '#!/bin/sh\n[ "$1" != --version ] || { echo 13.8.0; exit 0; }\nfor a in "$@"; do case $a in --output-path=*) o=${a#*=} ;; esac; done\necho %s >"$o"\n' "'{\"finalDisplayedUrl\":\"$S/en\",\"categories\":{\"performance\":{\"score\":1}},\"audits\":{\"first-contentful-paint\":{\"numericValue\":1},\"largest-contentful-paint\":{\"numericValue\":1},\"total-blocking-time\":{\"numericValue\":1},\"cumulative-layout-shift\":{\"numericValue\":0}}}'" >"$T/lh"
t "speed: the final address is named" 0 "speed: $S/ (final address $S/en): score 100" sp "$S/"
printf '#!/bin/sh\n[ "$1" != --version ] || { echo 13.8.0; exit 0; }\nexec sleep 20\n' >"$T/lh"
t "speed: a run over the limit is stopped" 1 "stopped after 1 s" env KIT_SPEED_LIMIT=1 sh "$tools/check-speed.sh" "$S/"
printf '#!/bin/sh\n[ "$1" != --version ] || { echo 13.8.0; exit 0; }\nexit 1\n' >"$T/lh"
t "speed: a failed run fails" 1 "fail: speed: $S/" sp "$S/"

echo "check-pages: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
