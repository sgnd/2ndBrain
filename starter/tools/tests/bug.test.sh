#!/bin/sh
# bug.test.sh: bug-label.sh and bug-count.sh against a small stand-in for gh written below, with an organization file
# of three repositories (one product in two repositories, one in one), and one where two keys share a list path. Nothing leaves the machine.
# Usage: sh starter/tools/tests/bug.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: awk, sed. Ends with "bug: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-bug-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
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
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) fail "$1 (the output lacks \"$2\")" ;; esac; }

# The stand-in: labels/<owner>_<name> holds "name<tab>colour<tab>description" lines, issues/<owner>_<name> holds
# "state<tab>createdAt<tab>closedAt" lines of the issues labelled bug; fails/<owner>_<name> makes every call on that
# repository fail; calls holds every write.
S=$T/stub; mkdir -p "$S/labels" "$S/issues" "$S/fails"
cat >"$T/gh" <<'EOF'
#!/bin/sh
cmd="$1 $2"; shift 2; r=; label=; color=; desc=; first=
while [ $# -gt 0 ]; do
  case $1 in -R) r=$2; shift 2 ;; --color) color=$2; shift 2 ;; --description) desc=$2; shift 2 ;; --label) label=$2; shift 2 ;;
    --limit|--json|-q|--state) shift 2 ;; *) [ -n "$first" ] || first=$1; shift ;; esac
done
f=$(printf '%s' "$r" | tr / _)
[ ! -e "$STUB/fails/$f" ] || { echo "gh: HTTP 404" >&2; exit 1; }
case $cmd in
  "label list") cat "$STUB/labels/$f" 2>/dev/null; exit 0 ;;
  "label create") echo "create $r $first $color $desc" >>"$STUB/calls"; printf '%s\t%s\t%s\n' "$first" "$color" "$desc" >>"$STUB/labels/$f" ;;
  "label edit") echo "edit $r $first $color $desc" >>"$STUB/calls"
    awk -F'\t' -v n="$first" -v c="$color" -v d="$desc" 'BEGIN { OFS = "\t" } $1 == n { $2 = c; $3 = d } { print }' "$STUB/labels/$f" >"$STUB/x" && mv "${STUB:?}/x" "${STUB:?}/labels/$f" ;;
  "issue list") [ "$label" = bug ] || exit 1; cat "$STUB/issues/$f" 2>/dev/null; exit 0 ;;
  *) echo "stub: unknown call $cmd" >&2; exit 1 ;;
esac
EOF
chmod 755 "$T/gh"
mkdir -p "$T/notes"
cat >"$T/ORGANIZATION.md" <<EOF
| Key | Value |
|---|---|
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $T/notes/app.md |
| \`products.app.prefix\` | AB |
| \`products.app_cloud.repo\` | demo/app-cloud |
| \`products.app_cloud.shares_list_with\` | app |
| \`products.web.repo\` | demo/web |
| \`products.web.list\` | $T/notes/web.md |
| \`products.web.prefix\` | WB |
EOF
cat >"$T/notes/app.md" <<'EOF'
| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| AB01 | A finding | P0 | S | not assigned | none | private | Open (2026-12-01) |
| AB02 | Another finding, issue: private | P1 | S | not assigned | none | none | Deferred (2026-12-01) |
| AB03 | A fixed finding | P1 | S | not assigned | none | private | Done (2026-12-02) |
| XY05 | Work folded into a missing row | P1 | S | not assigned | none | private | Folded into XY03 |
| AB04 | A feature | P2 | S | not assigned | none | demo/app#3 | Open (2026-12-01) |
EOF
cat >"$T/notes/web.md" <<'EOF'
| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| WB01 | A feature | P2 | S | not assigned | none | none | Open (2026-12-01) |
EOF
export KIT_GH="$T/gh" STUB="$S" KIT_ORG="$T/ORGANIZATION.md" KIT_GH_PAUSE=0 KIT_DATE=2026-12-27
unset KIT_PRODUCT
wdesc="Something does not work as it should"
bl() { sh "$tools/bug-label.sh" "$@"; }
bc() { sh "$tools/bug-count.sh" "$@"; }

# bug-label.sh
t "label: a stray word is a usage error" 2 usage bl --what
t "label: --product and --repo together are a usage error" 2 usage bl --product app --repo demo/web
t "label: --repo needs owner/name" 2 usage bl --repo web
printf 'bug\td73a4a\t%s\n' "$wdesc" >"$S/labels/demo_web"
printf 'Bug\tFF0000\tBroken\n' >"$S/labels/demo_app-cloud"
t "label: dry run names the create and makes none" 1 "dry-run: demo/app: would create the label bug" bl --dry-run
if [ ! -e "$S/calls" ]; then ok=$((ok + 1)); else fail "label: a dry run wrote nothing"; fi
t "label: a missing label is created" 1 "demo/app: created the label bug" bl
present "label: a label in place is left" "demo/web: the label bug is in place"
present "label: a label that differs, whatever its letter case, is reported" "demo/app-cloud: the label Bug differs (colour ff0000"
if grep -q "^create demo/app bug d73a4a $wdesc\$" "$S/calls"; then ok=$((ok + 1)); else fail "label: created with the colour and description"; fi
if grep -q "^edit demo/app-cloud" "$S/calls"; then fail "label: a label that differs is not changed without --fix"; else ok=$((ok + 1)); fi
if grep -c "^create demo/app bug " "$S/calls" | grep -qx 1; then ok=$((ok + 1)); else fail "label: a second run creates nothing again"; fi
t "label: --fix with --dry-run changes nothing" 0 "dry-run: demo/app-cloud: would set" bl --fix --dry-run
t "label: --fix sets the colour and description, keeping the name" 0 "demo/app-cloud: set the colour and description of the label Bug" bl --fix
if grep -q "^edit demo/app-cloud Bug d73a4a $wdesc\$" "$S/calls"; then ok=$((ok + 1)); else fail "label: edited by its own name"; fi
t "label: everything in place exits 0" 0 "demo/app-cloud: the label Bug is in place" bl
t "label: --product reads only that repository" 0 "demo/web: the label bug is in place" bl --product web
absent "label: --product leaves the others" "demo/app"
t "label: --product reaches a key named by shares_list_with" 0 "demo/app-cloud: the label Bug is in place" bl --product app
present "label: --product keeps the key's own repository" "demo/app: the label bug is in place"
absent "label: --product on a shared list leaves the other products" "demo/web"
t "label: --product on the sharing key reaches the owner's repository" 0 "demo/app: the label bug is in place" bl --product app_cloud
t "label: --product on a key not in the file fails" 1 "no products.nope.repo row" bl --product nope
: >"$S/fails/demo_web"
t "label: a repository that cannot be read fails" 1 "demo/web: cannot read the labels" bl
present "label: the others are still done" "demo/app: the label bug is in place"
t "label: --repo works on a repository outside the file" 0 "demo/other: created the label bug" bl --repo demo/other
# The labels for severity, platform, area and deliverable: one colour each, the same rules as bug.
for l in "severity: high b60205" "severity: medium d93f0b" "severity: low fbca04" "platform: macos 1d76db" "platform: ios 1d76db" \
    "area: pay 5319e7" "area: sign-in 5319e7" "area: plan 5319e7" "deliverable: cli 0e8a16" "deliverable: app 0e8a16" \
    "deliverable: site 0e8a16" "deliverable: cloud 0e8a16"; do
  if grep -q "^create demo/other $l " "$S/calls"; then ok=$((ok + 1)); else fail "label: creates $l"; fi
done
t "label: a second run finds every label in place" 0 "demo/other: the label severity: low is in place" bl --repo demo/other
printf 'severity: LOW\tffffff\tmine\n' >"$S/labels/demo_more"
t "label: a severity label that differs is reported" 1 "demo/more: the label severity: LOW differs" bl --repo demo/more
present "label: the other labels are still created" "demo/more: created the label platform: android"
t "label: dry run on a differing severity label changes nothing" 0 "dry-run: demo/more: would set the colour and description of the label severity: LOW" bl --repo demo/more --fix --dry-run
t "label: --fix sets a severity label" 0 "demo/more: set the colour and description of the label severity: LOW" bl --repo demo/more --fix
if grep -q "^edit demo/more severity: LOW fbca04 " "$S/calls"; then ok=$((ok + 1)); else fail "label: --fix edits the severity label by its own name"; fi
if grep -q "Severity is judged by hand" "$tools/bug-label.sh" && grep -q "Never label bugs low in bulk" "$tools/bug-label.sh"; then ok=$((ok + 1)); else fail "label: the help names hand labelling and no bulk low"; fi

# bug-count.sh
cat >"$S/issues/demo_app" <<'EOF'
OPEN	2026-12-25T10:00:00Z
OPEN	2026-11-01T10:00:00Z
CLOSED	2026-12-21T10:00:00Z	2026-12-26T10:00:00Z
CLOSED	2026-11-20T10:00:00Z	2026-12-10T10:00:00Z
CLOSED	2026-12-20T10:00:00Z	2026-12-20T23:00:00Z
EOF
printf 'OPEN\t2026-12-27T01:00:00Z\t\n' >"$S/issues/demo_app-cloud"
t "count: a stray word is a usage error" 2 usage bc --what
t "count: a repository that cannot be read exits 2" 2 "| web | demo/web | ? | ? | ? | ? | ? |" bc
present "count: says which repository it could not read" "Cannot see: demo/web: could not be read"
rm "${S:?}/fails/demo_web"
t "count: every repository read exits 0" 0 "| app | demo/app | 2 | 2 | 1 | 3 | 3 |" bc
present "count: the days are counted with today as one (7d starts on the 21st)" "| app | demo/app | 2 | 2 | 1 | 3 | 3 |"
present "count: a sibling repository counts under the key that holds the list" "| app | demo/app-cloud | 1 | 1 | 0 | 1 | 0 |"
present "count: the product total adds its repositories" "| app | total | 3 | 3 | 1 | 4 | 3 |"
present "count: a product of one repository has no total line" "| web | demo/web | 0 | 0 | 0 | 0 | 0 |"
absent "count: no total for a single repository" "| web | total"
present "count: open and deferred private rows are counted, done ones are not" "app: 3 open rows with issue: private; the list has no kind cell"
present "count: a list with no private row says 0" "web: 0 open rows with issue: private"
present "count: the private rows are named as unseen" "Cannot see: the bugs among the rows with issue: private; pull requests"
t "count: --repo reads no list" 0 "| - | demo/app | 2 |" bc --repo demo/app
absent "count: --repo prints no private line" "open rows with issue: private"
t "count: --product reads one product" 0 "| web | demo/web |" bc --product web
absent "count: --product leaves the others" "demo/app"
awk 'BEGIN { for (i = 0; i < 1000; i++) printf "OPEN\t2026-01-01T00:00:00Z\t\n" }' >"$S/issues/demo_web"
t "count: a read at the limit says older bugs are left out" 2 "demo/web: the read reached 1000 issues" bc --product web
rm "${S:?}/issues/demo_web"
mv "${T:?}/notes/web.md" "${T:?}/notes/gone.md"
t "count: a list that cannot be read exits 2" 2 "the list of web could not be read" bc --product web
mv "${T:?}/notes/gone.md" "${T:?}/notes/web.md"

# A list with no issue cell (columns 0,7) writes "issue: private" in its status cell.
cat >"$T/ORG3.md" <<EOF
| Key | Value |
|---|---|
| \`products.xy.repo\` | demo/xy |
| \`products.xy.list\` | $T/notes/xy.md |
| \`products.xy.columns\` | 0,7 |
EOF
cat >"$T/notes/xy.md" <<'EOF'
| ID | Gap | Priority | Size | Release | Dependency | Status |
|---|---|---|---|---|---|---|
| XY01 | A finding | P0 | S | v0.1.x | none | open, issue: private (security; opens when the fix ships) |
| XY02 | Another finding | P1 | M | v0.1.x | XY01 | Started (2026-12-02). issue: private |
| XY03 | A fixed finding | P1 | S | v0.1.0 | none | Done (2026-12-02). issue: private |
| XY04 | A feature | P2 | S | v0.2.0 | none | open |
EOF
KIT_ORG="$T/ORG3.md"; export KIT_ORG
t "count: a list with no issue cell counts issue: private in its status cell" 0 "xy: 2 open rows with issue: private" bc --product xy
KIT_ORG="$T/ORGANIZATION.md"; export KIT_ORG

# A product is every key with the same list file, also without shares_list_with; lines grouped, products in file order.
cat >"$T/ORG2.md" <<EOF
| Key | Value |
|---|---|
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $T/notes/app.md |
| \`products.web.repo\` | demo/web |
| \`products.web.list\` | $T/notes/web.md |
| \`products.app_cloud.repo\` | demo/app-cloud |
| \`products.app_cloud.list\` | $T/notes/app.md |
EOF
KIT_ORG="$T/ORG2.md"; export KIT_ORG
t "group: a key with the same list path counts under the key that owns it" 0 "| app | demo/app-cloud | 1 |" bc
absent "group: the sharing key is no product of its own" "| app_cloud |"
present "group: the total holds every key of the list" "| app | total | 3 | 3 | 1 | 4 | 3 |"
if [ "$(printf '%s\n' "$OUT" | grep -c 'open rows with issue: private')" = 2 ]; then ok=$((ok + 1)); else fail "group: private rows print once per list file"; fi
order=$(printf '%s\n' "$OUT" | awk -F' [|] ' '/^[|] (app|web) [|]/ { printf "%s ", $2 }')
if [ "$order" = "demo/app demo/app-cloud total demo/web " ]; then ok=$((ok + 1)); else fail "group: repositories together, then the total, products in file order (got: $order)"; fi
t "group: --product on a sharing key prints its whole product" 0 "| app | total |" bc --product app_cloud
absent "group: --product leaves the other products" "demo/web"
t "group: --product on a key not in the file is an error" 2 "no products.nope.repo row" bc --product nope
t "group: label --product reaches a key with the same list path" 0 "demo/app-cloud: the label Bug is in place" bl --product app
absent "group: label --product leaves the other products" "demo/web"
KIT_PRODUCT=web; export KIT_PRODUCT
t "group: label --product is not chosen by KIT_PRODUCT" 0 "demo/app-cloud: the label Bug is in place" bl --product app
t "group: KIT_PRODUCT does not choose a product" 0 "| app | demo/app |" bc
unset KIT_PRODUCT
KIT_ORG="$T/ORGANIZATION.md"; export KIT_ORG

# The bar: products.<key>.bug_bar gives a verdict per deliverable; a product without one prints counts only.
cat >"$T/ORG3.md" <<EOF
| Key | Value |
|---|---|
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $T/notes/app.md |
| \`products.app.bug_bar\` | cli 5, app 2 per platform, site 3, cloud 5 |
| \`products.app.platforms\` | macos |
| \`products.app.deliverables\` | cli, site, cloud |
| \`products.app_apps.repo\` | demo/app-apps |
| \`products.app_apps.shares_list_with\` | app |
| \`products.app_cloud.repo\` | demo/app-cloud |
| \`products.app_cloud.shares_list_with\` | app |
| \`products.app_site.repo\` | demo/app-www |
| \`products.app_site.shares_list_with\` | app |
| \`products.web.repo\` | demo/web |
| \`products.web.list\` | $T/notes/web.md |
EOF
KIT_ORG="$T/ORG3.md"; export KIT_ORG
# i <number> <labels>: one open bug line of the stand-in.
i() { printf 'OPEN\t2026-12-01T00:00:00Z\t\t%s\t%s\n' "$1" "$2"; }
{ i 1 "bug,severity: high"; i 2 "bug,deliverable: site,severity: low"
  printf 'CLOSED\t2026-12-01T00:00:00Z\t2026-12-02T00:00:00Z\t3\tbug,severity: medium\n'; } >"$S/issues/demo_app"
{ i 4 "bug,platform: macos,severity: low"; i 5 "bug,platform: windows,severity: low"; } >"$S/issues/demo_app-apps"
{ i 6 "bug,area: pay,severity: low"; i 7 "bug,severity: high"; } >"$S/issues/demo_app-cloud"
i 8 "bug" >"$S/issues/demo_app-www"
i 9 "bug,severity: high" >"$S/issues/demo_web"
t "bar: a high bug is over" 0 "| app | cli | 1 | 0 | 0 | 5 | over |" bc
present "bar: the deliverable label wins, a key ending in _site is site, a closed bug is left out, no severity is unknown" "| app | site | 0 | 0 | 1 | 3 | unknown (no severity: #8) |"
present "bar: a listed app platform with low bugs under its bar is under" "| app | app macos | 0 | 0 | 1 | 2 | under |"
present "bar: a platform with bugs that platforms leaves out is not released yet" "| app | app windows | 0 | 0 | 1 | 2 | not released yet |"
present "bar: a platform with no bugs that platforms leaves out is not released yet, never under" "| app | app ios | 0 | 0 | 0 | 2 | not released yet |"
present "bar: app N per platform shows all five platforms" "| app | app linux | 0 | 0 | 0 | 2 | not released yet |"
present "bar: and android" "| app | app android | 0 | 0 | 0 | 2 | not released yet |"
present "bar: a cloud high bug with no area counts" "| app | cloud | 1 | 0 | 1 | 5 | over |"
absent "bar: a cloud high bug with no area is not outside the bar" "#7 (cloud"
absent "bar: a product without a bar gets no verdict" "| web | cli |"
present "bar: the counts table is still there" "| web | demo/web | 1 |"
i 10 "bug,severity: low" >>"$S/issues/demo_app-apps"
t "bar: an app bug with no platform makes every platform unknown" 0 "| app | app macos | 0 | 0 | 1 | 2 | unknown (no platform: #10) |" bc --product app
present "bar: a platform that is not released stays not released yet" "| app | app ios | 0 | 0 | 0 | 2 | not released yet |"
{ i 4 "bug,platform: macos,severity: low"; i 11 "bug,platform: macos,severity: low"; i 12 "bug,deliverable: app,platform: macos,severity: low"; } >"$S/issues/demo_app-apps"
t "bar: more low bugs than the bar is over" 0 "| app | app macos | 0 | 0 | 3 | 2 | over |" bc --product app
{ i 13 "bug,area: plan,severity: low"; i 14 "bug,area: sign-in,severity: low"; i 15 "bug,area: pay,severity: low"
  i 16 "bug,area: pay,severity: low"; i 17 "bug,area: pay,severity: low"; } >"$S/issues/demo_app-cloud"
t "bar: as many low bugs as the bar is under" 0 "| app | cloud | 0 | 0 | 5 | 5 | under |" bc --product app
i 18 "bug,area: pay,severity: medium" >>"$S/issues/demo_app-cloud"
t "bar: a medium bug is over" 0 "| app | cloud | 0 | 1 | 5 | 5 | over |" bc --product app
t "bar: --repo prints no bar" 0 "| - | demo/app |" bc --repo demo/app
absent "bar: --repo has no verdict" "| Deliverable |"
sed 's/cli 5, app 2 per platform, site 3, cloud 5/cli five/' "$T/ORG3.md" >"$T/ORG4.md"
KIT_ORG="$T/ORG4.md"; export KIT_ORG
t "bar: a bar that cannot be read exits 2 and says why" 2 "products.app.bug_bar cannot be read" bc --product app
sed 's/| macos |/| macos, ios |/; s/app 2 per platform/app 2 per platform, app windows 1/' "$T/ORG3.md" >"$T/ORG5.md"
KIT_ORG="$T/ORG5.md"; export KIT_ORG
i 5 "bug,platform: windows,severity: low" >"$S/issues/demo_app-apps"
t "bar: platforms lists a platform, so no bugs there is under" 0 "| app | app ios | 0 | 0 | 0 | 2 | under |" bc --product app
present "bar: a platform the bar names but platforms leaves out is not released yet" "| app | app windows | 0 | 0 | 1 | 1 | not released yet |"
{ i 20 "bug,severity: medium"; i 21 "bug,severity: low"; } >"$S/issues/demo_app-cloud"
t "bar: a cloud medium bug with no area counts, so the cloud is over" 0 "| app | cloud | 0 | 1 | 0 | 5 | over |" bc --product app
present "bar: a cloud low bug with no area is outside the bar" "#21 (cloud low, no area: pay, sign-in or plan)"
absent "bar: a cloud medium bug with no area is not outside the bar" "#20 (cloud"
{ i 22 "bug,area: billing,severity: medium"; i 23 "bug,area: billing,severity: low"; i 24 "bug,area: plan,severity: low"; } >"$S/issues/demo_app-cloud"
t "bar: a cloud medium bug of another area counts" 0 "| app | cloud | 0 | 1 | 1 | 5 | over |" bc --product app
present "bar: a cloud low bug of another area is outside the bar" "#23 (cloud low, no area: pay, sign-in or plan)"
i 25 "bug" >"$S/issues/demo_app-cloud"
t "bar: a released cloud bug with no severity and no area makes the row unknown" 0 "| app | cloud | 0 | 0 | 0 | 5 | unknown (no severity: #25) |" bc --product app
absent "bar: a cloud bug with no severity is not outside the bar" "#25 (cloud"
rm "${S:?}/issues/demo_app" "${S:?}/issues/demo_app-apps" "${S:?}/issues/demo_app-cloud" "${S:?}/issues/demo_app-www" "${S:?}/issues/demo_web"
KIT_ORG="$T/ORGANIZATION.md"; export KIT_ORG

# The bar, read again: a repository not read, two severities, a platform without a bar, two deliverables.
KIT_ORG="$T/ORG3.md"; export KIT_ORG
i 1 "bug,severity: low" >"$S/issues/demo_app"
i 4 "bug,platform: macos,severity: low" >"$S/issues/demo_app-apps"
i 6 "bug,area: pay,severity: low" >"$S/issues/demo_app-cloud"
i 8 "bug,severity: low" >"$S/issues/demo_app-www"
: >"$S/fails/demo_app-cloud"
t "reread: a repository that cannot be read makes the verdicts unknown" 2 "| app | cli | 0 | 0 | 1 | 5 | unknown (repo not read: demo/app-cloud) |" bc --product app
absent "reread: a repository that cannot be read leaves no under" "| under |"
rm "${S:?}/fails/demo_app-cloud"
awk 'BEGIN { for (n = 100; n < 1100; n++) printf "CLOSED\t2026-01-01T00:00:00Z\t2026-01-02T00:00:00Z\t%d\tbug,severity: low\n", n }' >"$S/issues/demo_app-www"
t "reread: a read at the limit makes the verdicts unknown" 2 "| app | site | 0 | 0 | 0 | 3 | unknown (repo not read: demo/app-www) |" bc --product app
i 8 "bug,severity: low" >"$S/issues/demo_app-www"
i 1 "bug,severity: high,severity: low" >"$S/issues/demo_app"
t "reread: a bug with two severities counts as the worst" 0 "| app | cli | 1 | 0 | 0 | 5 | over |" bc --product app
i 1 "bug,severity: low,severity: medium" >"$S/issues/demo_app"
t "reread: the worst also when it comes last" 0 "| app | cli | 0 | 1 | 0 | 5 | over |" bc --product app
sed 's/app 2 per platform/app ios 3/; s/| macos |/| macos, windows |/' "$T/ORG3.md" >"$T/ORG6.md"
KIT_ORG="$T/ORG6.md"; export KIT_ORG
i 1 "bug,severity: low" >"$S/issues/demo_app"
{ i 5 "bug,platform: windows,severity: high"; i 4 "bug,platform: macos,severity: low"; } >"$S/issues/demo_app-apps"
t "reread: a high bug on a platform without a bar is over, not dropped" 0 "| app | app windows | 1 | 0 | 0 | - | over |" bc --product app
present "reread: a low bug on a platform without a bar is unknown" "| app | app macos | 0 | 0 | 1 | - | unknown (no bar for this platform) |"
present "reread: a platform only the bar names is not released yet" "| app | app ios | 0 | 0 | 0 | 3 | not released yet |"
absent "reread: a platform without a bar and without bugs gets no row" "| app | app linux |"
KIT_ORG="$T/ORG3.md"; export KIT_ORG
i 4 "bug,platform: macos,severity: low" >"$S/issues/demo_app-apps"
i 1 "bug,deliverable: cli,deliverable: site,severity: low" >"$S/issues/demo_app"
: >"$S/issues/demo_app-www"
t "reread: a bug with two deliverables counts for the first" 0 "| app | cli | 0 | 0 | 1 | 5 | under |" bc --product app
present "reread: and for the second" "| app | site | 0 | 0 | 1 | 3 | under |"
rm "${S:?}/issues/demo_app" "${S:?}/issues/demo_app-apps" "${S:?}/issues/demo_app-cloud" "${S:?}/issues/demo_app-www"

# What exists: products.<key>.deliverables and platforms; a thing that does not exist is never under.
sed '/products.app.deliverables/d' "$T/ORG3.md" >"$T/ORG7.md"
KIT_ORG="$T/ORG7.md"; export KIT_ORG
i 4 "bug,platform: macos,severity: low" >"$S/issues/demo_app-apps"
t "exists: no deliverables key makes every row unknown, also with no bugs" 0 "| app | cli | 0 | 0 | 0 | 5 | unknown (deliverables not set) |" bc --product app
present "exists: also an app platform" "| app | app macos | 0 | 0 | 1 | 2 | unknown (deliverables not set) |"
absent "exists: no deliverables key leaves no under" "| under |"
i 1 "bug,severity: high" >"$S/issues/demo_app"
t "exists: over beats deliverables not set" 0 "| app | cli | 1 | 0 | 0 | 5 | over |" bc --product app
sed 's/| cli, site, cloud |/| cli rc, cloud |/; s/| macos |/| |/' "$T/ORG3.md" >"$T/ORG8.md"
KIT_ORG="$T/ORG8.md"; export KIT_ORG
: >"$S/issues/demo_app"; : >"$S/issues/demo_app-apps"
t "exists: a deliverable left out of deliverables is not released yet with no bugs" 0 "| app | site | 0 | 0 | 0 | 3 | not released yet |" bc --product app
present "exists: rc only is said after the verdict" "| app | cli | 0 | 0 | 0 | 5 | under (rc only) |"
present "exists: no platforms means no app platform is released" "| app | app macos | 0 | 0 | 0 | 2 | not released yet |"
present "exists: and that holds for all five" "| app | app ios | 0 | 0 | 0 | 2 | not released yet |"
present "exists: a deliverable in the list is under with no bugs" "| app | cloud | 0 | 0 | 0 | 5 | under |"
i 2 "bug,deliverable: site,severity: medium" >"$S/issues/demo_app"
t "exists: a medium bug on a deliverable not released yet is not over" 0 "| app | site | 0 | 1 | 0 | 3 | not released yet |" bc --product app
# Nothing released but the cli: every other row keeps its counts and says not released yet, high and medium too.
sed 's/| cli, site, cloud |/| cli rc |/; s/| macos |/| |/' "$T/ORG3.md" >"$T/ORG10.md"
KIT_ORG="$T/ORG10.md"; export KIT_ORG
: >"$S/issues/demo_app"; : >"$S/issues/demo_app-www"
# n <count> <first number> <labels>: that many open bugs with those labels.
n() { k=0; while [ "$k" -lt "$1" ]; do i $(($2 + k)) "$3"; k=$((k + 1)); done; }
{ n 2 100 "bug,platform: macos,severity: high"; n 17 200 "bug,platform: macos,severity: medium"
  n 28 300 "bug,platform: macos,severity: low"; n 2 400 "bug,platform: ios,severity: medium"
  n 4 500 "bug,platform: ios,severity: low"; } >"$S/issues/demo_app-apps"
{ i 600 "bug,area: pay,severity: high"; i 601 "bug,area: pay,severity: low"; i 602 "bug,area: plan,severity: low"; } >"$S/issues/demo_app-cloud"
t "released: an app platform with high bugs that is not released says so, with its counts" 0 "| app | app macos | 2 | 17 | 28 | 2 | not released yet |" bc --product app
present "released: one with medium bugs too" "| app | app ios | 0 | 2 | 4 | 2 | not released yet |"
present "released: a cloud with a high bug that is not released says so" "| app | cloud | 1 | 0 | 2 | 5 | not released yet |"
absent "released: no row that is not released is over" "| over |"
absent "released: rc only is not said on a row not released" "not released yet (rc only)"
i 1 "bug,severity: high" >"$S/issues/demo_app"
t "released: a released deliverable with a high bug is still over, rc only after it" 0 "| app | cli | 1 | 0 | 0 | 5 | over (rc only) |" bc --product app
: >"$S/fails/demo_app-cloud"
t "released: a repository not read leaves not released yet as it is" 2 "| app | site | 0 | 0 | 0 | 3 | not released yet |" bc --product app
rm "${S:?}/fails/demo_app-cloud" "${S:?}/issues/demo_app-cloud" "${S:?}/issues/demo_app-www"
: >"$S/issues/demo_app"; : >"$S/issues/demo_app-apps"
sed 's/| cli, site, cloud |/| cli beta, app |/' "$T/ORG3.md" >"$T/ORG9.md"
KIT_ORG="$T/ORG9.md"; export KIT_ORG
t "exists: deliverables that cannot be read exit 2 and say why" 2 "products.app.deliverables names \"cli beta\"" bc --product app
rm "${S:?}/issues/demo_app" "${S:?}/issues/demo_app-apps"
KIT_ORG="$T/ORGANIZATION.md"; export KIT_ORG

# The days are UTC: with no KIT_DATE, today is the UTC date, whatever the local zone.
utc=$(date -u +%Y-%m-%d)
printf 'OPEN\t%sT00:30:00Z\t\n' "$utc" >"$S/issues/demo_web"
OUT=$(env -u KIT_DATE TZ=Pacific/Kiritimati sh "$tools/bug-count.sh" --product web 2>&1)
present "utc: an issue opened today UTC counts as today in a zone ahead of UTC" "| web | demo/web | 1 | 1 | 0 | 1 | 0 |"
OUT=$(env -u KIT_DATE TZ=Pacific/Pago_Pago sh "$tools/bug-count.sh" --product web 2>&1)
present "utc: and in a zone behind UTC" "| web | demo/web | 1 | 1 | 0 | 1 | 0 |"
rm "${S:?}/issues/demo_web"

echo "bug: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
