#!/bin/sh
# bug.test.sh: bug-label.sh and bug-count.sh against a small stand-in for gh written below, with an organization file
# of three repositories (one product in two repositories, one in one), and one where two keys share a list path. Nothing leaves the machine.
# Usage: sh starter/tools/tests/bug.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: awk, sed. Ends with "bug: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-bug-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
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
| AB04 | A feature | P2 | S | not assigned | none | demo/app#3 | Open (2026-12-01) |
EOF
cat >"$T/notes/web.md" <<'EOF'
| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| WB01 | A feature | P2 | S | not assigned | none | none | Open (2026-12-01) |
EOF
export KIT_GH="$T/gh" STUB="$S" KIT_ORG="$T/ORGANIZATION.md" KIT_DATE=2026-12-27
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
if grep -q "demo/app-cloud" "$S/calls"; then fail "label: a label that differs is not changed without --fix"; else ok=$((ok + 1)); fi
if grep -c . "$S/calls" | grep -qx 1; then ok=$((ok + 1)); else fail "label: a second run creates nothing again"; fi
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
present "count: open and deferred private rows are counted, done ones are not" "app: 2 open rows with issue: private; the list has no kind cell"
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
