#!/bin/sh
# tools.test.sh: one tool at a time, with the cases the walk does not reach: the refusals and edge cases of every
# tool. Each case runs a tool against a local fixture (a bare git repository as the remote, gh-stub.sh in place
# of gh) and compares the exit code and a piece of the output. Nothing is published, and the real gh is never
# called. Sample secrets are built from parts at run time, so this file holds no token, address or path of
# its own that the privacy gate would flag.
# Usage: sh starter/tools/tests/tools.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: git, awk, sed, jq (the stand-in runs the filters of the tools on reviews with it). Ends with "tools: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample rows are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-tools.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
export KIT_GH="$here/gh-stub.sh" STUB_REPO=demo/app KIT_PRODUCT=app KIT_WAIT=0 KIT_READ_WAIT=0 KIT_WRITE_WAIT=0 KIT_TRIES=3 KIT_DATE=2026-12-07
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
export GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
unset PRIVATE_WORDS_TEXT KIT_VISIBILITY

ok=0; bad=0; OUT=
# t <name> <want exit> <want text or -> <command ...>: runs in the current folder.
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); rc=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$rc" = "$want" ] && { [ "$text" = - ] || [ "$has" = 1 ]; }; then ok=$((ok + 1))
  else bad=$((bad + 1)); echo "FAIL: $name (exit $rc, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; fi
}
# absent <name> <text>: the output of the last t does not hold the text.
absent() {
  has=0; case $OUT in *"$2"*) has=1 ;; esac
  if [ "$has" = 1 ]; then bad=$((bad + 1)); echo "FAIL: $1 (the output holds \"$2\")"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; else ok=$((ok + 1)); fi
}
# present <name> <text>: the output of the last t holds the text.
present() {
  has=0; case $OUT in *"$2"*) has=1 ;; esac
  if [ "$has" = 1 ]; then ok=$((ok + 1)); else bad=$((bad + 1)); echo "FAIL: $1 (the output lacks \"$2\")"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; fi
}
sha() { git -C "$1" rev-parse HEAD; }

# fx <name> [visibility]: a fresh remote, clone, organization file, list and stub, in $F. The organization file sets
# require_review to no, so that a small change lands without a review where a test is about another rule; the
# default, a ready review on every head, has tests of its own.
fx() {
  F=$T/$1; vis=${2-public}; visrow=; [ -z "$vis" ] || visrow="| \`products.app.visibility\` | $vis |"
  mkdir -p "$F/gh/runs" "$F/gh/checks" "$F/notes"
  export STUB_DIR="$F/gh" STUB_BARE="$F/remote.git" KIT_ORG="$F/ORGANIZATION.md"
  cat >"$KIT_ORG" <<EOF
| Key | Value |
|---|---|
| \`org.author\` | Jane Example <jane@example.com> |
| \`org.merge_author\` | maintainer |
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | $F/notes/gaps.md |
| \`products.app.prefix\` | AB |
$visrow
| \`products.app.review_lines\` | 40 |
| \`products.app.require_review\` | no |
| \`private.word.1\` | \`Secret Project Q\` |
| \`private.allow.1\` | \`github\\.com/demo/app\` |
EOF
  cat >"$F/notes/gaps.md" <<'EOF'
# Planned work

| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| AB01 | First gap | P1 | S | not assigned | none | none | Open (2026-12-01) |
| AB02 | Second gap | P2 | S | not assigned | none | none | Open (2026-12-01) |
EOF
  git init -q --bare -b main "$STUB_BARE"
  git clone -q "$STUB_BARE" "$F/app" 2>/dev/null
  (cd "$F/app" && echo "# app" >README.md && git add README.md && git commit -q -m "docs: start" && git push -q origin main)
  echo "CI:completed:success" >"$STUB_DIR/runs/$(git --git-dir="$STUB_BARE" rev-parse main)"
  cd "$F/app" || exit 1
}
# mkpr <branch> <title> <body text>: a branch with one file, shipped with ship.sh (pushed, pull request opened, ship
# record posted); sets PR and H.
mkpr() {
  slug=${1#*/}
  git checkout -q -b "$1" origin/main
  echo "$1" >"file-$slug.txt"; git add "file-$slug.txt"; git commit -q -m "$2"
  printf '%s\n' "$3" >"$F/body-$slug"
  shipout=$(sh "$tools/ship.sh" "$2" "$F/body-$slug" 2>&1)
  PR=$(printf '%s\n' "$shipout" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p'); H=$(sha .)
  git checkout -q main
}
# mkpr_raw: the same, but the pull request is opened straight on the stand-in, with no ship record.
mkpr_raw() {
  slug=${1#*/}
  git checkout -q -b "$1" origin/main
  echo "$1" >"file-$slug.txt"; git add "file-$slug.txt"; git commit -q -m "$2"; git push -q origin "$1"
  printf '%s\n' "$3" >"$F/body-$slug"
  url=$("$KIT_GH" pr create -R demo/app -H "$1" -B main -t "$2" -F "$F/body-$slug")
  PR=${url##*/}; H=$(sha .)
  git checkout -q main
}
mark() { echo "SUCCESS test" >"$STUB_DIR/checks/$H"; }

# ---------------------------------------------------------------- org.awk and lib.sh
fx org
t "org.awk: the last row of a key wins and backticks go" 0 "Jane Example <jane@example.com>" awk -v want=org.author -f "$tools/org.awk" "$KIT_ORG"
printf '| `products.app.prefix` | ZZ |\n' >>"$KIT_ORG"
t "org.awk: a later row replaces an earlier one" 0 "ZZ" awk -v want=products.app.prefix -f "$tools/org.awk" "$KIT_ORG"
printf '| `x.pipe` | a \\| b |\n' >>"$KIT_ORG"
t "org.awk: an escaped pipe stays in the value" 0 "a | b" awk -v want=x.pipe -f "$tools/org.awk" "$KIT_ORG"
grep -v 'products.app.prefix' "$KIT_ORG" >"$F/noprefix.md"
t "next-id: a missing organization key names the key and the file" 1 "the key products.app.prefix is missing" env KIT_ORG="$F/noprefix.md" sh "$tools/next-id.sh" --peek --list "$F/notes/gaps.md"
t "next-id: no organization file says where to put it" 1 "no organization file at" sh -c "KIT_ORG=$T/none.md sh $tools/next-id.sh --list $F/notes/gaps.md"
fx notes-dir
printf '| `org.notes_dir` | %s |\n' "$F/notes" >>"$KIT_ORG"
printf '| `products.app.list` | gaps.md |\n' >>"$KIT_ORG"
t "list_file: a relative list starts at org.notes_dir" 0 "AB03" sh "$tools/next-id.sh" --peek

# The product is found from the address of origin when KIT_PRODUCT is not set.
fx origin
git remote set-url origin https://github.com/demo/app.git
t "product: found from an https origin address" 0 "AB03" env -u KIT_PRODUCT sh "$tools/next-id.sh" --peek
git remote set-url origin git@github.com:demo/app.git
t "product: found from an ssh origin address" 0 "AB03" env -u KIT_PRODUCT sh "$tools/next-id.sh" --peek
git remote set-url origin https://github.com/other/thing.git
git remote set-url origin https://github.com/Demo/App.git
t "product: an origin in another letter case is the same repository" 0 "AB03" env -u KIT_PRODUCT sh "$tools/next-id.sh" --peek
git remote set-url origin https://github.com/other/thing.git
t "product: an origin that no products row names is refused" 1 "no products.<name>.repo row says other/thing" env -u KIT_PRODUCT sh "$tools/next-id.sh" --peek

# A hyphen typed for an underscore: the line names the key that holds the rows. Made-up names.
fx hyphen
printf '| `products.shop_cloud.repo` | demo/app |\n| `products.shop_cloud.list` | %s |\n| `products.shop_cloud.prefix` | SC |\n' "$F/notes/gaps.md" >>"$KIT_ORG"
hint="products.shop_cloud.repo is: use KIT_PRODUCT=shop_cloud"
t "product: a hyphen name with an underscore row names that key" 1 "no products.shop-cloud row is in $KIT_ORG, but $hint" env KIT_PRODUCT=shop-cloud sh "$tools/next-id.sh" --peek
absent "product: and the underscore key is not read instead" "SC01"
t "product: a tool stops on it before a key that has a default" 2 "$hint" env KIT_PRODUCT=shop-cloud sh "$tools/sync-check.sh"
t "product: every hyphen of the name becomes an underscore" 1 "the key products.a-b-c.list is missing" env KIT_PRODUCT=a-b-c sh "$tools/next-id.sh" --peek
printf '| `products.a_b_c.repo` | demo/app |\n' >>"$KIT_ORG"
t "product: a name with two hyphens names its key" 1 "use KIT_PRODUCT=a_b_c" env KIT_PRODUCT=a-b-c sh "$tools/next-id.sh" --peek
t "product: a hyphen name with neither row gives the missing-key line" 1 "the key products.other-shop.list is missing" env KIT_PRODUCT=other-shop sh "$tools/next-id.sh" --peek
absent "product: and no hint" "use KIT_PRODUCT="
printf '| `products.half_set.prefix` | HS |\n' >>"$KIT_ORG"
t "product: an underscore form with no repo row is not suggested" 1 "the key products.half-set.list is missing" env KIT_PRODUCT=half-set sh "$tools/next-id.sh" --peek
t "product: the underscore name itself is read as before" 0 "SC01" env KIT_PRODUCT=shop_cloud sh "$tools/next-id.sh" --peek
printf '| `products.shop-cloud.list` | %s |\n| `products.shop-cloud.prefix` | HY |\n' "$F/notes/gaps.md" >>"$KIT_ORG"
t "product: a hyphen name with a row of its own is read, also beside the underscore key" 0 "HY01" env KIT_PRODUCT=shop-cloud sh "$tools/next-id.sh" --peek

# ---------------------------------------------------------------- next-id, add-row, mark-row
fx ids
t "next-id: the next number after the highest" 0 "AB03" sh "$tools/next-id.sh" --peek
printf '| AB09 | Late gap | P2 | S | x | none | none | Open (2026-12-01) |\n' >>"$F/notes/gaps.md"
t "next-id: a gap in the numbers is not filled; 09 counts as nine" 0 "AB10" sh "$tools/next-id.sh" --peek
printf '| AB09 | Same ID again | P2 | S | x | none | none | Open |\n' >>"$F/notes/gaps.md"
t "next-id: warns about one ID on two rows" 0 "one ID is on two rows: AB09" sh "$tools/next-id.sh" --peek
t "next-id: a list that is not there" 1 "no list at" sh "$tools/next-id.sh" --peek --list "$F/none.md"
t "next-id: an option it does not know" 2 "usage:" sh "$tools/next-id.sh" --peek --bogus
# A row ID may end in one lowercase letter (a row split by hand). next-id.sh never makes such an ID, and the letter
# is never a number: the digits before it count, so no number is given twice and none is skipped.
printf '| Q42 | g | P1 | S | o | - | none | Open |\n| Q42a | g | P1 | S | o | - | none | Open |\n| Q42b | g | P1 | S | o | - | none | Open |\n| Q43 | g | P1 | S | o | - | none | Open |\n' >"$F/suffix-ids.md"
sed 's#`products.app.prefix` | AB |#`products.app.prefix` | Q |#' "$KIT_ORG" >"$F/org-c.md"
t "next-id: Q42, Q42a, Q42b and Q43 present: the next is Q44" 0 "Q44" env KIT_ORG="$F/org-c.md" sh "$tools/next-id.sh" --peek --list "$F/suffix-ids.md"
absent "next-id: Q42 and Q42a are two IDs, not one on two rows" "one ID is on two rows"
printf '| Q41 | g | P1 | S | o | - | none | Open |\n| Q42a | g | P1 | S | o | - | none | Open |\n| Q42b | g | P1 | S | o | - | none | Open |\n' >"$F/suffix-ids2.md"
t "next-id: the number 42 is held by Q42a and Q42b, so it is not given again" 0 "Q43" env KIT_ORG="$F/org-c.md" sh "$tools/next-id.sh" --peek --list "$F/suffix-ids2.md"
# A take reserves its ID: a second take before the row is written gets the next one, also when two run at once.
fx hold
t "next-id: a take reserves the ID" 0 "AB03" sh "$tools/next-id.sh"
t "next-id: a second take before the row is written gets the next" 0 "AB04" sh "$tools/next-id.sh"
t "next-id: a peek sees the reservations and reserves nothing" 0 "AB05" sh "$tools/next-id.sh" --peek
t "next-id: so the next take still gets that one" 0 "AB05" sh "$tools/next-id.sh"
printf '| AB03 | Written | P2 | S | x | none | none | Open |\n| AB04 | Written | P2 | S | x | none | none | Open |\n| AB05 | Written | P2 | S | x | none | none | Open |\n' >>"$F/notes/gaps.md"
t "next-id: rows written for the reserved IDs" 0 "AB06" sh "$tools/next-id.sh"
t "next-id: their reservations are gone once the list holds them" 1 - test -d "$F/notes/.gaps.md.ids/AB03"
mkdir "$F/notes/.gaps.md.ids/AB40"; touch -t 202001010000 "$F/notes/.gaps.md.ids/AB40"
t "next-id: a reservation older than the hold time is reclaimed" 0 "AB07" sh "$tools/next-id.sh"
t "next-id: and its folder is gone" 1 - test -d "$F/notes/.gaps.md.ids/AB40"
t "next-id: a hold time that is not a number is refused" 1 "KIT_ID_HOLD is x" env KIT_ID_HOLD=x sh "$tools/next-id.sh"
for i in 1 2 3 4 5 6 7 8; do sh "$tools/next-id.sh" >"$F/par.$i" 2>&1 & done; wait
t "next-id: eight takes at once get eight different IDs" 0 "8" sh -c "cat '$F'/par.* | sort -u | grep -c '^AB'"
# The same where mkdir says yes to a folder another process made a moment before (uutils coreutils before 0.11, the
# mkdir of Ubuntu 26.04): the claim decides, not mkdir. Five rounds of eight, 40 different IDs.
MS=$T/mkdirbin; mkdir -p "$MS"; printf '#!/bin/sh\nexec sh "%s/mkdir-stub.sh" "$@"\n' "$here" >"$MS/mkdir"; chmod 755 "$MS/mkdir"
rm -f "${F:?}"/par.*
for r in 1 2 3 4 5; do
  for i in 1 2 3 4 5 6 7 8; do env STUB_REAL_PATH="$PATH" PATH="$MS:$PATH" sh "$tools/next-id.sh" >"$F/par.$r.$i" 2>&1 & done; wait
done
t "next-id: forty takes, eight at once, get forty different IDs where mkdir says yes to a folder another made" 0 "40" sh -c "cat '$F'/par.* | sort -u | grep -c '^AB'"
t "next-id: and no claim is left behind" 0 "0" sh -c "find '$F/notes/.gaps.md.ids' -name '.*.claim' | wc -l | tr -d ' '"
: >"$F/notes/.gaps.md.ids/.AB57.claim"; touch -t 202001010000 "$F/notes/.gaps.md.ids/.AB57.claim"
: >"$F/notes/.gaps.md.ids/.AB56.claim"
t "next-id: a claim held by another take is passed over, and the next is free once an old claim is cleared" 0 "AB57" sh "$tools/next-id.sh"
t "next-id: a claim older than the hold time, left by a take that died, is cleared" 1 - test -e "$F/notes/.gaps.md.ids/.AB57.claim"
t "next-id: a fresh claim stays" 0 - test -e "$F/notes/.gaps.md.ids/.AB56.claim"

fx rows
t "add-row: writes the next ID and prints it" 0 "AB03" sh "$tools/add-row.sh" "A pipe | in the gap" --priority P1 --size M
t "add-row: the row is in the list, the pipe escaped, the status dated" 0 "| AB03 | A pipe \\| in the gap | P1 | M | not assigned | none | none | Open (2026-12-07) |" grep '^| AB03' "$F/notes/gaps.md"
t "add-row: the written row holds no reservation any more" 1 - test -d "$F/notes/.gaps.md.ids/AB03"
t "add-row: a dry run writes nothing" 0 "would add" sh "$tools/add-row.sh" "Not written" --dry-run
t "add-row: the dry run left the list alone" 1 - grep -q 'Not written' "$F/notes/gaps.md"
t "add-row: the dry run reserved nothing" 0 "AB04" sh "$tools/next-id.sh" --peek
t "add-row: no text is a usage error" 2 "usage:" sh "$tools/add-row.sh"
t "add-row: two texts are a usage error" 2 "give the text once" sh "$tools/add-row.sh" one two
printf '# empty\n' >"$F/empty.md"
sed "s#products.app.list\` | .*#products.app.list\` | $F/empty.md |#" "$KIT_ORG" >"$F/org-empty.md"
t "add-row: a list without a table is refused" 1 "no table" env KIT_ORG="$F/org-empty.md" sh "$tools/add-row.sh" "x"
t "mark-row: done goes first and the old status stays after Earlier" 0 "row AB01: Done (2026-12-07)" sh "$tools/mark-row.sh" AB01 "done" "https://github.com/demo/app/pull/7"
t "mark-row: the cell reads as written" 0 "Done (2026-12-07): https://github.com/demo/app/pull/7 Earlier: Open (2026-12-01)" grep '^| AB01' "$F/notes/gaps.md"
cp "$F/notes/gaps.md" "${F:?}/before.md"
t "mark-row: a row that is not there writes nothing" 1 "is not in" sh "$tools/mark-row.sh" AB99 "done" "x"
t "mark-row: the list is unchanged after the refusal" 0 - cmp "$F/before.md" "$F/notes/gaps.md"
printf '| AB02 | Twin | P2 | S | x | none | none | Open |\n' >>"$F/notes/gaps.md"
cp "$F/notes/gaps.md" "${F:?}/before.md"
t "mark-row: a row on two lines writes nothing" 1 "exactly once" sh "$tools/mark-row.sh" AB02 "done" "x"
t "mark-row: the list is unchanged after the refusal on two lines" 0 - cmp "$F/before.md" "$F/notes/gaps.md"
t "mark-row: an unknown state word" 2 "open, done, part, released, deferred or dropped" sh "$tools/mark-row.sh" AB01 finished "x"
t "mark-row: text is required" 2 "usage:" sh "$tools/mark-row.sh" AB01 "done"
t "mark-row: a dry run shows the row and writes nothing" 0 "would read" sh "$tools/mark-row.sh" AB01 part "half" --dry-run
t "mark-row: the dry run kept the done state first" 0 "Done (2026-12-07)" grep '^| AB01' "$F/notes/gaps.md"
printf '| A-MV1 | g | P1 | S | o | - | none | Done. |\n| AB-12 | g | P1 | S | o | - | none | Open |\n| ABCD-X1 | g | P1 | S | o | - | none | Open |\n' >"$F/hyphen-rows.md"
t "rows.awk: an ID with a hyphen and letters before the number is a row" 0 "ids=A-MV1:done," sh -c "printf 'ids='; awk -f $tools/rows.awk $F/hyphen-rows.md | awk -F'\t' '{ printf \"%s:%s,\", \$1, \$2 }'"
cat >"$F/suffix-rows.md" <<'EOF'
## Q42z a heading, not a row
| Q42 | gap one | P1 | S | o | - | demo/app#11 | Open |
| Q42a | gap two | P1 | S | o | - | demo/app#12 | Done. |
| **Q42b** | gap three | P1 | S | o | - | demo/app#13 | Deferred. |
| XY7 | gap four | P1 | S | o | - | demo/app#14 | Open |
EOF
t "rows.awk: an ID with one lowercase letter after the number is a row, with its own cells" 0 "got=Q42:open:demo/app#11:gap one,Q42a:done:demo/app#12:gap two,Q42b:deferred:demo/app#13:gap three,XY7:open:demo/app#14:gap four,end" sh -c "printf 'got='; awk -f $tools/rows.awk $F/suffix-rows.md | awk -F'\t' '{ printf \"%s:%s:%s:%s,\", \$1, \$2, \$3, \$6 }'; printf end"
# An ID is read only in the ID cell, and only in the form letters, digits, at most one lowercase letter.
cat >"$F/suffix-not-ids.md" <<'EOF'
## Q42b is a heading
| AB05 | a note on Q42a, v2a and PR12a | P1 | S | o | - | none | Done (see PR12a and XY7b) |
| Q42ab | two letters after the number | P1 | S | o | - | none | Open |
| Q42B | a capital after the number | P1 | S | o | - | none | Open |
| q42a | a lowercase prefix | P1 | S | o | - | none | Open |
| Q42-a | a hyphen before the letter | P1 | S | o | - | none | Open |
| Q42a1 | a digit after the letter | P1 | S | o | - | none | Open |
| v2a | a version | P1 | S | o | - | none | Open |
EOF
t "rows.awk: text in other cells, a heading and look-alike ID cells are not rows" 0 "got=AB05:done,end" sh -c "printf 'got='; awk -f $tools/rows.awk $F/suffix-not-ids.md | awk -F'\t' '{ printf \"%s:%s,\", \$1, \$2 }'; printf end"
grep -v '^## ' "$F/suffix-rows.md" >"$F/suffix-mark.md"; cp "$F/suffix-mark.md" "${F:?}/suffix-mark.before"
t "mark-row: an ID with a lowercase letter marks that row" 0 "row Q42b: Done (2026-12-07)" sh "$tools/mark-row.sh" Q42b "done" "pull request 7" --list "$F/suffix-mark.md"
t "mark-row: Q42b is the only line that changed, not Q42 and not Q42a" 0 "changed=1 Q42b." sh -c "printf 'changed=%s ' \$(diff $F/suffix-mark.before $F/suffix-mark.md | grep -c '^>'); diff $F/suffix-mark.before $F/suffix-mark.md | grep '^>' | cut -d'|' -f2 | tr -d ' *\n'; printf '.'"
cp "$F/suffix-mark.md" "${F:?}/suffix-mark.before"
t "mark-row: marking Q42 changes that line only, not Q42a or Q42b" 0 "changed=1 Q42." sh -c "sh $tools/mark-row.sh Q42 part 'half' --list $F/suffix-mark.md >/dev/null; printf 'changed=%s ' \$(diff $F/suffix-mark.before $F/suffix-mark.md | grep -c '^>'); diff $F/suffix-mark.before $F/suffix-mark.md | grep '^>' | cut -d'|' -f2 | tr -d ' *\n'; printf '.'"
t "mark-row: a letter that no row has writes nothing" 1 "is not in" sh "$tools/mark-row.sh" Q42c "done" "x" --list "$F/suffix-mark.md"
printf '| AB77 | g | P1 | S | o | - | none | Open. Issue: https://github.com/demo/app/issues/9 |\n| AB78 | g. Issue: https://github.com/demo/app/issues/7 | P1 | S | o | - | none | Open. Issue: https://github.com/demo/app/issues/8 |\n' >"$F/status-issue.md"
t "rows.awk: an issue named in the status cell is read; one in the gap text wins" 0 "got=AB77:demo/app#9,AB78:demo/app#7," sh -c "printf 'got='; awk -f $tools/rows.awk $F/status-issue.md | awk -F'\t' '{ printf \"%s:%s,\", \$1, \$3 }'"
t "mark-row: deferred is its own state for rows.awk" 0 "deferred" sh -c "sh $tools/mark-row.sh AB01 deferred 'waits on X' >/dev/null && awk -f $tools/rows.awk $F/notes/gaps.md | awk -F'\\t' '\$1 == \"AB01\" { print \$2 }'"
t "mark-row: open writes a dated note on a row that stays open" 0 "row AB01: Open (2026-12-07)" sh "$tools/mark-row.sh" AB01 open "waits on the design"
t "mark-row: the open note goes first and the old status stays after Earlier" 0 "| Open (2026-12-07): waits on the design Earlier: Deferred (2026-12-07): waits on X" grep '^| AB01' "$F/notes/gaps.md"
t "mark-row: a row with an open note is open for rows.awk" 0 "open" sh -c "awk -f $tools/rows.awk $F/notes/gaps.md | awk -F'\\t' '\$1 == \"AB01\" { print \$2 }'"

# ---------------------------------------------------------------- check-private
fx priv
tok="ghp_$(printf '%036d' 0)"; key="-----BEGIN ""RSA PRIVATE KEY-----"; mail="bob@real""corp.io"; home="/Us""ers/carol/x"; hp="/ho""me/dave/y"
grep -v 'private.word' "$KIT_ORG" >"$F/org-nowords.md"
printf 'clean text\n' >"$F/p-clean"
printf 'the key is %s\n' "$tok" >"$F/p-token"
printf '%s\nabc\n' "$key" >"$F/p-key"
printf 'write to %s\n' "$mail" >"$F/p-mail"
printf 'see %s\n' "$home" >"$F/p-home"
printf 'see %s\n' "$hp" >"$F/p-hp"
printf 'about Secret Project Q\n' >"$F/p-word"
printf 'write to a@example.com and noreply@github.com and /Us''ers/you/x and git@github.com:o/r\n' >"$F/p-ok"
printf 'see github.com/demo/app and Secret Project Q\n' >"$F/p-allowed-then-word"
t "check-private: clean text passes" 0 "0 hits" sh "$tools/check-private.sh" --no-files --file "$F/p-clean"
t "check-private: an API token" 1 "p-token:1: token" sh "$tools/check-private.sh" --no-files --file "$F/p-token"
absent "check-private: the token is not printed" "$tok"
t "check-private: a private key header" 1 "p-key:1: token" sh "$tools/check-private.sh" --no-files --file "$F/p-key"
t "check-private: an email address" 1 "p-mail:1: email" sh "$tools/check-private.sh" --no-files --file "$F/p-mail"
absent "check-private: the address is not printed" "$mail"
t "check-private: a macOS home path" 1 "p-home:1: home path" sh "$tools/check-private.sh" --no-files --file "$F/p-home"
t "check-private: a Linux home path" 1 "p-hp:1: home path" sh "$tools/check-private.sh" --no-files --file "$F/p-hp"
t "check-private: a private word from ORGANIZATION.md" 1 "p-word:1: private word private.word.1" sh "$tools/check-private.sh" --no-files --file "$F/p-word"
absent "check-private: the word is not printed" "Secret Project"
t "check-private: example domains, noreply, placeholder paths and git@github.com are fine" 0 "0 hits" sh "$tools/check-private.sh" --no-files --file "$F/p-ok"
t "check-private: an allowed text is removed, a word beside it still hits" 1 "private word private.word.1" sh "$tools/check-private.sh" --no-files --file "$F/p-allowed-then-word"
t "check-private: a word from PRIVATE_WORDS_TEXT" 1 "private word PRIVATE_WORDS_TEXT line 1" env PRIVATE_WORDS_TEXT="clean" sh "$tools/check-private.sh" --no-files --file "$F/p-clean"
t "check-private: no organization file and no PRIVATE_WORDS_TEXT fails closed" 1 "no organization file" env KIT_ORG="$T/none.md" sh "$tools/check-private.sh" --no-files --file "$F/p-clean"
t "check-private: --example-words checks the sample words and says so" 0 "EXAMPLE WORDS ONLY" env KIT_ORG="$T/none.md" sh "$tools/check-private.sh" --no-files --example-words --file "$F/p-clean"
t "check-private: a file with no private.word row fails closed" 1 "has no private.word row" env KIT_ORG="$F/org-nowords.md" sh "$tools/check-private.sh" --no-files --file "$F/p-clean"
t "check-private: PRIVATE_WORDS_TEXT alone is enough" 0 "0 hits" env KIT_ORG="$T/none.md" PRIVATE_WORDS_TEXT="zzzz" sh "$tools/check-private.sh" --no-files --file "$F/p-clean"
t "check-private: an option it does not know" 2 "usage:" sh "$tools/check-private.sh" --bogus
t "check-private: a file that is not there" 1 "no file" sh "$tools/check-private.sh" --no-files --file "$F/none"
printf 'tracked\n' >"$F/app/ORGANIZATION.md"; git add -f ORGANIZATION.md
t "check-private: a tracked ORGANIZATION.md in a public repository" 1 "organization file (tracked or staged" sh "$tools/check-private.sh" --no-files
git rm -q --cached ORGANIZATION.md; rm -f ORGANIZATION.md

# ---- private.allow_path: listed names in listed files of one repository only
X=$T/xy-site; mkdir -p "$X/content" "$X/src"
git init -q "$X"; git -C "$X" remote add origin https://github.com/xy-org/xy-site.git
cat >"$T/org-xy.md" <<'EOF'
| Key | Value |
|---|---|
| `private.word.1` | `Secret Project Q` |
| `private.competitor.1` | `\bglobex\b` |
| `private.competitor.2` | `\binitech\b` |
| `private.competitor.3` | `\bumbrella corp\b` |
| `private.allow_path.1` | `xy-org/xy-site:content/compare.*.md \bglobex\b \bumbrella[[:space:]]corp\b` |
EOF
printf 'XY beats Globex and UMBRELLA CORP on speed.\n' >"$X/content/compare.en.md"
printf 'XY lebih cepat dari globex.\n' >"$X/content/compare.id.md"
printf 'All about XY.\n' >"$X/content/home.md"
printf 'package x\n' >"$X/src/x.go"
git -C "$X" add -A; git -C "$X" commit -q -m "docs: compare page"
xy() { (cd "$X" && env KIT_ORG="$T/org-xy.md" "$@"); }
t "allow_path: an allowed name in the allowed file and its translation passes" 0 "0 hits" xy sh "$tools/check-private.sh"
printf 'See Globex too.\n' >>"$X/content/home.md"
t "allow_path: the same name in another file is a hit" 1 "content/home.md:2: private word private.competitor.1" xy sh "$tools/check-private.sh"
git -C "$X" checkout -q -- content/home.md
printf 'package x\n\n// faster than Globex\n' >"$X/src/x.go"
t "allow_path: the name in a code comment is a hit" 1 "src/x.go:3: private word private.competitor.1" xy sh "$tools/check-private.sh"
git -C "$X" checkout -q -- src/x.go
printf 'feat: compare\n\nXY now beats Globex.\n' >"$T/xy-body"
t "allow_path: the name in a pull request body is a hit" 1 "xy-body:3: private word private.competitor.1" xy sh "$tools/check-private.sh" --no-files --file "$T/xy-body"
t "allow_path: the allowed file given as a text (no tracked path) is a hit" 1 "compare.en.md:1: private word private.competitor.1" xy sh "$tools/check-private.sh" --no-files --file "$X/content/compare.en.md"
t "allow_path: a text given with the allowed path (--file-as) passes" 0 "0 hits" xy sh "$tools/check-private.sh" --no-files --file-as content/compare.en.md "$X/content/compare.en.md"
t "allow_path: the same text given with another path is a hit" 1 "content/home.md:1: private word private.competitor.1" xy sh "$tools/check-private.sh" --no-files --file-as content/home.md "$X/content/compare.en.md"
t "allow_path: --file-as needs a path and a file" 2 "usage" xy sh "$tools/check-private.sh" --no-files --file-as content/home.md
t "allow_path: the name in a title or branch is a hit" 1 "name string #1: private word private.competitor.1" xy sh "$tools/check-private.sh" --no-files --name "feat/globex-compare"
git -C "$X" commit -q --allow-empty -m "docs: compare with Globex"
t "allow_path: the name in a commit message is a hit" 1 "private word private.competitor.1" xy sh "$tools/check-private.sh" --no-files --commits HEAD~1..HEAD
printf 'Initech is slower.\n' >>"$X/content/compare.en.md"
t "allow_path: a name not on the row is a hit in the allowed file" 1 "content/compare.en.md:2: private word private.competitor.2" xy sh "$tools/check-private.sh"
absent "allow_path: the allowed names on line 1 are still allowed" "compare.en.md:1:"
git -C "$X" checkout -q -- content/compare.en.md
printf 'reads Globex files\n' >"$X/content/compare.globex.md"
t "allow_path: an allowed file may carry an allowed name in its own file name" 0 "0 hits" xy sh "$tools/check-private.sh"
printf 'x\n' >"$X/src/globex.go"
t "allow_path: the same name in another file name is a hit" 1 "file name #" xy sh "$tools/check-private.sh"
case $(printf '%s\n' "$OUT" | grep -c '^file name #') in 1) ok=$((ok + 1)) ;; *) bad=$((bad + 1)); echo "FAIL: allow_path: only the other file name is a hit" ;; esac
rm -f "${X:?}/src/globex.go"
rm -f "${X:?}/content/compare.globex.md"
git -C "$X" remote set-url origin https://github.com/xy-org/other.git
t "allow_path: the row names another repository: a hit" 1 "content/compare.en.md:1: private word private.competitor.1" xy sh "$tools/check-private.sh"
git -C "$X" remote set-url origin https://github.com/XY-Org/xy-site
t "allow_path: the repository is matched without regard to case" 0 "0 hits" xy sh "$tools/check-private.sh"
cp "${T:?}/org-xy.md" "${T:?}/org-xy-good.md"
printf '| `private.word.2` | `globex[[:space:]]+merger` |\n' >>"$T/org-xy.md"
printf 'the Globex merger is secret\n' >>"$X/content/compare.en.md"
t "allow_path: a longer private word that holds an allowed name is a hit in the allowed file" 1 "content/compare.en.md:2: private word private.word.2" xy sh "$tools/check-private.sh"
absent "allow_path: the competitor word on that line is still allowed" "compare.en.md:2: private word private.competitor.1"
git -C "$X" checkout -q -- content/compare.en.md
for broad in '.*' '.+' '[a-z]+' 'a' 'x?'; do
  cp "${T:?}/org-xy-good.md" "${T:?}/org-xy.md"
  printf '| `private.allow_path.2` | `xy-org/xy-site:content/compare.*.md %s` |\n' "$broad" >>"$T/org-xy.md"
  t "allow_path: the name pattern $broad, which names more than one thing, stops the gate" 1 "matches more than one name" xy sh "$tools/check-private.sh" --no-files --file "$T/xy-body"
done
printf '| Key | Value |\n|---|---|\n| `private.competitor.1` | `\\bglobex\\b` |\n| `private.allow_path.1` | `content/compare.en.md` |\n' >"$T/org-xy.md"
t "allow_path: a row without repository and names stops the gate" 1 "private.allow_path.1 is not \"<owner/repo>" xy sh "$tools/check-private.sh"
t "allow_path: a bad row stops the gate also when no file is read" 1 "private.allow_path.1 is not" xy sh "$tools/check-private.sh" --no-files --name x

# ---- body_issues: every issue a text names, and with "closing" only those it closes
cat >"$F/issues.sh" <<'EOS'
set -eu
. "$1/lib.sh"
printf 'got='; body_issues "$2" demo/app ${3:+"$3"} | tr '\n' ','
EOS
printf 'Closes #1\nRefs #2\nfixes demo/app#3\nResolves https://github.com/demo/app/issues/4\nrefs https://github.com/other/thing/issues/5\n' >"$F/b-issues"
t "body_issues: without a form, Refs names an issue as well" 0 "got=demo/app#1,demo/app#2,demo/app#3,demo/app#4,other/thing#5," sh "$F/issues.sh" "$tools" "$F/b-issues"
t "body_issues: closing leaves out Refs" 0 "got=demo/app#1,demo/app#3,demo/app#4," sh "$F/issues.sh" "$tools" "$F/b-issues" closing

printf 'Part of #1\nCloses #2, part of #3\nRefs #4\npart of https://github.com/other/thing/issues/5.\nPart of the work.\n' >"$F/p-issues"
t "body_issues: Part of names an issue as well" 0 "got=demo/app#2,demo/app#4,demo/app#1,demo/app#3,other/thing#5," sh "$F/issues.sh" "$tools" "$F/p-issues"
t "body_issues: closing leaves out Part of" 0 "got=demo/app#2," sh "$F/issues.sh" "$tools" "$F/p-issues" closing
t "body_issues: part gives the Part of issues only" 0 "got=demo/app#1,demo/app#3,other/thing#5," sh "$F/issues.sh" "$tools" "$F/p-issues" part

# one form a line: every natural form of the part link, then every form of a closing word.
for x in 'Part of #7' 'Part of: #7' '- Part of #7' '**Part of** #7' '**Part of:** #7' '  part OF #7.' 'This is part of #7, not all.' 'Part of demo/app#7' 'Part of https://github.com/demo/app/issues/7' 'Part of [#7](https://example.com)' 'Part of GH-7' '_Part of_ #7' '<b>Part of #7</b>'; do
  printf '%s\n' "$x" >"$F/p-one"
  t "body_issues: part link: $x" 0 "got=demo/app#7," sh "$F/issues.sh" "$tools" "$F/p-one" part
done
printf 'A counterpart of #7, the part of the text, Part-of: #7.\n' >"$F/p-one"
t "body_issues: other words are no part link" 0 "got=" sh "$F/issues.sh" "$tools" "$F/p-one" part
absent "body_issues: other words name no issue" "#7"
cat >"$F/both.sh" <<'EOS'
set -eu
. "$1/lib.sh"
printf 'got=%s\n' "$(part_and_closed "$2" demo/app </dev/null)"
EOS
for x in 'close #7' 'Closes #7' 'CLOSED #7' 'fix #7' 'Fixes: #7' 'fixed #7' 'resolve #7' 'resolves #7' 'resolved #7' '**closes** #7' 'closes **#7**' '_closes #7_' '`closes` #7' 'closes:#7' 'closes : #7' 'closes [#7](https://example.com)' 'closes GH-7' "$(printf 'closes\t#7')" "$(printf 'closes\n#7')" "$(printf 'closes\r\n\r\n#7')" 'closes demo/app#7' 'closes Demo/App#7' 'closes https://github.com/demo/app/issues/7' 'closes http://github.com/demo/app/issues/7' 'closes <https://www.github.com/demo/app/issues/7>' 'auto-close #7' 'It also fixes #7 here.' '<b>Closes #7</b>' '<p>fixes #7</p>' '<sub>resolves #7</sub>' '<br>closes #7' '<b>closes</b> #7' 'closes<br/>#7' '<a href="https://example.com">closes</a> #7' 'a <b and this fixes #7 -> done' 'List<T x closes #7 y>z' 'closes <demo/app#7>' "$(printf 'a <b\ncloses #7\n>')"; do
  printf 'Part of #7\n%s\n' "$x" >"$F/p-both"
  t "part_and_closed: $x" 0 "got=demo/app#7" sh "$F/both.sh" "$tools" "$F/p-both"
done
# Three commit messages: a "<b" in one, the closing word in the next, ">" in a third.
printf 'Part of #7\n' >"$F/p-both"
cat >"$F/commits.sh" <<'EOS'
set -eu
. "$1/lib.sh"
printf 'got=%s\n' "$(printf 'docs: a <b\n.\ndocs: closes #7\n.\ndocs: c >\n.\n' | part_and_closed "$2" demo/app)"
EOS
t "part_and_closed: a stray < in one commit message hides nothing in the next" 0 "got=demo/app#7" sh "$F/commits.sh" "$tools" "$F/p-both"
printf 'a <b\nPart of #7\n>\n' >"$F/p-one"
t "body_issues: part link between stray brackets, once" 0 "got=demo/app#7," sh "$F/issues.sh" "$tools" "$F/p-one" part
for x in 'prefix #7' 'hotfix #7' 'closes #70' 'closes other/thing#7' 'closes the gap, see #7' 'Refs #7'; do
  printf 'Part of #7\n%s\n' "$x" >"$F/p-both"
  t "part_and_closed: not a closing of #7: $x" 0 "got=" sh "$F/both.sh" "$tools" "$F/p-both"
  absent "part_and_closed: nothing printed for: $x" "demo/app#7"
done

# ---- whose organization file: one that Git tracks came with the repository, so no tool takes its settings
H="$T/org home"; mkdir -p "$H"
me() { env KIT_ORG= XDG_CONFIG_HOME= HOME="$H" "$@"; }
printf 'nightjar\n' >"$F/p-night"
cp "$KIT_ORG" "${F:?}/app/ORGANIZATION.md"
printf '| `private.allow.1` | nightjar |\n| `products.app.visibility` | private |\n' >>ORGANIZATION.md
printf 'ORGANIZATION.md\n' >>.git/info/exclude
t "org file: your own ignored file at the top of your product repository is used" 0 "0 hits" me env PRIVATE_WORDS_TEXT=nightjar sh "$tools/check-private.sh" --no-files --file "$F/p-night"
git add -f ORGANIZATION.md
t "org file: a tracked one cannot switch the privacy gate off" 1 "Git tracks" me env PRIVATE_WORDS_TEXT=nightjar sh "$tools/check-private.sh" --no-files --file "$F/p-night"
t "org file: a tracked one is refused by a tool that writes" 1 "Git tracks" me sh "$tools/next-id.sh" --peek
t "org file: and where the product is looked up, said once" 1 "Git tracks" me env KIT_PRODUCT= sh "$tools/ship.sh" "docs: x" "$F/p-night"
absent "org file: no second message about a missing row" "no products."
cat >"$F/strict.sh" <<'EOS'
set -eu
. "$1/lib.sh"
if [ "$(visibility)" = public ]; then echo "the gate runs"; fi
EOS
t "org file: a refused one leaves the visibility public, so no tool skips the privacy gate" 0 "the gate runs" me sh "$F/strict.sh" "$tools"
mkdir -p deep; cd deep || exit 1
t "org file: from a subfolder too" 1 "Git tracks" me sh "$tools/next-id.sh" --peek
cd .. || exit 1; rmdir deep
t "org file: GIT_INDEX_FILE does not hide that it is tracked" 1 "Git tracks" me env GIT_INDEX_FILE="$T/no index" sh "$tools/next-id.sh" --peek
t "org file: a git that cannot answer is a refusal" 1 "cannot ask Git" me env GIT_LITERAL_PATHSPECS=1 sh "$tools/next-id.sh" --peek
t "org file: KIT_ORG names it: used" 0 "AB" me env KIT_ORG="$F/app/ORGANIZATION.md" sh "$tools/next-id.sh" --peek
blob=$(git rev-parse :ORGANIZATION.md); git rm -q --cached ORGANIZATION.md
t "org file: untracked again, used again" 0 "AB" me sh "$tools/next-id.sh" --peek
git update-index --add --cacheinfo "100644,$blob,organization.md"
t "org file: tracked in another letter case is refused" 1 "Git tracks" me sh "$tools/next-id.sh" --peek
git update-index --force-remove organization.md
# ordinary tracked files can give a subfolder the shape of a git folder of its own, with an empty index
mkdir -p tool/objects tool/refs tool/docs; : >tool/objects/k; : >tool/refs/k; : >tool/docs/k
printf 'ref: refs/heads/main\n' >tool/HEAD
printf '[core]\n\trepositoryformatversion = 0\n\tbare = false\n\tworktree = .\n' >tool/config
cp ORGANIZATION.md "${F:?}/app/tool/ORGANIZATION.md"; git add -f tool
for d in tool tool/docs; do
  cd "$F/app/$d" || exit 1
  t "org file: a subfolder shaped like a git folder does not hide that its file is tracked ($d)" 1 "p-night:1: private word" me env PRIVATE_WORDS_TEXT=nightjar sh "$tools/check-private.sh" --no-files --file "$F/p-night"
done
cd "$F/app" || exit 1
git rm -q -r -f --cached tool; rm -rf "${F:?}/app/tool"
rm -f ORGANIZATION.md
mkdir -p .config/2ndbrain; cp "$KIT_ORG" "${F:?}/app/.config/2ndbrain/ORGANIZATION.md"
t "org file: a relative XDG_CONFIG_HOME does not lead into the repository" 1 "no organization file at $H/.config/2ndbrain/ORGANIZATION.md" me env XDG_CONFIG_HOME=.config sh "$tools/next-id.sh" --peek
rm -rf "${F:?}/app/.config"
mkdir -p "$H/.config/2ndbrain"; cp "$KIT_ORG" "${H:?}/.config/2ndbrain/ORGANIZATION.md"
git init -q -b main "$H/.config/2ndbrain"; git -C "$H/.config/2ndbrain" add -A
cd "$H/.config/2ndbrain" || exit 1
t "org file: your own configuration folder may be a repository that tracks it" 0 "AB" me sh "$tools/next-id.sh" --peek
cd "$F/app" || exit 1
rm -f "${F:?}/p-night"
printf 'hello\n' >hello.txt; git add hello.txt; git commit -q -m "docs: about Secret Project Q"
t "check-private: a commit message is read" 1 "commit-" sh "$tools/check-private.sh" --no-files --commits HEAD~1..HEAD
printf 'a file with Secret Project Q in it\n' >tracked-word.txt; git add tracked-word.txt
t "check-private: the default run reads every tracked file" 1 "tracked-word.txt:1: private word private.word.1" sh "$tools/check-private.sh"
git rm -q -f --cached tracked-word.txt; rm -f tracked-word.txt

# ---------------------------------------------------------------- check-commits
fx commits
git checkout -q -b feat/x origin/main
echo a >a.txt; git add a.txt; git commit -q -m "scripts: add a"
t "check-commits: a good commit" 0 "1 commits pass" sh "$tools/check-commits.sh"
echo b >b.txt; git add b.txt; git -c user.name="Other Person" -c user.email=other@example.com commit -q --author="Other Person <other@example.com>" -m "scripts: add b"
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
t "check-commits: another author" 1 "author is Other Person" sh "$tools/check-commits.sh"
git reset -q --hard HEAD~1
echo c >c.txt; git add c.txt; git commit -q -m "Added c"
t "check-commits: a subject without an area" 1 "the subject does not match" sh "$tools/check-commits.sh"
git commit -q --amend -m "fixup! scripts: add a"
t "check-commits: a fixup commit" 1 "fixup, squash or WIP" sh "$tools/check-commits.sh"
git commit -q --amend -m "scripts: WIP on c"
t "check-commits: a WIP commit" 1 "fixup, squash or WIP" sh "$tools/check-commits.sh"
git commit -q --amend -m "scripts: a subject that is far too long to read in one line of a log, as it runs past seventy-two"
t "check-commits: a subject over 72 characters" 1 "longer than 72" sh "$tools/check-commits.sh"
git commit -q --amend -m "scripts: add c"
t "check-commits: an empty range" 1 "no commits in" sh "$tools/check-commits.sh" HEAD..HEAD
t "check-commits: two ranges are a usage error" 2 "usage:" sh "$tools/check-commits.sh" one two
# a pushed branch moves its base by merging the default branch in: git's own subject passes, known by the shape
git reset -q --hard origin/main; git commit -q --allow-empty -m "scripts: on the branch"
mainmove() { git -C "$F" clone -q "$STUB_BARE" "m$1" 2>/dev/null; (cd "$F/m$1" && git commit -q --allow-empty -m "docs: main $1" && git push -q origin main); rm -rf "${F:?}/m$1"; git fetch -q origin; }
mainmove 1; git merge -q --no-ff --no-edit origin/main
mainmove 2; git branch -q -f main origin/main; git merge -q --no-ff --no-edit main
t "check-commits: two merges of main with git's own subjects pass" 0 "commits pass" sh "$tools/check-commits.sh"
git log --format=%s origin/main..HEAD >"$F/subjects"
t "check-commits: the test merged with both default subjects" 0 "Merge remote-tracking branch 'origin/main'" cat "$F/subjects"
present "check-commits: and the local main one" "Merge branch 'main'"
git checkout -q -b feat/other origin/main; git commit -q --allow-empty -m "scripts: other work"
git checkout -q feat/x; git merge -q --no-ff --no-edit feat/other
t "check-commits: a merge of another branch keeps the subject rule" 1 "Merge branch 'feat/other'" sh "$tools/check-commits.sh"
git reset -q --hard HEAD~1; git commit -q --allow-empty -m "Merge branch 'main' into feat/x"
t "check-commits: a plain commit with a merge subject is refused" 1 "the subject does not match" sh "$tools/check-commits.sh"
fx commits-private private
git checkout -q -b feat/y origin/main
echo a >a.txt; git add a.txt; git commit -q -m "scripts: about Secret Project Q"
t "check-commits: private text passes in a private repository" 0 "1 commits pass" sh "$tools/check-commits.sh"

# ---------------------------------------------------------------- issue-for-row, start-branch
fx issue
t "issue-for-row: opens the issue and writes owner/repo#n into the row" 0 "issue demo/app#1" sh "$tools/issue-for-row.sh" AB01
t "issue-for-row: the title carries the row ID when IDs are public" 0 "AB01: First gap" cat "$STUB_DIR/issue/1/title"
t "issue-for-row: the row links the issue" 0 "demo/app#1" grep '^| AB01' "$F/notes/gaps.md"
t "issue-for-row: a linked row opens nothing again" 0 "already links" sh "$tools/issue-for-row.sh" AB01
t "issue-for-row: no second issue was made" 1 - test -d "$STUB_DIR/issue/2"
t "issue-for-row: a row that is not there" 1 "is not in" sh "$tools/issue-for-row.sh" AB77
t "issue-for-row: a dry run opens nothing" 0 "would open an issue" sh "$tools/issue-for-row.sh" AB02 --dry-run
t "issue-for-row: the dry run opened nothing" 1 - test -d "$STUB_DIR/issue/2"
t "issue-for-row: no ID is a usage error" 2 "usage:" sh "$tools/issue-for-row.sh"
fx issue-noid
printf '| `products.app.public_ids` | no |\n' >>"$KIT_ORG"
t "issue-for-row: private IDs are left out of a public title" 0 "issue demo/app#1" sh "$tools/issue-for-row.sh" AB01
t "issue-for-row: the public title is the gap alone" 0 "First gap" cat "$STUB_DIR/issue/1/title"
absent "issue-for-row: no ID in the public title" "AB01"
sed -i.bak 's/Second gap/Second gap for Secret Project Q/' "$F/notes/gaps.md"
t "issue-for-row: private text in a public issue is refused" 1 "private text" sh "$tools/issue-for-row.sh" AB02 --dry-run
t "issue-for-row: the refusal opened nothing" 1 - test -d "$STUB_DIR/issue/2"
fx branch
t "start-branch: makes the branch and the worktree from origin/main" 0 "branch feat/AB01-greet" sh "$tools/start-branch.sh" AB01 feat greet
t "start-branch: the worktree is there" 0 - test -d "$F/wt-AB01-greet"
t "start-branch: a kind it does not know" 1 "kind is feat" sh "$tools/start-branch.sh" AB01 wip greet
t "start-branch: a slug with capitals" 1 "lowercase words" sh "$tools/start-branch.sh" AB01 feat Greet
t "start-branch: a row that is not there" 1 "is not in" sh "$tools/start-branch.sh" AB77 feat greet
t "start-branch: a missing slug is a usage error" 2 "usage:" sh "$tools/start-branch.sh" AB01 feat
t "start-branch: the same branch twice fails" 1 "exists already" sh "$tools/start-branch.sh" AB01 feat greet
git worktree remove --force "$F/wt-AB01-greet"
t "start-branch: a branch that exists without its worktree is refused with its own message" 1 "the branch feat/AB01-greet exists already" sh "$tools/start-branch.sh" AB01 feat greet
fx branch-noid
printf '| `products.app.public_ids` | no |\n' >>"$KIT_ORG"
t "start-branch: private IDs stay out of branch and worktree names" 0 "branch feat/greet in" sh "$tools/start-branch.sh" AB01 feat greet
t "start-branch: a dry run adds nothing" 0 "dry-run:" sh "$tools/start-branch.sh" AB02 fix typo --dry-run
t "start-branch: the dry run made no worktree" 1 - test -d "$F/wt-typo"

# ---------------------------------------------------------------- ship, post-review
fx ship
printf 'Row: AB01\n' >"$F/text"
git checkout -q -b feat/s origin/main; echo s >s.txt; git add s.txt; git commit -q -m "scripts: add s"
t "ship: a text file that is not there" 1 "is empty" sh "$tools/ship.sh" "scripts: add s" "$F/none-text-here"
printf 'No row here.\n' >"$F/text0"
t "ship: a text that names no row and no issue" 1 "names no row and no issue" sh "$tools/ship.sh" "scripts: add s" "$F/text0"
printf 'Row: AB99\n' >"$F/text9"
t "ship: a row that is not in the list" 1 "names row AB99" sh "$tools/ship.sh" "scripts: add s" "$F/text9"
git commit -q --amend -m "Added s"
t "ship: a commit that fails the commit checks, with a good title" 1 "a commit fails the checks" sh "$tools/ship.sh" "scripts: add s" "$F/text"
git commit -q --amend -m "scripts: add s"
t "ship: a title without an area" 1 "title does not match" sh "$tools/ship.sh" "Add s" "$F/text"
echo dirty >dirty.txt
t "ship: uncommitted changes" 1 "uncommitted changes" sh "$tools/ship.sh" "scripts: add s" "$F/text"
rm -f dirty.txt
printf 'Row: AB01\nSecret Project Q\n' >"$F/textp"
t "ship: private text in a public pull request text" 1 "private text" sh "$tools/ship.sh" "scripts: add s" "$F/textp"
t "ship: a dry run says what it would do and pushes nothing" 0 "would push" sh "$tools/ship.sh" "scripts: add s" "$F/text" --dry-run
printf '| A-MV1 | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"; printf 'Row: A-MV1\n' >"$F/texth"
t "ship: a row ID with a hyphen is read from the Row: line" 0 "for: row A-MV1" sh "$tools/ship.sh" "scripts: add s" "$F/texth" --dry-run
printf 'Row: A-MV1 part\n' >"$F/texthp"
t "ship: a row ID with a hyphen may be part of a row" 0 "row A-MV1 (part)" sh "$tools/ship.sh" "scripts: add s" "$F/texthp" --dry-run
printf '| Q42 | g | P1 | S | o | - | none | Open |\n| Q42b | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
printf 'Row: Q42b\n' >"$F/textsx"
t "ship: a row ID with a lowercase letter after the number is read from the Row: line" 0 "for: row Q42b" sh "$tools/ship.sh" "scripts: add s" "$F/textsx" --dry-run
printf 'Row: Q42b part\n' >"$F/textsxp"
t "ship: a row ID with a lowercase letter may be part of a row" 0 "row Q42b (part)" sh "$tools/ship.sh" "scripts: add s" "$F/textsxp" --dry-run
printf 'Row: Q42a\n' >"$F/textsxu"
t "ship: a row ID with a lowercase letter that is not in the list is refused by name" 1 "names row Q42a" sh "$tools/ship.sh" "scripts: add s" "$F/textsxu" --dry-run
printf 'Row: Q42bb\nSee Q42b and PR12a in the notes.\n' >"$F/textsxn"
t "ship: two letters after the number are no row ID, and a word in the prose is not read" 1 "names no row ID" sh "$tools/ship.sh" "scripts: add s" "$F/textsxn" --dry-run
t "ship: the dry run pushed nothing" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/heads/feat/s
git checkout -q main
t "ship: refuses the default branch" 1 "work on a branch" sh "$tools/ship.sh" "scripts: add s" "$F/text"
git checkout -q feat/s
(cd "$F" && git clone -q "$STUB_BARE" other 2>/dev/null && cd other && git config user.name x && git config user.email x@example.com && echo o >o.txt && git add o.txt && git commit -q -m "docs: other" && git push -q origin main)
t "ship: a branch that does not hold origin/main" 1 "does not hold origin/main" sh "$tools/ship.sh" "scripts: add s" "$F/text"
git merge -q origin/main -m "scripts: merge main" 2>/dev/null || git merge -q origin/main --no-edit
: >"$STUB_DIR/lag"
t "ship: pushes and opens the pull request, also when GitHub is slow to list it" 0 "SHIPPED demo/app#1" sh "$tools/ship.sh" "scripts: add s" "$F/text"
rm "${STUB_DIR:?}/lag"
t "ship: the ship record went on the new pull request" 0 "kit-ship: head=" cat "$STUB_DIR/pr/1/comments"
t "ship: the same branch again does not open a second pull request" 0 "SHIPPED demo/app#1" sh "$tools/ship.sh" "scripts: add s" "$F/text"
t "ship: no force push, the remote branch equals the local head" 0 "$(sha .)" git --git-dir="$STUB_BARE" rev-parse refs/heads/feat/s
git commit -q --allow-empty -m "scripts: more"
git checkout -q --detach
t "ship: a detached head is refused" 1 "work on a branch" sh "$tools/ship.sh" "scripts: add s" "$F/text"
git checkout -q feat/s
printf 'Verdict: ready\n\nRead by someone who did not write it.\n' >"$F/rv"
printf 'No verdict line.\n' >"$F/rvbad"
printf 'Verdict: ready\nSecret Project Q is named.\n' >"$F/rvpriv"
t "post-review: a first line that is not a verdict" 1 "is not 'Verdict: ready'" sh "$tools/post-review.sh" 1 "$F/rvbad"
t "post-review: private text in a public review" 1 "private text" sh "$tools/post-review.sh" 1 "$F/rvpriv"
t "post-review: an empty file" 1 "no review text" sh "$tools/post-review.sh" 1 "$F/none-rv"
t "post-review: no pull request number is a usage error" 2 "usage:" sh "$tools/post-review.sh" 1
t "post-review: a dry run posts nothing" 0 "would post" sh "$tools/post-review.sh" 1 "$F/rv" --dry-run
t "post-review: nothing was posted by the dry run" 0 - test ! -s "$STUB_DIR/pr/1/reviews"
echo "0000000000000000000000000000000000000000" >"$STUB_DIR/review-commit"
t "post-review: a review recorded on another head is not accepted" 1 "not on the head" sh "$tools/post-review.sh" 1 "$F/rv"
rm -f "${STUB_DIR:?}/review-commit"
: >"$STUB_DIR/lag"
t "post-review: posts and reads the review back on the head, also when GitHub is slow to show it" 0 "REVIEWED demo/app#1 on head" sh "$tools/post-review.sh" 1 "$F/rv"
rm "${STUB_DIR:?}/lag"
t "post-review: it is a comment review" 0 - grep -q -e "pr review 1 -R demo/app --comment" "$STUB_DIR/calls"
t "post-review: never an approval" 1 - grep -q -e "--approve" "$STUB_DIR/calls"

# A branch whose remote copy has a commit the local one lacks: the push must be refused, never forced.
fx ship-ff
git checkout -q -b feat/f origin/main; echo f >f.txt; git add f.txt; git commit -q -m "scripts: add f"
printf 'Row: AB01\n' >"$F/text"
(cd "$F" && git clone -q "$STUB_BARE" other 2>/dev/null && cd other && git config user.name x && git config user.email x@example.com && git checkout -q -b feat/f origin/main && echo g >g.txt && git add g.txt && git commit -q -m "scripts: remote only" && git push -q origin feat/f)
remote_before=$(git --git-dir="$STUB_BARE" rev-parse refs/heads/feat/f)
t "ship: a remote branch that has moved is refused, not overwritten" 1 - sh "$tools/ship.sh" "scripts: add f" "$F/text"
t "ship: the remote branch is untouched after the refusal" 0 "$remote_before" git --git-dir="$STUB_BARE" rev-parse refs/heads/feat/f

# ---------------------------------------------------------------- merge-when-green
fx mwg
mkpr feat/m "scripts: add m" "Row: AB01"; M=$PR; MH=$H
t "merge-when-green: a short sha" 1 "full 40-character" sh "$tools/merge-when-green.sh" "$M" abc123
t "merge-when-green: no checks yet" 1 "no checks on" sh "$tools/merge-when-green.sh" "$M" "$MH"
echo "PENDING test" >"$STUB_DIR/checks/$MH"
t "merge-when-green: a check that never finishes" 1 "still running" sh "$tools/merge-when-green.sh" "$M" "$MH"
printf 'SUCCESS lint\nFAILURE test\n' >"$STUB_DIR/checks/$MH"
t "merge-when-green: one red check in two" 1 "not green" sh "$tools/merge-when-green.sh" "$M" "$MH"
for s in CANCELLED TIMED_OUT ACTION_REQUIRED STARTUP_FAILURE; do
  printf 'SUCCESS lint\n%s test\n' "$s" >"$STUB_DIR/checks/$MH"
  t "merge-when-green: a $s check is not green" 1 "not green" sh "$tools/merge-when-green.sh" "$M" "$MH"
done
echo "SKIPPED test" >"$STUB_DIR/checks/$MH"
t "merge-when-green: every check skipped is not a pass" 1 "fewer than" sh "$tools/merge-when-green.sh" "$M" "$MH"
printf 'SUCCESS test\n' >"$STUB_DIR/checks/$MH"
printf '| `products.app.min_checks` | 2 |\n' >>"$KIT_ORG"
t "merge-when-green: fewer passing checks than min_checks" 1 "1 passing checks, fewer than 2" sh "$tools/merge-when-green.sh" "$M" "$MH"
sed -i.bak '/min_checks/d' "$KIT_ORG"
echo true >"$STUB_DIR/pr/$M/draft"
t "merge-when-green: a draft" 1 "still a draft" sh "$tools/merge-when-green.sh" "$M" "$MH"
echo false >"$STUB_DIR/pr/$M/draft"
echo develop >"$STUB_DIR/pr/$M/base"
t "merge-when-green: a base that is not the default branch" 1 "the base is develop" sh "$tools/merge-when-green.sh" "$M" "$MH"
echo main >"$STUB_DIR/pr/$M/base"
t "merge-when-green: a head that is not the sha given" 1 "the head is" sh "$tools/merge-when-green.sh" "$M" "0000000000000000000000000000000000000000"
t "merge-when-green: a dry run merges nothing" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$M" "$MH" --dry-run
t "merge-when-green: the dry run left the pull request open" 0 "OPEN" cat "$STUB_DIR/pr/$M/state"
t "merge-when-green: no pull request number is a usage error" 2 "usage:" sh "$tools/merge-when-green.sh" "$M"
t "merge-when-green: merges when every check passed" 0 "MERGED " sh "$tools/merge-when-green.sh" "$M" "$MH"
t "merge-when-green: the merge call never used --admin" 1 - grep -q -e "--admin" "$STUB_DIR/calls"
t "merge-when-green: the merge call named the head it was checked at" 0 "--match-head-commit $MH" grep -- "--match-head-commit" "$STUB_DIR/calls"

# ---------------------------------------------------------------- land
fx land
fx land2
mkpr_raw feat/l2 "docs: add l2" "No row."; L=$PR; LH=$H; mark
t "land: a pull request opened by hand has no ship record and no review" 1 "no ship record" sh "$tools/land.sh" "$L" "$LH"
fx land3
git checkout -q -b feat/big origin/main; i=1; while [ $i -le 50 ]; do echo "line $i" >>big.txt; i=$((i + 1)); done
git add big.txt; git commit -q -m "docs: a big text"
printf 'Row: AB01\n\nNo independent read: just text.\n' >"$F/bigbody"
L=$(sh "$tools/ship.sh" "docs: a big text" "$F/bigbody" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p'); LH=$(sha .); H=$LH; git checkout -q main; mark
t "land: more changed lines than review_lines need a review, and the text line \"No independent read\" does not change that" 1 "more than 40" sh "$tools/land.sh" "$L" "$LH"
fx land4
mkpr feat/l4 "docs: add l4" "Row: AB01"; L=$PR; LH=$H; mark
t "land: a dry run reads and merges nothing" 0 "would squash-merge" sh "$tools/land.sh" "$L" "$LH" --dry-run
t "land: the dry run left the row open" 0 "Open (2026-12-01)" grep '^| AB01' "$F/notes/gaps.md"
t "land: lands, marks the row done with the pull request address" 0 "LANDED $L" sh "$tools/land.sh" "$L" "$LH"
t "land: the row is done and names the pull request" 0 "Done (2026-12-07): https://github.com/demo/app/pull/$L" grep '^| AB01' "$F/notes/gaps.md"
t "land: the merge commit is on origin/main" 0 - sh -c "git fetch -q origin && git merge-base --is-ancestor \$(git --git-dir=$STUB_BARE rev-parse main) origin/main"
fx land5
t "land: an issue the text closes is closed and its row done" 0 - sh "$tools/issue-for-row.sh" AB02
mkpr feat/l5 "docs: add l5" "Closes #1"; L=$PR; LH=$H; mark
t "land: lands a change that closes an issue" 0 "issue demo/app#1: closed by land" sh "$tools/land.sh" "$L" "$LH"
t "land: the row that links the issue is done" 0 "Done (2026-12-07)" grep '^| AB02' "$F/notes/gaps.md"
t "land: the issue is closed" 0 "CLOSED" cat "$STUB_DIR/issue/1/state"
fx land5r
t "land: a row with an issue, named with Refs" 0 - sh "$tools/issue-for-row.sh" AB02
mkpr feat/l5r "docs: add l5r" "Refs #1"; L=$PR; LH=$H; mark
t "land: lands a change whose text only refers to an issue" 0 "LANDED $L" sh "$tools/land.sh" "$L" "$LH"
t "land: an issue named with Refs stays open" 0 "OPEN" cat "$STUB_DIR/issue/1/state"
t "land: the row of an issue named with Refs stays open" 0 "Open (2026-12-01)" grep '^| AB02' "$F/notes/gaps.md"
fx land5c
t "land: a row with an issue, for a text in another letter case" 0 - sh "$tools/issue-for-row.sh" AB02
mkpr feat/l5c "docs: add l5c" "Closes Demo/App#1"; L=$PR; LH=$H; mark
t "land: ship takes an issue of this repository written in another letter case" 0 "issues=Demo/App#1" sh -c "cat $STUB_DIR/pr/$L/comments"
t "land: lands it and closes the issue" 0 "issue Demo/App#1: closed by land" sh "$tools/land.sh" "$L" "$LH"
t "land: the row that links the issue in another letter case is done" 0 "Done (2026-12-07)" grep '^| AB02' "$F/notes/gaps.md"
fx land6
mkpr feat/l6 "docs: add l6" "Row: AB01"; L=$PR; LH=$H; mark
t "land: a red check blocks the merge" 1 "NOT LANDED" sh -c "echo 'FAILURE test' >$STUB_DIR/checks/$LH; sh $tools/land.sh $L $LH"
echo "SUCCESS test" >"$STUB_DIR/checks/$LH"
echo "CI:completed:failure" >"$STUB_DIR/main-run"
t "land: a red main after the merge is reported and exits 1" 1 "RED" sh "$tools/land.sh" "$L" "$LH"
fx land7
mkpr feat/l7 "docs: add l7" "Row: AB01"; L=$PR; LH=$H; mark
echo "CI:in_progress:" >"$STUB_DIR/main-run"
t "land: a main run that never finishes is not called green" 1 "NO FINISHED RUN" sh "$tools/land.sh" "$L" "$LH" --wait-main
fx land8
mkpr feat/l8 "docs: add l8" "Row: AB01"; L=$PR; LH=$H; mark
t "land: --no-main-run skips the read of main" 0 "main: not read" sh "$tools/land.sh" "$L" "$LH" --no-main-run
t "land: no sha is a usage error" 2 "usage:" sh "$tools/land.sh" "$L"

# ---------------------------------------------------------------- land, sync-check and start-branch: merged worktrees
# mkwt <branch> <title> <body text>: a worktree beside the clone with a branch of one file, shipped from it with
# ship.sh; sets W (the worktree), Wn (its last two names, as the tools print a path that macOS may resolve through
# /private), PR and H. The clone stays on main.
mkwt() {
  slug=${1#*/}; W="$F/wt-$slug"; Wn="${F##*/}/wt-$slug"
  git worktree add -q -b "$1" "$W" origin/main
  (cd "$W" && echo "$1" >"file-$slug.txt" && git add "file-$slug.txt" && git commit -q -m "$2")
  printf '%s\n' "$3" >"$F/body-$slug"
  shipout=$(cd "$W" && sh "$tools/ship.sh" "$2" "$F/body-$slug" 2>&1)
  PR=$(printf '%s\n' "$shipout" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p'); H=$(sha "$W")
}
fx wtclean
mkwt feat/w1 "docs: add w1" "Row: AB01"; mark
git worktree add -q -b feat/other "$F/wt-other" origin/main
t "land: removes the clean worktree of the branch that landed" 0 "cleanup: removed the worktree " sh "$tools/land.sh" "$PR" "$H" --no-main-run
present "land: it names that worktree" "/$Wn"
present "land: and deletes its branch with -d" "cleanup: deleted the branch feat/w1"
t "land: the LANDED line stays the last line" 0 "LANDED $PR" sh -c "printf '%s\n' \"\$1\" | tail -1" sh "$OUT"
t "land: the worktree folder is gone" 1 - test -e "$W"
t "land: the local branch is gone" 1 - git show-ref -q --verify refs/heads/feat/w1
t "land: a worktree of another branch is not touched" 0 - test -d "$F/wt-other"
t "land: nor its branch" 0 - git show-ref -q --verify refs/heads/feat/other
t "land: the main checkout stays on main" 0 "main" git rev-parse --abbrev-ref HEAD
fx wtdirty
mkwt feat/w2 "docs: add w2" "Row: AB01"; mark; echo "draft" >"$W/notes.txt"
t "land: a worktree with changes is left, with the reason" 0 "/$Wn: it has changes (git status --porcelain is not empty)" sh "$tools/land.sh" "$PR" "$H" --no-main-run
absent "land: and its branch is not deleted" "deleted the branch"
t "land: the worktree with changes is still there" 0 "draft" cat "$W/notes.txt"
t "sync-check: lists a merged worktree with its branch and size" 0 "/$Wn (feat/w2, " sh "$tools/sync-check.sh"
present "sync-check: and the number and total" "Merged worktrees of demo/app: 1, "
present "sync-check: the size is in MB" " MB in all"
git worktree add -q -b feat/open "$F/wt-open" origin/main
t "sync-check: a worktree whose branch is not merged is not listed" 0 "Merged worktrees of demo/app: 1, " sh "$tools/sync-check.sh"
absent "sync-check: not that one" "wt-open"
t "sync-check: with --summary only the total line" 0 "Merged worktrees of demo/app: 1, " sh "$tools/sync-check.sh" --summary
absent "sync-check: no line for each worktree" "Merged worktree: "
: >"$STUB_DIR/merged-heads-fail"
t "sync-check: merged pull requests that cannot be read make the list unknown, the exit stays 0" 0 "Merged worktrees of demo/app: unknown (cannot read the merged pull requests)" sh "$tools/sync-check.sh"
rm "${STUB_DIR:?}/merged-heads-fail"
t "sync-check: run outside a checkout it does not read worktrees" 0 "Merged worktrees of demo/app: not read (this folder is no checkout of demo/app)" sh -c "cd '$T' && sh '$tools/sync-check.sh'"
fx wthidden
mkwt feat/w10 "docs: add w10" "Row: AB01"; mark; git -C "$W" config status.showUntrackedFiles no; echo "draft" >"$W/notes.txt"
t "land: an untracked file that status.showUntrackedFiles=no hides still leaves the worktree" 0 "/$Wn: it has changes (git status --porcelain is not empty)" sh "$tools/land.sh" "$PR" "$H" --no-main-run
t "land: that untracked file is still there" 0 "draft" cat "$W/notes.txt"
fx wtassume
mkwt feat/w11 "docs: add w11" "Row: AB01"; mark; git -C "$W" update-index --assume-unchanged file-w11.txt; echo "local edit" >>"$W/file-w11.txt"
t "land: an edit of an assume-unchanged file leaves the worktree" 0 "/$Wn: a file is marked assume-unchanged or skip-worktree" sh "$tools/land.sh" "$PR" "$H" --no-main-run
t "land: that edit is still there" 0 "local edit" cat "$W/file-w11.txt"
fx wtskip
mkwt feat/w12 "docs: add w12" "Row: AB01"; mark; git -C "$W" update-index --skip-worktree file-w12.txt; echo "local edit" >>"$W/file-w12.txt"
t "land: an edit of a skip-worktree file leaves the worktree" 0 "/$Wn: a file is marked assume-unchanged or skip-worktree" sh "$tools/land.sh" "$PR" "$H" --no-main-run
t "land: that skip-worktree edit is still there" 0 "local edit" cat "$W/file-w12.txt"
fx wtstash
mkwt feat/w3 "docs: add w3" "Row: AB01"; mark
(cd "$W" && echo "half" >>"file-w3.txt" && git stash push -q -m "half done")
t "land: a worktree whose branch has a stash entry is left, with the reason" 0 "/$Wn: a stash entry names feat/w3 (git stash list)" sh "$tools/land.sh" "$PR" "$H" --no-main-run
t "land: the worktree with a stash is still there" 0 - test -d "$W"
fx wtahead
mkwt feat/w4 "docs: add w4" "Row: AB01"; mark
(cd "$W" && echo "more" >more.txt && git add more.txt && git commit -q -m "docs: more")
t "land: a branch with a commit that did not land is left, with the reason" 0 "cleanup: left the branch feat/w4: it is at" sh "$tools/land.sh" "$PR" "$H" --no-main-run
present "land: it says it is not the head that landed" "not at the head that landed"
t "land: that worktree is still there" 0 - test -d "$W"
fx wtmain
git checkout -q -b feat/w5 origin/main; echo w5 >file-w5.txt; git add file-w5.txt; git commit -q -m "docs: add w5"
printf 'Row: AB01\n' >"$F/body-w5"; PR=$(sh "$tools/ship.sh" "docs: add w5" "$F/body-w5" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p'); H=$(sha .); mark
t "land: the main checkout that holds the branch is never touched" 0 "cleanup: left the branch feat/w5: the main checkout holds it" sh "$tools/land.sh" "$PR" "$H" --no-main-run
t "land: the main checkout stays on that branch" 0 "feat/w5" git rev-parse --abbrev-ref HEAD
t "sync-check: the main checkout is never listed, also on a merged branch" 0 "Merged worktrees of demo/app: none" sh "$tools/sync-check.sh"
fx wthere
mkwt feat/w6 "docs: add w6" "Row: AB01"; mark
t "land: the worktree land.sh runs in is left" 0 "/$Wn: land.sh runs in it" sh -c "cd '$W' && sh '$tools/land.sh' '$PR' '$H' --no-main-run"
t "land: that worktree is still there" 0 - test -d "$W"
fx wtlocked
mkwt feat/w8 "docs: add w8" "Row: AB01"; mark; git worktree lock "$W"
t "land: a worktree git refuses to remove (locked) is left, with git's reason" 0 "/$Wn: git worktree remove refused: " sh "$tools/land.sh" "$PR" "$H" --no-main-run
t "land: the locked worktree is still there" 0 - test -d "$W"
git worktree unlock "$W"
fx wtnoup
mkwt feat/w9 "docs: add w9" "Row: AB01"; mark; git -C "$W" branch -q --unset-upstream
t "land: a branch git branch -d calls not merged is left, with git's reason, after its worktree went" 0 "cleanup: left the branch feat/w9: git branch -d refused: " sh "$tools/land.sh" "$PR" "$H" --no-main-run
present "land: its worktree was removed" "cleanup: removed the worktree "
t "land: that branch is still there" 0 - git show-ref -q --verify refs/heads/feat/w9
fx wtnone
mkwt feat/w7 "docs: add w7" "Row: AB01"; mark; git worktree remove "$W"; git branch -q -D feat/w7
t "land: with no worktree and no local branch it says so" 0 "cleanup: no local branch feat/w7" sh "$tools/land.sh" "$PR" "$H" --no-main-run
fx wtfree
t "start-branch: warns below 15 GB free and goes on" 0 "warning: 1.0 GB free on the disk of " env KIT_FREE_KB=1048576 sh "$tools/start-branch.sh" AB01 feat lowdisk
present "start-branch: it names the folder and the limit" "/${F##*/}, less than 15 GB: remove merged worktrees (sync-check.sh lists them)"
t "start-branch: the worktree is made all the same" 0 - test -d "$F/wt-AB01-lowdisk"
t "start-branch: no warning at the limit" 0 "branch feat/AB01-atlimit" env KIT_FREE_KB=15728640 sh "$tools/start-branch.sh" AB01 feat atlimit
absent "start-branch: not at the limit" "warning:"
t "start-branch: a GB is 1048576 KB" 0 "warning: 14.6 GB free" env KIT_FREE_KB=15360000 sh "$tools/start-branch.sh" AB01 feat binarygb
printf '| `org.min_free_gb` | 40 |\n' >>"$KIT_ORG"
t "start-branch: the limit is set with org.min_free_gb" 0 "less than 40 GB" env KIT_FREE_KB=20971520 sh "$tools/start-branch.sh" AB01 feat setlimit
printf '| `org.min_free_gb` | 0 |\n' >>"$KIT_ORG"
t "start-branch: org.min_free_gb 0 never warns" 0 "branch feat/AB01-nolimit" env KIT_FREE_KB=1 sh "$tools/start-branch.sh" AB01 feat nolimit
absent "start-branch: no warning with 0" "warning:"
t "start-branch: org.min_free_gb 0 does not read the free space" 0 "branch feat/AB01-noread" env KIT_FREE_KB=x sh "$tools/start-branch.sh" AB01 feat noread
absent "start-branch: no warning with 0, also when the free space cannot be read" "warning:"
printf '| `org.min_free_gb` | lots |\n' >>"$KIT_ORG"
t "start-branch: a limit that is no whole number warns and 15 is used" 0 "org.min_free_gb is a whole number of GB, not lots: 15 is used" env KIT_FREE_KB=1048576 sh "$tools/start-branch.sh" AB01 feat badlimit
present "start-branch: and the free space is still checked against 15" "less than 15 GB"
printf '| `org.min_free_gb` | 15 |\n' >>"$KIT_ORG"
t "start-branch: a free space that cannot be read warns and goes on" 0 "/${F##*/} cannot be read (df -k)" env KIT_FREE_KB=x sh "$tools/start-branch.sh" AB01 feat nodf
t "start-branch: the real df is read" 0 "branch feat/AB01-realdf" sh "$tools/start-branch.sh" AB01 feat realdf
absent "start-branch: and read as a number" "cannot be read"

# ---------------------------------------------------------------- release
# The soak: passed runs of every kind on soak_days distinct dates of the window that ends today, on the commit to tag.
fx soak
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf '## v0.1.0\n\n- A thing.\n\nRollback: install v0.0.0 again.\n' >"$F/notes-ok"
t "release: no soak keys change nothing" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
absent "release: no soak line without soak keys" "soak:"
printf '| `products.app.soak_days` | 3 |\n| `products.app.soak_kinds` | blue red |\n| `products.app.soak_evidence` | soak.md |\n| `org.notes_dir` | %s |\n' "$F/notes" >>"$KIT_ORG"
S=$(git rev-parse origin/main); s7=$(printf '%s' "$S" | cut -c1-7); X=0123456789abcdef0123456789abcdef01234567
# soak <rows...>: the log, with its header; a row is "date kind commit verdict".
# shellcheck disable=SC2086  # words split on purpose
soak() { { printf '| Date | Kind | Commit | Run | Verdict |\n|---|---|---|---|---|\n'; for r in "$@"; do set -- $r; printf '| %s | %s | `%s` | https://ci.example/run/1 | %s |\n' "$1" "$2" "$3" "$4"; done; } >"$F/notes/soak.md"; }
full="2026-12-05 blue $S pass|2026-12-06 blue $s7 pass|2026-12-07 blue $S pass|2026-12-05 red $S pass|2026-12-06 red $S PASS|2026-12-07 red $s7 pass"
IFS='|'
# shellcheck disable=SC2086  # words split on purpose
set -- $full
unset IFS; soak "$@"
t "release: enough soak days of every kind pass" 0 "soak: 3 days of blue red passed on $S (2026-12-05 to 2026-12-07)" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
soak "2026-12-05 blue $S pass" "2026-12-06 blue $S pass" "2026-12-05 red $S pass" "2026-12-06 red $S pass" "2026-12-07 red $S pass"
t "release: one soak day short refuses" 1 "blue: 2 of 3 days (2026-12-05,2026-12-06). A run counts once" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
absent "release: the kind with enough days is not named" "red:"
soak "2026-12-05 blue $S pass" "2026-12-06 blue $S pass" "2026-12-06 blue $S pass" "2026-12-05 red $S pass" "2026-12-06 red $S pass" "2026-12-07 red $S pass"
t "release: two runs on one date are one day" 1 "blue: 2 of 3 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
soak "2026-12-05 blue $S pass" "2026-12-06 blue $S pass" "2026-12-07 blue $X pass" "2026-12-05 red $S pass" "2026-12-06 red $S pass" "2026-12-07 red $S pass"
t "release: a run on another commit does not count" 1 "blue: 2 of 3 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
soak "2026-12-05 blue $S pass" "2026-12-06 blue $S pass" "2026-12-07 blue $S pass"
t "release: a kind with no run refuses, named with 0" 1 "on $S in $F/notes/soak.md from 2026-12-05 to 2026-12-07: red: 0 of 3 days." sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
soak "2026-12-05 blue $S pass" "2026-12-06 blue $S pass" "2026-12-07 blue $S fail" "2026-12-05 red $S pass" "2026-12-06 red $S pass" "2026-12-07 red $S pass"
t "release: a failed run does not count" 1 "blue: 2 of 3 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
soak "2026-12-05 blue $S pass" "2026-12-06 blue $S pass" "2026-12-08 blue $S pass" "2026-12-05 red $S pass" "2026-12-06 red $S pass" "2026-12-07 red $S pass"
t "release: a run dated after today does not count" 1 "blue: 2 of 3 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
soak "2026-12-04 blue $S pass" "2026-12-05 blue $S pass" "2026-12-06 blue $S pass" "2026-12-05 red $S pass" "2026-12-06 red $S pass" "2026-12-07 red $S pass"
t "release: a run before the window does not count" 1 "blue: 2 of 3 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${F:?}/notes/soak.md"
t "release: a soak with no evidence log refuses" 1 "no soak evidence log at $F/notes/soak.md" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
printf '| `products.app.soak_days` | 0 |\n' >>"$KIT_ORG"
t "release: soak_days 0 is refused" 1 "soak_days is a whole number of days from 1 to 999, not 0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
fx rel
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"  # these tags come from commits pushed straight to main
printf '## v0.1.0\n\n- A thing.\n\nRollback: install v0.0.0 again.\n' >"$F/notes-ok"
printf '## v0.1.0\n\n- A thing.\n' >"$F/notes-norollback"
printf '## v0.1.0\n\nRollback: no.\n\nSecret Project Q\n' >"$F/notes-private"
: >"$F/notes-empty"
t "release: a version that is not vX.Y.Z" 1 "the version is vX.Y.Z" sh "$tools/release.sh" 0.1.0 "$F/notes-ok"
t "release: empty notes" 1 "is empty" sh "$tools/release.sh" v0.1.0 "$F/notes-empty"
t "release: notes without a Rollback line" 1 "no line 'Rollback:" sh "$tools/release.sh" v0.1.0 "$F/notes-norollback"
t "release: private text in public notes" 1 "private text" sh "$tools/release.sh" v0.1.0 "$F/notes-private"
t "release: no notes file is a usage error" 2 "usage:" sh "$tools/release.sh" v0.1.0
t "release: an asset that is not there" 1 "no asset" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" "$F/none-asset"
t "release: a major version needs the person's yes" 1 "major release" sh "$tools/release.sh" v1.0.0 "$F/notes-ok"
t "release: a standing KIT_MAJOR_YES=yes is not enough, it must name the version" 1 "KIT_MAJOR_YES=v1.0.0" env KIT_MAJOR_YES=yes sh "$tools/release.sh" v1.0.0 "$F/notes-ok"
t "release: the yes names the version, and the dry run shows it" 0 "would tag v1.0.0" env KIT_MAJOR_YES=v1.0.0 sh "$tools/release.sh" v1.0.0 "$F/notes-ok" --dry-run
rm -f "${STUB_DIR:?}/runs/"*
t "release: no CI run on main means no tag" 1 "no CI run on main" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
echo "CI:in_progress:" >"$STUB_DIR/runs/$(git rev-parse origin/main)"
t "release: a CI run still going means no tag" 1 "not all finished and green" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
echo "CI:completed:failure" >"$STUB_DIR/runs/$(git rev-parse origin/main)"
t "release: a red CI run means no tag" 1 "not all finished and green" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
printf 'CI:completed:success\nAudit:completed:failure\n' >"$STUB_DIR/runs/$(git rev-parse origin/main)"
t "release: one red run among green ones means no tag" 1 "not all finished and green" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
# A scheduled run and one started by hand on the head are said and left out; a run of any other event counts.
H0=$(git rev-parse origin/main)
printf 'CI:completed:success:1\nEvidence:completed:failure:2:schedule\nBy-hand:in_progress::3:workflow_dispatch\n' >"$STUB_DIR/runs/$H0"
t "release: a scheduled run that failed and a run by hand still going hold no tag" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
present "release: it says the runs it left out" "left out of CI on main at $H0, as a schedule or a person started them: Evidence (schedule, failure, run 2), By-hand (workflow_dispatch, in_progress, run 3)"
printf 'CI:completed:success:1\nChained:completed:failure:4:workflow_run\n' >"$STUB_DIR/runs/$H0"
t "release: a red run of another event, such as workflow_run, holds the tag" 1 "not all finished and green" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
printf 'CI:completed:failure:1\nEvidence:completed:success:2:schedule\n' >"$STUB_DIR/runs/$H0"
t "release: a green scheduled run does not pass a red run of a push" 1 "not all finished and green" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
printf 'Evidence:completed:success:2:schedule\n' >"$STUB_DIR/runs/$H0"
t "release: a head with only scheduled runs has no CI run" 1 "no CI run on main at $H0 but scheduled runs and runs started by hand: no tag" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
echo "CI:completed:success" >"$STUB_DIR/runs/$(git rev-parse origin/main)"
t "release: a dry run tags nothing" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
present "release: a head without a pre-tag check is said in one line" "no pre-tag check (scripts/pre-tag-check.sh) in $(git rev-parse origin/main): none run"
t "release: the dry run made no tag" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.1.0
# The pre-tag check of the repository: scripts/pre-tag-check.sh in the commit to tag, given the version.
mkdir -p scripts; printf 'grep -qx "NEWEST=$1" install.sh || { echo "install.sh does not name $1 as NEWEST"; exit 4; }\n' >scripts/pre-tag-check.sh
echo NEWEST=v0.0.9 >install.sh; git add scripts install.sh; git commit -q -m "chore: pre-tag check"; git push -q origin HEAD:main
echo "CI:completed:success" >"$STUB_DIR/runs/$(git rev-parse HEAD)"
t "release: a failing pre-tag check stops the dry run, with its output" 1 "install.sh does not name v0.1.0 as NEWEST" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
present "release: it names the check and its exit" "the pre-tag check scripts/pre-tag-check.sh refused v0.1.0 at $(git rev-parse HEAD) (exit 4)"
t "release: a failing pre-tag check stops the tag" 1 "install.sh does not name v0.1.0 as NEWEST" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
t "release: nothing was tagged after the refused check" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.1.0
t "release: the check's checkout is gone" 0 - sh -c "! git worktree list | grep -q pretag"
echo NEWEST=v0.1.0 >install.sh; git commit -q -am "chore: newest v0.1.0"; git push -q origin HEAD:main
echo "CI:completed:success" >"$STUB_DIR/runs/$(git rev-parse HEAD)"
echo NEWEST=v0.0.1 >install.sh
t "release: the check runs on the commit to tag, not on the files here" 0 "the pre-tag check scripts/pre-tag-check.sh passed for v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
git checkout -q install.sh
echo bin >"$F/app-linux"
: >"$STUB_DIR/lag"
t "release: tags, writes the entry with checksums, also when GitHub is slow to show the entry" 0 "RELEASED v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" "$F/app-linux"
rm "${STUB_DIR:?}/lag"
t "release: the tag is on the remote" 0 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.1.0
t "release: checksums.txt names the asset with its SHA-256" 0 "app-linux" cat "$STUB_DIR/release/v0.1.0/checksums.txt"
t "release: the title is the tag alone" 0 "--title v0.1.0" grep -- "release create" "$STUB_DIR/calls"
t "release: notes with no check passed without get no Not run line" 0 - cmp -s "$F/notes-ok" "$STUB_DIR/release/v0.1.0/notes"
t "release: the same tag again" 1 "exists already" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
t "release: a version below the newest tag" 1 "is not above the newest tag" sh "$tools/release.sh" v0.0.9 "$F/notes-ok"

# ---------------------------------------------------------------- release: the tagged commit is the right one
# GS: a folder whose git is git-stub.sh, put first on PATH for one call: a tag that slips to another commit, a push
# that times out after it took place or fails every time. newhead: one more commit on main, green on CI.
GS=$T/gitbin; mkdir -p "$GS"; printf '#!/bin/sh\nexec sh "%s/git-stub.sh" "$@"\n' "$here" >"$GS/git"; chmod 755 "$GS/git"
GIT_REAL=$(command -v git); export GIT_REAL
newhead() { git commit -q --allow-empty -m "docs: ${1:-more}"; git push -q origin HEAD:main; echo "CI:completed:success" >"$STUB_DIR/runs/$(git rev-parse HEAD)"; }
calls() { grep -c "^$1" "$STUB_DIR/calls" || true; }
fx reltag
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"  # these tags come from commits pushed straight to main
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
old=$(git rev-parse HEAD); newhead one
t "release: tags the head of main" 0 "RELEASED v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
t "release: a tag on the commit of the newest tag is refused: no tag goes backwards" 1 "is the commit of v0.1.0 or an older one" sh "$tools/release.sh" v0.1.1 "$F/notes-ok"
t "release: nothing was tagged" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.1.1
git --git-dir="$STUB_BARE" update-ref refs/heads/main "$old"
t "release: a main moved back to an older commit is not tagged" 1 "$old is the commit of v0.1.0 or an older one" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
git push -q origin HEAD:main
printf '| `products.app.branch` | trunk |\n' >>"$KIT_ORG"
t "release: a default branch origin does not have is refused with the reason" 1 "cannot read the commit of origin/trunk as a full 40-character sha" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
sed -i.bak '/products.app.branch/d' "$KIT_ORG"
# A fetch that does not bring main: the copy of main here is older than main on origin.
git config remote.origin.fetch '+refs/tags/*:refs/tags/*'
(cd "$F" && git clone -q "$STUB_BARE" moved 2>/dev/null && cd moved && git commit -q --allow-empty -m "docs: moved" && git push -q origin HEAD:main)
echo "CI:completed:success" >"$STUB_DIR/runs/$(git --git-dir="$STUB_BARE" rev-parse main)"
newer=$(git --git-dir="$STUB_BARE" rev-parse main)
t "release: a copy of main older than main on origin is not tagged" 1 "but main on origin is $newer: the fetch did not bring the newest main" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
git config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'; git pull -q origin main
git tag -a v0.2.0 -m "by hand" "$old"
t "release: a tag of that name here that origin does not have is refused" 1 "a tag v0.2.0 is in this checkout, but not on origin" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
git tag -d v0.2.0 >/dev/null
: >"$STUB_DIR/git-tag-elsewhere"
t "release: a tag that names another commit than the one read is deleted before the push" 1 "names $(git rev-parse HEAD~1), not $newer: it is deleted again and nothing was pushed" env PATH="$GS:$PATH" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
rm "${STUB_DIR:?}/git-tag-elsewhere"
t "release: the slipped tag is not on origin" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.2.0
t "release: the slipped tag is not here either" 1 - git rev-parse -q --verify refs/tags/v0.2.0
# Writes that fail: a push or an entry that took place before the time-out is not made again; one that fails every
# time is made three times, then the tool says how to finish by hand.
: >"$STUB_DIR/git-push-timeout"
t "release: a tag push that times out after it took place counts as pushed" 0 "RELEASED v0.2.0" env PATH="$GS:$PATH" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
t "release: the tag was pushed once" 0 "1" sh -c "grep -c 'refs/tags/v0.2.0' '$STUB_DIR/git-pushes'"
newhead two; : >"$STUB_DIR/git-push-fails"
t "release: a tag push that fails every time stops the tool with the way back" 1 "the tag v0.3.0 could not be pushed (three tries, each read back). Delete it here (git tag -d v0.3.0)" env PATH="$GS:$PATH" sh "$tools/release.sh" v0.3.0 "$F/notes-ok"
present "release: it ends with what origin shows" "tag v0.3.0 was NOT created on origin"
rm "${STUB_DIR:?}/git-push-fails"
t "release: the push was tried three times" 0 "3" sh -c "grep -c 'refs/tags/v0.3.0' '$STUB_DIR/git-pushes'"
git tag -d v0.3.0 >/dev/null
# A push that prints the rule of a ruleset: what origin shows decides, and the tool says it.
printf 'remote: Cannot create ref due to creations being restricted\n' >"$STUB_DIR/git-push-says"; : >"$STUB_DIR/git-push-fails"
t "release: a push that prints the ruleset line and fails says the tag was not created" 1 "tag v0.2.1 was NOT created on origin" env PATH="$GS:$PATH" sh "$tools/release.sh" v0.2.1 "$F/notes-ok"
rm "${STUB_DIR:?}/git-push-fails"; git tag -d v0.2.1 >/dev/null
t "release: a push that prints the ruleset line and passes says where the tag is on origin" 0 "tag v0.2.1 exists on origin at $(git rev-parse HEAD)" env PATH="$GS:$PATH" sh "$tools/release.sh" v0.2.1 "$F/notes-ok"
present "release: the line of the remote was there" "Cannot create ref due to creations being restricted"
t "release: the last line is what origin shows" 0 "tag v0.2.1 exists on origin at" sh -c "printf '%s\n' \"\$1\" | tail -1" sh "$OUT"
rm "${STUB_DIR:?}/git-push-says"
newhead three-b
mkdir -p "$STUB_DIR/write-timeout"; : >"$STUB_DIR/write-timeout/release-create"
t "release: an entry that times out after it was written counts as written" 0 "RELEASED v0.3.0" sh "$tools/release.sh" v0.3.0 "$F/notes-ok"
t "release: the entry was written once" 0 "1" calls "release create v0.3.0"
newhead three; mkdir -p "$STUB_DIR/write-fails"; : >"$STUB_DIR/write-fails/release-create"
t "release: an entry that fails every time names the command and --finish" 1 "gh release create v0.4.0 -R demo/app --title v0.4.0 --notes-file $F/notes-ok --verify-tag, then sh $tools/release.sh v0.4.0 --finish" sh "$tools/release.sh" v0.4.0 "$F/notes-ok"
rm "${STUB_DIR:?}/write-fails/release-create"
present "release: a failed entry ends with what origin shows" "tag v0.4.0 exists on origin at"
t "release: the entry was tried three times" 0 "3" calls "release create v0.4.0"
"$KIT_GH" release create v0.4.0 -R demo/app --title v0.4.0 --notes-file "$F/notes-ok" --verify-tag
t "release: --finish reads back the entry written by hand" 0 "RELEASED v0.4.0" sh "$tools/release.sh" v0.4.0 --finish
t "release: --finish of a tag origin does not have is refused" 1 "the tag v0.9.0 is not on origin" sh "$tools/release.sh" v0.9.0 --finish
t "release: --finish with an asset file is a usage error" 2 "usage:" sh "$tools/release.sh" v0.4.0 "$F/notes-ok" "$F/notes-ok" --finish


# ---------------------------------------------------------------- release: versions that do not follow the history
# A tag with a lower version on a later commit still holds an older commit: that commit is not tagged again.
fx relorder
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
git tag -a v0.3.1 -m v0.3.1; git push -q origin v0.3.1
newhead between; mid=$(git rev-parse HEAD)
newhead later; git tag -a v0.0.38 -m v0.0.38; git push -q origin v0.0.38
git --git-dir="$STUB_BARE" update-ref refs/heads/main "$mid"
t "release: a commit a tag of a lower version holds already is not tagged" 1 "$mid is the commit of v0.0.38 or an older one: no tag goes backwards" sh "$tools/release.sh" v0.4.0 "$F/notes-ok"
t "release: nothing was tagged there" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.4.0
# ---------------------------------------------------------------- release: an entry left half written
fx relpartial
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"; echo linux >"$F/app-linux"; echo mac >"$F/app-mac"
mkdir -p "$STUB_DIR/write-partial"; : >"$STUB_DIR/write-partial/release-create"
t "release: a create that left a draft without a file is not reported released" 1 "the release entry of v0.1.0 is not complete (draft: true, title: v0.1.0, missing: checksums.txt)" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" "$F/app-linux" "$F/app-mac"
absent "release: no RELEASED line" "RELEASED"
present "release: it names the commands that finish it" "gh release upload v0.1.0 -R demo/app "
present "release: the upload names the checksum file that was kept" "/checksums.txt --clobber"
present "release: and the publish" "gh release edit v0.1.0 -R demo/app --title v0.1.0 --draft=false; then sh $tools/release.sh v0.1.0 --finish"
t "release: the last line is what origin shows" 0 "tag v0.1.0 exists on origin at" sh -c "printf '%s\n' \"\$1\" | tail -1" sh "$OUT"
t "release: the create was not made again" 0 "1" calls "release create v0.1.0"

# ---------------------------------------------------------------- release: rows of tags whose versions do not follow the history
fx relorderrows
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf '| AB03 | Third gap | P1 | S | o | - | none | Open (2026-12-01) |\n| AB04 | Fourth gap | P1 | S | o | - | none | Open (2026-12-01) |\n' >>"$F/notes/gaps.md"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
tagmain() { git fetch -q origin; git tag -a "$1" -m "$1" origin/main; git push -q origin "$1"; }
mkpr feat/oa "docs: add oa" "Row: AB01"; mark; sh "$tools/land.sh" "$PR" "$H" --no-main-run >/dev/null 2>&1; tagmain v0.1.0
mkpr feat/ob "docs: add ob" "Row: AB02"; mark; sh "$tools/land.sh" "$PR" "$H" --no-main-run >/dev/null 2>&1; tagmain v0.3.1
mkpr feat/oc "docs: add oc" "Row: AB03"; mark; sh "$tools/land.sh" "$PR" "$H" --no-main-run >/dev/null 2>&1; tagmain v0.0.13
mkpr feat/od "docs: add od" "Row: AB04"; mark; sh "$tools/land.sh" "$PR" "$H" --no-main-run >/dev/null 2>&1
t "release: a release after tags whose versions went back" 0 "RELEASED v0.4.0" sh "$tools/release.sh" v0.4.0 "$F/notes-ok"
present "release: the row of the first tag gets that tag, not the lowest version" "row AB01: released in v0.1.0"
present "release: the row of the second tag gets that tag" "row AB02: released in v0.3.1"
present "release: the row of the later, lower version gets it" "row AB03: released in v0.0.13"
present "release: the new work gets the new tag" "row AB04: released in v0.4.0"

# ---------------------------------------------------------------- release: notes from a changelog
fx relcl
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
mkdir -p "$F/cl"
printf '# Changelog\n\n## Unreleased\n\n## v0.2.0 - 2026-12-20\n\n- Two.\n\n## v0.1.0 - 2026-12-01\n\n- One.\n\nRollback: install v0.0.0.\n' >"$F/cl/CHANGELOG.md"
t "release: a changelog whose part of the version has no Rollback line is refused, though an older part has one" 1 "no line 'Rollback:" sh "$tools/release.sh" v0.2.0 "$F/cl/CHANGELOG.md" --dry-run
t "release: a changelog with no heading for the version is refused" 1 "has no heading for v0.3.0" sh "$tools/release.sh" v0.3.0 "$F/cl/CHANGELOG.md" --dry-run
printf '# Changelog\n\n## [0.2.0] - 2026-12-20\n\n### Fixed\n\n- Two.\n\nRollback: install v0.1.0.\n\n## [0.1.0] - 2026-12-01\n\n- One.\n' >"$F/cl/CHANGELOG.md"
t "release: the part of the version is the notes" 0 "RELEASED v0.2.0" sh "$tools/release.sh" v0.2.0 "$F/cl/CHANGELOG.md"
t "release: the notes written hold the part of the version, its lower headings too" 0 "### Fixed" cat "$STUB_DIR/release/v0.2.0/notes"
t "release: the notes written stop at the next version" 1 - grep -q "One" "$STUB_DIR/release/v0.2.0/notes"

# ---------------------------------------------------------------- release: the workflow writes the entry
# tagrun <file> <status> <conclusion> <run id>: the workflow run of a tag as `run list` answers it, written to
# tagruns/<tag> (now) or tagruns-next/<tag> (once the run ended).
tagrun() {
  mkdir -p "${1%/*}"
  jq -nc --arg s "$2" --arg c "$3" --argjson i "$4" '[{databaseId: $i, name: "Release", status: $s, conclusion: $c, url: ("https://github.com/demo/app/actions/runs/" + ($i | tostring))}]' >"$1"
}
# pending <tag> <title> <draft> <notes> <reads> [asset]: the release a workflow will have written after <reads> reads,
# by a run of the tag that ended green.
pending() {
  d="$STUB_DIR/release-pending/$1"; mkdir -p "$d"; printf '%s\n' "$2" >"$d/title"; echo "$3" >"$d/draft"; printf '%b\n' "$4" >"$d/notes"
  [ -z "${6:-}" ] || echo bin >"$d/$6"; echo "$5" >"$STUB_DIR/release-pending-reads"
  tagrun "$STUB_DIR/tagruns/$1" completed success 500
}
# wfdraft <folder> <tag> <draft> <notes>: a release of the workflow with one asset, in release/ or release-next/.
wfdraft() { d="$STUB_DIR/$1/$2"; mkdir -p "$d"; echo "$2" >"$d/title"; echo "$3" >"$d/draft"; printf '%b\n' "$4" >"$d/notes"; echo bin >"$d/app-linux"; }
fx relwf
printf '| `products.app.require_walk` | no |\n| `products.app.release_entry` | workflow |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"; echo bin >"$F/app-linux"
t "release: with release_entry workflow asset files are refused" 1 "the workflow attaches the assets, so name no asset files" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" "$F/app-linux"
t "release: the dry run says it waits for the workflow" 0 "wait for the release entry the workflow writes" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
pending v0.1.0 v0.1.0 false 'Notes.\n\nRollback: install v0.0.0.' 1 app-linux
t "release: waits for the release of the workflow and reads it back" 0 "release entry of the workflow read back" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
present "release: and marks the rows" "RELEASED v0.1.0"
t "release: with release_entry workflow the tool writes no entry" 0 "0" calls "release create"
newhead two; pending v0.2.0 v0.2.0 false 'Notes.\n\nRollback: install v0.1.0.' 9 app-linux
t "release: a release not published in time says the tag is pushed and how to finish" 3 "tag pushed, release not published yet: no release of v0.2.0 after 3 reads. When it is published, finish with: sh $tools/release.sh v0.2.0 --finish" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
t "release: the tag is on origin" 0 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.2.0
echo 0 >"$STUB_DIR/release-pending-reads"
t "release: --finish reads it back once it is published" 0 "RELEASED v0.2.0" sh "$tools/release.sh" v0.2.0 --finish
# A workflow that leaves a draft with the assets: release.sh writes the notes and the title into it and publishes it.
newhead three; pending v0.3.0 "Draft of the workflow" true '' 0 app-linux; echo sums >"$STUB_DIR/release-pending/v0.3.0/checksums.txt"
t "release: a draft of the workflow gets the notes and is published" 0 "RELEASED v0.3.0" sh "$tools/release.sh" v0.3.0 "$F/notes-ok"
present "release: it names the assets of the draft and the checksum file" "with 2 assets: app-linux, checksums.txt (checksums: checksums.txt)"
t "release: the draft is published" 0 "false" cat "$STUB_DIR/release/v0.3.0/draft"
t "release: its notes are the notes given" 0 "Rollback: install the version before." cat "$STUB_DIR/release/v0.3.0/notes"
t "release: its title is the tag" 0 "v0.3.0" cat "$STUB_DIR/release/v0.3.0/title"
t "release: it created no release" 0 "0" calls "release create"
newhead four; pending v0.4.0 v0.4.0 true '' 0
t "release: a draft with no assets is not published" 1 "the draft release of v0.4.0 has no assets: the workflow attaches them. No release was published" sh "$tools/release.sh" v0.4.0 "$F/notes-ok"
t "release: the last line of that stop is what origin shows" 0 "tag v0.4.0 exists on origin at" sh -c "printf '%s\n' \"\$1\" | tail -1" sh "$OUT"
t "release: it stays a draft" 0 "true" cat "$STUB_DIR/release/v0.4.0/draft"
t "release: --finish waits for a draft someone else publishes" 3 "the release of v0.4.0 is still a draft after 3 reads" sh "$tools/release.sh" v0.4.0 --finish
present "release: it names the command that publishes the draft with the notes" "published with your notes by: sh $tools/release.sh v0.4.0 <notes file> --finish"
present "release: a stop after the push ends with what origin shows" "tag v0.4.0 exists on origin at"
echo app >"$STUB_DIR/release/v0.4.0/app-linux"
t "release: --finish with the notes publishes a draft that came late" 0 "RELEASED v0.4.0" sh "$tools/release.sh" v0.4.0 "$F/notes-ok" --finish
t "release: that draft is published" 0 "false" cat "$STUB_DIR/release/v0.4.0/draft"
newhead five; pending v0.5.0 v0.5.0 true '' 0 app-linux; mkdir -p "$STUB_DIR/write-fails"; : >"$STUB_DIR/write-fails/release-edit"
t "release: a draft that cannot be published names the command" 1 "or by hand: gh release edit v0.5.0 -R demo/app --title v0.5.0 --notes-file $F/notes-ok --draft=false" sh "$tools/release.sh" v0.5.0 "$F/notes-ok"
rm "${STUB_DIR:?}/write-fails/release-edit"
rm -r "${STUB_DIR:?}/release/v0.3.0"; pending v0.3.0 "Release 0.3.0" false 'Notes.\n\nRollback: install v0.2.0.' 0 app-linux
t "release: a release whose title is not the tag alone is refused" 1 "is titled \"Release 0.3.0\", not the tag alone" sh "$tools/release.sh" v0.3.0 --finish
rm -r "${STUB_DIR:?}/release/v0.3.0"; pending v0.3.0 v0.3.0 false 'Notes.\n\nRollback: install v0.2.0.' 0
t "release: a release of the workflow with no assets is refused" 1 "the release of v0.3.0 has no assets" sh "$tools/release.sh" v0.3.0 --finish
rm -r "${STUB_DIR:?}/release/v0.3.0"; pending v0.3.0 v0.3.0 false 'Notes only.' 0 app-linux
t "release: a release of the workflow without a Rollback line is refused" 1 "the notes of the release of v0.3.0 have no line 'Rollback:" sh "$tools/release.sh" v0.3.0 --finish
present "release: that stop names the command that puts the notes on" "Put the reviewed notes on it with: sh $tools/release.sh v0.3.0 <notes file> --finish"
printf 'Notes.\n\nNo way back.\n' >"$F/notes-bad"
t "release: --finish with notes that lack the Rollback line is refused" 1 "the notes have no line 'Rollback:" sh "$tools/release.sh" v0.3.0 "$F/notes-bad" --finish
t "release: and the published notes are not touched" 0 "0" calls "release edit v0.3.0 -R demo/app --notes-file"
t "release: --finish with the notes puts them on a published release that lacks the Rollback line" 0 "the release of v0.3.0 was published with notes that have no line 'Rollback:': the reviewed notes ($F/notes-ok) were put on it and read back" sh "$tools/release.sh" v0.3.0 "$F/notes-ok" --finish
present "release: and finishes" "RELEASED v0.3.0"
t "release: its notes are now the reviewed notes" 0 "Rollback: install the version before." cat "$STUB_DIR/release/v0.3.0/notes"
t "release: it stays published" 0 "false" cat "$STUB_DIR/release/v0.3.0/draft"
# The release workflow run of the tag decides when the release is looked at: a run still going leaves its draft alone,
# a run that failed stops the tool, and a draft the run published itself is read back, not published again.
newhead six; wfdraft release v0.6.0 true ''; tagrun "$STUB_DIR/tagruns/v0.6.0" in_progress "" 601
t "release: a run of the tag still going leaves its draft alone" 3 "tag pushed, release not published yet: the workflow run 601 of v0.6.0 is in_progress (https://github.com/demo/app/actions/runs/601) after 3 reads" sh "$tools/release.sh" v0.6.0 "$F/notes-ok"
present "release: it names the command that finishes it" "published with your notes by: sh $tools/release.sh v0.6.0 <notes file> --finish"
t "release: the draft of a run still going stays a draft" 0 "true" cat "$STUB_DIR/release/v0.6.0/draft"
t "release: the draft of a run still going is not edited" 0 "0" calls "release edit v0.6.0"
t "release: --finish waits for the run too" 3 "the workflow run 601 of v0.6.0 is in_progress (https://github.com/demo/app/actions/runs/601) after 3 reads" sh "$tools/release.sh" v0.6.0 "$F/notes-ok" --finish
t "release: still not edited" 0 "0" calls "release edit v0.6.0"
newhead seven; wfdraft release v0.7.0 true ''; tagrun "$STUB_DIR/tagruns/v0.7.0" completed failure 701
t "release: a run of the tag that failed stops the tool with its link" 1 'the workflow run "Release" of v0.7.0 ended failure: https://github.com/demo/app/actions/runs/701' sh "$tools/release.sh" v0.7.0 "$F/notes-ok"
t "release: the last line of that stop is what origin shows" 0 "tag v0.7.0 exists on origin at" sh -c "printf '%s\n' \"\$1\" | tail -1" sh "$OUT"
t "release: the draft of a failed run stays a draft" 0 "true" cat "$STUB_DIR/release/v0.7.0/draft"
t "release: the draft of a failed run is not edited" 0 "0" calls "release edit v0.7.0"
newhead eight; wfdraft release v0.8.0 true ''; tagrun "$STUB_DIR/tagruns/v0.8.0" in_progress "" 801; mkdir -p "$STUB_DIR/tagruns-reads"; echo 1 >"$STUB_DIR/tagruns-reads/v0.8.0"
tagrun "$STUB_DIR/tagruns-next/v0.8.0" completed success 801; wfdraft release-next v0.8.0 false 'Notes of the workflow.\n\nRollback: install v0.7.0.'
t "release: a draft the run publishes itself after a while is read back" 0 "release entry of the workflow read back" sh "$tools/release.sh" v0.8.0 "$F/notes-ok"
present "release: and the rows are marked" "RELEASED v0.8.0"
t "release: the draft the run published is not edited" 0 "0" calls "release edit v0.8.0"
t "release: its notes are those of the workflow" 0 "Notes of the workflow." cat "$STUB_DIR/release/v0.8.0/notes"
newhead nine; wfdraft release v0.9.0 true ''; tagrun "$STUB_DIR/tagruns/v0.9.0" completed success 901
t "release: a draft that stays after a green run is finished with the notes" 0 "notes written into the draft release of v0.9.0, and published" sh "$tools/release.sh" v0.9.0 "$F/notes-ok"
t "release: that draft is published with the notes" 0 "Rollback: install the version before." cat "$STUB_DIR/release/v0.9.0/notes"
newhead ten
t "release: no run of the tag in time says so" 3 "tag pushed, release not published yet: no workflow run of the tag v0.10.0 after 3 reads" sh "$tools/release.sh" v0.10.0 "$F/notes-ok"
printf '| `products.app.release_entry` | both |\n' >>"$KIT_ORG"
t "release: release_entry other than tool or workflow stops the tool" 1 "products.app.release_entry is tool or workflow, not both" sh "$tools/release.sh" v0.6.0 "$F/notes-ok" --dry-run

# ---------------------------------------------------------------- release: prereleases
# vX.Y.Z-rc.N and vX.Y.Z-beta.N: every check of a release, above every tag of the same X.Y.Z and below vX.Y.Z, created
# as a prerelease that is not Latest, and no row marked.
fx relpre
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"; printf 'Rollback: no.\n\nSecret Project Q\n' >"$F/notes-private"
mkpr feat/pa "docs: add pa" "Row: AB01"; A=$PR; mark; sh "$tools/land.sh" "$A" "$H" --no-main-run >/dev/null 2>&1
t "release: a prerelease that is not rc or beta is refused" 1 "the version is vX.Y.Z, or vX.Y.Z-rc.N or vX.Y.Z-beta.N for a prerelease, not v0.1.0-alpha.1" sh "$tools/release.sh" v0.1.0-alpha.1 "$F/notes-ok"
t "release: a prerelease number with a leading zero is refused" 1 "the version is vX.Y.Z, or vX.Y.Z-rc.N or vX.Y.Z-beta.N for a prerelease, not v0.1.0-rc.01" sh "$tools/release.sh" v0.1.0-rc.01 "$F/notes-ok"
t "release: an rc is tagged and created as a prerelease" 0 "RELEASED v0.1.0-rc.1, a prerelease: no row is marked" sh "$tools/release.sh" v0.1.0-rc.1 "$F/notes-ok"
absent "release: a prerelease marks no row" "row AB01"
t "release: the tag of the prerelease is on origin" 0 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.1.0-rc.1
t "release: it is created with --prerelease" 0 "--prerelease" grep -- "release create v0.1.0-rc.1" "$STUB_DIR/calls"
t "release: it is a prerelease" 0 "true" cat "$STUB_DIR/release/v0.1.0-rc.1/prerelease"
t "release: it is not Latest" 1 - test -e "$STUB_DIR/latest"
t "release: the row stays done" 1 - grep -q '^| AB01 .*Released' "$F/notes/gaps.md"
t "release: the same prerelease again" 1 "the tag v0.1.0-rc.1 exists already" sh "$tools/release.sh" v0.1.0-rc.1 "$F/notes-ok"
t "release: a beta after an rc of the same version is refused" 1 "v0.1.0-beta.1 is not above the newest tag v0.1.0-rc.1" sh "$tools/release.sh" v0.1.0-beta.1 "$F/notes-ok"
t "release: a second rc on the commit of the first is refused" 1 "is the commit of v0.1.0-rc.1 or an older one" sh "$tools/release.sh" v0.1.0-rc.2 "$F/notes-ok"
t "release: the release may tag the commit of its rc, and marks the row" 0 "row AB01: released in v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
t "release: the release is Latest" 0 "v0.1.0" cat "$STUB_DIR/latest"
t "release: no prerelease after its release" 1 "v0.1.0-rc.3 is a prerelease of v0.1.0, which is released already: no prerelease after its release" sh "$tools/release.sh" v0.1.0-rc.3 "$F/notes-ok"
t "release: a prerelease below the newest release is refused" 1 "v0.0.9-rc.1 is not above the newest tag v0.1.0" sh "$tools/release.sh" v0.0.9-rc.1 "$F/notes-ok"
printf '| AB03 | g | P1 | S | o | - | none | Done (2026-12-02): https://github.com/demo/app/pull/%s. |\n' "$A" >>"$F/notes/gaps.md"
mkpr feat/pb "docs: add pb" "Row: AB02"; B=$PR; mark; sh "$tools/land.sh" "$B" "$H" --no-main-run >/dev/null 2>&1
t "release: a beta of the next version" 0 "RELEASED v0.2.0-beta.1, a prerelease: no row is marked" sh "$tools/release.sh" v0.2.0-beta.1 "$F/notes-ok"
absent "release: no row of its own pull request" "row AB02"
absent "release: and no row of an earlier release either" "row AB03"
t "release: the Latest release stays" 0 "v0.1.0" cat "$STUB_DIR/latest"
git fetch -q origin; git reset -q --hard origin/main
newhead pre-rc
t "release: an rc after a beta" 0 "RELEASED v0.2.0-rc.1, a prerelease" sh "$tools/release.sh" v0.2.0-rc.1 "$F/notes-ok"
newhead pre-rel
t "release: the release after its prereleases marks the rows" 0 "row AB02: released in v0.2.0" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
present "release: also the row of the earlier release" "row AB03: released in v0.1.0"
newhead pre-major
t "release: a prerelease of a major needs the person's yes" 1 "KIT_MAJOR_YES=v1.0.0-rc.1" sh "$tools/release.sh" v1.0.0-rc.1 "$F/notes-ok"
t "release: the yes for the release is not the yes for its prerelease" 1 "major release" env KIT_MAJOR_YES=v1.0.0 sh "$tools/release.sh" v1.0.0-rc.1 "$F/notes-ok" --dry-run
t "release: the yes that names the prerelease" 0 "would tag v1.0.0-rc.1 at $(git rev-parse HEAD) and write its release entry, a prerelease, with no assets" env KIT_MAJOR_YES=v1.0.0-rc.1 sh "$tools/release.sh" v1.0.0-rc.1 "$F/notes-ok" --dry-run
echo "CI:completed:failure" >"$STUB_DIR/runs/$(git rev-parse HEAD)"
t "release: a prerelease on a red CI run is refused" 1 "not all finished and green" sh "$tools/release.sh" v0.3.0-rc.1 "$F/notes-ok"
echo "CI:completed:success" >"$STUB_DIR/runs/$(git rev-parse HEAD)"
t "release: private text in the notes of a prerelease is refused" 1 "private text" sh "$tools/release.sh" v0.3.0-rc.1 "$F/notes-private"
sed -i.bak '/products.app.require_walk/d' "$KIT_ORG"
t "release: a prerelease needs the walk too" 1 "is no squash merge of a pull request" sh "$tools/release.sh" v0.3.0-rc.1 "$F/notes-ok"
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
t "release: nothing was tagged by the refusals" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/tags/v0.3.0-rc.1
# Releases written by hand, read back by --finish: a prerelease must be marked so and not be Latest, a release not so.
git tag -a v0.3.0-rc.1 -m v0.3.0-rc.1; git push -q origin v0.3.0-rc.1
"$KIT_GH" release create v0.3.0-rc.1 -R demo/app --title v0.3.0-rc.1 --notes-file "$F/notes-ok" --verify-tag
t "release: a prerelease written as a release is refused" 1 "the release of v0.3.0-rc.1 is not marked prerelease: mark it (gh release edit v0.3.0-rc.1 -R demo/app --prerelease)" sh "$tools/release.sh" v0.3.0-rc.1 --finish
echo true >"$STUB_DIR/release/v0.3.0-rc.1/prerelease"
t "release: a prerelease that is Latest is refused" 1 "the release of v0.3.0-rc.1 is marked Latest: a prerelease is never Latest" sh "$tools/release.sh" v0.3.0-rc.1 --finish
echo v0.2.0 >"$STUB_DIR/latest"
t "release: a prerelease marked so and not Latest is read back" 0 "RELEASED v0.3.0-rc.1, a prerelease" sh "$tools/release.sh" v0.3.0-rc.1 --finish
git tag -a v0.3.0 -m v0.3.0; git push -q origin v0.3.0
"$KIT_GH" release create v0.3.0 -R demo/app --title v0.3.0 --notes-file "$F/notes-ok" --verify-tag --prerelease
t "release: a release marked prerelease is refused" 1 "the release of v0.3.0 is marked prerelease, but v0.3.0 is a release" sh "$tools/release.sh" v0.3.0 --finish
# With the workflow: a draft is published only when the workflow marked it as its tag says, and read back so.
fx relprewf
printf '| `products.app.require_walk` | no |\n| `products.app.release_entry` | workflow |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
newhead wf-rc1; wfdraft release v0.1.0-rc.1 true ''; echo true >"$STUB_DIR/release/v0.1.0-rc.1/prerelease"; tagrun "$STUB_DIR/tagruns/v0.1.0-rc.1" completed success 1001
t "release: a prerelease draft of the workflow is published with the notes" 0 "RELEASED v0.1.0-rc.1, a prerelease: no row is marked" sh "$tools/release.sh" v0.1.0-rc.1 "$F/notes-ok"
t "release: that draft is published" 0 "false" cat "$STUB_DIR/release/v0.1.0-rc.1/draft"
t "release: and is not Latest" 1 - test -e "$STUB_DIR/latest"
newhead wf-rc2; wfdraft release v0.1.0-rc.2 true ''; tagrun "$STUB_DIR/tagruns/v0.1.0-rc.2" completed success 1002
t "release: a draft of a prerelease the workflow did not mark is not published" 1 "the draft release of v0.1.0-rc.2 is not marked prerelease: published, it would be the Latest release" sh "$tools/release.sh" v0.1.0-rc.2 "$F/notes-ok"
t "release: it is not edited" 0 "0" calls "release edit v0.1.0-rc.2"
newhead wf-rc3; wfdraft release v0.1.0-rc.3 false 'Notes.\n\nRollback: install v0.0.0.'; tagrun "$STUB_DIR/tagruns/v0.1.0-rc.3" completed success 1003
t "release: a prerelease the workflow published unmarked is refused" 1 "the release of v0.1.0-rc.3 is not marked prerelease" sh "$tools/release.sh" v0.1.0-rc.3 "$F/notes-ok"
newhead wf-rel; wfdraft release v0.1.0 true ''; echo true >"$STUB_DIR/release/v0.1.0/prerelease"; tagrun "$STUB_DIR/tagruns/v0.1.0" completed success 1004
t "release: a draft of a release the workflow marked prerelease is not published" 1 "the draft release of v0.1.0 is marked prerelease, but v0.1.0 is a release" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
t "release: that one is not edited either" 0 "0" calls "release edit v0.1.0 -R"

# ---------------------------------------------------------------- release: a release is the Latest release
# Install scripts download the Latest release: a release that no release tag is above is read back Latest.
fx rellatest
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
: >"$STUB_DIR/latest-keep"
t "release: a release GitHub did not make Latest is refused" 1 "the release of v0.1.0 is not the Latest release, though no published release is above it: install scripts download the Latest release. Mark it (gh release edit v0.1.0 -R demo/app --latest), then sh $tools/release.sh v0.1.0 --finish" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
absent "release: no RELEASED line" "RELEASED"
echo v0.1.0 >"$STUB_DIR/latest"
t "release: once it is Latest, --finish reads it back" 0 "RELEASED v0.1.0" sh "$tools/release.sh" v0.1.0 --finish
rm "${STUB_DIR:?}/latest-keep"; newhead two
t "release: a new release becomes Latest and is read back so" 0 "RELEASED v0.2.0" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
t "release: an older release is not Latest, and is read back" 0 "the release of v0.1.0 is not the Latest release, as the release v0.2.0 is above it" sh "$tools/release.sh" v0.1.0 --finish
present "release: and is read back" "RELEASED v0.1.0"
echo v0.1.0 >"$STUB_DIR/latest"
t "release: an older release that took Latest from a newer one is refused" 1 "the release of v0.1.0 is the Latest release, though the release v0.2.0 is above it: install scripts would download the older one. Mark v0.2.0 Latest (gh release edit v0.2.0 -R demo/app --latest)" sh "$tools/release.sh" v0.1.0 --finish
echo v0.2.0 >"$STUB_DIR/latest"
# The same for a release the workflow publishes: GitHub makes it Latest unless it was published with make_latest false.
printf '| `products.app.release_entry` | workflow |\n' >>"$KIT_ORG"
newhead three; : >"$STUB_DIR/latest-keep"; pending v0.3.0 v0.3.0 false 'Notes.\n\nRollback: install v0.2.0.' 0 app-linux
t "release: a release the workflow published that GitHub did not make Latest is refused" 1 "the release of v0.3.0 is not the Latest release, though no published release is above it" sh "$tools/release.sh" v0.3.0 "$F/notes-ok"
rm "${STUB_DIR:?}/latest-keep"; newhead four; pending v0.4.0 v0.4.0 false 'Notes.\n\nRollback: install v0.3.0.' 0 app-linux
t "release: a release the workflow published becomes Latest and is read back" 0 "RELEASED v0.4.0" sh "$tools/release.sh" v0.4.0 "$F/notes-ok"
# The read of the change: a higher tag whose release is not out yet (none, or a draft) does not count. v0.5.0 is
# finished after v0.6.0 was tagged; its release is the newest published one, so it is rightly Latest.
newhead five; git tag -a v0.5.0 -m v0.5.0; git push -q origin v0.5.0
newhead six; git tag -a v0.6.0 -m v0.6.0; git push -q origin v0.6.0
wfdraft release v0.5.0 true ''; tagrun "$STUB_DIR/tagruns/v0.5.0" completed success 551
t "release: an older release finished after a higher tag with no release is Latest, and is read back" 0 "RELEASED v0.5.0" sh "$tools/release.sh" v0.5.0 "$F/notes-ok" --finish
t "release: it is Latest" 0 "v0.5.0" cat "$STUB_DIR/latest"
wfdraft release v0.6.0 true ''
t "release: a higher tag whose release is a draft does not count either" 0 "RELEASED v0.5.0" sh "$tools/release.sh" v0.5.0 --finish
absent "release: it is not refused as Latest" "though the release"

# ---------------------------------------------------------------- release: the rows a release marks
# A row is marked with the first tag that holds the squash merges of all its pull requests, once; a second run changes
# nothing. donerow <ID> <status text>: a done row added by hand.
donerow() { printf '| %s | g | P1 | S | o | - | none | Done (2026-12-02): %s |\n' "$1" "$2" >>"$F/notes/gaps.md"; }
prurl() { printf 'https://github.com/demo/app/pull/%s' "$1"; }
fx relrows
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
mkpr feat/ra "docs: add ra" "Row: AB01"; A=$PR; mark; sh "$tools/land.sh" "$A" "$H" --no-main-run >/dev/null 2>&1
t "release: the first release marks the row of its pull request" 0 "row AB01: released in v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
donerow AB03 "$(prurl "$A")."
mkpr feat/rb "docs: add rb" "Row: AB02"; B=$PR; mark; sh "$tools/land.sh" "$B" "$H" --no-main-run >/dev/null 2>&1
mkpr feat/rc "docs: add rc" "Row: none, a part"; C=$PR; mark; sh "$tools/land.sh" "$C" "$H" --no-main-run >/dev/null 2>&1
mkpr feat/rd "docs: add rd" "Row: none, a part"; D=$PR; mark; sh "$tools/land.sh" "$D" "$H" --no-main-run >/dev/null 2>&1
donerow AB04 "$(prurl "$B"). Earlier: Part done: $(prurl "$A")."
donerow AB06 "$(prurl "$B"), $(prurl "$C") and $(prurl "$D")."
donerow AB07 "$(prurl 999)."
donerow AB08 "$(prurl "$B"). Earlier: Part done: $(prurl 999)."
t "release: the second release" 0 "RELEASED v0.2.0" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
present "release: a row of this release is marked with it" "row AB02: released in v0.2.0"
present "release: a done row that shipped in an earlier tag gets that tag, not the new one" "row AB03: released in v0.1.0"
present "release: a row whose pull requests span two tags gets the tag that holds the last of them" "row AB04: released in v0.2.0"
absent "release: a row marked released before is not marked again" "row AB01"
absent "release: a row whose pull request is not merged is not marked" "row AB07"
absent "release: a row with one pull request not merged is not marked, though another one is" "row AB08"
t "release: the list holds the earlier tag for the row that shipped in it" 0 "Released (2026-12-07): v0.1.0. Earlier: Done" sh -c "grep '^| AB03 ' '$F/notes/gaps.md'"
t "release: a row with three pull requests of the release is marked once" 0 "1" sh -c "grep '^| AB06 ' '$F/notes/gaps.md' | grep -o 'Released (' | grep -c ."
t "release: the row of the first release still has one mark" 0 "1" sh -c "grep '^| AB01 ' '$F/notes/gaps.md' | grep -o 'Released (' | grep -c ."
cp "$F/notes/gaps.md" "${F:?}/gaps-before"
t "release: a second run of the same release" 0 "RELEASED v0.2.0" sh "$tools/release.sh" v0.2.0 --finish
t "release: changes nothing in the list" 0 - cmp -s "$F/gaps-before" "$F/notes/gaps.md"

# ---------------------------------------------------------------- release: a job that never got a runner
# runjob <run id> <name> <conclusion> <steps> [<runner>]: one more job of that run on the head of main.
runjob() { mkdir -p "$STUB_DIR/runjobs"; jobto "$STUB_DIR/runjobs/$1" "$2" "$3" "$4" "${5:-}"; }
# jobto <jobs file> <name> <conclusion> <steps> [<runner>]: one more job on the head of main in that file.
jobto() {
  f=$1; [ -f "$f" ] || echo '{"jobs":[]}' >"$f"
  jq --arg n "$2" --arg c "$3" --argjson s "$4" --arg r "${5:-}" --arg h "$(git --git-dir="$STUB_BARE" rev-parse main)" --argjson i "$(( $(jq '.jobs | length' "$f") + 900 ))" \
    '.jobs += [{id: $i, name: $n, head_sha: $h, status: "completed", conclusion: $c, runner_id: (if $r == "" then 0 else 7 end), runner_name: $r, steps: [range($s) | {name: "step"}]}]' "$f" >"${f:?}.new" && mv "${f:?}.new" "${f:?}"
}
fx relrunner
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
M=$(git --git-dir="$STUB_BARE" rev-parse main)
printf 'CI:completed:success:76\nMac:completed:failure:77\n' >"$STUB_DIR/runs/$M"
runjob 77 "mac build" failure 0; runjob 76 "test" success 3 runner-1
t "release: a run that failed only for a job that never got a runner still stops the tag without the name" 1 "not all finished and green" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
t "release: --without-check passes a job that never got a runner" 0 'passes without the check "mac build", which never got a runner: no macOS runner today' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no macOS runner today"
t "release: --without-check without a reason is a usage error" 2 "usage:" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --without-check "mac build"
t "release: --without-check with --finish is a usage error" 2 "usage:" sh "$tools/release.sh" v0.1.0 --finish --without-check "mac build=x"
t "release: a name that is no job of CI on main is refused, a typo too" 1 "\"linux\" is no job of CI on main at $M (jobs: test, mac build): check the name. No tag" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner" --without-check "linux=no runner"
t "release: a named job that passed on main is refused" 1 "\"test\" passed on main at $M (success): --without-check names only a check that did not run. Leave it out. No tag" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner" --without-check "test=flaky"
t "release: a reason with private text is refused before anything is read of CI" 1 "private text" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=Secret Project Q"
t "release: the dry run says the line the notes get" 0 'dry-run: the notes written get the line: Not run: "mac build" (no runner)' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner"
rm "${STUB_DIR:?}/runjobs/77"; runjob 77 "mac build" cancelled 2 runner-1
t "release: a named job that was cancelled after it ran steps is refused" 1 '"mac build" got a runner or ran a step (job 900: runner runner-1, 2 steps)' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner"
rm "${STUB_DIR:?}/runjobs/77"; runjob 77 "mac build" failure 0
printf 'CI:completed:success:76\n' >"$STUB_DIR/runs/$M"
t "release: on a green main a name that is no job is refused, never left aside" 1 "\"mac build\" is no job of CI on main at $M (jobs: test): check the name. No tag" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner"
t "release: on a green main a named job that passed is refused" 1 "\"test\" passed on main at $M (success)" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "test=flaky"
runjob 76 "flaky" failure 0
t "release: a named job that is not green only in a run that ended green is refused" 1 "\"flaky\" is not green only in a run on main at $M that ended green, so it holds no tag: leave it out. No tag" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "flaky=allowed to fail"
rm "${STUB_DIR:?}/runjobs/76"; runjob 76 "test" success 3 runner-1
printf 'CI:completed:success:76\nMac:completed:failure:77\n' >"$STUB_DIR/runs/$M"
printf '[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"mac build"}]}}]\n' >"$STUB_DIR/rules"
t "release: a required check is never passed without" 1 '"mac build" is a required check: --without-check passes only a check that is not required. No tag' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner"
rm "${STUB_DIR:?}/rules"
runjob 77 "lint" failure 3 runner-1
t "release: another job that ran and failed in the same run is refused" 1 'the job "lint" of the run 77 is failure. No tag' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner"
t "release: a job that ran a step is never passed without" 1 '"lint" got a runner or ran a step' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner" --without-check "lint=flaky"
rm "${STUB_DIR:?}/runjobs/77"; runjob 77 "mac build" failure 0
printf 'CI:completed:success:76\nMac:completed:failure:77\nDeploy:completed:startup_failure:78\n' >"$STUB_DIR/runs/$M"; echo '{"jobs":[]}' >"$STUB_DIR/runjobs/78"
t "release: a run that failed at start-up with no jobs is refused, though another job is named" 1 "the run 78 (Deploy) is startup_failure and no job of it is named: no tag" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner"
printf 'CI:completed:success:76\nMac:completed:failure:77\n' >"$STUB_DIR/runs/$M"
t "release: a named job that failed with no runner and no step passes" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner"
absent "release: it does not state the merge rule of min_checks" "at least 1 must pass"
# A job green in one run and never started in another on the same head is a check that did not run there.
runjob 76 "mac build" success 3 runner-1
t "release: a job green in one run and with no runner in another passes when named" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-check "mac build=no runner"
rm "${STUB_DIR:?}/runjobs/76"; runjob 76 "test" success 3 runner-1
rm "${STUB_DIR:?}/runjobs/77"; runjob 77 "mac build" cancelled 0
t "release: tags with a cancelled job that never got a runner, and the RELEASED line names it" 0 'RELEASED v0.1.0; without: "mac build" (no macOS runner today)' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --without-check "mac build=no macOS runner today"
present "release: it said so before the tag" 'passes without the check "mac build", which never got a runner: no macOS runner today'
t "release: the release notes name the check not run and its reason" 0 'Not run: "mac build" (no macOS runner today)' cat "$STUB_DIR/release/v0.1.0/notes"
t "release: that line is a paragraph of its own right before the Rollback line, which stays last" 0 - sh -c "printf 'Notes.\n\nNot run: \"mac build\" (no macOS runner today)\n\nRollback: install the version before.\n' | cmp -s - '$STUB_DIR/release/v0.1.0/notes'"
t "release: the notes file itself is not changed" 0 - sh -c "printf 'Notes.\n\nRollback: install the version before.\n' | cmp -s - '$F/notes-ok'"

# ---------------------------------------------------------------- release: the runs of the tag, read late, red or without a runner
# runsof <file> <id:name:status:conclusion> ...: the workflow runs of a tag as `run list` answers them.
runsof() {
  f=$1; shift; mkdir -p "${f%/*}"
  for r in "$@"; do
    printf '%s\n' "$r" | awk -F: '{ printf "{\"databaseId\": %s, \"name\": \"%s\", \"status\": \"%s\", \"conclusion\": \"%s\", \"url\": \"https://github.com/demo/app/actions/runs/%s\"}\n", $1, $2, $3, $4, $1 }'
  done | jq -s . >"$f"
}
fx relwfruns
printf '| `products.app.require_walk` | no |\n| `products.app.release_entry` | workflow |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
# A run that GitHub lists only after the first read, all green: its draft waits for it.
newhead late; wfdraft release v0.1.0 true ''; runsof "$STUB_DIR/tagruns/v0.1.0" 10:Lint:completed:success
mkdir -p "$STUB_DIR/tagruns-reads"; echo 1 >"$STUB_DIR/tagruns-reads/v0.1.0"
runsof "$STUB_DIR/tagruns-next/v0.1.0" 10:Lint:completed:success 11:Release:in_progress:
t "release: a run listed after the first green read is waited for before the draft is touched" 3 "the workflow run 11 of v0.1.0 is in_progress (https://github.com/demo/app/actions/runs/11) after 3 reads" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
t "release: the draft of that run stays a draft" 0 "true" cat "$STUB_DIR/release/v0.1.0/draft"
t "release: and is not edited" 0 "0" calls "release edit v0.1.0 -R"
runsof "$STUB_DIR/tagruns/v0.1.0" 10:Lint:completed:success 11:Release:completed:success
t "release: once that run ended green, --finish publishes the draft" 0 "RELEASED v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --finish
# A run that is not green: the release that is published already is read back, and the run is named.
newhead redpub; wfdraft release v0.2.0 false 'Notes.\n\nRollback: install v0.1.0.'
runsof "$STUB_DIR/tagruns/v0.2.0" 20:Release:completed:success 21:Docs:completed:cancelled
t "release: a cancelled run of the tag does not hold a release that is published" 0 'RELEASED v0.2.0; run of the tag not green: "Docs" cancelled (https://github.com/demo/app/actions/runs/21)' sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
present "release: it says what the run was" 'the workflow run "Docs" of v0.2.0 ended cancelled (https://github.com/demo/app/actions/runs/21), but the release is published: it is read back'
t "release: the published release is not edited" 0 "0" calls "release edit v0.2.0 -R"
# The same with a draft: the tool stops and leaves the draft as it is.
newhead reddraft; wfdraft release v0.3.0 true ''
runsof "$STUB_DIR/tagruns/v0.3.0" 30:Release:completed:success 31:Docs:completed:failure
t "release: a red run of the tag stops the tool while the release is a draft" 1 'the workflow run "Docs" of v0.3.0 ended failure: https://github.com/demo/app/actions/runs/31. The release is a draft and was not touched' sh "$tools/release.sh" v0.3.0 "$F/notes-ok" --rerun-wait 0
present "release: it names --without-check for a job that never got a runner" '--without-check "<job>=<reason>"'
t "release: that draft stays a draft" 0 "true" cat "$STUB_DIR/release/v0.3.0/draft"
t "release: and is not edited" 0 "0" calls "release edit v0.3.0 -R"
# A run whose job never got a runner: named with --without-check, as for land.sh, also in --finish.
newhead norunner; wfdraft release v0.4.0 true ''; printf 'CI:completed:success:42\n' >"$STUB_DIR/runs/$(git rev-parse HEAD)"; runjob 42 test success 3 runner-1
runsof "$STUB_DIR/tagruns/v0.4.0" 40:Release:completed:success 41:Mac:completed:cancelled; runjob 41 "mac build" cancelled 0
t "release: a run of the tag with a job that never got a runner stops the tool without the name, with no rerun left" 1 'the workflow run "Mac" of v0.4.0 ended cancelled: https://github.com/demo/app/actions/runs/41. Its jobs "mac build" never got a runner, and it was run again 0 times, the limit (--reruns 0)' sh "$tools/release.sh" v0.4.0 "$F/notes-ok" --reruns 0
t "release: --finish with the name passes it and publishes the draft" 0 'RELEASED v0.4.0; without: "mac build" (no macOS runner)' sh "$tools/release.sh" v0.4.0 "$F/notes-ok" --finish --without-check "mac build=no macOS runner"
present "release: it says so" 'passed without: "mac build" (no macOS runner)'
t "release: that draft is published" 0 "false" cat "$STUB_DIR/release/v0.4.0/draft"
t "release: with the notes, which name the job of the tag not run" 0 'Not run: "mac build" (no macOS runner)' cat "$STUB_DIR/release/v0.4.0/notes"
newhead ranstep; wfdraft release v0.5.0 true ''
runsof "$STUB_DIR/tagruns/v0.5.0" 50:Release:completed:success 51:Lint:completed:failure; runjob 51 lint failure 3 runner-1
printf 'CI:completed:success:60\n' >"$STUB_DIR/runs/$(git rev-parse HEAD)"; runjob 60 test success 3 runner-1
t "release: with workflow a named job that passed on the head is said and kept for the runs of the tag" 0 "\"test\" passed on main at $(git rev-parse HEAD) (success): it is kept for the runs of the tag v0.5.0" sh "$tools/release.sh" v0.5.0 "$F/notes-ok" --dry-run --without-check "test=flaky"
t "release: a named job of a run of the tag that ran a step is refused" 1 '"lint" got a runner or ran a step' sh "$tools/release.sh" v0.5.0 "$F/notes-ok" --without-check "lint=flaky" --rerun-wait 0
present "release: with workflow a name that is no job on the head is said and kept for the runs of the tag" "\"lint\" is no job of CI on main at $(git rev-parse HEAD) (jobs: test): it is kept for the runs of the tag v0.5.0"
t "release: and its draft is not edited" 0 "0" calls "release edit v0.5.0 -R"
runsof "$STUB_DIR/tagruns/v0.5.0" 50:Release:completed:success 52:Deploy:completed:startup_failure; echo '{"jobs":[]}' >"$STUB_DIR/runjobs/52"
t "release: a run of the tag with no job named is refused, though a name is given" 1 'the workflow run "Deploy" of v0.5.0 ended startup_failure: https://github.com/demo/app/actions/runs/52 (no job of it is named)' sh "$tools/release.sh" v0.5.0 "$F/notes-ok" --finish --without-check "lint=flaky" --rerun-wait 0
t "release: a run with no job at all is not run again" 0 "0" calls "run rerun 52"

# ---------------------------------------------------------------- release: a run of the tag whose jobs never got a runner
# A run of the tag whose jobs that are not green were all cancelled with no runner and no step is run again, a set
# number of times, a set wait apart. Any other red run stops the tool as before.
fx relrerun
printf '| `products.app.require_walk` | no |\n| `products.app.release_entry` | workflow |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
printf 'Notes.\nRollback: install the version before.\n' >"$F/notes-tight"
# A sleep that writes down how long it was asked to wait, and waits not at all.
mkdir -p "$F/bin"; printf '#!/bin/sh\necho "$1" >>"%s/sleeps"\n' "$F" >"$F/bin/sleep"; chmod +x "$F/bin/sleep"
# smokerun <run id> <conclusion> <steps> [<runner>]: a release run on the head of main: the build passed, the smoke job
# ended so, and the release job that needs it was skipped.
smokerun() { runjob "$1" build success 3 runner-1; runjob "$1" "smoke mac" "$2" "$3" "${4:-}"; runjob "$1" release skipped 0; }
# greenrerun <run id>: the first rerun of that run ends green, every job with a runner.
greenrerun() {
  x="$STUB_DIR/rerun-next/$1/1"; mkdir -p "$x"; echo success >"$x/conclusion"
  jobto "$x/jobs" build success 3 runner-1; jobto "$x/jobs" "smoke mac" success 4 runner-2; jobto "$x/jobs" release success 2 runner-3
}
newhead a; runsof "$STUB_DIR/tagruns/v0.1.0" 10:Lint:completed:success 11:Release:completed:cancelled; smokerun 11 cancelled 0
greenrerun 11; wfdraft rerun-next/11/1/release v0.1.0 true ''
t "release: a run of the tag whose job never got a runner is run again, and the draft it then makes is published" 0 "RELEASED v0.1.0" env PATH="$F/bin:$PATH" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --rerun-wait 7
present "release: it says the limit and the wait when it starts to wait" "a run of the tag v0.1.0 whose jobs never got a runner is run again up to 6 times, 7 seconds apart (--reruns, --rerun-wait)"
present "release: it says the rerun with its count" 'the workflow run "Release" of v0.1.0 ended cancelled (https://github.com/demo/app/actions/runs/11): its jobs "smoke mac" never got a runner. Run again, 1 of 6: gh run rerun 11 -R demo/app --failed; the runs are read again in 7 seconds'
t "release: it ran the run again once, only its jobs that did not pass" 0 "1" calls "run rerun 11 -R demo/app --failed"
t "release: it waited the time given before it read the runs again" 0 - grep -qx 7 "$F/sleeps"
t "release: the draft of the rerun is published" 0 "false" cat "$STUB_DIR/release/v0.1.0/draft"
t "release: with the notes" 0 "Rollback: install the version before." cat "$STUB_DIR/release/v0.1.0/notes"
newhead b; runsof "$STUB_DIR/tagruns/v0.2.0" 20:Release:completed:failure; smokerun 20 failure 0
t "release: a run whose job failed is not run again, also with no runner and no step" 1 'the workflow run "Release" of v0.2.0 ended failure: https://github.com/demo/app/actions/runs/20. The release is not there and was not touched' env PATH="$F/bin:$PATH" sh "$tools/release.sh" v0.2.0 "$F/notes-ok"
present "release: by default the limit is 6 reruns, 600 seconds apart" "is run again up to 6 times, 600 seconds apart"
t "release: that run was not run again" 0 "0" calls "run rerun 20"
newhead c; runsof "$STUB_DIR/tagruns/v0.3.0" 30:Release:completed:failure; smokerun 30 cancelled 0; runjob 30 lint failure 3 runner-1
t "release: a run with a job that ran and failed is not run again, though another job never got a runner" 1 'the workflow run "Release" of v0.3.0 ended failure: https://github.com/demo/app/actions/runs/30. The release is not there' sh "$tools/release.sh" v0.3.0 "$F/notes-ok" --rerun-wait 0
t "release: that run was not run again" 0 "0" calls "run rerun 30"
newhead d; runsof "$STUB_DIR/tagruns/v0.4.0" 40:Release:completed:cancelled; smokerun 40 cancelled 2 runner-1
t "release: a job cancelled after it got a runner and ran steps is not run again" 1 'the workflow run "Release" of v0.4.0 ended cancelled: https://github.com/demo/app/actions/runs/40. The release is not there' sh "$tools/release.sh" v0.4.0 "$F/notes-ok" --rerun-wait 0
t "release: that run was not run again" 0 "0" calls "run rerun 40"
# Only runs of the tag's own head are run again: a tag taken back and pushed again on another commit lists the old runs
# too.
newhead d2; smokerun 41 cancelled 0; O=$(git rev-parse HEAD~1)
jq --arg o "$O" '.jobs |= map(.head_sha = $o)' "$STUB_DIR/runjobs/41" >"$STUB_DIR/runjobs/41.new" && mv "${STUB_DIR:?}/runjobs/41.new" "${STUB_DIR:?}/runjobs/41"
runsof "$STUB_DIR/tagruns/v0.4.1" 41:Release:completed:cancelled
t "release: a run whose job never got a runner on another commit than the tagged one is not run again" 1 'the workflow run "Release" of v0.4.1 ended cancelled: https://github.com/demo/app/actions/runs/41. The release is not there' sh "$tools/release.sh" v0.4.1 "$F/notes-ok" --rerun-wait 0
t "release: that run was not run again" 0 "0" calls "run rerun 41"
newhead e; runsof "$STUB_DIR/tagruns/v0.5.0" 50:Release:completed:cancelled; smokerun 50 cancelled 0
t "release: at the limit of reruns the tool stops with the count" 1 'the workflow run "Release" of v0.5.0 ended cancelled: https://github.com/demo/app/actions/runs/50. Its jobs "smoke mac" never got a runner, and it was run again 2 times, the limit (--reruns 2). The release is not there and was not touched' sh "$tools/release.sh" v0.5.0 "$F/notes-ok" --reruns 2 --rerun-wait 0
present "release: it said each rerun" "Run again, 2 of 2"
t "release: the last line of that stop is what origin shows" 0 "tag v0.5.0 exists on origin at" sh -c "printf '%s\n' \"\$1\" | tail -1" sh "$OUT"
t "release: it ran the run again as many times as --reruns says" 0 "2" calls "run rerun 50"
newhead f; runsof "$STUB_DIR/tagruns/v0.6.0" 60:Release:completed:cancelled; smokerun 60 cancelled 0; : >"$STUB_DIR/rerun-fails"
t "release: a rerun GitHub refuses stops the tool with the command" 1 "the run 60 of v0.6.0 could not be run again. The release is not there and was not touched. Run it again by hand (gh run rerun 60 -R demo/app --failed)" sh "$tools/release.sh" v0.6.0 "$F/notes-ok" --rerun-wait 0
rm "${STUB_DIR:?}/rerun-fails"
newhead g; wfdraft release v0.7.0 false 'Notes.\n\nRollback: install v0.6.0.'; runsof "$STUB_DIR/tagruns/v0.7.0" 70:Release:completed:cancelled; smokerun 70 cancelled 0
t "release: a run of a release published already is not run again" 0 'RELEASED v0.7.0; run of the tag not green: "Release" cancelled' sh "$tools/release.sh" v0.7.0 "$F/notes-ok" --rerun-wait 0
t "release: that run was not run again" 0 "0" calls "run rerun 70"
# A run GitHub lists only at the read right before the draft is published is run again too.
newhead h; wfdraft release v0.8.0 true ''; runsof "$STUB_DIR/tagruns/v0.8.0" 80:Lint:completed:success
mkdir -p "$STUB_DIR/tagruns-reads"; echo 1 >"$STUB_DIR/tagruns-reads/v0.8.0"
runsof "$STUB_DIR/tagruns-next/v0.8.0" 80:Lint:completed:success 81:Release:completed:cancelled; smokerun 81 cancelled 0; greenrerun 81
t "release: a run listed late whose job never got a runner is run again before the draft is published" 0 "notes written into the draft release of v0.8.0, and published" sh "$tools/release.sh" v0.8.0 "$F/notes-ok" --rerun-wait 0
t "release: that run was run again once" 0 "1" calls "run rerun 81"
# GitHub may end a run whose only job that is not green never got a runner with the conclusion failure: the jobs decide.
newhead h2; runsof "$STUB_DIR/tagruns/v0.8.1" 85:Release:completed:failure; smokerun 85 cancelled 0
greenrerun 85; wfdraft rerun-next/85/1/release v0.8.1 true ''
t "release: a run that ended failure while its jobs only never got a runner is run again" 0 "RELEASED v0.8.1" sh "$tools/release.sh" v0.8.1 "$F/notes-ok" --rerun-wait 0
t "release: that run was run again once" 0 "1" calls "run rerun 85"
t "release: --reruns takes a whole number" 2 "--reruns is a whole number from 0 to 99, not x" sh "$tools/release.sh" v0.9.0 "$F/notes-ok" --dry-run --reruns x
t "release: --rerun-wait takes a whole number of seconds" 2 "--rerun-wait is a whole number of seconds from 0 to 99999, not -5" sh "$tools/release.sh" v0.9.0 "$F/notes-ok" --dry-run --rerun-wait -5
t "release: --reruns without a value is a usage error" 2 "usage:" sh "$tools/release.sh" v0.9.0 "$F/notes-ok" --dry-run --reruns
t "release: --reruns above 99 is refused" 2 "--reruns is a whole number from 0 to 99, not 100" sh "$tools/release.sh" v0.9.0 "$F/notes-ok" --dry-run --reruns 100
t "release: --rerun-wait above 99999 is refused" 2 "--rerun-wait is a whole number of seconds from 0 to 99999, not 100000" sh "$tools/release.sh" v0.9.0 "$F/notes-ok" --dry-run --rerun-wait 100000
t "release: --reruns with a line break is refused, though a line of it is a number" 2 "--reruns is a whole number from 0 to 99, not 2" sh "$tools/release.sh" v0.9.0 "$F/notes-ok" --dry-run --reruns "$(printf '2\nx')"
t "release: --rerun-wait with a line break is refused, though a line of it is a number" 2 "--rerun-wait is a whole number of seconds from 0 to 99999, not 600" sh "$tools/release.sh" v0.9.0 "$F/notes-ok" --dry-run --rerun-wait "$(printf '600\nx')"
# The read of #118: a name of --without-check that matched no job is named in the RELEASED line.
newhead n1; H=$(git rev-parse HEAD); printf 'CI:completed:success:90\n' >"$STUB_DIR/runs/$H"; runjob 90 test success 3 runner-1
runsof "$STUB_DIR/tagruns/v0.10.0" 91:Release:completed:success; runjob 91 build success 3 runner-1; wfdraft release v0.10.0 false 'Notes.\n\nRollback: install v0.9.0.'
t "release: with workflow a name that is no job of the head nor of a run of the tag is named in the RELEASED line" 0 'RELEASED v0.10.0; named, never seen: "mac-buld"' sh "$tools/release.sh" v0.10.0 "$F/notes-ok" --without-check "mac-buld=no runner" --without-check "build=no runner"
present "release: it says so" 'named with --without-check, but no job of a run of the tag v0.10.0 or of CI on main: "mac-buld"'
absent "release: a name that is a job of a run of the tag is not in that list" 'never seen: "mac-buld", "build"'
t "release: --finish names a name that is no job of a run of the tag" 0 'RELEASED v0.10.0; named, never seen: "mac-buld"' sh "$tools/release.sh" v0.10.0 --finish --without-check "mac-buld=no runner"
t "release: --finish leaves out a name that is a job of a run of the tag" 0 "RELEASED v0.10.0" sh "$tools/release.sh" v0.10.0 --finish --without-check "build=no runner"
absent "release: no name is said never seen" "never seen"
# A job that never got a runner on the head and on the tag is one check; the Not run line is a paragraph of its own.
newhead n2; H=$(git rev-parse HEAD); printf 'CI:completed:success:92\nMac:completed:cancelled:93\n' >"$STUB_DIR/runs/$H"
runjob 92 test success 3 runner-1; runjob 93 "mac build" cancelled 0
runsof "$STUB_DIR/tagruns/v0.11.0" 94:Release:completed:success 95:Mac:completed:cancelled; runjob 95 "mac build" cancelled 0; wfdraft release v0.11.0 true ''
t "release: a job that never got a runner on the head and on the tag is one check in the RELEASED line" 0 'RELEASED v0.11.0; without: "mac build" (no runner)' sh "$tools/release.sh" v0.11.0 "$F/notes-tight" --without-check "mac build=no runner"
absent "release: not two" '"mac build" (no runner), "mac build"'
t "release: and one in the Not run line, a paragraph of its own also after a line of text" 0 - sh -c "printf 'Notes.\n\nNot run: \"mac build\" (no runner)\n\nRollback: install the version before.\n' | cmp -s - '$STUB_DIR/release/v0.11.0/notes'"
t "release: a run that passes with --without-check is not run again" 0 "0" calls "run rerun 95"
# The command that finishes later carries every --without-check given, quoted for the shell: without them --finish
# publishes the notes without their Not run line.
newhead w2; H=$(git rev-parse HEAD); printf 'CI:completed:success:120\nMac:completed:cancelled:121\n' >"$STUB_DIR/runs/$H"
runjob 120 test success 3 runner-1; runjob 121 "mac build" cancelled 0
runsof "$STUB_DIR/tagruns/v0.13.0" 122:Release:in_progress:; wfdraft release v0.13.0 true ''
t "release: a stop at the read limit names --finish with every --without-check given" 3 "When it is published, finish with: sh $tools/release.sh v0.13.0 --finish --without-check 'mac build=no runner, it'\\''s arm64'" sh "$tools/release.sh" v0.13.0 "$F/notes-ok" --without-check "mac build=no runner, it's arm64"
fin=$(printf '%s\n' "$OUT" | sed -n 's/.*published with your notes by: //p' | head -1)
present "release: and the one that publishes the draft with the notes" "sh $tools/release.sh v0.13.0 <notes file> --finish --without-check 'mac build"
runsof "$STUB_DIR/tagruns/v0.13.0" 122:Release:completed:success
t "release: that command, run as printed, writes the Not run line of a check of the head into the draft" 0 "RELEASED v0.13.0; without: \"mac build\" (no runner, it's arm64)" sh -c "${fin%% <notes file> *} \"\$1\" ${fin#* <notes file> }" sh "$F/notes-ok"
t "release: the notes published hold the line" 0 "Not run: \"mac build\" (no runner, it's arm64)" cat "$STUB_DIR/release/v0.13.0/notes"
newhead w3; H=$(git rev-parse HEAD); printf 'CI:completed:success:130\nMac:completed:cancelled:131\n' >"$STUB_DIR/runs/$H"
runjob 130 test success 3 runner-1; runjob 131 "mac build" cancelled 0
runsof "$STUB_DIR/tagruns/v0.14.0" 132:Release:completed:cancelled; smokerun 132 cancelled 0
t "release: the stop at the rerun limit names --finish with every --without-check and the rerun settings given" 1 "then finish with: sh $tools/release.sh v0.14.0 [<notes file>] --finish --without-check 'mac build=no runner' --reruns 0 --rerun-wait 600" sh "$tools/release.sh" v0.14.0 "$F/notes-ok" --without-check "mac build=no runner" --reruns 0
# A named job that the release needs: its run passes, the jobs after it were skipped, and no draft comes. The tool says
# at the start that such a name is kept for the runs of the tag, and stops as soon as every run of the tag has ended.
newhead w4; H=$(git rev-parse HEAD); printf 'CI:completed:success:140\n' >"$STUB_DIR/runs/$H"; runjob 140 test success 3 runner-1
runsof "$STUB_DIR/tagruns/v0.15.0" 141:Release:completed:cancelled; smokerun 141 cancelled 0
t "release: a named job the release needs stops the tool at the end of the wait with the reason" 1 'no release of v0.15.0 came on 3 reads in a row, 0 seconds apart, while every workflow run of the tag had ended: the run "Release" (https://github.com/demo/app/actions/runs/141) passed only with --without-check "smoke mac", and its jobs "release" were skipped (gh run rerun 141 -R demo/app --failed runs it again)' sh "$tools/release.sh" v0.15.0 "$F/notes-ok" --without-check "smoke mac=no runner" --without-check "lint=no runner"
present "release: it said at the start that such a name is kept for the runs of the tag" "it is kept for the runs of the tag v0.15.0. Name no job the release job needs"
present "release: it says which run passed only so" "141 Release (cancelled, passed with --without-check)"
present "release: its --finish keeps every name given" "then finish with: sh $tools/release.sh v0.15.0 [<notes file>] --finish --without-check 'smoke mac=no runner' --without-check 'lint=no runner'"
t "release: that run was not run again" 0 "0" calls "run rerun 141"
t "release: with a longer wait it stops once that held on 10 reads in a row" 1 "no release of v0.15.0 came on 10 reads in a row" env KIT_TRIES=20 sh "$tools/release.sh" v0.15.0 "$F/notes-ok" --finish --without-check "smoke mac=no runner"
# The read of the change: a job skipped by its own if: and a draft GitHub lists one read late. The tool waits for it.
newhead w6; H=$(git rev-parse HEAD); printf 'CI:completed:success:170\n' >"$STUB_DIR/runs/$H"; runjob 170 test success 3 runner-1
runsof "$STUB_DIR/tagruns/v0.15.1" 171:Release:completed:cancelled; runjob 171 build success 3 runner-1; runjob 171 "smoke mac" cancelled 0; runjob 171 preview skipped 0
d="$STUB_DIR/release-pending/v0.15.1"; mkdir -p "$d"; echo v0.15.1 >"$d/title"; echo true >"$d/draft"; : >"$d/notes"; echo bin >"$d/app-linux"; echo 2 >"$STUB_DIR/release-pending-reads"
t "release: a draft listed late after a run that passed with --without-check and has a job skipped by its if: is published" 0 'RELEASED v0.15.1; without: "smoke mac" (no runner)' sh "$tools/release.sh" v0.15.1 "$F/notes-ok" --without-check "smoke mac=no runner"
newhead w5; H=$(git rev-parse HEAD); printf 'CI:completed:success:150\n' >"$STUB_DIR/runs/$H"; runjob 150 test success 3 runner-1
runsof "$STUB_DIR/tagruns/v0.16.0" 151:Release:completed:cancelled; smokerun 151 cancelled 0; wfdraft release v0.16.0 true ''
t "release: a named job whose run still left a draft does not stop the tool" 0 'RELEASED v0.16.0; without: "smoke mac" (no runner)' sh "$tools/release.sh" v0.16.0 "$F/notes-ok" --without-check "smoke mac=no runner"
printf '| `products.app.release_entry` | tool |\n' >>"$KIT_ORG"
t "release: --reruns with release_entry tool is a usage error" 2 "usage:" sh "$tools/release.sh" v0.12.0 "$F/notes-ok" --dry-run --reruns 2
t "release: --rerun-wait with release_entry tool is a usage error" 2 "usage:" sh "$tools/release.sh" v0.12.0 "$F/notes-ok" --dry-run --rerun-wait 5

# ---------------------------------------------------------------- release, land and sync-check: the Dependabot alerts
# alert <severity> <scope or null> <created_at> <package> <manifest>: one more open alert as GitHub gives it, on the
# first page (the file holds one page a line).
alert() {
  f=$STUB_DIR/alerts; [ -f "$f" ] || echo '[]' >"$f"
  jq -c --arg v "$1" --arg s "$2" --arg c "$3" --arg p "$4" --arg m "$5" \
    '. += [{number: (length + 1), state: "open", dependency: {package: {ecosystem: "npm", name: $p}, manifest_path: $m, scope: (if $s == "null" then null else $s end)},
      security_advisory: {severity: $v}, security_vulnerability: {severity: $v}, created_at: $c}]' "$f" >"${f:?}.new" && mv "${f:?}.new" "${f:?}"
}
fx relalerts
held=$(sed -n 's/^| \([A-Z]*[0-9]*\) | First gap .*/\1/p' "$F/notes/gaps.md")  # the row that holds the alerts
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
printf 'Notes.\n\nRollback: install the version before.\n' >"$F/notes-ok"
t "release: alerts that are on (204) with an empty list pass and say the count" 0 "Dependabot alerts of demo/app: 0 open (critical=0 high=0 medium=0 low=0), none critical or high in a package that ships" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
t "release: the alerts are asked open, every page" 0 "dependabot/alerts?state=open&per_page=100 --paginate" cat "$STUB_DIR/calls"
t "release: whether alerts are on is read first, with the status line" 0 "api repos/demo/app/vulnerability-alerts -i" sh -c "grep -m1 -e vulnerability-alerts -e dependabot '$STUB_DIR/calls'"
alert low runtime 2026-12-01T10:00:00Z lib-low package-lock.json; alert medium runtime 2026-11-01T10:00:00Z lib-medium package-lock.json
t "release: low and medium alerts in a package that ships pass with their row" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --known-alert "1=$held" --known-alert "2=$held"
present "release: and are counted" "2 open (critical=0 high=0 medium=1 low=1)"
alert high development 2026-11-27T10:00:00Z lib-dev site/package-lock.json
t "release: a high alert in a development package with its row does not stop the tag" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --known-alert "1=$held" --known-alert "2=$held" --known-alert "3=$held"
present "release: it warns with the package, severity, manifest and age" "in development packages, which do not ship, so they do not stop the tag:
  - lib-dev: high, site/package-lock.json, open 10 days"
alert high runtime 2026-12-05T23:59:00Z lib-high go.sum
t "release: a high alert in a package that ships stops the tag" 1 "stop the tag: critical or high in a package that ships (every scope but development), or a severity other than low, medium, high and critical:
  - lib-high: high, go.sum, open 2 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
present "release: it says how to clear it" "Patch them and release a head with the fix, or dismiss an alert in GitHub with its reason when it does not apply. No tag"
present "release: the development alert is still said" "  - lib-dev: high, site/package-lock.json, open 10 days"
alert critical runtime 2026-12-06T08:00:00Z lib-crit package-lock.json; alert high runtime 2026-11-20T08:00:00Z lib-old Cargo.lock
t "release: a critical alert in a package that ships stops the tag, listed first, then the oldest" 1 "  - lib-crit: critical, package-lock.json, open 1 days
  - lib-old: high, Cargo.lock, open 17 days
  - lib-high: high, go.sum, open 2 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts"; alert critical null 2026-12-06T08:00:00Z lib-noscope requirements.txt
t "release: a critical alert with no scope given counts as one that ships" 1 "  - lib-noscope: critical, requirements.txt, open 1 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts"; alert high "" 2026-12-06T08:00:00Z lib-emptyscope go.sum
t "release: a high alert with an empty scope counts as one that ships" 1 "  - lib-emptyscope: high, go.sum, open 1 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
absent "release: and the tool does not also say none ships" "none critical or high in a package that ships"
rm "${STUB_DIR:?}/alerts"; alert critical optional 2026-12-06T08:00:00Z lib-newscope go.sum
t "release: a critical alert with a scope GitHub may add later counts as one that ships" 1 "  - lib-newscope: critical, go.sum, open 1 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts"; alert "" development 2026-12-06T08:00:00Z lib-nosev go.sum
t "release: an alert with no severity stops the tag, in a development package too" 1 "  - lib-nosev: unknown, go.sum, open 1 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts"; alert moderate runtime 2026-12-06T08:00:00Z lib-newsev go.sum
t "release: an alert with a severity the kit does not know stops the tag" 1 "  - lib-newsev: moderate, go.sum, open 1 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts"; alert low runtime 2026-12-06T08:00:00Z lib-page1 go.sum
jq -nc '[{number: 101, state: "open", dependency: {package: {ecosystem: "npm", name: "lib-page2"}, manifest_path: "package-lock.json", scope: "runtime"}, security_advisory: {severity: "critical"}, security_vulnerability: {severity: "critical"}, created_at: "2026-12-04T08:00:00Z"}]' >>"$STUB_DIR/alerts"
t "release: an alert on the second page counts" 1 "  - lib-page2: critical, package-lock.json, open 3 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts"; alert critical runtime 2026-12-06T08:00:00Z "$(printf 'lib\033[2Jname')" "$(printf 'web/\033[0mpackage.json')"
t "release: control characters in a package or manifest name are taken out before they are printed" 1 "  - lib[2Jname: critical, web/[0mpackage.json, open 1 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts"; alert critical development 2026-12-06T08:00:00Z lib-devcrit package-lock.json
t "release: a critical alert in a development package warns only" 0 "  - lib-devcrit: critical, package-lock.json, open 1 days" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --known-alert "1=$held"
t "release: --without-alerts while the alerts can be read is refused" 1 "--without-alerts: the Dependabot alerts of demo/app could be read, so the check ran: leave it out. No tag" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-alerts "alerts off"
rm "${STUB_DIR:?}/alerts"; echo 404 >"$STUB_DIR/alerts-status"; : >"$STUB_DIR/calls"
t "release: alerts that are off (404) are unknown and stop the tag, though the list of alerts answers empty" 1 "the Dependabot alerts of demo/app are unknown (alerts are off, or the gh login has no admin access to the repository: repos/demo/app/vulnerability-alerts answers HTTP 404), and unknown is not none" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
t "release: alerts that are off are asked once" 0 "1" grep -c vulnerability-alerts "$STUB_DIR/calls"
t "release: and their list is asked once, for GitHub's own word that they are off" 0 "1" sh -c "grep -c dependabot '$STUB_DIR/calls' || true"
echo 403 >"$STUB_DIR/alerts-status"; : >"$STUB_DIR/calls"
t "release: another answer to whether alerts are on is unknown and stops the tag" 1 "the Dependabot alerts of demo/app are unknown (they cannot be read: Error (HTTP 403))" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
t "release: such an answer is asked three times" 0 "3" grep -c vulnerability-alerts "$STUB_DIR/calls"
t "release: and the list is never read" 0 "0" sh -c "grep -c dependabot '$STUB_DIR/calls' || true"
echo offline >"$STUB_DIR/alerts-status"
t "release: no answer to whether alerts are on stops the tag" 1 "they cannot be read: error connecting to api.github.com" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts-status"
echo "Dependabot alerts are not available for archived repositories." >"$STUB_DIR/alerts-off"
t "release: alerts not available, as on an archived repository, are off" 1 "alerts are off: Dependabot alerts are not available for archived repositories. (HTTP 403)" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rm "${STUB_DIR:?}/alerts-off"; : >"$STUB_DIR/alerts-fails"; : >"$STUB_DIR/calls"
t "release: alerts that cannot be read are unknown and stop the tag" 1 "the Dependabot alerts of demo/app are unknown (they cannot be read: HTTP 502)" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
t "release: a failed read is made three times" 0 "3" grep -c dependabot "$STUB_DIR/calls"
rm "${STUB_DIR:?}/alerts-fails"; echo 404 >"$STUB_DIR/alerts-status"
t "release: --without-alerts with no reason is a usage error" 2 "usage:" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-alerts ""
t "release: --without-alerts given twice is a usage error" 2 "usage:" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-alerts a --without-alerts b
t "release: --without-alerts with nothing after it is a usage error" 2 "usage:" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-alerts
t "release: --without-alerts with --finish and release_entry tool is a usage error" 2 "usage:" sh "$tools/release.sh" v0.1.0 --finish --without-alerts "alerts off"
t "release: a --without-alerts reason with private text is refused" 1 "private text" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-alerts "Secret Project Q"
t "release: --without-alerts passes alerts that are off, and the dry run says the Not run line" 0 'dry-run: the notes written get the line: Not run: "Dependabot alerts" (alerts are off on this repository)' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run --without-alerts "alerts are off on this repository"
present "release: it says it tags without them" "tags without the Dependabot alerts of demo/app, which are unknown (alerts are off, or the gh login has no admin access to the repository: repos/demo/app/vulnerability-alerts answers HTTP 404): alerts are off on this repository"
t "release: tags without the alerts, and the RELEASED line names them" 0 'RELEASED v0.1.0; without: "Dependabot alerts" (alerts are off on this repository)' sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --without-alerts "alerts are off on this repository"
t "release: the notes get the Not run line right before the Rollback line" 0 - sh -c "printf 'Notes.\n\nNot run: \"Dependabot alerts\" (alerts are off on this repository)\n\nRollback: install the version before.\n' | cmp -s - '$STUB_DIR/release/v0.1.0/notes'"
# With release_entry workflow a stop before the release is out names --finish with --without-alerts, and that command
# writes the Not run line into the draft it publishes.
printf '| `products.app.release_entry` | workflow |\n' >>"$KIT_ORG"
newhead a2; runsof "$STUB_DIR/tagruns/v0.2.0" 160:Release:in_progress:; wfdraft release v0.2.0 true ''
t "release: a stop at the read limit names --finish with --without-alerts" 3 "When it is published, finish with: sh $tools/release.sh v0.2.0 --finish --without-alerts 'alerts are off'" sh "$tools/release.sh" v0.2.0 "$F/notes-ok" --without-alerts "alerts are off"
runsof "$STUB_DIR/tagruns/v0.2.0" 160:Release:completed:success
t "release: --finish with --without-alerts writes its Not run line into the draft it publishes" 0 'RELEASED v0.2.0; without: "Dependabot alerts" (alerts are off)' sh "$tools/release.sh" v0.2.0 "$F/notes-ok" --finish --without-alerts "alerts are off"
t "release: the notes published hold the line" 0 'Not run: "Dependabot alerts" (alerts are off)' cat "$STUB_DIR/release/v0.2.0/notes"
fx landalerts
mkpr feat/la "docs: add la" "Row: AB01"; L=$PR; LH=$H; mark
alert critical runtime 2026-12-01T10:00:00Z lib-crit package-lock.json; alert medium development 2026-12-01T10:00:00Z lib-med package-lock.json
t "land: prints the open alerts of the repository after the merge" 0 "Dependabot alerts of demo/app: 2 open (critical=1 high=0 medium=1 low=0)" sh "$tools/land.sh" "$L" "$LH"
present "land: and a critical alert does not hold the merge" "LANDED $L"
mkpr feat/lb "docs: add lb" "Row: AB02"; L=$PR; LH=$H; mark; echo 404 >"$STUB_DIR/alerts-status"
t "land: alerts that are off are said as unknown, and the merge lands" 0 "Dependabot alerts of demo/app: unknown (alerts are off, or the gh login has no admin access to the repository: repos/demo/app/vulnerability-alerts answers HTTP 404)" sh "$tools/land.sh" "$L" "$LH"
present "land: it landed" "LANDED $L"
t "land: the alert line comes before the LANDED line, which stays last" 0 "LANDED $L" sh -c "printf '%s\n' \"\$1\" | tail -1" sh "$OUT"
fx syncalerts
alert high runtime 2026-12-01T10:00:00Z lib-high go.sum; alert low development 2026-12-01T10:00:00Z lib-low go.sum
t "sync-check: lists the open alerts by severity" 0 "Dependabot alerts of demo/app: 2 open (critical=0 high=1 medium=0 low=1)" sh "$tools/sync-check.sh"
present "sync-check: open alerts are no mismatch" "SUMMARY demo/app: in sync"
t "sync-check: --summary keeps the alerts line" 0 "Dependabot alerts of demo/app: 2 open" sh "$tools/sync-check.sh" --summary
echo 404 >"$STUB_DIR/alerts-status"
t "sync-check: alerts that are off are unknown" 0 "Dependabot alerts of demo/app: unknown (alerts are off" sh "$tools/sync-check.sh"
present "sync-check: and the in sync line says it cannot see them" "the Dependabot alerts of demo/app are unknown)"

# ---------------------------------------------------------------- check-deploy: a deploy never goes backwards
fx deploy
git tag -a v0.1.0 -m v0.1.0; c1=$(git rev-parse HEAD)
git commit -q --allow-empty -m "docs: two"; git tag -a v0.2.0 -m v0.2.0; c2=$(git rev-parse HEAD)
git checkout -q -b side "$c1"; git commit -q --allow-empty -m "docs: side"; git tag -a v0.1.1 -m v0.1.1; git checkout -q main
t "check-deploy: a newer tag passes" 0 "DEPLOY OK v0.2.0 $c2: newer than the live commit $c1" sh "$tools/check-deploy.sh" v0.2.0 "$c1"
t "check-deploy: an older tag is refused" 1 "the tag v0.1.0 ($c1) is older than the commit live now ($c2): a deploy never goes backwards" sh "$tools/check-deploy.sh" v0.1.0 "$c2"
t "check-deploy: a rollback run by a person passes" 0 "a rollback from $c2" env -u GITHUB_ACTIONS sh "$tools/check-deploy.sh" v0.1.0 "$c2" --rollback
t "check-deploy: a rollback in a run a push started is refused" 1 "--rollback in a run started by push" env GITHUB_ACTIONS=true GITHUB_EVENT_NAME=push sh "$tools/check-deploy.sh" v0.1.0 "$c2" --rollback
t "check-deploy: a rollback in a run started by hand passes" 0 "a rollback from $c2" env GITHUB_ACTIONS=true GITHUB_EVENT_NAME=workflow_dispatch sh "$tools/check-deploy.sh" v0.1.0 "$c2" --rollback
t "check-deploy: the commit live already passes (a deploy run again)" 0 "the commit live already" sh "$tools/check-deploy.sh" v0.2.0 "$c2"
t "check-deploy: a commit on another line of history passes with a note" 0 "on another line of history" sh "$tools/check-deploy.sh" v0.1.1 "$c2"
t "check-deploy: nothing live yet passes" 0 "nothing is live yet" sh "$tools/check-deploy.sh" v0.1.0 none
t "check-deploy: a short live sha is refused" 1 "not a full 40-character sha" sh "$tools/check-deploy.sh" v0.2.0 "$(printf %s "$c1" | cut -c1-12)"
t "check-deploy: a live commit not in the history here is refused" 1 "is not in the history here" sh "$tools/check-deploy.sh" v0.2.0 1111111111111111111111111111111111111111
t "check-deploy: a tag that names no commit here is refused" 1 "the tag v9.9.9 names no commit here" sh "$tools/check-deploy.sh" v9.9.9 "$c1"
printf '%s\n' "$c2" >"$F/live.txt"
t "check-deploy: the live commit read from a file" 1 "is older than the commit live now ($c2)" sh "$tools/check-deploy.sh" v0.1.0 --live-file "$F/live.txt"
: >"$F/live-empty.txt"
t "check-deploy: an empty live file is refused, never taken for nothing live" 1 "the live file $F/live-empty.txt is missing or empty" sh "$tools/check-deploy.sh" v0.1.0 --live-file "$F/live-empty.txt"
t "check-deploy: a missing live file is refused" 1 "is missing or empty" sh "$tools/check-deploy.sh" v0.1.0 --live-file "$F/none.txt"
t "check-deploy: a live commit and a live file together are a usage error" 2 "usage:" sh "$tools/check-deploy.sh" v0.1.0 "$c1" --live-file "$F/live.txt"
t "check-deploy: no live commit is a usage error" 2 "usage:" sh "$tools/check-deploy.sh" v0.1.0

# ---------------------------------------------------------------- writes that fail or time out
# A write that times out after it took place is read back and not made twice; one that fails every time is made three
# times, then the tool prints the command that finishes it by hand. One that fails once without taking place is made again.
fx writes
mkdir -p "$STUB_DIR/write-timeout" "$STUB_DIR/write-fails" "$STUB_DIR/write-fails-once"
: >"$STUB_DIR/write-timeout/pr-create"; : >"$STUB_DIR/write-timeout/pr-comment"
i1=$("$KIT_GH" issue create -R demo/app -t w1); i1=${i1##*/}
mkpr feat/w1 "docs: add w1" "Closes #$i1"
t "ship: a pull request and a ship record that time out after they were written are made once" 0 "SHIPPED demo/app#" printf '%s\n' "$shipout"
t "ship: one pull request" 0 "1" sh -c "ls -d '$STUB_DIR'/pr/* | grep -c ."
t "ship: one ship record" 0 "1" sh -c "grep -c 'kit-ship: head=' '$STUB_DIR/pr/$PR/comments'"
W1=$PR; W1H=$H; mark
# A row links the issue: land.sh exits 3 for a closed issue that no row links.
printf '| %s09 | w one. Issue: https://github.com/demo/app/issues/%s | P1 | S | x | none | none | Open (2026-12-01) |\n' AB "$i1" >>"$F/notes/gaps.md"
git checkout -q -b feat/w2 origin/main; echo w2 >w2.txt; git add w2.txt; git commit -q -m "docs: add w2"; printf 'Row: AB02\n' >"$F/body-w2"
: >"$STUB_DIR/write-fails/pr-comment"
t "ship: a ship record that fails every time names the way to finish" 1 "its ship record could not be posted (three tries, each read back): run ship.sh again on feat/w2" sh "$tools/ship.sh" "docs: add w2" "$F/body-w2"
rm "${STUB_DIR:?}/write-fails/pr-comment"
t "ship: run again, it posts the record on the same pull request" 0 "is open already" sh "$tools/ship.sh" "docs: add w2" "$F/body-w2"
git checkout -q main
printf 'Verdict: ready\n\nRead by someone who did not write it.\n' >"$F/rvw"
: >"$STUB_DIR/write-timeout/pr-review"
t "post-review: a review that times out after it was posted is posted once" 0 "REVIEWED demo/app#$W1" sh "$tools/post-review.sh" "$W1" "$F/rvw"
t "post-review: one review" 0 "1" sh -c "grep -c . '$STUB_DIR/pr/$W1/reviews'"
: >"$STUB_DIR/write-fails/pr-review"
: >"$STUB_DIR/calls"
t "post-review: a review that fails every time names the command" 1 "the review could not be posted (three tries, each read back): post it by hand: gh pr review $W1 -R demo/app --comment --body-file $F/rvw" sh "$tools/post-review.sh" "$W1" "$F/rvw"
rm "${STUB_DIR:?}/write-fails/pr-review"
t "post-review: it was tried three times" 0 "3" sh -c "grep -c '^pr review $W1 ' '$STUB_DIR/calls'"
: >"$STUB_DIR/write-timeout/issue-close"; : >"$STUB_DIR/write-fails-once/pr-merge"
t "land: a merge call that fails once is made again, and a close that times out after it closed counts" 0 "LANDED $W1" sh "$tools/land.sh" "$W1" "$W1H" --no-main-run
present "land: the issue is closed by land" "issue demo/app#$i1: closed by land"
t "land: the issue was closed once" 0 "1" sh -c "grep -c '^issue close $i1 ' '$STUB_DIR/calls'"
i3=$("$KIT_GH" issue create -R demo/app -t w3); i3=${i3##*/}
mkpr feat/w3 "docs: add w3" "Closes #$i3"; W3=$PR; W3H=$H; mark
: >"$STUB_DIR/write-fails/issue-close"
t "land: a close that fails every time names the command" 3 "issue demo/app#$i3: NOT closed (three tries, each read back): close it by hand: gh issue close $i3 -R demo/app" sh "$tools/land.sh" "$W3" "$W3H" --no-main-run
rm "${STUB_DIR:?}/write-fails/issue-close"
: >"$STUB_DIR/write-timeout/issue-create"
t "issue-for-row: an issue that times out after it was opened is opened once and linked" 0 "row AB01: issue demo/app#" sh "$tools/issue-for-row.sh" AB01
t "issue-for-row: one issue with that title" 0 "1" sh -c "grep -lx 'AB01: First gap' '$STUB_DIR'/issue/*/title | grep -c ."
: >"$STUB_DIR/write-fails/issue-create"
t "issue-for-row: an issue that fails every time names the command" 1 "could not open the issue (three tries, each read back): open it by hand" sh "$tools/issue-for-row.sh" AB02
rm "${STUB_DIR:?}/write-fails/issue-create"

# ---------------------------------------------------------------- sync-check
# sc: the pull request, issue and release state is crafted straight into the stub's folders.
mpr() { d="$STUB_DIR/pr/$1"; mkdir -p "$d"; echo "$2" >"$d/head"; echo main >"$d/base"; echo t >"$d/title"; printf '%s\n' "$3" >"$d/body"; echo MERGED >"$d/state"; }
mis() { d="$STUB_DIR/issue/$1"; mkdir -p "$d"; echo "$2" >"$d/state"; printf '%s\n' "$3" >"$d/title"; }
fx sync
t "sync-check: a list with open rows and nothing else is in sync" 0 "in sync" sh "$tools/sync-check.sh"
t "sync-check: --summary prints one line" 0 "SUMMARY demo/app: in sync" sh "$tools/sync-check.sh" --summary
t "sync-check: an option it does not know" 2 "usage:" sh "$tools/sync-check.sh" --bogus
fx sync-dup
printf '| AB01 | Again | P2 | S | x | none | none | Open |\n' >>"$F/notes/gaps.md"
t "sync-check: one ID on two rows" 1 "duplicate-id AB01" sh "$tools/sync-check.sh"
fx sync-doneopen
sh "$tools/mark-row.sh" AB01 "done" "https://github.com/demo/app/pull/9." >/dev/null; sed -i.bak 's#| none | Done#| demo/app\#4 | Done#' "$F/notes/gaps.md"; mis 4 OPEN "AB01: First gap"
t "sync-check: a done row whose issue is open" 1 "done-row-open-issue AB01" sh "$tools/sync-check.sh"
fx sync-openclosed
sed -i.bak 's#| none | none | Open (2026-12-01) |$#| none | demo/app\#4 | Open (2026-12-01) |#;t' "$F/notes/gaps.md"; sed -i.bak 's#^| AB01 \(.*\)| none | none | Open#| AB01 \1| none | demo/app\#4 | Open#' "$F/notes/gaps.md"; mis 4 CLOSED "AB01: First gap"
t "sync-check: an open row whose issue is closed" 1 "open-row-closed-issue AB01" sh "$tools/sync-check.sh"
fx sync-alsolist
mis 5 OPEN "ZZ07: a row kept in another list"
printf '| ZZ07 | g | P1 | S | o | - | none | Open |\n' >"$F/notes/other.md"
printf '| `products.app.also_lists` | %s |\n' "$F/notes/other.md" >>"$KIT_ORG"
t "sync-check: an issue whose row is in a list named by also_lists is not reported" 0 "in sync" sh "$tools/sync-check.sh"
mis 6 OPEN "QQ09: a row in no list"
t "sync-check: also_lists does not hide an issue that has no row there" 1 "issue-without-row demo/app#6" sh "$tools/sync-check.sh"
sed 's#notes/other.md |#notes/missing.md |#' "$KIT_ORG" >"$KIT_ORG.also"
t "sync-check: also_lists that names no file is refused" 2 "also_lists" env KIT_ORG="$KIT_ORG.also" sh "$tools/sync-check.sh"
fx sync-alsospace
mis 5 OPEN "ZZ07: a row kept in a list whose path has spaces"
mkdir -p "$F/notes/my lists"
printf '| ZZ07 | g | P1 | S | o | - | none | Open |\n' >"$F/notes/my lists/other one.md"
printf '| ZZ08 | g | P1 | S | o | - | none | Open |\n' >"$F/notes/second.md"
printf '| `products.app.also_lists` | %s |\n' "$F/notes/my lists/other one.md" >>"$KIT_ORG"
t "sync-check: an also_lists path with spaces is one list, not several" 0 "in sync" sh "$tools/sync-check.sh"
mis 6 OPEN "ZZ08: a row kept in a second list"
sed "s#other one.md |#other one.md , $F/notes/second.md |#" "$KIT_ORG" >"$KIT_ORG.two"
t "sync-check: also_lists splits on commas only and trims around each name" 0 "in sync" env KIT_ORG="$KIT_ORG.two" sh "$tools/sync-check.sh"
fx sync-alsounreadable
printf '| ZZ07 | g | P1 | S | o | - | none | Open |\n' >"$F/notes/locked.md"
printf '| `products.app.also_lists` | %s |\n' "$F/notes/locked.md" >>"$KIT_ORG"
chmod 000 "$F/notes/locked.md"
if [ -r "$F/notes/locked.md" ]; then echo "skipped: the list stays readable for this user (root), so an unreadable also_lists list is not tested"
else t "sync-check: an also_lists list that cannot be read is NOT CHECKED, never in sync" 2 "NOT CHECKED (cannot read the list $F/notes/locked.md)" sh "$tools/sync-check.sh"; fi
chmod 600 "$F/notes/locked.md"
fx sync-noissuerow
mis 5 OPEN "Something nobody listed"
t "sync-check: an open issue no row links" 1 "issue-without-row demo/app#5" sh "$tools/sync-check.sh"
mis 5 OPEN "AB02: Second gap"
t "sync-check: an issue whose title names a row of the list is fine" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-case
printf '| AB09 | g Issue: https://github.com/Demo/App/issues/5 | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "Something"
t "sync-check: an issue address in another letter case links the issue" 0 "in sync" sh "$tools/sync-check.sh"
mpr 8 feat/c "Closes #5"
t "sync-check: a pull request that closes it is matched to the row" 1 "open-row-merged-pr AB09" sh "$tools/sync-check.sh"
fx sync-case2
printf '| AB09 | g | P1 | S | o | - | Demo/App#5 | Done (2026-12-02) |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "Something"
t "sync-check: a done row whose issue cell is in another letter case, issue open, printed as written" 1 "done-row-open-issue AB09: Demo/App#5 is open" sh "$tools/sync-check.sh"
fx sync-case3
sed 's#| `products.app.repo` | demo/app |#| `products.app.repo` | Demo/App |#' "$KIT_ORG" >"$KIT_ORG.c"; mv "${KIT_ORG:?}.c" "${KIT_ORG:?}"
printf '| AB09 | g | P1 | S | o | - | demo/app#5 | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "Something"; mis 6 OPEN "Nobody listed this"
t "sync-check: a repository written with capitals finds the issue of a row in lower case, and prints an issue as it writes the repository" 1 "issue-without-row Demo/App#6" sh "$tools/sync-check.sh"
absent "sync-check: the issue the row links is not reported" "Demo/App#5"
mpr 8 feat/c "Closes #5"
t "sync-check: a closing word with a repository written with capitals finds the row" 1 "open-row-merged-pr AB09" sh "$tools/sync-check.sh"
fx sync-hyphen
printf '| A-MV1 | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "A-MV1: an issue titled with a row ID that holds a hyphen"
t "sync-check: an issue whose title names a row ID with a hyphen is fine" 0 "in sync" sh "$tools/sync-check.sh"
mis 5 CLOSED "A-MV1: an issue titled with a row ID that holds a hyphen"
mpr 8 feat/x "Row: A-MV1"
t "sync-check: a merged pull request names a row ID with a hyphen that is still open" 1 "open-row-merged-pr A-MV1" sh "$tools/sync-check.sh"
fx sync-suffix
printf '| Q42 | g | P1 | S | o | - | none | Open |\n| Q42a | g | P1 | S | o | - | none | Open |\n| Q42b | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "Q42b: an issue titled with a row ID that has a lowercase letter after the number"
t "sync-check: an issue whose title names a row ID with a lowercase letter is fine" 0 "in sync" sh "$tools/sync-check.sh"
mis 5 OPEN "Q42bb: two letters after the number"
t "sync-check: two letters after the number are no row ID in an issue title" 1 "issue-without-row demo/app#5" sh "$tools/sync-check.sh"
mis 5 OPEN "Q42B: a capital after the number"
t "sync-check: a capital after the number is no row ID in an issue title" 1 "issue-without-row demo/app#5" sh "$tools/sync-check.sh"
mis 5 OPEN "About Q42b: the row ID is not at the start of the title"
t "sync-check: a row ID that is not at the start of an issue title does not link it" 1 "issue-without-row demo/app#5" sh "$tools/sync-check.sh"
mis 5 CLOSED "Q42b: an issue titled with a row ID that has a lowercase letter after the number"
mpr 8 feat/x "Row: Q42b"
t "sync-check: a merged pull request names a row ID with a lowercase letter that is still open" 1 "open-row-merged-pr Q42b" sh "$tools/sync-check.sh"
absent "sync-check: Q42 is not reported for a pull request that names Q42b" "open-row-merged-pr Q42:"
absent "sync-check: Q42a is not reported for a pull request that names Q42b" "open-row-merged-pr Q42a:"
mpr 9 feat/y "Prose only: Q42a and PR12a are mentioned, but no Row: line and no issue."
t "sync-check: a row ID in the prose of a pull request text is not a Row: line" 1 "merged-pr-without-row #9" sh "$tools/sync-check.sh"
# A row links every issue it names: all the "Issue: <address>" of its text, all the owner/repo#n of its issue cell.
fx sync-twotext
printf '| AB09 | g Issue: https://github.com/demo/app/issues/5 and Issue: https://github.com/demo/other/issues/6 | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
printf '| AB10 | h Issue: https://github.com/demo/app/issues/7 and Issue: https://github.com/Demo/App/issues/8 | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "Something"; mis 7 OPEN "Something else"; mis 8 OPEN "A third one"
printf '| `products.other.repo` | demo/other |\n| `products.other.shares_list_with` | app |\n' >>"$KIT_ORG"
mkdir -p "$STUB_DIR/repos/demo/other/issue/6" "$STUB_DIR/repos/demo/other/pr"; echo OPEN >"$STUB_DIR/repos/demo/other/issue/6/state"; echo t >"$STUB_DIR/repos/demo/other/issue/6/title"
t "sync-check: a row that names two issues in its text links both, in any letter case" 0 "in sync" sh "$tools/sync-check.sh"
mis 9 OPEN "Nobody listed this"
t "sync-check: an issue that no row names is still reported next to rows that name two" 1 "issue-without-row demo/app#9" sh "$tools/sync-check.sh"
absent "sync-check: the second issue of a row is not reported" "demo/app#8"
fx sync-twocell
printf '| AB09 | g | P1 | S | o | - | demo/app#5, Demo/App#6 | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "Something"; mis 6 OPEN "Something else"
t "sync-check: an issue cell that holds two issues links both" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-twostate
printf '| AB09 | g | P1 | S | o | - | demo/app#5 demo/app#6 | Done (2026-12-02): https://github.com/demo/app/pull/3 |\n| AB10 | h Issue: https://github.com/demo/app/issues/7 and Issue: https://github.com/demo/app/issues/8 | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
mis 5 CLOSED "Something"; mis 6 OPEN "Something else"; mis 7 CLOSED "Third"; mis 8 OPEN "Fourth"
t "sync-check: a done row is reported for the second of its issues that is open" 1 "done-row-open-issue AB09: demo/app#6 is open" sh "$tools/sync-check.sh"
absent "sync-check: the closed issue of a done row is not reported" "demo/app#5 is open"
absent "sync-check: an open row with one issue still open is not called closed" "open-row-closed-issue"
mis 8 CLOSED "Fourth"
t "sync-check: an open row whose issues are all closed is reported with both" 1 "open-row-closed-issue AB10: demo/app#7, demo/app#8 are closed" sh "$tools/sync-check.sh"
fx sync-twopr
printf '| AB09 | g Issue: https://github.com/demo/app/issues/5 and Issue: https://github.com/demo/app/issues/6 | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "Something"; mis 6 OPEN "Something else"
mpr 8 feat/c "Closes #6"
t "sync-check: a pull request that closes the second issue of a row is matched to the row" 1 "open-row-merged-pr AB09" sh "$tools/sync-check.sh"
# A pipe inside the gap text that is not written \| splits the row: the address is still found when the list has no issue cell.
fx sync-pipe
printf '| `products.app.columns` | 0,7 |\n' >>"$KIT_ORG"
printf '| ID | Gap | Priority | Size | Owner | Depends on | Status |\n|---|---|---|---|---|---|---|\n' >"$F/notes/gaps.md"
printf '| AB03 | pick a|b|c Issue: https://github.com/demo/app/issues/5 | P1 | S | o | none | Open |\n| AB04 | pick d\\|e Issue: https://github.com/demo/app/issues/6 | P1 | S | o | none | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "Something"; mis 6 OPEN "Something else"
t "sync-check: an issue named after an unescaped pipe in the gap text, in a list with no issue cell, is linked" 0 "in sync" sh "$tools/sync-check.sh"
mis 7 OPEN "Nobody listed this"
t "sync-check: an issue that no row names is still reported in that list" 1 "issue-without-row demo/app#7" sh "$tools/sync-check.sh"
absent "sync-check: the issue after the pipe is not reported" "demo/app#5"
# A row with as many cells as its table is read as before: an address in a cell other than the gap links nothing.
printf '| AB05 | g | P1 | S | o | Issue: https://github.com/demo/app/issues/8 | Open |\n' >>"$F/notes/gaps.md"
mis 8 OPEN "Something named in the Depends on cell"
t "sync-check: an address in the Depends on cell of a well-formed row is not a link of the row" 1 "issue-without-row demo/app#8" sh "$tools/sync-check.sh"
# The ID of a Row: line ends where an ID cannot go on: a letter, a digit or a hyphen after it makes it no ID.
fx sync-rowend
printf '| Q42 | g | P1 | S | o | - | none | Open |\n| Q42b | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
mpr 8 feat/x "Row: Q42bc"
t "sync-check: two letters after the number name no row in a pull request text" 1 "merged-pr-without-row #8" sh "$tools/sync-check.sh"
absent "sync-check: Row: Q42bc does not read Q42b" "open-row-merged-pr Q42b"
mpr 8 feat/x "Row: Q42B"
t "sync-check: a capital after the number names no row in a pull request text" 1 "merged-pr-without-row #8" sh "$tools/sync-check.sh"
absent "sync-check: Row: Q42B does not read Q42" "open-row-merged-pr Q42:"
mpr 8 feat/x "Row: Q42-1"
t "sync-check: a hyphen and a digit after the number name no row in a pull request text" 1 "merged-pr-without-row #8" sh "$tools/sync-check.sh"
mpr 8 feat/x "Row: Q42b, and more text"
t "sync-check: a row ID followed by a comma is read" 1 "open-row-merged-pr Q42b" sh "$tools/sync-check.sh"
mpr 8 feat/x "Row: Q42b."
t "sync-check: a row ID followed by a full stop is read" 1 "open-row-merged-pr Q42b" sh "$tools/sync-check.sh"
fx sync-pr
mpr 8 feat/x "Row: AB01"
t "sync-check: a merged pull request names a row that is still open" 1 "open-row-merged-pr AB01" sh "$tools/sync-check.sh"
sh "$tools/mark-row.sh" AB01 part "see https://github.com/demo/app/pull/8" >/dev/null
t "sync-check: the row records the pull request: in sync" 0 "in sync" sh "$tools/sync-check.sh"
mpr 9 feat/y "Nothing named here."
t "sync-check: a merged pull request that names no row" 1 "merged-pr-without-row #9" sh "$tools/sync-check.sh"
printf '| `products.app.since_pr` | 9 |\n' >>"$KIT_ORG"
t "sync-check: pull requests up to since_pr are not asked for a row" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-refs
t "sync-check: a row with an issue" 0 - sh "$tools/issue-for-row.sh" AB02
mpr 8 feat/r "Refs #1"
t "sync-check: a merged pull request that refers to the issue of an open row names it and is in sync" 0 "in sync" sh "$tools/sync-check.sh"
mpr 8 feat/r "Closes #1"
t "sync-check: a merged pull request that closes the issue of an open row is reported" 1 "open-row-merged-pr AB02" sh "$tools/sync-check.sh"
fx sync-partof
mpr 8 feat/p "Part-of: AB01"
t "sync-check: a merged Part-of pull request with the row still open is in sync" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-partof-issue
t "sync-check: a row with an issue" 0 - sh "$tools/issue-for-row.sh" AB02
mpr 8 feat/q "Part-of: #1"
t "sync-check: a merged Part-of #n pull request with the row still open is in sync" 0 "in sync" sh "$tools/sync-check.sh"
pa=AB # the prefix of the fixture: a sample row ID is put together here, so none stands in the file
fx sync-link
t "sync-check: a row with an issue" 0 - sh "$tools/issue-for-row.sh" "${pa}02"
mpr 8 feat/l "Part of #1"
t "sync-check: a merged pull request that takes part in the issue of an open row names it and is in sync" 0 "in sync" sh "$tools/sync-check.sh"
for x in 'Part of: #1' '- **Part of** #1' 'This is part of demo/app#1.' 'Part of https://github.com/demo/app/issues/1'; do
  mpr 8 feat/l "$x"
  t "sync-check: the part link is read: $x" 0 "in sync" sh "$tools/sync-check.sh"
done
fx sync-rownone
mpr 8 feat/n "$(printf 'Intro.\nRow: none, tooling only\n')"
t "sync-check: a merged pull request with Row: none and a reason names a row, as ship.sh reads it" 0 "in sync" sh "$tools/sync-check.sh"
mpr 8 feat/n "$(printf 'row: None. A reason after a full stop\n')"
t "sync-check: Row: none is read without regard to case and with a full stop" 0 "in sync" sh "$tools/sync-check.sh"
mpr 8 feat/n "$(printf 'Row: none\nMore text on the next line.\n')"
t "sync-check: Row: none with no reason on its line is still reported" 1 "merged-pr-without-row #8" sh "$tools/sync-check.sh"
mpr 8 feat/n "See Row: none, a reason that is not at the start of a line"
t "sync-check: Row: none inside a line is not the statement" 1 "merged-pr-without-row #8" sh "$tools/sync-check.sh"
mpr 8 feat/n "$(printf 'Row: nonexistent, reason\n')"
t "sync-check: a word that only starts with none is not none" 1 "merged-pr-without-row #8" sh "$tools/sync-check.sh"
fx sync-donepr
sh "$tools/mark-row.sh" AB02 "done" "finished" >/dev/null
t "sync-check: a done row that names no pull request" 1 "done-row-without-pr AB02" sh "$tools/sync-check.sh"
sh "$tools/mark-row.sh" AB02 "done" "no pull request: a note" >/dev/null
t "sync-check: 'no pull request' is a stated reason" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-doneprno
sh "$tools/mark-row.sh" AB02 "done" "finished" >/dev/null
printf '| `products.app.done_row_needs_pr` | no |\n' >>"$KIT_ORG"
t "sync-check: done_row_needs_pr no: a done row is not asked for a pull request" 0 "in sync" sh "$tools/sync-check.sh"
sed 's/done_row_needs_pr` | no |/done_row_needs_pr` | maybe |/' "$KIT_ORG" >"$KIT_ORG.bad"
t "sync-check: a done_row_needs_pr value that is not yes or no is refused" 2 "done_row_needs_pr" env KIT_ORG="$KIT_ORG.bad" sh "$tools/sync-check.sh"
fx sync-release
git tag -a v0.1.0 -m v0.1.0; git push -q origin v0.1.0
t "sync-check: a tag without a release entry" 1 "tag-without-release v0.1.0" sh "$tools/sync-check.sh"
mkdir -p "$STUB_DIR/release/v0.1.0"; printf 'Notes only.\n' >"$STUB_DIR/release/v0.1.0/notes"
t "sync-check: a release entry without a Rollback line" 1 "release-without-rollback v0.1.0" sh "$tools/sync-check.sh"
printf '| `products.app.since_release` | v0.0.9 |\n' >>"$KIT_ORG"
t "sync-check: since_release below the release still asks it for a Rollback line" 1 "release-without-rollback v0.1.0" sh "$tools/sync-check.sh"
sed 's/since_release` | v0.0.9 |/since_release` | v0.1.0 |/' "$KIT_ORG" >"$KIT_ORG.rel"
t "sync-check: releases up to since_release are not asked for a Rollback line" 0 "in sync" env KIT_ORG="$KIT_ORG.rel" sh "$tools/sync-check.sh"
sed 's/since_release` | v0.0.9 |/since_release` | newest |/' "$KIT_ORG" >"$KIT_ORG.rel"
t "sync-check: a since_release value that is not vX.Y.Z is refused" 2 "since_release" env KIT_ORG="$KIT_ORG.rel" sh "$tools/sync-check.sh"
for val in v0.1.0-rc1 v0.1.0.4 v0.1.0x 0.1.0 v0.1 v0.1.x "v0.1.0 beta"; do
  sed "s/since_release\` | v0.0.9 |/since_release\` | $val |/" "$KIT_ORG" >"$KIT_ORG.rel"
  t "sync-check: a since_release value of $val is refused, naming the setting" 2 "products.<name>.since_release is \"$val\"" env KIT_ORG="$KIT_ORG.rel" sh "$tools/sync-check.sh"
done
mkdir -p "$STUB_DIR/release/v0.1.0-rc1"; printf 'Notes only.\n' >"$STUB_DIR/release/v0.1.0-rc1/notes"
sed 's/since_release` | v0.0.9 |/since_release` | v0.1.0 |/' "$KIT_ORG" >"$KIT_ORG.rel"
t "sync-check: a release whose tag is not vX.Y.Z is asked for a Rollback line, never skipped by since_release" 1 "release-without-rollback v0.1.0-rc1" env KIT_ORG="$KIT_ORG.rel" sh "$tools/sync-check.sh"
rm -r "${STUB_DIR:?}/release/v0.1.0-rc1"
printf 'Notes.\n\nRollback: do it again.\n' >"$STUB_DIR/release/v0.1.0/notes"
t "sync-check: tag, release and rollback agree" 0 "in sync" sh "$tools/sync-check.sh"
t "sync-check: an unreadable list is NOT CHECKED, never in sync" 2 "NOT CHECKED" sh -c "rm \"${F:?}/notes/gaps.md\"; sh $tools/sync-check.sh"

# stale-pr: opr <n> <created> <newest commit date or -> <title>: an open pull request with those dates. KIT_DATE is 2026-12-07,
# so with the default of 7 days the cutoff is 2026-11-30: a pull request is stale when it was opened before that day and has
# no commit on or after it.
opr() { d="$STUB_DIR/pr/$1"; mkdir -p "$d"; echo "feat/p$1" >"$d/head"; echo main >"$d/base"; printf '%s\n' "$4" >"$d/title"; : >"$d/body"; echo OPEN >"$d/state"; echo "$2" >"$d/created"; [ "$3" = - ] || echo "$3" >"$d/commits"; }
fx sync-stale
t "sync-check: no open pull request, in sync, and it says what it cannot see" 0 "in sync (cannot see:" sh "$tools/sync-check.sh"
present "sync-check: the in-sync line names the commits-only blind spot of stale-pr" "stale-pr counts commits only"
opr 11 2026-11-01T10:00:00Z 2026-11-02T10:00:00Z "feat: old work"
t "sync-check: an old pull request with an old last commit is stale" 1 "stale-pr #11: opened 2026-11-01, last commit 2026-11-02: feat: old work" sh "$tools/sync-check.sh"
t "sync-check: the SUMMARY counts stale-pr" 1 "stale-pr=1" sh "$tools/sync-check.sh" --summary
absent "sync-check: a mismatch line does not claim to be in sync" "in sync"
opr 12 2026-11-01T10:00:00Z 2026-12-05T10:00:00Z "feat: old but active"
t "sync-check: an old pull request with a recent commit is not stale" 1 "stale-pr #11" sh "$tools/sync-check.sh"
absent "sync-check: a recent commit keeps an old pull request fresh" "stale-pr #12"
opr 13 2026-12-05T10:00:00Z - "feat: new, no commit read"
t "sync-check: a new pull request is not stale, whatever its commits" 1 "stale-pr #11" sh "$tools/sync-check.sh"
absent "sync-check: a pull request opened inside the window is not asked for its commits" "stale-pr #13"
opr 14 2026-11-01T10:00:00Z - "feat: old, no commit"
t "sync-check: an old pull request with no commit is stale" 1 "stale-pr #14: opened 2026-11-01, no commit: feat: old, no commit" sh "$tools/sync-check.sh"
opr 15 2026-11-30T23:00:00Z - "feat: opened on the cutoff day"
t "sync-check: opened on the cutoff day is not older than seven days" 1 "stale-pr #14" sh "$tools/sync-check.sh"
absent "sync-check: the cutoff day itself is inside the window" "stale-pr #15"
opr 16 2026-11-29T23:00:00Z - "feat: opened the day before"
t "sync-check: opened the day before the cutoff is stale" 1 "stale-pr #16" sh "$tools/sync-check.sh"
opr 17 2026-11-01T10:00:00Z 2026-11-30T00:00:00Z "feat: commit on the cutoff day"
t "sync-check: a commit on the cutoff day counts as an update" 1 "stale-pr #14" sh "$tools/sync-check.sh"
absent "sync-check: a commit on the cutoff day keeps it fresh" "stale-pr #17"
fx sync-stale-days
opr 21 2026-12-01T10:00:00Z 2026-12-02T10:00:00Z "feat: six days quiet"
t "sync-check: five quiet days is not stale by default" 0 "in sync" sh "$tools/sync-check.sh"
printf '| `products.app.stale_pr_days` | 3 |\n' >>"$KIT_ORG"
t "sync-check: stale_pr_days 3 makes it stale" 1 "stale-pr #21" sh "$tools/sync-check.sh"
sed 's/stale_pr_days` | 3 |/stale_pr_days` | 7 |/' "$KIT_ORG" >"$KIT_ORG.seven"
t "sync-check: stale_pr_days 7 is the default" 0 "in sync" env KIT_ORG="$KIT_ORG.seven" sh "$tools/sync-check.sh"
sed 's/stale_pr_days` | 3 |/stale_pr_days` | off |/' "$KIT_ORG" >"$KIT_ORG.off"
: >"$STUB_DIR/calls"
t "sync-check: stale_pr_days off reports nothing" 0 "in sync" env KIT_ORG="$KIT_ORG.off" sh "$tools/sync-check.sh"
present "sync-check: with stale_pr_days off the in-sync line says stale-pr is off" "stale-pr is off"
t "sync-check: with stale_pr_days off the open pull requests are not even read" 1 - grep -q "state open" "$STUB_DIR/calls"
for val in soon 0 -3 2.5; do
  sed "s/stale_pr_days\` | 3 |/stale_pr_days\` | $val |/" "$KIT_ORG" >"$KIT_ORG.bad"
  t "sync-check: a stale_pr_days value of $val is refused" 2 "stale_pr_days" env KIT_ORG="$KIT_ORG.bad" sh "$tools/sync-check.sh"
done
for val in 03 003; do
  sed "s/stale_pr_days\` | 3 |/stale_pr_days\` | $val |/" "$KIT_ORG" >"$KIT_ORG.zero"
  t "sync-check: a stale_pr_days value of $val is read as 3" 1 "stale-pr #21" env KIT_ORG="$KIT_ORG.zero" sh "$tools/sync-check.sh"
done
sed "s/stale_pr_days\` | 3 |/stale_pr_days\` | 00 |/" "$KIT_ORG" >"$KIT_ORG.bad"
t "sync-check: a stale_pr_days value of 00 is refused" 2 "stale_pr_days" env KIT_ORG="$KIT_ORG.bad" sh "$tools/sync-check.sh"
sed "s/stale_pr_days\` | 3 |/stale_pr_days\` | 07 |/" "$KIT_ORG" >"$KIT_ORG.zero"
t "sync-check: stale_pr_days 07 is seven days, not refused" 0 "in sync" env KIT_ORG="$KIT_ORG.zero" sh "$tools/sync-check.sh"
fx sync-stale-draft
opr 22 2026-11-01T10:00:00Z 2026-11-02T10:00:00Z "feat: a draft, quiet"
echo true >"$STUB_DIR/pr/22/draft"
t "sync-check: a draft pull request counts like any other" 1 "stale-pr #22" sh "$tools/sync-check.sh"
fx sync-stale-utc
opr 23 2026-11-30T23:00:00Z - "feat: opened on the cutoff day in UTC"
mkdir -p "$F/bin"; printf '#!/bin/sh\ncase $1 in -u) echo 2026-12-07 ;; *) echo 2026-12-08 ;; esac\n' >"$F/bin/date"; chmod +x "$F/bin/date"
t "sync-check: today is the UTC date, as the dates of the host are" 0 "in sync" env -u KIT_DATE PATH="$F/bin:$PATH" sh "$tools/sync-check.sh"
fx sync-stale-many
opr 41 2026-11-01T10:00:00Z - "feat: a long branch"
{ i=0; while [ $i -lt 100 ]; do echo 2026-11-02T10:00:00Z; i=$((i + 1)); done; i=0; while [ $i -lt 5 ]; do echo 2026-12-05T10:00:00Z; i=$((i + 1)); done; } >"$STUB_DIR/pr/41/commits"
t "sync-check: the newest commit of a pull request with more than 100 commits is the last one, not the 100th" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-stale-limit
i=1; while [ $i -le 3 ]; do opr $((50 + i)) 2026-12-06T10:00:00Z - "feat: new $i"; i=$((i + 1)); done
t "sync-check: three open pull requests under a limit of five are all read" 0 "in sync" env KIT_OPEN_PR_LIMIT=5 sh "$tools/sync-check.sh"
absent "sync-check: a list under its limit is not called cut" "only the newest"
t "sync-check: a list that reaches its limit says so in the line of what it cannot see" 0 "does not keep a pull request fresh; only the newest 3 open pull requests were read" env KIT_OPEN_PR_LIMIT=3 sh -c 'sh "$1" 2>/dev/null' x "$tools/sync-check.sh"
t "sync-check: a list that reaches its limit says so on stderr too" 0 "only the newest 3 open pull requests were read" env KIT_OPEN_PR_LIMIT=3 sh -c 'sh "$1" >/dev/null' x "$tools/sync-check.sh"
for val in abc 0 -2 1.5; do
  t "sync-check: a KIT_OPEN_PR_LIMIT of $val is refused" 2 "KIT_OPEN_PR_LIMIT is \"$val\"" env KIT_OPEN_PR_LIMIT=$val sh "$tools/sync-check.sh"
done
fx sync-stale-limit-stale
opr 50 2026-11-01T10:00:00Z - "feat: old"
opr 51 2026-12-06T10:00:00Z - "feat: new"
t "sync-check: a list under its limit with a stale pull request is reported without a cut note" 1 "stale-pr #50" env KIT_OPEN_PR_LIMIT=5 sh "$tools/sync-check.sh"
absent "sync-check: no cut note under the limit" "only the newest"
t "sync-check: a list that reaches its limit says so also when something is reported" 1 "only the newest 2 open pull requests were read" env KIT_OPEN_PR_LIMIT=2 sh "$tools/sync-check.sh"
fx sync-stale-beyond
opr 50 2026-12-06T10:00:00Z - "feat: new"
opr 51 2026-11-01T10:00:00Z - "feat: old, beyond the limit"
t "sync-check: a pull request beyond the limit is not read, and that is said" 0 "only the newest 1 open pull requests were read" env KIT_OPEN_PR_LIMIT=1 sh "$tools/sync-check.sh"
fx sync-stale-read
opr 31 2026-11-01T10:00:00Z 2026-11-02T10:00:00Z "feat: old"
: >"$STUB_DIR/open-pr-list-fails"
t "sync-check: unreadable open pull requests are NOT CHECKED, never in sync" 2 "NOT CHECKED (cannot read the open pull requests)" sh "$tools/sync-check.sh"
rm "${STUB_DIR:?}/open-pr-list-fails"; : >"$STUB_DIR/pr-commits-fail"
t "sync-check: unreadable commits of an old pull request are NOT CHECKED, never in sync" 2 "NOT CHECKED (cannot read the commits of pull request #31)" sh "$tools/sync-check.sh"

# release-not-known: the newest vX.Y.Z tag against a notice note in release_notice_dir and the files named by release_pin rows.
rel() { for v in "$@"; do git tag -a "$v" -m "$v"; git push -q origin "$v"; mkdir -p "$STUB_DIR/release/$v"; printf 'Notes.\n\nRollback: do it again.\n' >"$STUB_DIR/release/$v/notes"; done; }
pin() { mkdir -p "$STUB_DIR/contents/demo/site"; printf '%s\n' "$1" >"$STUB_DIR/contents/demo/site/package.json"; }
# The folder does not matter: every read is of the repository of the product (KIT_PRODUCT), not of origin here.
fx sync-tag-baseline
rel v0.1.0 v0.2.0
git tag -a v0.2.5 -m v0.2.5; git push -q origin v0.2.5
rm -r "${STUB_DIR:?}/release/v0.2.0"
printf '| `products.app.since_release` | v0.2.5 |\n' >>"$KIT_ORG"
t "sync-check: a tag up to since_release without a release entry is not reported" 0 "in sync" sh "$tools/sync-check.sh"
git tag -a v0.2.6 -m v0.2.6; git push -q origin v0.2.6
t "sync-check: a tag above since_release without a release entry is reported" 1 "tag-without-release v0.2.6" sh "$tools/sync-check.sh"
absent "sync-check: a tag at or below since_release is still not reported next to a newer one" "tag-without-release v0.2.5"
fx sync-elsewhere
rel v0.2.0
git tag -a v0.3.0 -m v0.3.0; git push -q origin v0.3.0
printf '| `products.app.release_pin.1` | demo/site\\|package.json\\|"app" |\n' >>"$KIT_ORG"
pin '"app": "0.2.0",'
git init -q --bare "$F/other.git"; git remote set-url origin "$F/other.git"
t "sync-check: a tag without a release is found from a checkout of another repository" 1 "tag-without-release v0.3.0" sh "$tools/sync-check.sh"
present "sync-check: a pin behind the newest tag is found from a checkout of another repository" "release-not-known v0.3.0: demo/site package.json pins 0.2.0"
fx sync-notags
t "sync-check: a repository with no tags is in sync, not an error" 0 "in sync" sh "$tools/sync-check.sh"
: >"$STUB_DIR/tags-read-fails"
t "sync-check: tags that cannot be read are NOT CHECKED, never in sync" 2 "NOT CHECKED (cannot read the tags of demo/app)" sh "$tools/sync-check.sh"
printf 'gh: Git Repository is empty. (HTTP 409)\n' >"$STUB_DIR/tags-read-fails"
t "sync-check: a repository with no commit has no tags: the check goes on" 0 "in sync" sh "$tools/sync-check.sh"
printf 'gh: Must have admin rights to Repository. (HTTP 403)\n' >"$STUB_DIR/tags-read-fails"
t "sync-check: another HTTP error on the tags is still NOT CHECKED" 2 "NOT CHECKED (cannot read the tags of demo/app)" sh "$tools/sync-check.sh"
printf 'gh: Conflict (HTTP 409)\n' >"$STUB_DIR/tags-read-fails"
t "sync-check: a 409 that is not the empty repository is still NOT CHECKED" 2 "NOT CHECKED (cannot read the tags of demo/app)" sh "$tools/sync-check.sh"

# A tool that acts on the checkout (push, tag, branch) refuses when origin is another GitHub repository than the product's.
fx origin-guard
printf 'Row: AB01\n' >"$F/text"; printf 'Notes.\n\nRollback: undo it.\n' >"$F/notes-ok"
git commit -q --allow-empty -m "docs: one more"
git remote set-url origin https://github.com/other/thing.git
t "ship: refuses when origin is another repository" 1 "origin here is other/thing, not demo/app" sh "$tools/ship.sh" "scripts: add s" "$F/text" --dry-run
t "release: refuses when origin is another repository" 1 "origin here is other/thing, not demo/app" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
t "land: refuses when origin is another repository" 1 "origin here is other/thing, not demo/app" sh "$tools/land.sh" 1 0123456789abcdef0123456789abcdef01234567 --dry-run
t "start-branch: refuses when origin is another repository" 1 "origin here is other/thing, not demo/app" sh "$tools/start-branch.sh" AB01 feat x --dry-run
t "check-commits: the default range refuses when origin is another repository" 1 "origin here is other/thing, not demo/app" sh "$tools/check-commits.sh"
t "check-commits: a range that is named is read whatever origin is" 0 "commits pass" sh "$tools/check-commits.sh" HEAD~1..HEAD
for u in https://github.com/demo/app.git git@github.com:demo/app.git https://github.com/Demo/App "$F/remote.git"; do
  git remote set-url origin "$u"
  t "need_origin: origin $u is the product's repository or cannot be compared" 0 - sh -c '. "$(dirname "$0")/lib.sh"; need_origin' "$tools/probe"
done
git remote set-url origin https://github.com/demo/app-cloud.git
t "need_origin: a repository whose name only starts like the product's is another repository" 1 "not demo/app" sh -c '. "$(dirname "$0")/lib.sh"; need_origin' "$tools/probe"
git remote remove origin
t "need_origin: no origin at all is refused" 1 "no origin" sh -c '. "$(dirname "$0")/lib.sh"; need_origin' "$tools/probe"

fx sync-notice
rel v0.1.0 v0.2.0
t "sync-check: with no notice or pin settings the newest tag is not asked for anything" 0 "in sync" sh "$tools/sync-check.sh"
present "sync-check: the in-sync line says release-not-known is off" "release-not-known is off"
mkdir -p "$F/notes/plans"
printf '| `products.app.release_notice_dir` | %s |\n' "$F/notes/plans" >>"$KIT_ORG"
t "sync-check: the newest tag has no notice note" 1 "release-not-known v0.2.0: no notice note for v0.2.0 in $F/notes/plans" sh "$tools/sync-check.sh"
t "sync-check: the SUMMARY counts release-not-known" 1 "release-not-known=1" sh "$tools/sync-check.sh" --summary
absent "sync-check: only the newest tag is asked for a notice" "release-not-known v0.1.0"
: >"$F/notes/plans/2026-12-07-v0-2-0-release.md"
t "sync-check: a note without notice in its name is no notice" 1 "release-not-known v0.2.0" sh "$tools/sync-check.sh"
: >"$F/notes/plans/2026-12-07-v0-20-0-consumer-notice.md"
t "sync-check: the notice of v0.20.0 is not the notice of v0.2.0" 1 "release-not-known v0.2.0" sh "$tools/sync-check.sh"
: >"$F/notes/plans/2026-12-07-v0-2-1-consumer-notice.md"
t "sync-check: the notice of v0.2.1 is not the notice of v0.2.0" 1 "release-not-known v0.2.0" sh "$tools/sync-check.sh"
: >"$F/notes/plans/2026-12-07-v0-2-0-consumer-notice.md"
t "sync-check: a notice note for the newest tag is known" 0 "in sync" sh "$tools/sync-check.sh"
present "sync-check: the in-sync line names what release-not-known reads" "release-not-known reads only the newest tag"
rm "${F:?}/notes/plans/2026-12-07-v0-2-0-consumer-notice.md"; : >"$F/notes/plans/2026-12-07-0-2-0-consumer-notice.md"
t "sync-check: a notice note may name the version without the v" 0 "in sync" sh "$tools/sync-check.sh"
sed 's#release_notice_dir` | [^ ]*plans |#release_notice_dir` | plans |#' "$KIT_ORG" >"$KIT_ORG.rel"
printf '| `org.notes_dir` | %s |\n' "$F/notes" >>"$KIT_ORG.rel"
t "sync-check: a relative release_notice_dir starts at org.notes_dir" 0 "in sync" env KIT_ORG="$KIT_ORG.rel" sh "$tools/sync-check.sh"
sed 's#release_notice_dir` | [^ ]*plans |#release_notice_dir` | nowhere |#' "$KIT_ORG" >"$KIT_ORG.rel"
t "sync-check: a release_notice_dir that is no folder is refused" 2 "release_notice_dir" env KIT_ORG="$KIT_ORG.rel" sh "$tools/sync-check.sh"
rm "${F:?}/notes/plans/2026-12-07-0-2-0-consumer-notice.md"
printf '| `products.app.since_release` | v0.2.0 |\n' >>"$KIT_ORG"
t "sync-check: a tag up to since_release is not asked for a notice" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-order
rel v0.9.0 v0.10.0
mkdir -p "$F/notes/plans"; : >"$F/notes/plans/2026-12-07-v0-10-0-consumer-notice.md"
printf '| `products.app.release_notice_dir` | %s |\n' "$F/notes/plans" >>"$KIT_ORG"
t "sync-check: the newest tag is the highest number, v0.10.0 above v0.9.0" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-pin
rel v0.2.0
printf '| `products.app.release_pin.1` | demo/site\\|package.json\\|"app" |\n' >>"$KIT_ORG"
pin '"app": "0.1.9",'
t "sync-check: a pin that names an older version" 1 "release-not-known v0.2.0: demo/site package.json pins 0.1.9" sh "$tools/sync-check.sh"
pin '"app": "0.2.0",'
t "sync-check: a pin that names the newest version is known" 0 "in sync" sh "$tools/sync-check.sh"
present "sync-check: the in-sync line names the pins it read" "the release_pin files"
pin '"other": "0.2.0",'
t "sync-check: a pin whose line is not in the file" 1 "demo/site package.json pins no version" sh "$tools/sync-check.sh"
rm "${STUB_DIR:?}/contents/demo/site/package.json"
t "sync-check: a pin file that cannot be read is reported, not skipped" 1 "demo/site package.json could not be read" sh "$tools/sync-check.sh"
pin '"app": "0.2.0",'
printf '| `products.app.release_pin.2` | demo/other\\|VERSION\\|^v |\n' >>"$KIT_ORG"
mkdir -p "$STUB_DIR/contents/demo/other"; printf 'v0.2.1\n' >"$STUB_DIR/contents/demo/other/VERSION"
t "sync-check: every pin is read, the second too" 1 "demo/other VERSION pins 0.2.1" sh "$tools/sync-check.sh"
absent "sync-check: a pin at the newest version is not listed" "demo/site package.json pins"
sed 's#demo/other\\|VERSION\\|^v#demo/other\\|VERSION#' "$KIT_ORG" >"$KIT_ORG.bad"
t "sync-check: a pin with two fields is refused" 2 "release_pin.2" env KIT_ORG="$KIT_ORG.bad" sh "$tools/sync-check.sh"
sed 's#demo/other\\|VERSION\\|^v#demo/other\\|VERSION\\|^v\\|x#' "$KIT_ORG" >"$KIT_ORG.bad"
t "sync-check: a pin with a pipe in its pattern is refused" 2 "release_pin.2" env KIT_ORG="$KIT_ORG.bad" sh "$tools/sync-check.sh"
sed 's#demo/other\\|VERSION\\|^v#other\\|VERSION\\|^v#' "$KIT_ORG" >"$KIT_ORG.bad"
t "sync-check: a pin whose repository is not owner/name is refused" 2 "release_pin.2" env KIT_ORG="$KIT_ORG.bad" sh "$tools/sync-check.sh"

fx sync-pin-baseline
rel v0.2.0
printf '| `products.app.since_release` | v0.2.0 |\n| `products.app.release_pin.1` | demo/site\\|package.json\\|"app" |\n' >>"$KIT_ORG"
mkdir -p "$F/notes/plans"; printf '| `products.app.release_notice_dir` | %s |\n' "$F/notes/plans" >>"$KIT_ORG"
pin '"app": "0.1.9",'
t "sync-check: a consumer that pins an older version is reported even when the newest tag is the since_release baseline" 1 "release-not-known v0.2.0: demo/site package.json pins 0.1.9" sh "$tools/sync-check.sh"
absent "sync-check: the notice is still not asked for at the baseline" "no notice note"
pin '"app": "0.2.0",'
t "sync-check: a consumer at the baseline version and no notice note is in sync" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-pin-below
rel v0.1.0 v0.2.0
printf '| `products.app.since_release` | v0.3.0 |\n| `products.app.release_pin.1` | demo/site\\|package.json\\|"app" |\n' >>"$KIT_ORG"
pin '"app": "0.1.9",'
t "sync-check: the pins are read against the newest tag also when since_release is above it" 1 "release-not-known v0.2.0: demo/site package.json pins 0.1.9" sh "$tools/sync-check.sh"

# ---------------------------------------------------------------- sync-check: the minimum release age
# put <path> <text>: a file of demo/app as `gh api repos/demo/app/contents/<path>` answers it. noage: no file at all.
# unread <path>: that file cannot be read (HTTP 502).
put() { mkdir -p "$STUB_DIR/contents/demo/app/$(dirname "$1")"; printf '%s\n' "$2" >"$STUB_DIR/contents/demo/app/$1"; }
noage() { rm -rf "${STUB_DIR:?}/contents"; rm -f "${STUB_DIR:?}/contents-fails"; }
unread() { echo "demo/app/$1" >"$STUB_DIR/contents-fails"; }
fx syncage
t "sync-check: no package.json and no README line is a missing release age" 0 'Minimum release age of demo/app: missing (no package.json, and README.md has no line "Minimum release age: 14 days")' sh "$tools/sync-check.sh"
present "sync-check: a missing release age is no mismatch" "SUMMARY demo/app: in sync"
put package.json '{"name": "app", "dependencies": {"left": "1.0.0"}}'
t "sync-check: a package.json with no setting anywhere is a missing release age" 0 "Minimum release age of demo/app: missing (no min-release-age in .npmrc, no npm_config_min_release_age in a workflow, no pnpm-workspace.yaml, no npmMinimalAgeGate in .yarnrc.yml, no minimumReleaseAge in bunfig.toml)" sh "$tools/sync-check.sh"
put README.md 'Minimum release age: 14 days'
t "sync-check: with a dependency in package.json a README line does not count" 0 "Minimum release age of demo/app: missing (no min-release-age" sh "$tools/sync-check.sh"
# pnpm
put pnpm-workspace.yaml "$(printf 'packages:\n  - "."\nminimumReleaseAge: 20160\nminimumReleaseAgeExclude:\n  - "@demo/*"')"
t "sync-check: pnpm-workspace.yaml with 20160 minutes passes" 0 "Minimum release age of demo/app: 20160 minutes in pnpm-workspace.yaml" sh "$tools/sync-check.sh"
t "sync-check: --summary keeps the release age line" 0 "Minimum release age of demo/app: 20160 minutes" sh "$tools/sync-check.sh" --summary
put pnpm-workspace.yaml 'minimumReleaseAge: "43200" # 30 days'
t "sync-check: a quoted value with a comment after it is read" 0 "Minimum release age of demo/app: 43200 minutes in pnpm-workspace.yaml" sh "$tools/sync-check.sh"
put pnpm-workspace.yaml 'minimumReleaseAge: 20159'
put .npmrc 'minimum-release-age=20160'
t "sync-check: one minute below 14 days is too low, and the pnpm file decides before .npmrc" 0 'Minimum release age of demo/app: too low (pnpm-workspace.yaml sets minimumReleaseAge to "20159"; the least is 20160 minutes, 14 days)' sh "$tools/sync-check.sh"
present "sync-check: a low release age is no mismatch" "SUMMARY demo/app: in sync"
put pnpm-workspace.yaml "$(printf '# minimumReleaseAge: 20160\ncatalog:\n  minimumReleaseAge: 20160')"
t "sync-check: a commented or nested key is not the setting, so pnpm's key in .npmrc decides" 0 "Minimum release age of demo/app: 20160 minutes in .npmrc (minimum-release-age)" sh "$tools/sync-check.sh"
put .npmrc 'minimum-release-age=14'
t "sync-check: pnpm's key in .npmrc is in minutes, so 14 is too low" 0 'Minimum release age of demo/app: too low (.npmrc sets minimum-release-age to "14"; the least is 20160 minutes, 14 days)' sh "$tools/sync-check.sh"
put .npmrc 'min-release-age=14'
t "sync-check: npm's key in a pnpm repository is set for npm, not for pnpm" 0 "Minimum release age of demo/app: set for npm, not for pnpm (.npmrc sets min-release-age; pnpm reads minimumReleaseAge in pnpm-workspace.yaml or minimum-release-age in .npmrc, in minutes)" sh "$tools/sync-check.sh"
rm "${STUB_DIR:?}/contents/demo/app/.npmrc"; put .github/workflows/ci.yml "$(printf 'env:\n  npm_config_min_release_age: 14\n')"
t "sync-check: npm's workflow env in a pnpm repository is set for npm, not for pnpm" 0 "Minimum release age of demo/app: set for npm, not for pnpm (.github/workflows/ci.yml sets npm_config_min_release_age;" sh "$tools/sync-check.sh"
noage; put package.json '{}'; put pnpm-lock.yaml "lockfileVersion: '9.0'"; put .npmrc 'min-release-age=14'
t "sync-check: a pnpm-lock.yaml alone makes it a pnpm repository" 0 "Minimum release age of demo/app: set for npm, not for pnpm (.npmrc sets min-release-age;" sh "$tools/sync-check.sh"
rm "${STUB_DIR:?}/contents/demo/app/.npmrc"
t "sync-check: a pnpm repository with no setting is missing" 0 "Minimum release age of demo/app: missing (a pnpm repository: no minimumReleaseAge in pnpm-workspace.yaml, no minimum-release-age in .npmrc)" sh "$tools/sync-check.sh"
# npm
noage; put .npmrc 'min-release-age=14'
t "sync-check: .npmrc with 14 days passes" 0 "Minimum release age of demo/app: 14 days in .npmrc" sh "$tools/sync-check.sh"
put .npmrc "$(printf '; min-release-age=30\nmin-release-age=30\nmin-release-age = 13')"
t "sync-check: in .npmrc the last setting wins, as npm reads it" 0 'Minimum release age of demo/app: too low (.npmrc sets min-release-age to "13"; the least is 14 days)' sh "$tools/sync-check.sh"
put .npmrc "$(printf 'min-release-age=14\n[other]\nmin-release-age=1')"
t "sync-check: a key under an ini section is not read" 0 "Minimum release age of demo/app: 14 days in .npmrc" sh "$tools/sync-check.sh"
put .npmrc 'min-release-age=14d'
t "sync-check: a value that is no whole number is too low" 0 'Minimum release age of demo/app: too low (.npmrc sets min-release-age to "14d"; the least is 14 days)' sh "$tools/sync-check.sh"
put .npmrc 'min-release-age=1\nSUMMARY'
t "sync-check: a value is printed as it is, a backslash is no escape" 0 'too low (.npmrc sets min-release-age to "1\nSUMMARY"; the least is 14 days)' sh "$tools/sync-check.sh"
noage; put package.json '{}'; put .github/workflows/ci.yml "$(printf 'env:\n  NPM_CONFIG_MIN_RELEASE_AGE: "14"\n')"
t "sync-check: a workflow env value passes as CI only, in any letter case" 0 "Minimum release age of demo/app: 14 days in .github/workflows/ci.yml, CI only (a local install does not read it)" sh "$tools/sync-check.sh"
noage; put package.json '{}'; put .github/workflows/a.yml "$(printf '    # npm_config_min_release_age: 30\nenv:\n  npm_config_min_release_age: 3')"; put .github/workflows/b.yaml "$(printf 'jobs:\n  t:\n    env:\n      npm_config_min_release_age: 21\n')"
t "sync-check: one workflow at 14 days or more passes, though another is lower" 0 "Minimum release age of demo/app: 21 days in .github/workflows/b.yaml, CI only" sh "$tools/sync-check.sh"
rm "${STUB_DIR:?}/contents/demo/app/.github/workflows/b.yaml"
t "sync-check: a workflow below 14 days is too low" 0 'Minimum release age of demo/app: too low (.github/workflows/a.yml sets npm_config_min_release_age to "3"; the least is 14 days)' sh "$tools/sync-check.sh"
put .github/workflows/notes.txt 'npm_config_min_release_age: 30'
t "sync-check: a file that is no workflow is not read" 0 "Minimum release age of demo/app: too low (.github/workflows/a.yml" sh "$tools/sync-check.sh"
noage; put package.json '{"dependencies": {"left": "1.0.0"}}'; put .github/workflows/ci.yml "$(printf 'jobs:\n  t:\n    steps:\n      - run: echo "npm_config_min_release_age: 30"\n    env:\n      X_NPM_CONFIG_MIN_RELEASE_AGE: 30\n')"
t "sync-check: the key inside a run line or in a longer name is no env key" 0 "Minimum release age of demo/app: missing (no min-release-age" sh "$tools/sync-check.sh"
# yarn and bun read their own file, never npm's setting
noage; put package.json '{"dependencies": {"left": "1.0.0"}}'; put .npmrc 'min-release-age=30'; put .yarnrc.yml "$(printf 'nodeLinker: node-modules\nnpmMinimalAgeGate: 14d # two weeks\n')"
t "sync-check: yarn's own setting with a unit passes" 0 "Minimum release age of demo/app: 14d in .yarnrc.yml (npmMinimalAgeGate" sh "$tools/sync-check.sh"
put .yarnrc.yml 'npmMinimalAgeGate: 20159'
t "sync-check: yarn's number is in minutes, and it decides before .npmrc" 0 'Minimum release age of demo/app: too low (.yarnrc.yml sets npmMinimalAgeGate to "20159"; the least is 20160 minutes, 14d)' sh "$tools/sync-check.sh"
put .yarnrc.yml 'npmMinimalAgeGate: "99 years"'
t "sync-check: a yarn value in another form is too low" 0 'Minimum release age of demo/app: too low (.yarnrc.yml sets npmMinimalAgeGate to "99"' sh "$tools/sync-check.sh"
rm "${STUB_DIR:?}/contents/demo/app/.yarnrc.yml"; put bunfig.toml "$(printf '[install]\nminimumReleaseAge = 1209600\n')"
t "sync-check: bun's own setting passes" 0 "Minimum release age of demo/app: 1209600 seconds in bunfig.toml" sh "$tools/sync-check.sh"
put bunfig.toml "$(printf '[install]\nminimumReleaseAge = 20160\n')"
t "sync-check: bun's number is in seconds" 0 'Minimum release age of demo/app: too low (bunfig.toml sets minimumReleaseAge to "20160"; the least is 1209600 seconds, 14 days)' sh "$tools/sync-check.sh"
unread .yarnrc.yml
t "sync-check: an unreadable .yarnrc.yml makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read .yarnrc.yml: HTTP 502)" sh "$tools/sync-check.sh"
unread bunfig.toml
t "sync-check: an unreadable bunfig.toml makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read bunfig.toml: HTTP 502)" sh "$tools/sync-check.sh"
# README
noage; put README.md "$(printf '# app\n\n- **Minimum release age:** 14 days, checked by hand.\n')"
t "sync-check: no package.json and a README line passes by hand" 0 "Minimum release age of demo/app: 14 days by hand (no package.json; README.md says so)" sh "$tools/sync-check.sh"
put README.md "$(printf '# app\n\n## Minimum release age: 21 days\n')"
t "sync-check: a README heading with the phrase passes by hand" 0 "Minimum release age of demo/app: 21 days by hand" sh "$tools/sync-check.sh"
put README.md 'Minimum release age: 7 days'
t "sync-check: a README line below 14 days is too low" 0 'Minimum release age of demo/app: too low (README.md says "7" days; the least is 14 days)' sh "$tools/sync-check.sh"
put README.md 'Minimum release age: 20160 minutes'
t "sync-check: a README line in another unit is an unknown unit" 0 'Minimum release age of demo/app: unknown unit (README.md says "20160 minutes"; write it in days: "Minimum release age: 14 days")' sh "$tools/sync-check.sh"
put README.md 'Minimum release age: 14'
t "sync-check: a README line with no unit is an unknown unit" 0 'Minimum release age of demo/app: unknown unit (README.md says "14 "' sh "$tools/sync-check.sh"
# package.json without dependencies: the README line counts
hand="Minimum release age of demo/app: 14 days by hand (package.json has no dependencies; README.md says so)"
noage; put README.md 'Minimum release age: 14 days'; put package.json '{"name": "app", "scripts": {"t": "true"}}'
t "sync-check: a package.json with no dependency field and a README line passes by hand" 0 "$hand" sh "$tools/sync-check.sh"
put package.json '{"dependencies": {}, "devDependencies": {}, "optionalDependencies": {}, "peerDependencies": {}, "workspaces": []}'
t "sync-check: empty dependency objects pass by hand" 0 "$hand" sh "$tools/sync-check.sh"
for f in dependencies devDependencies optionalDependencies peerDependencies; do
  put package.json "{\"$f\": {\"left\": \"1.0.0\"}}"
  t "sync-check: one entry in $f demands the real setting" 0 "Minimum release age of demo/app: missing (no min-release-age" sh "$tools/sync-check.sh"
done
put package.json '{"workspaces": ["packages/*"]}'
t "sync-check: workspaces demand the real setting" 0 "Minimum release age of demo/app: missing (no min-release-age" sh "$tools/sync-check.sh"
put package.json '{"dependencies": []}'
t "sync-check: an empty array in a dependency field demands the real setting" 0 "Minimum release age of demo/app: missing (no min-release-age" sh "$tools/sync-check.sh"
put package.json '{"devDependencies": null}'
t "sync-check: a dependency field that is no empty object demands the real setting" 0 "Minimum release age of demo/app: missing (no min-release-age" sh "$tools/sync-check.sh"
put package.json '{"name": "app",'
t "sync-check: an invalid package.json makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read package.json: " sh "$tools/sync-check.sh"
present "sync-check: and the in sync line names the invalid package.json case" "the minimum release age of demo/app is unknown"
put package.json '[]'
t "sync-check: a package.json that is no object makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read package.json: " sh "$tools/sync-check.sh"
put package.json ''
t "sync-check: an empty package.json makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read package.json: unexpected end of JSON input)" sh "$tools/sync-check.sh"
put package.json 'null'
t "sync-check: a package.json that is only null makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read package.json: " sh "$tools/sync-check.sh"
put package.json '{} {}'
t "sync-check: two JSON values in package.json make the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read package.json: invalid character" sh "$tools/sync-check.sh"
put package.json '{}'; rm "${STUB_DIR:?}/contents/demo/app/README.md"
t "sync-check: no dependencies and no README line is missing" 0 'Minimum release age of demo/app: missing (package.json has no dependencies, and README.md has no line "Minimum release age: 14 days")' sh "$tools/sync-check.sh"
# unreadable files
noage; unread pnpm-workspace.yaml
t "sync-check: an unreadable pnpm-workspace.yaml makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read pnpm-workspace.yaml: HTTP 502)" sh "$tools/sync-check.sh"
unread pnpm-lock.yaml
t "sync-check: an unreadable pnpm-lock.yaml makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read pnpm-lock.yaml: HTTP 502)" sh "$tools/sync-check.sh"
put package.json '{}'; unread .npmrc
t "sync-check: an unreadable .npmrc makes the release age unknown, and the exit code stays" 0 "Minimum release age of demo/app: unknown (cannot read .npmrc: HTTP 502)" sh "$tools/sync-check.sh"
present "sync-check: and the in sync line says it cannot see it" "the minimum release age of demo/app is unknown"
unread .github/workflows
t "sync-check: a workflow folder that cannot be read makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read .github/workflows: HTTP 502)" sh "$tools/sync-check.sh"
put .github/workflows/ci.yml 'on: push'; unread .github/workflows/ci.yml
t "sync-check: a workflow file that cannot be read makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read .github/workflows/ci.yml: HTTP 502)" sh "$tools/sync-check.sh"
noage; put package.json '{}'; put README.md 'Minimum release age: 14 days'; unread package.json
t "sync-check: an unreadable package.json makes the release age unknown, never by hand" 0 "Minimum release age of demo/app: unknown (cannot read package.json: HTTP 502)" sh "$tools/sync-check.sh"
rm "${STUB_DIR:?}/contents/demo/app/package.json"; unread README.md
t "sync-check: an unreadable README.md makes the release age unknown" 0 "Minimum release age of demo/app: unknown (cannot read README.md: HTTP 502)" sh "$tools/sync-check.sh"
noage; printf '| AB01 | Again | P2 | S | x | none | none | Open |\n' >>"$F/notes/gaps.md"
t "sync-check: a mismatch still exits 1 beside a missing release age" 1 "Minimum release age of demo/app: missing" sh "$tools/sync-check.sh"

# ---------------------------------------------------------------- fill-template, check-kit
fx fill
printf '| `org.name` | Acme Example Ltd |\n| `org.short_name` | Acme |\n' >>"$KIT_ORG"
printf 'Hello {{org.short_name}}, from {{org.name}}.\nNo key here.\n' >"$F/tpl"
t "fill-template: replaces every key" 0 "wrote" sh "$tools/fill-template.sh" "$F/tpl" "$F/out"
t "fill-template: the text reads as filled" 0 "Hello Acme, from Acme Example Ltd." cat "$F/out"
t "fill-template: never overwrites" 1 "exists already" sh "$tools/fill-template.sh" "$F/tpl" "$F/out"
printf 'Hello {{org.nothing}}.\n' >"$F/tpl2"
t "fill-template: a key with no value stops and names the key" 1 "org.nothing" sh "$tools/fill-template.sh" "$F/tpl2" "$F/out2"
t "fill-template: nothing was written for the missing key" 1 - test -e "$F/out2"
t "fill-template: one word is a usage error" 2 "usage:" sh "$tools/fill-template.sh" "$F/tpl"

# check-kit runs in a fresh git repository that holds a copy of the tools and a .gitignore.
fx kit
K=$F/kit; mkdir -p "$K/starter" && cp -R "${tools:?}" "${K:?}/starter/tools" && rm -rf "${K:?}/starter/tools/tests"
cp "$tools/../ORGANIZATION.example.md" "$K/starter/" 2>/dev/null || true
(cd "$K" && git init -q -b main && printf 'ORGANIZATION.md\n**/ORGANIZATION.md\n' >.gitignore && git add -A && git commit -q -m "docs: kit copy")
ck="$K/starter/tools/check-kit.sh"
t "check-kit: a clean copy passes" 0 "0 hits" sh "$ck"
printf 'x\n' >"$K/ORGANIZATION.md"; (cd "$K" && git add -f ORGANIZATION.md)
t "check-kit: a tracked ORGANIZATION.md fails" 1 "ORGANIZATION.md: the real organization file is tracked" sh "$ck"
(cd "$K" && git rm -q -f --cached ORGANIZATION.md); rm -f "${K:?}/ORGANIZATION.md"
printf '# a tool\nmail=%s\n' "ann@real""corp.io" >"$K/starter/tools/x.sh"
t "check-kit: an email address in a tool" 1 "x.sh:2: a email" sh "$ck"
absent "check-kit: the address is not printed" "corp.io"
printf '# a tool\nrepo=github.com/some''one/thing\n' >"$K/starter/tools/x.sh"
t "check-kit: a GitHub address in a tool" 1 "x.sh:2: a GitHub address" sh "$ck"
printf '# a tool\nhome=/Us''ers/zed/x\n' >"$K/starter/tools/x.sh"
t "check-kit: a home path in a tool" 1 "x.sh:2: a home path" sh "$ck"
printf '# a tool\nname="Secret Project Q"\n' >"$K/starter/tools/x.sh"
t "check-kit: a private word of ORGANIZATION.md in a tool" 1 "x.sh:2: the value of private.word.1 is hardcoded" sh "$ck"
printf '| `org.short_name` | Zorbalux |\n' >>"$KIT_ORG"
printf '# a tool\nname="Zorbalux"\n' >"$K/starter/tools/x.sh"
t "check-kit: a value of ORGANIZATION.md (a name) in a tool" 1 "x.sh:2: the value of org.short_name is hardcoded" sh "$ck"
rm -f "${K:?}/starter/tools/x.sh"
printf 'Zorbalux\n' >"$K/starter/AGENTS.example.md"
t "check-kit: a value of ORGANIZATION.md in a template" 1 "AGENTS.example.md:1: the value of org.short_name is hardcoded" sh "$ck"
rm -f "${K:?}/starter/AGENTS.example.md"
mkdir -p "$K/starter/notes/sub"; printf '# p\n' >"$K/starter/notes/plan.md"
printf '# i\n\nSee [[other]].\n' >"$K/starter/notes/index.md"
t "check-kit: a wikilink fails" 1 "index.md:3: a [[wikilink]]" sh "$ck"
printf '# i\n\n[gone](missing.md)\n' >"$K/starter/notes/index.md"
t "check-kit: a relative link to no file fails" 1 "index.md:3: the link missing.md points to no file" sh "$ck"
printf '# i\n\n[gone](plan.md#top)\n[also](sub/gone.md)\n' >"$K/starter/notes/index.md"
t "check-kit: a link with an anchor to a file that is there passes, one in a folder that lacks the file fails" 1 "index.md:4: the link sub/gone.md points to no file" sh "$ck"
printf '# i\n\n[ok](plan.md) [web](https://example.com/x) [top](#top) [dir](sub/) and `[[code]]` `[x](nofile.md)`\n\n```\n[[fenced]] [x](nofile.md)\n```\n' >"$K/starter/notes/index.md"
t "check-kit: good links, web links, anchors, code spans and fenced code pass" 0 "0 hits" sh "$ck"
printf '# i\n\n[x]: missing.md\n[y]: plan.md "title"\n[z]: <sub/>\n\n[use][x]\n' >"$K/starter/notes/index.md"
t "check-kit: a reference-style link to no file fails, one to a file that is there passes" 1 "index.md:3: the link missing.md points to no file" sh "$ck"
absent "check-kit: the good reference-style links are not reported" "plan.md"
printf '# i\n\n[out](../../../../../../../../../../../../../../../../../../../../../../../../etc/hosts) [out2](../../../../../../../../../../../../../../../../../../../../../../../../)\n' >"$K/starter/notes/index.md"
t "check-kit: a link that leaves the repository fails even when the target exists" 1 "leaves the repository" sh "$ck"
mkdir -p "$K/starter/notes/odd dir"; printf '# p\n' >"$K/starter/notes/odd dir/a name.md"; printf '# i\n\n[ok](odd%%20dir/a%%20name.md)\n' >"$K/starter/notes/index.md"
t "check-kit: a file name with a space is read, not a crash" 0 "0 hits" sh "$ck"
t "check-kit: a folder name with a space can be named on the command line" 0 "0 hits" sh "$ck" "$K/starter/notes/odd dir"
rm -rf "${K:?}/starter/notes"
printf '' >"$K/.gitignore"
t "check-kit: the name ORGANIZATION.md must be ignored" 1 "not in .gitignore" sh "$ck"
mkdir -p "$F/mynotes/sub dir"
printf '# My notes\n\nOur repository is github.com/demo/app and we mention Secret Project Q and jane@example.com.\n\n[plan](sub%%20dir/my%%20plan.md)\n' >"$F/mynotes/index.md"
printf '# plan\n\n[back](../index.md)\n' >"$F/mynotes/sub dir/my plan.md"
t "check-kit --notes: a person's own notes may name their repository and private words; only links are checked" 0 "0 hits" sh "$ck" --notes "$F/mynotes"
t "check-kit: the same notes as kit files do hit (the hardcoded rule is for kit files)" 1 "hardcoded" sh "$ck" "$F/mynotes"
printf '[gone](nothing.md) [[wiki]]\n' >>"$F/mynotes/sub dir/my plan.md"
t "check-kit --notes: a broken link in a note with a space in its name is found" 1 "my plan.md:4: the link nothing.md points to no file" sh "$ck" --notes "$F/mynotes"
present "check-kit --notes: and the wikilink" "a [[wikilink]]"
t "check-kit --notes: a folder is required" 2 "usage:" sh "$ck" --notes

# ---------------------------------------------------------------- the privacy gate: what it must not let through
sc() { sh "$tools/check-private.sh" "$@"; }
fx gate
printf '| `private.word.2` | `nightjar` |\n' >>"$KIT_ORG"
zw=$(printf '\342\200\213')
for n in "$(printf 'plan-\303\251.md')" "a name with spaces.md" "$(printf 'tab\tname.md')" 'quote"name.md' "$(printf 'new\nline.md')"; do
  printf 'about Secret Project Q\n' >"$n"
  t "gate: a file with an awkward name is still read" 1 "private word private.word.1" sc
  absent "gate: the hit does not print the word" "Secret Project"
  rm -f "${n:?}"
done
printf 'x\n' >nightjar-roadmap.md
t "gate: a file name that holds a private word" 1 "file name" sc
absent "gate: the name is not printed" "nightjar"
rm -f nightjar-roadmap.md
t "gate: a name string (a branch, a title) with a private word" 1 "private word private.word.2" sc --no-files --name "feat/nightjar-x"
absent "gate: the string is not printed" "nightjar"
t "gate: a clean name string" 0 "0 hits" sc --no-files --name "feat/greet"
printf 'about secret project q\n' >"$F/g-case"
t "gate: a word in other case" 1 "private word private.word.1" sc --no-files --file "$F/g-case"
printf 'about Sec%sret Project Q\n' "$zw" >"$F/g-zw"
t "gate: a zero-width character inside a word" 1 "private word private.word.1" sc --no-files --file "$F/g-zw"
printf 'about Secret Pro\nject Q\n' >"$F/g-nl"
t "gate: a word split by a line break" 1 "across a line break" sc --no-files --file "$F/g-nl"
printf 'about Secret Project\nQ\n' >"$F/g-nl2"
t "gate: a word with spaces split at a space by a line break" 1 "across a line break" sc --no-files --file "$F/g-nl2"
printf 'write to noreply@night''jar.com\n' >"$F/g-m1"
t "gate: a private word in a noreply domain" 1 "private word private.word.2" sc --no-files --file "$F/g-m1"
printf 'write to x@night''jar.example\n' >"$F/g-m2"
t "gate: a private word in an .example domain" 1 "private word private.word.2" sc --no-files --file "$F/g-m2"
printf 'write to nightjar@example.com\n' >"$F/g-m3"
t "gate: a private word in the local part of an example address" 1 "private word private.word.2" sc --no-files --file "$F/g-m3"
printf 'about Secret Project Q\n' | iconv -f UTF-8 -t UTF-16 >"$F/g-16"
t "gate: a UTF-16 file is read" 1 "private word private.word.1" sc --no-files --file "$F/g-16"
printf '\211PNG\r\n\032\n\0\0\0\rIHDR' >"$F/g-bin"
t "gate: a binary file is counted as not checked" 0 "1 binary files not checked" sc --no-files --file "$F/g-bin"
t "gate: --fail-on-binary fails on a binary file" 1 "not read as text" sc --no-files --fail-on-binary --file "$F/g-bin"
printf 'about Secret\302\240Project Q\n' >"$F/g-nbsp"
t "gate: a non-breaking space inside a listed word" 1 "private word private.word.1" sc --no-files --file "$F/g-nbsp"
printf 'about Secret   Project \t Q\n' >"$F/g-runs"
t "gate: a run of spaces and tabs inside a listed word" 1 "private word private.word.1" sc --no-files --file "$F/g-runs"
printf 'about Secret\343\200\200Project\342\200\203Q\n' >"$F/g-wide"
t "gate: an ideographic or em space inside a listed word" 1 "private word private.word.1" sc --no-files --file "$F/g-wide"
for cp in '\342\201\243' '\342\200\256' '\302\255' '\341\240\216' '\342\201\244' '\363\240\201\201' '\357\273\277' '\330\234'; do
  # shellcheck disable=SC2059  # the code point is an octal escape in the format on purpose
  printf "about Sec${cp}ret Project Q\n" >"$F/g-fmt"
  t "gate: an invisible format character inside a listed word" 1 "private word private.word.1" sc --no-files --file "$F/g-fmt"
done
printf 'about Secret Project Q\n' | iconv -f UTF-8 -t UTF-16LE >"$F/g-16le"
t "gate: UTF-16 little endian without a byte-order mark" 1 "private word private.word.1" sc --no-files --file "$F/g-16le"
printf 'about Secret Project Q\n' | iconv -f UTF-8 -t UTF-16BE >"$F/g-16be"
t "gate: UTF-16 big endian without a byte-order mark" 1 "private word private.word.1" sc --no-files --file "$F/g-16be"
printf 'about Secret Project Q\n' | gzip >"$F/g-gz.gz"
t "gate: a compressed file is counted as binary, not read" 0 "1 binary files not checked" sc --no-files --file "$F/g-gz.gz"
t "gate: --fail-on-binary fails on a compressed file" 1 "not read as text" sc --no-files --fail-on-binary --file "$F/g-gz.gz"
t "gate: --allow-binary names the binary files the repository really holds" 0 "0 hits" sc --no-files --fail-on-binary --allow-binary 'g-gz\.gz$' --file "$F/g-gz.gz"
t "gate: --allow-binary does not allow another binary file" 1 "not read as text" sc --no-files --fail-on-binary --allow-binary 'g-gz\.gz$' --file "$F/g-bin"
fx gate2
printf '| `private.word.2` | `(unclosed` |\n' >>"$KIT_ORG"
printf 'clean\n' >"$F/g-clean"
t "gate: a word that is not a valid regular expression fails" 1 "not a valid regular expression" sc --no-files --file "$F/g-clean"
fx gate3
printf '| `private.word.2` | `nightjar` |\n' >>"$KIT_ORG"
printf 'Row: AB01\n' >"$F/text"
git checkout -q -b feat/s origin/main; echo s >s.txt; git add s.txt; git commit -q -m "scripts: add s"
t "ship: a title that holds a private word is refused" 1 "private word private.word.2" sh "$tools/ship.sh" "scripts: nightjar release" "$F/text"
git branch -q -m feat/nightjar-s
t "ship: a branch name that holds a private word is refused" 1 "private word private.word.2" sh "$tools/ship.sh" "scripts: add s" "$F/text"
git checkout -q main
t "start-branch: a slug that holds a private word is refused" 1 "private word private.word.2" sh "$tools/start-branch.sh" "$(grep -m1 -oE '^\| AB[0-9]+' "$F/notes/gaps.md" | cut -c3-)" feat nightjar-x

# ---------------------------------------------------------------- unreadable visibility is treated as public
fx vis ""
touch "$STUB_DIR/repo-view-fails"
printf 'Verdict: ready\nSecret Project Q is named.\n' >"$F/rvpriv"
t "visibility: unreadable counts as public, so the privacy gate runs" 1 "private text" sh "$tools/post-review.sh" 1 "$F/rvpriv"
present "visibility: the tool says it could not read it" "could not read the visibility"
t "visibility: unreadable hides row IDs from branch names" 0 "branch feat/greet in" sh "$tools/start-branch.sh" AB01 feat greet
t "visibility: unreadable hides row IDs from issue titles" 0 "issue demo/app#1" sh "$tools/issue-for-row.sh" AB02
t "visibility: the issue title has no row ID" 0 "Second gap" cat "$STUB_DIR/issue/1/title"
absent "visibility: no ID in the title" "AB02"
rm -f "${STUB_DIR:?}/repo-view-fails"; echo WEIRD >"$STUB_DIR/visibility"
t "visibility: an answer that is not public, private or internal counts as unreadable" 1 "private text" sh "$tools/post-review.sh" 1 "$F/rvpriv"
echo PRIVATE >"$STUB_DIR/visibility"
t "visibility: a readable private repository skips the gate (then fails on the missing pull request)" 1 "Could not" sh -c "sh $tools/post-review.sh 1 $F/rvpriv 2>&1; echo Could not; exit 1"
absent "visibility: private text did not stop a private repository" "private text"

# ---------------------------------------------------------------- the ship record and what land trusts
fx rec
mkpr feat/r1 "scripts: add r1" "Row: AB01"; R1=$PR; RH=$H
t "ship: posts a record, as the logged-in user, naming head and rows" 0 "kit-ship: head=$RH" cat "$STUB_DIR/pr/$R1/comments"
t "ship: the record names the row" 0 "rows=AB01" cat "$STUB_DIR/pr/$R1/comments"
git checkout -q -b feat/r2 origin/main; echo 2 >r2.txt; git add r2.txt; git commit -q -m "scripts: add r2"
printf 'Closes https://github.com/other/thing/issues/9\n' >"$F/b-other"
t "ship: an issue in another repository is refused" 1 "another repository" sh "$tools/ship.sh" "scripts: add r2" "$F/b-other"
git checkout -q main
fx rec2
mkpr feat/e1 "docs: add e1" "Row: AB01"; E=$PR; EH=$H; mark
printf 'Row: AB02\nCloses other/thing#9\n' >"$STUB_DIR/pr/$E/body"
t "land: the rows come from the ship record, not from the text edited afterwards" 0 "LANDED $E" sh "$tools/land.sh" "$E" "$EH"
present "land: says the text changed after ship" "changed after ship"
t "land: the row of the record is done" 0 "Done (2026-12-07)" grep '^| AB01' "$F/notes/gaps.md"
t "land: the row only the edited text named stays open" 0 "Open (2026-12-01)" grep '^| AB02' "$F/notes/gaps.md"
t "land: no issue of another repository was closed" 1 - grep -q "issue close 9" "$STUB_DIR/calls"
fx rec4
mkpr feat/f1 "docs: add f1" "Row: AB01"; F1=$PR; F1H=$H; mark
"$KIT_GH" pr comment "$F1" -R demo/app -b "kit-ship: head=$F1H body=x rows=AB01 issues=other/thing#9" >/dev/null
t "land: an issue of another repository in a record is not closed" 3 "issue other/thing#9: in another repository, not closed" sh "$tools/land.sh" "$F1" "$F1H"
t "land: no issue close call went to another repository" 1 - grep -q "issue close 9" "$STUB_DIR/calls"
fx rec3
mkpr_raw feat/n1 "docs: add n1" "Row: AB01"; N1=$PR; N1H=$H; mark
t "land: no ship record and no review is refused" 1 "no ship record" sh "$tools/land.sh" "$N1" "$N1H"
echo other >"$STUB_DIR/login"
"$KIT_GH" pr comment "$N1" -R demo/app -b "kit-ship: head=$N1H body=x rows=AB02 issues=" >/dev/null
echo maintainer >"$STUB_DIR/login"
t "land: a record written by another login is not trusted" 1 "no ship record" sh "$tools/land.sh" "$N1" "$N1H"
printf 'Verdict: ready\n\nRead by someone else.\n' >"$F/rv"
mkdir -p "$STUB_DIR/perm"; echo write >"$STUB_DIR/perm/reviewer"
echo reviewer >"$STUB_DIR/login"; sh "$tools/post-review.sh" "$N1" "$F/rv" >/dev/null; echo maintainer >"$STUB_DIR/login"
t "land: a review without a ship record lands, but leaves the plan alone" 3 "no ship record: the plan is not updated" sh "$tools/land.sh" "$N1" "$N1H"
t "land: the row stayed open" 0 "Open (2026-12-01)" grep '^| AB01' "$F/notes/gaps.md"

fx rec5
mkpr_raw feat/n5 "docs: add n5" "Row: AB01"; N5=$PR; N5H=$H; mark
printf 'Verdict: ready\n\nRead.\n' >"$F/rv"
echo stranger >"$STUB_DIR/login"; sh "$tools/post-review.sh" "$N5" "$F/rv" >/dev/null; echo maintainer >"$STUB_DIR/login"
t "land: with no ship record, a review by an outside login is not enough" 1 "no ship record and no review" sh "$tools/land.sh" "$N5" "$N5H"
present "land: it says why the review did not count" "without write permission"

# ---------------------------------------------------------------- who reviewed
fx who
git checkout -q -b feat/big origin/main; i=1; while [ $i -le 50 ]; do echo "line $i" >>big.txt; i=$((i + 1)); done
git add big.txt; git commit -q -m "docs: a big text"
printf 'Row: AB01\n' >"$F/bigbody"
B=$(sh "$tools/ship.sh" "docs: a big text" "$F/bigbody" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p'); BH=$(sha .); git checkout -q main; H=$BH; mark
printf 'Verdict: ready\n\nRead.\n' >"$F/rv"
t "post-review: by the author, it says it cannot prove independence" 0 "you are the author of this pull request" sh "$tools/post-review.sh" "$B" "$F/rv"
t "land: a review by the author is accepted, with a note" 0 "the only review on this head is by the pull request's author" sh "$tools/land.sh" "$B" "$BH" --dry-run
printf '| `products.app.require_other_reviewer` | yes |\n' >>"$KIT_ORG"
t "land: require_other_reviewer refuses a review by the author" 1 "someone other than the author" sh "$tools/land.sh" "$B" "$BH" --dry-run
echo stranger >"$STUB_DIR/login"; sh "$tools/post-review.sh" "$B" "$F/rv" >/dev/null; echo maintainer >"$STUB_DIR/login"
t "land: a review by a login without write permission does not count, even as another login" 1 "without write permission" sh "$tools/land.sh" "$B" "$BH" --dry-run
mkdir -p "$STUB_DIR/perm"; echo write >"$STUB_DIR/perm/reviewer"
echo reviewer >"$STUB_DIR/login"; sh "$tools/post-review.sh" "$B" "$F/rv" >/dev/null; echo maintainer >"$STUB_DIR/login"
t "land: a review by a login with write permission passes the option" 0 "would squash-merge" sh "$tools/land.sh" "$B" "$BH" --dry-run
absent "land: no note when someone else read it" "only review"
fx many
printf '| `products.app.review_lines` | 100000 |\n' >>"$KIT_ORG"
git checkout -q -b feat/many origin/main; mkdir d; i=1; while [ $i -le 100 ]; do echo "$i" >"d/f$i.txt"; i=$((i + 1)); done
git add d; git commit -q -m "docs: many files"
printf 'Row: AB01\n' >"$F/manybody"
M2=$(sh "$tools/ship.sh" "docs: many files" "$F/manybody" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p'); H=$(sha .); git checkout -q main; mark
t "land: 100 or more changed files need a review" 1 "100 or more files" sh "$tools/land.sh" "$M2" "$H"
t "land: a pull request address is not a number" 1 "not a pull request number" sh "$tools/land.sh" "https://github.com/x/y/pull/1" "$H"
t "merge-when-green: a pull request address is not a number" 1 "not a pull request number" sh "$tools/merge-when-green.sh" "https://github.com/x/y/pull/1" "$H"
t "post-review: a pull request address is not a number" 1 "not a pull request number" sh "$tools/post-review.sh" "https://github.com/x/y/pull/1" "$F/rv"
fx req
mkpr feat/q1 "docs: add q1" "Row: AB01"; Q=$PR; QH=$H
printf '| `products.app.required_checks` | lint,test |\n' >>"$KIT_ORG"
echo "SUCCESS test" >"$STUB_DIR/checks/$QH"
t "merge-when-green: a named required check that is missing blocks the merge" 1 "required check lint never ran on $QH: was the job renamed or removed?" sh "$tools/merge-when-green.sh" "$Q" "$QH"
printf 'SUCCESS test\nSKIPPED lint\n' >"$STUB_DIR/checks/$QH"
t "merge-when-green: a named required check that was skipped is not a pass" 1 "required check lint is not passing" sh "$tools/merge-when-green.sh" "$Q" "$QH"
printf 'SUCCESS test\nFAILURE lint\n' >"$STUB_DIR/checks/$QH"
t "merge-when-green: a named required check that failed blocks the merge" 1 "not green" sh "$tools/merge-when-green.sh" "$Q" "$QH"
printf 'SUCCESS test\nSUCCESS lint\n' >"$STUB_DIR/checks/$QH"
t "merge-when-green: every named required check passing is enough" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$Q" "$QH" --dry-run
fx req2
mkpr feat/q3 "docs: add q3" "Row: AB01"; Q=$PR; QH=$H
printf '| `products.app.required_checks` | checks / starter, lint |\n' >>"$KIT_ORG"
printf 'SUCCESS checks / starter\nSUCCESS lint\n' >"$STUB_DIR/checks/$QH"
t "merge-when-green: a required check name with spaces matches whole" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$Q" "$QH" --dry-run
printf 'SUCCESS checks\nSUCCESS lint\n' >"$STUB_DIR/checks/$QH"
t "merge-when-green: a part of a required name is not the name" 1 "required check checks / starter never ran on $QH" sh "$tools/merge-when-green.sh" "$Q" "$QH"
fx onecheck
mkpr feat/q2 "docs: add q2" "Row: AB01"; Q=$PR; QH=$H; echo "SUCCESS test" >"$STUB_DIR/checks/$QH"
t "merge-when-green: without required_checks it warns that one check may not be all of them" 0 "set products.app.required_checks" sh "$tools/merge-when-green.sh" "$Q" "$QH" --dry-run
# The required checks GitHub names for the base must pass; every other check must not be red, and is waited for while
# it runs.
fx reqgh
mkpr feat/g1 "docs: add g1" "Row: AB01"; G=$PR; GH=$H
printf '[{"type":"pull_request"},{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"test"}]}}]\n' >"$STUB_DIR/rules"
printf 'SUCCESS test\nSUCCESS extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: the required check and every other check passed" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
present "merge-when-green: it says the required checks come from the rules of the base" "required checks from GitHub (the rules of main): test"
for s in FAILURE TIMED_OUT ACTION_REQUIRED STARTUP_FAILURE ERROR CANCELLED; do
  printf 'SUCCESS test\n%s extra\n' "$s" >"$STUB_DIR/checks/$GH"
  t "merge-when-green: a $s check that GitHub's rules do not require holds the merge" 1 "not green" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
  present "merge-when-green: the refusal names the $s check" "$s extra"
done
printf 'SUCCESS test\nPENDING stuck\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: a check that GitHub's rules do not require and that still runs is waited for" 1 "still running" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf 'SUCCESS test\nIN_PROGRESS stuck\n' >"$STUB_DIR/checks/$GH"; printf 'SUCCESS test\nSUCCESS stuck\n' >"$STUB_DIR/checks-next"
t "merge-when-green: the wait for a check that is not required ends when it passes" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf 'SUCCESS test\nIN_PROGRESS stuck\n' >"$STUB_DIR/checks/$GH"; printf 'SUCCESS test\nFAILURE stuck\n' >"$STUB_DIR/checks-next"
t "merge-when-green: a check that is not required and fails after the wait holds the merge" 1 "not green" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf 'FAILURE test\nSUCCESS extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: a red check that GitHub's rules require is refused" 1 "not green" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
present "merge-when-green: the refusal names the red required check" "FAILURE test"
printf 'PENDING test\nSUCCESS extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: a required check that still runs holds the merge" 1 "still running" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf 'SUCCESS extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: a required check that never reports, once every other check finished, stops the merge" 1 "required check test never ran on $GH: was the job renamed or removed?" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
: >"$STUB_DIR/calls"
t "merge-when-green: it stops at the second read, not at the time limit" 1 "never ran on" env KIT_TRIES=50 sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
t "merge-when-green: two reads of the checks, not fifty" 0 - sh -c "[ \$(grep -c '^pr checks' '$STUB_DIR/calls') = 2 ]"
printf 'PENDING extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: a required check that has not appeared while another check runs is waited for" 1 "required check test has not appeared after 3 reads" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf 'PENDING extra\n' >"$STUB_DIR/checks/$GH"; printf 'SUCCESS extra\nSUCCESS test\n' >"$STUB_DIR/checks-next"
t "merge-when-green: a required check that appears late is waited for" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf '| `products.app.min_checks` | 2 |\n' >>"$KIT_ORG"
printf 'SUCCESS test\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: min_checks does not apply when a check is required" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
sed -i.bak '/min_checks/d' "$KIT_ORG"
printf '[{"type":"pull_request"}]\n[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"test"}]}}]\n' >"$STUB_DIR/rules"
printf 'SUCCESS extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: a required check on the second page of the rules is read" 1 "required check test never ran on" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
present "merge-when-green: the second page names the source" "required checks from GitHub (the rules of main): test"
printf '[]\n' >"$STUB_DIR/rules"
printf '{"contexts":["test"],"checks":[{"context":"test","app_id":1}]}\n' >"$STUB_DIR/protection"
t "merge-when-green: the required checks of classic branch protection are read too" 1 "required check test never ran on" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
present "merge-when-green: it says they come from branch protection" "required checks from GitHub (the branch protection of main): test"
rm "${STUB_DIR:?}/protection"
# No required check anywhere (no rules, no branch protection, no required_checks): every check decides, as before.
printf 'SUCCESS test\nPENDING stuck\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: empty rules and no override keep every check deciding" 1 "still running" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
present "merge-when-green: it says no check is required and why" "no check is required, because GitHub names no required check for main and products.app.required_checks is not set"
printf 'SUCCESS test\nFAILURE extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: with no required check a red check holds the merge" 1 "not green" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf '| `products.app.required_checks` | test |\n' >>"$KIT_ORG"
printf 'SUCCESS extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: empty rules fall back to required_checks" 1 "required check test never ran on" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
present "merge-when-green: it says the override decides and why" "products.app.required_checks, because GitHub names no required check for main"
printf '[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"other"}]}}]\n' >"$STUB_DIR/rules"
printf 'gh: HTTP 502\n' >"$STUB_DIR/rules-fails"
printf 'SUCCESS test\nSUCCESS extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: a failed read of the rules stops the merge, also with required_checks" 1 "could not read the rules of main (gh: HTTP 502): try again. No merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
sed -i.bak '/required_checks/d' "$KIT_ORG"
t "merge-when-green: a failed read of the rules without an override stops the merge" 1 "could not read the rules of main (gh: HTTP 502): try again. No merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf '{"contexts":["test"]}\n' >"$STUB_DIR/protection"
t "merge-when-green: a failed read of the rules stops the merge, also when branch protection names checks" 1 "could not read the rules of main" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
rm "${STUB_DIR:?}/rules-fails" "${STUB_DIR:?}/protection"; printf '[]\n' >"$STUB_DIR/rules"
printf 'gh: Not Found (HTTP 404)\n' >"$STUB_DIR/protection-fails"
t "merge-when-green: branch protection it may not read is said, not taken for none" 1 "could not read the branch protection of main (gh: Not Found (HTTP 404)): try again. No merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
rm "${STUB_DIR:?}/protection-fails"
# A private repository on a free plan: GitHub answers 403 for the rules and for branch protection. No rules are known,
# so every check decides, and the tool says why.
printf 'gh: Upgrade to GitHub Pro or make this repository public to enable this feature. (HTTP 403)\n' >"$STUB_DIR/rules-fails"
printf 'gh: Upgrade to GitHub Pro or make this repository public to enable this feature. (HTTP 403)\n' >"$STUB_DIR/protection-fails"
t "merge-when-green: a 403 for the rules and branch protection is no rules known" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
present "merge-when-green: it says it read no rules because of the 403" "no check is required, because GitHub answered 403 for the rules of main and for the branch protection of main"
printf 'SUCCESS test\nFAILURE extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: after a 403 every check decides" 1 "not green" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
rm "${STUB_DIR:?}/protection-fails"; printf 'gh: HTTP 502\n' >"$STUB_DIR/protection-fails"
printf 'SUCCESS test\nSUCCESS extra\n' >"$STUB_DIR/checks/$GH"
t "merge-when-green: a 403 for the rules does not excuse a failed read of branch protection" 1 "could not read the branch protection of main (gh: HTTP 502)" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
rm "${STUB_DIR:?}/rules-fails" "${STUB_DIR:?}/protection-fails"
# Any other 403 stops the merge with its own reason: a rate limit, or a token without the right to read the rules.
printf 'gh: API rate limit exceeded for user ID 1. (HTTP 403)\n' >"$STUB_DIR/rules-fails"
t "merge-when-green: a 403 for a rate limit stops the merge" 1 "GitHub answered 403 for the rules of main: a rate limit (gh: API rate limit exceeded for user ID 1. (HTTP 403)): try again later. No merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
printf 'gh: Resource not accessible by personal access token (HTTP 403)\n' >"$STUB_DIR/rules-fails"
t "merge-when-green: a 403 for a token without the right stops the merge" 1 "could not read the rules of main: GitHub answered 403 (gh: Resource not accessible by personal access token (HTTP 403)): give the token the right to read it. No merge" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
rm "${STUB_DIR:?}/rules-fails"; printf 'gh: Resource not accessible by personal access token (HTTP 403)\n' >"$STUB_DIR/protection-fails"
t "merge-when-green: a 403 for branch protection that is not the plan answer stops the merge" 1 "could not read the branch protection of main: GitHub answered 403" sh "$tools/merge-when-green.sh" "$G" "$GH" --dry-run
rm "${STUB_DIR:?}/protection-fails"

# --without-check "<name>=<reason>": a check that is not required and never got a runner (cancelled, or queued with no
# runner and no step) passes only when the caller names it; the tool says so, and posts it on the pull request.
fx without
mkpr feat/w1 "docs: add w1" "Row: AB01"; WP=$PR; WPH=$H
printf '[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"test"}]}}]\n' >"$STUB_DIR/rules"
printf 'mac build\thttps://github.com/demo/app/actions/runs/5/job/77\ntest\thttps://github.com/demo/app/actions/runs/5/job/78\n' >"$STUB_DIR/links"
mkdir -p "$STUB_DIR/jobs"; touch "$STUB_DIR/checks-exit-8"
# job <name> <head sha> <status> <conclusion or ""> <runner id or null> <runner name or ""> <steps>: the job as GitHub
# answers it.
job() {
  jq -nc --arg n "$1" --arg h "$2" --arg s "$3" --arg c "$4" --argjson r "$5" --arg rn "$6" --argjson st "$7" \
    '{name: $n, head_sha: $h, status: $s, conclusion: (if $c == "" then null else $c end), runner_id: $r,
      runner_name: (if $rn == "" then null else $rn end), steps: [range($st) | {name: "a step", status: "completed"}]}' >"$STUB_DIR/jobs/77"
}
printf 'SUCCESS test\nQUEUED mac build\n' >"$STUB_DIR/checks/$WPH"; job "mac build" "$WPH" queued "" null "" 0
t "merge-when-green: a check that is not required and never got a runner holds the merge when nobody names it" 1 "still running" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run
t "merge-when-green: named with --without-check, a queued check with no runner and no step passes" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no macOS runner today"
present "merge-when-green: it says which check it passed and why" 'passes without the check "mac build", which never got a runner: no macOS runner today'
t "merge-when-green: a dry run posts nothing" 1 - grep -q "never got a runner" "$STUB_DIR/pr/$WP/comments"
t "merge-when-green: --without-check without a reason is a usage error" 2 "usage:" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build"
t "merge-when-green: --without-check with an empty reason is a usage error" 2 "usage:" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build="
t "merge-when-green: --without-check with an empty name is a usage error" 2 "usage:" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "=a reason"
t "merge-when-green: --without-check with no value is a usage error" 2 "usage:" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check
t "merge-when-green: naming a required check is refused" 1 '"test" is a required check' sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "test=flaky"
t "merge-when-green: naming a check that is not on the head is refused" 1 '"windows" is not a check on' sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner" --without-check "windows=no runner"
# Only the exact name: a part of it, another letter case or other spaces are another name, refused at the first read.
for nm in "mac" "Mac build" "mac build " " mac build" "mac  build" "build"; do
  t "merge-when-green: \"$nm\" is not the name \"mac build\"" 1 "\"$nm\" is not a check on $WPH" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "$nm=no runner"
done
: >"$STUB_DIR/calls"
t "merge-when-green: a name that is not a check is refused at the first read, without the wait" 1 '"mac" is not a check on' env KIT_TRIES=50 sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac=no runner"
t "merge-when-green: one read of the checks, not fifty" 0 - sh -c "[ \$(grep -c '^pr checks' '$STUB_DIR/calls') = 1 ]"
job "mac build" "$WPH" queued "" 3 "mac-1" 0
t "merge-when-green: a queued check that has a runner is refused" 1 '"mac build" got a runner or ran a step' sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
job "mac build" "$WPH" queued "" null "" 2
t "merge-when-green: a queued check that has run a step is refused" 1 '"mac build" got a runner or ran a step' sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
job "mac build" "$WPH" in_progress "" null "" 0
t "merge-when-green: a job that GitHub no longer calls queued is refused" 1 "is in_progress" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
job "mac build" 0000000000000000000000000000000000000000 queued "" null "" 0
t "merge-when-green: the job of another head is no proof" 1 "not the job of" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
job "windows" "$WPH" queued "" null "" 0
t "merge-when-green: the job of another check is no proof" 1 "not the job of" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
job "mac build" "$WPH" queued "" null "" 0
printf 'mac build\thttps://github.com/other/app/actions/runs/5/job/77\n' >"$STUB_DIR/links"
t "merge-when-green: a link to a job of another repository is no proof" 1 "its link is not a job of demo/app" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
printf 'mac build\thttps://ci.example.com/build/77\n' >"$STUB_DIR/links"
t "merge-when-green: a check that is not a job of GitHub Actions is refused" 1 "its link is not a job of demo/app" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
printf 'test\thttps://github.com/demo/app/actions/runs/5/job/78\n' >"$STUB_DIR/links"
t "merge-when-green: a check with no link is refused, and the refusal says so" 1 'cannot show that "mac build" never got a runner: its link is not a job of demo/app (no link)' sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
printf 'mac build\thttps://github.com/demo/app/actions/runs/5/job/77\n' >"$STUB_DIR/links"
rm "${STUB_DIR:?}/jobs/77"
t "merge-when-green: a job that cannot be read is no proof" 1 "could not read the job of" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
printf 'SUCCESS test\nCANCELLED mac build\n' >"$STUB_DIR/checks/$WPH"; job "mac build" "$WPH" completed cancelled 0 "" 0
t "merge-when-green: named, a cancelled check that never got a runner passes" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=cancelled before a runner took it"
job "mac build" "$WPH" completed cancelled 5 "mac-1" 4
t "merge-when-green: a cancelled check that had a runner is refused" 1 '"mac build" got a runner or ran a step' sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=cancelled"
# A job no runner took fails with no runner and no step.
printf 'SUCCESS test\nFAILURE mac build\n' >"$STUB_DIR/checks/$WPH"; job "mac build" "$WPH" completed failure 0 "" 0
t "merge-when-green: named, a failed check that no runner took passes" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=not acquired by a runner"
job "mac build" "$WPH" completed failure 5 "mac-1" 3
t "merge-when-green: a failed check that ran steps is refused" 1 '"mac build" got a runner or ran a step' sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=flaky"
for s in FAILURE SUCCESS IN_PROGRESS; do
  printf 'SUCCESS test\n%s mac build\n' "$s" >"$STUB_DIR/checks/$WPH"; job "mac build" "$WPH" queued "" null "" 0
  t "merge-when-green: naming a $s check is refused" 1 "\"mac build\" is $s" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
done
printf 'SUCCESS test\nQUEUED mac build\nFAILURE lint\n' >"$STUB_DIR/checks/$WPH"
t "merge-when-green: a named check does not let another red check pass" 1 "not green" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
printf '| `products.app.ci` | none |\n' >>"$KIT_ORG"
t "merge-when-green: --without-check with --no-ci is a usage error" 2 "usage:" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --no-ci --without-check "mac build=no runner"
sed -i.bak '/products.app.ci/d' "$KIT_ORG"
printf '[]\n' >"$STUB_DIR/rules"
printf 'SUCCESS test\nQUEUED mac build\n' >"$STUB_DIR/checks/$WPH"
t "merge-when-green: with no required check a named check that never got a runner passes too" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --dry-run --without-check "mac build=no runner"
printf '[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"test"}]}}]\n' >"$STUB_DIR/rules"
mkdir -p "$STUB_DIR/write-fails"; : >"$STUB_DIR/write-fails/pr-comment"
t "merge-when-green: a comment that cannot be posted stops the merge" 1 "could not post the checks passed without on pull request $WP (three tries, each read back): no merge" sh "$tools/merge-when-green.sh" "$WP" "$WPH" --without-check "mac build=no macOS runner today"
t "merge-when-green: nothing was merged when the comment failed" 0 "OPEN" cat "$STUB_DIR/pr/$WP/state"
rm "${STUB_DIR:?}/write-fails/pr-comment"
t "land: without the name the check holds the landing" 1 "NOT LANDED $WP: checks still running" sh "$tools/land.sh" "$WP" "$WPH" --no-main-run
t "land: --without-check without a reason is refused before the merge" 1 "usage:" sh "$tools/land.sh" "$WP" "$WPH" --no-main-run --without-check "mac build"
t "land: --without-check with no value is a usage error" 2 "usage:" sh "$tools/land.sh" "$WP" "$WPH" --without-check
t "land: lands with a named check that never got a runner and says so on the LANDED line" 0 "LANDED $WP" sh "$tools/land.sh" "$WP" "$WPH" --without-check "mac build=no macOS runner today"
present "land: the LANDED line names the check and the reason" 'without: "mac build" (no macOS runner today)'
t "land: the pull request has a comment that names the check and the reason" 0 'never got a runner: "mac build" (QUEUED): no macOS runner today' cat "$STUB_DIR/pr/$WP/comments"
present "land: the comment names the head" "merging $WPH"
t "land: the comment is posted once" 0 - sh -c "[ \$(grep -c 'merge-when-green: merging' '$STUB_DIR/pr/$WP/comments') = 1 ]"
t "merge-when-green: a check passed with --without-check is not run again" 0 "0" calls "run rerun"

# ---------------------------------------------------------------- merge-when-green: a check whose job never got a runner
# A check whose job was cancelled with no runner and no step is run again (gh run rerun <run> --failed), a set number of
# times, a set wait apart, whatever the check says of itself (GitHub may call it failure). Any other red check refuses.
fx unacq
printf '[{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"test"}]}}]\n' >"$STUB_DIR/rules"
printf 'test\thttps://github.com/demo/app/actions/runs/8/job/81\nmac build\thttps://github.com/demo/app/actions/runs/9/job/91\nlint\thttps://github.com/demo/app/actions/runs/9/job/92\n' >"$STUB_DIR/links"
mkdir -p "$STUB_DIR/jobs" "$F/bin"; printf '#!/bin/sh\necho "$1" >>"%s/sleeps"\n' "$F" >"$F/bin/sleep"; chmod +x "$F/bin/sleep"
# jobid <file> <name> <head sha> <status> <conclusion or ""> <runner id or null> <runner name or ""> <steps>: a job as
# GitHub answers it; its id is the name of the file.
jobid() {
  mkdir -p "${1%/*}"
  jq -nc --argjson i "${1##*/}" --arg n "$2" --arg h "$3" --arg s "$4" --arg c "$5" --argjson r "$6" --arg rn "$7" --argjson st "$8" \
    '{id: $i, name: $n, head_sha: $h, status: $s, conclusion: (if $c == "" then null else $c end), runner_id: $r,
      runner_name: (if $rn == "" then null else $rn end), steps: [range($st) | {name: "a step", status: "completed"}]}' >"$1"
}
# runof <run id> <job id> ...: the jobs of that run (runjobs/<run id>) are those jobs/<job id>.
runof() { r=$1; shift; mkdir -p "$STUB_DIR/runjobs"; (cd "$STUB_DIR/jobs" && jq -s '{jobs: .}' "$@") >"$STUB_DIR/runjobs/$r"; }
# unpr <n> <check state of mac build>: a new pull request whose "mac build" job (the only job of run 9 that is not
# green) was cancelled with no runner and no step; its first rerun makes every check green.
unpr() {
  git fetch -q origin; mkpr "feat/u$1" "docs: add u$1" "Row: AB01"; UP=$PR; UPH=$H
  printf 'SUCCESS test\n%s mac build\n' "$2" >"$STUB_DIR/checks/$UPH"
  jobid "$STUB_DIR/jobs/91" "mac build" "$UPH" completed cancelled 0 "" 0; runof 9 91
  rm -rf "${STUB_DIR:?}/rerun-next" "${STUB_DIR:?}/rerun-count"; x="$STUB_DIR/rerun-next/9/1"
  mkdir -p "$x/checks"; printf 'SUCCESS test\nSUCCESS mac build\n' >"$x/checks/$UPH"
  jobid "$x/job/91" "mac build" "$UPH" completed success 4 "mac-1" 5
  : >"$STUB_DIR/calls"; rm -f "${F:?}/sleeps"
}
unpr 1 FAILURE
t "merge-when-green: a failure check whose job never got a runner is run again, and merges once green" 0 "MERGED" env PATH="$F/bin:$PATH" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 7
present "merge-when-green: it says the rerun with its count, the limit and the wait" 'the checks "mac build" never got a runner (cancelled with no runner and no step). Run again, 1 of 6: gh run rerun 9 -R demo/app --failed; the checks are read again in 7 seconds'
t "merge-when-green: it ran the run again once, only its jobs that did not pass" 0 "1" calls "run rerun 9 -R demo/app --failed"
t "merge-when-green: it waited the time given before it read the checks again" 0 - grep -qx 7 "$F/sleeps"
t "merge-when-green: the pull request is merged" 0 "MERGED" cat "$STUB_DIR/pr/$UP/state"
unpr 2 CANCELLED
t "merge-when-green: a dry run says the rerun and runs nothing" 0 'dry-run: would run again the runs of "mac build", which never got a runner (gh run rerun 9 -R demo/app --failed), then squash-merge demo/app#'"$UP"' at '"$UPH"' once its checks are green' env PATH="$F/bin:$PATH" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --dry-run
t "merge-when-green: the dry run ran nothing again" 0 "0" calls "run rerun"
t "merge-when-green: at the limit of reruns it stops with the count" 1 'the checks "mac build" never got a runner, and their runs were run again 0 times, the limit (--reruns 0). Run them again later (gh run rerun 9 -R demo/app --failed)' sh "$tools/merge-when-green.sh" "$UP" "$UPH" --reruns 0 --rerun-wait 0
rm -rf "${STUB_DIR:?}/rerun-next"
t "merge-when-green: a run that stays without a runner is run again as many times as --reruns says, then refused" 1 "run again 2 times, the limit (--reruns 2)" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --reruns 2 --rerun-wait 0
present "merge-when-green: it said each rerun" "Run again, 2 of 2"
t "merge-when-green: it ran the run again twice" 0 "2" calls "run rerun 9"
: >"$STUB_DIR/calls"; jobid "$STUB_DIR/jobs/91" "mac build" "$UPH" completed failure 0 "" 0; printf 'SUCCESS test\nFAILURE mac build\n' >"$STUB_DIR/checks/$UPH"
t "merge-when-green: a failed job is not run again, also with no runner and no step" 1 "not green" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 0
t "merge-when-green: that run was not run again" 0 "0" calls "run rerun"
jobid "$STUB_DIR/jobs/91" "mac build" "$UPH" completed cancelled 5 "mac-1" 2; printf 'SUCCESS test\nCANCELLED mac build\n' >"$STUB_DIR/checks/$UPH"
t "merge-when-green: a job cancelled after it got a runner and ran steps is not run again" 1 "not green" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 0
t "merge-when-green: that run was not run again" 0 "0" calls "run rerun"
jobid "$STUB_DIR/jobs/91" "mac build" "$UPH" completed cancelled 0 "" 0; jobid "$STUB_DIR/jobs/92" lint "$UPH" completed failure 6 "lin-1" 3
printf 'SUCCESS test\nCANCELLED mac build\nFAILURE lint\n' >"$STUB_DIR/checks/$UPH"
t "merge-when-green: a run with a job that failed is not run again, though another job never got a runner" 1 "not green" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 0
t "merge-when-green: that run was not run again" 0 "0" calls "run rerun"
jobid "$STUB_DIR/jobs/91" "mac build" 0000000000000000000000000000000000000000 completed cancelled 0 "" 0; printf 'SUCCESS test\nCANCELLED mac build\n' >"$STUB_DIR/checks/$UPH"
t "merge-when-green: a job of another head is not run again" 1 "not green" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 0
t "merge-when-green: that run was not run again" 0 "0" calls "run rerun"
jobid "$STUB_DIR/jobs/91" "mac build" "$UPH" completed cancelled 0 "" 0; : >"$STUB_DIR/rerun-fails"
t "merge-when-green: a rerun GitHub refuses stops the tool with the command" 1 "the run 9 could not be run again: run it again by hand (gh run rerun 9 -R demo/app --failed). No merge" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 0
rm "${STUB_DIR:?}/rerun-fails"
# A red check beside it that cannot be proved holds the rerun: a link that is no job of this repository, a job that
# cannot be read.
: >"$STUB_DIR/calls"; printf 'SUCCESS test\nCANCELLED mac build\nFAILURE deploy\n' >"$STUB_DIR/checks/$UPH"; printf 'deploy\thttps://ci.example.com/build/5\n' >>"$STUB_DIR/links"
t "merge-when-green: a red check whose link is no job of this repository is not run again, nor is the run beside it" 1 "not green" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 0
t "merge-when-green: no run was run again" 0 "0" calls "run rerun"
: >"$STUB_DIR/calls"; printf 'SUCCESS test\nCANCELLED mac build\nCANCELLED linux build\n' >"$STUB_DIR/checks/$UPH"; printf 'linux build\thttps://github.com/demo/app/actions/runs/9/job/94\n' >>"$STUB_DIR/links"
t "merge-when-green: a red check whose job cannot be read is not run again, nor is the run beside it" 1 "not green" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 0
t "merge-when-green: no run was run again" 0 "0" calls "run rerun"
# Every job of the run decides, as in release.sh: gh run rerun --failed would also run a job named with
# --without-check that failed after its steps.
: >"$STUB_DIR/calls"; printf 'SUCCESS test\nCANCELLED mac build\nFAILURE lint\n' >"$STUB_DIR/checks/$UPH"; jobid "$STUB_DIR/jobs/92" lint "$UPH" completed failure 6 "lin-1" 3; runof 9 91 92
t "merge-when-green: a run whose job failed is not run again, though that job is named with --without-check" 1 '"lint" got a runner or ran a step' sh "$tools/merge-when-green.sh" "$UP" "$UPH" --rerun-wait 0 --without-check "lint=flaky"
t "merge-when-green: that run was not run again" 0 "0" calls "run rerun"
runof 9 91
t "merge-when-green: --reruns takes a whole number" 2 "--reruns is a whole number from 0 to 99, not x" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --dry-run --reruns x
t "merge-when-green: --rerun-wait takes a whole number of seconds" 2 "--rerun-wait is a whole number of seconds from 0 to 99999, not -5" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --dry-run --rerun-wait -5
t "merge-when-green: --reruns without a value is a usage error" 2 "usage:" sh "$tools/merge-when-green.sh" "$UP" "$UPH" --dry-run --reruns
unpr 3 CANCELLED; printf 'CANCELLED win build\n' >>"$STUB_DIR/checks/$UPH"; printf 'win build\thttps://github.com/demo/app/actions/runs/9/job/93\n' >>"$STUB_DIR/links"
jobid "$STUB_DIR/jobs/93" "win build" "$UPH" completed cancelled 0 "" 0; runof 9 91 93; printf 'SUCCESS win build\n' >>"$STUB_DIR/rerun-next/9/1/checks/$UPH"
t "merge-when-green: two checks of one run that never got a runner run it again once" 0 "MERGED" env PATH="$F/bin:$PATH" sh "$tools/merge-when-green.sh" "$UP" "$UPH"
present "merge-when-green: by default the limit is 6 rounds, 600 seconds apart" 'the checks "mac build", "win build" never got a runner (cancelled with no runner and no step). Run again, 1 of 6: gh run rerun 9 -R demo/app --failed; the checks are read again in 600 seconds'
t "merge-when-green: the run was run again once" 0 "1" calls "run rerun 9"
t "merge-when-green: it waited 600 seconds" 0 - grep -qx 600 "$F/sleeps"
unpr 4 CANCELLED
t "land: a check whose job never got a runner is run again, and the change lands" 0 "LANDED $UP" env PATH="$F/bin:$PATH" sh "$tools/land.sh" "$UP" "$UPH" --no-main-run --rerun-wait 9
present "land: it says the rerun with its count" 'the checks "mac build" never got a runner (cancelled with no runner and no step). Run again, 1 of 6: gh run rerun 9 -R demo/app --failed; the checks are read again in 9 seconds'
t "land: it ran the run again once" 0 "1" calls "run rerun 9 -R demo/app --failed"
t "land: --rerun-wait reached the wait" 0 - grep -qx 9 "$F/sleeps"
unpr 5 CANCELLED
t "land: --reruns reaches the wait, and the limit refuses" 1 "NOT LANDED $UP: the checks \"mac build\" never got a runner, and their runs were run again 0 times, the limit (--reruns 0)" env PATH="$F/bin:$PATH" sh "$tools/land.sh" "$UP" "$UPH" --no-main-run --reruns 0
t "land: --reruns without a value is a usage error" 2 "usage:" sh "$tools/land.sh" "$UP" "$UPH" --reruns
# The checks are green at the wait, and a job loses its runner before the merge step reads them: no rerun after the
# reviews were read, the merge step refuses.
unpr 6 CANCELLED; cp "${STUB_DIR:?}/checks/$UPH" "${STUB_DIR:?}/checks-next"; printf 'SUCCESS test\nSUCCESS mac build\n' >"$STUB_DIR/checks/$UPH"
t "land: a check that loses its runner after the wait is not run again by the merge step" 1 "NOT LANDED $UP: the checks \"mac build\" never got a runner, and their runs were run again 0 times, the limit (--reruns 0)" env PATH="$F/bin:$PATH" sh "$tools/land.sh" "$UP" "$UPH" --no-main-run
t "land: that run was not run again" 0 "0" calls "run rerun"

# ---------------------------------------------------------------- release: recovery
fx rel2
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"  # these tags come from commits pushed straight to main
printf '## v0.1.0\n\n- A thing.\n\nRollback: install v0.0.0 again.\n' >"$F/notes-ok"
mkdir -p "$STUB_DIR/write-fails"; : >"$STUB_DIR/write-fails/release-create"
t "release: a failed release entry says the tag is on origin and how to recover" 1 "the release entry failed (three tries, each read back)" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
present "release: it ends with what origin shows of the tag" "tag v0.1.0 exists on origin at $(git rev-parse HEAD)"
present "release: it names the command to write the entry by hand" "gh release create v0.1.0"

# ---------------------------------------------------------------- columns: a list with other cells
fx cols
cat >"$F/notes/gaps.md" <<'ROWS'
# Planned work

| ID | Gap | Priority | Size | Owner | Depends on | First step |
|---|---|---|---|---|---|---|
| AB01 | First gap. Issue: https://github.com/demo/app/issues/1 | P1 | S | x | none | Open (2026-12-01) |
| AB07 | Done gap | P2 | S | x | none | Done (2026-12-02): finished |
ROWS
t "columns: without the setting no row of a 7-cell list is found, so the next ID is the first" 0 "AB01" sh "$tools/next-id.sh" --peek
printf '| `products.app.columns` | 0,7 |\n' >>"$KIT_ORG"
t "columns: with the setting the next ID follows the highest" 0 "AB08" sh "$tools/next-id.sh" --peek
t "columns: rows reads the status cell and an empty issue" 0 "AB07	done		Done (2026-12-02): finished" sh -c '. "$(dirname "$0")/lib.sh"; rows' "$tools/probe"
t "columns: mark-row writes the status cell" 0 "row AB01: Done" sh "$tools/mark-row.sh" AB01 "done" "https://github.com/demo/app/pull/7"
t "columns: the row keeps 7 cells and the old status" 0 "| AB01 | First gap. Issue: https://github.com/demo/app/issues/1 | P1 | S | x | none | Done (2026-12-07): https://github.com/demo/app/pull/7 Earlier: Open (2026-12-01) |" grep '^| AB01' "$F/notes/gaps.md"
t "columns: add-row writes the next ID" 0 "AB08" sh "$tools/add-row.sh" "New one"
t "columns: the new row has 7 cells and no issue cell" 0 "| AB08 | New one | P2 | S | not assigned | none | Open (2026-12-07) |" grep '^| AB08' "$F/notes/gaps.md"
t "columns: an issue cell cannot be set when the list has none" 1 "no issue cell" sh -c '. "$(dirname "$0")/lib.sh"; set_cell AB01 issue x' "$tools/probe"
printf '| `products.app.columns` | seven |\n' >>"$KIT_ORG"
t "columns: a bad value names the key" 1 "products.app.columns is" sh "$tools/next-id.sh" --peek
fx cols8
t "columns: the default is the 8-cell layout" 0 "AB03" sh "$tools/next-id.sh" --peek
printf '| AB03 | Wide | P2 | S | x | none | none | Done | extra |\n' >>"$F/notes/gaps.md"
t "columns: a cell after the status cell is not the status" 0 "AB03	done	none	Done" sh -c '. "$(dirname "$0")/lib.sh"; rows | grep "^AB03"' "$tools/probe"
printf '| `products.app.columns` | 7,9 |\n' >>"$KIT_ORG"
t "columns: an issue and a status cell are read where the setting says" 0 "AB03	open	none	extra" sh -c '. "$(dirname "$0")/lib.sh"; rows | grep "^AB03"' "$tools/probe"

# ---------------------------------------------------------------- row forms, the date from which a row is required, the squash text
# nb <branch> <title>: a branch off origin/main with one commit, checked out.
nb() { slug=${1#*/}; git checkout -q -b "$1" origin/main; echo "$1" >"file-$slug.txt"; git add "file-$slug.txt"; git commit -q -m "$2"; }
fx rf
nb feat/rf0 "docs: add rf0"
printf 'Row: none\n' >"$F/b1"; t "ship: 'Row: none' without a reason is refused" 1 "needs a reason" sh "$tools/ship.sh" "docs: add rf0" "$F/b1"
printf 'Row: please\n' >"$F/b2"; t "ship: a Row: line that names nothing is refused" 1 "names no row ID (and a Row: line not 'none')" sh "$tools/ship.sh" "docs: add rf0" "$F/b2"
printf 'Row: AB01\nRow: none, a chore\n' >"$F/b3"; t "ship: a row and 'none' together are refused" 1 "a row and 'none'" sh "$tools/ship.sh" "docs: add rf0" "$F/b3"
printf 'Row: AB99 part\n' >"$F/b4"; t "ship: a part row that is not in the list is refused" 1 "names row AB99" sh "$tools/ship.sh" "docs: add rf0" "$F/b4"
printf 'Row: AB01 part\n' >"$F/b5"; t "ship: 'Row: <ID> part' is accepted" 0 "row AB01 (part)" sh "$tools/ship.sh" "docs: add rf0" "$F/b5"
t "ship: the record names the part row, not a done row" 0 "rows= part=AB01 none=no" cat "$STUB_DIR/pr/1/comments"
nb feat/rf1 "docs: add rf1"
printf 'Row: none, a chore\n' >"$F/b6"; t "ship: 'Row: none, <reason>' is accepted" 0 "SHIPPED demo/app#2" sh "$tools/ship.sh" "docs: add rf1" "$F/b6"
t "ship: the record says none" 0 "rows= part= none=yes" cat "$STUB_DIR/pr/2/comments"
nb feat/rf2 "docs: add rf2"
printf 'Row: AB01\nRow: AB02 part\n' >"$F/b7"; t "ship: done and part rows in one text" 0 "SHIPPED demo/app#3" sh "$tools/ship.sh" "docs: add rf2" "$F/b7"
t "ship: the record keeps them apart" 0 "rows=AB01 part=AB02 none=no" cat "$STUB_DIR/pr/3/comments"
nb feat/rf3 "docs: add rf3"
printf 'Closes #5\n' >"$F/b8"
printf '| `products.app.row_required_from` | 2026-12-01 |\n' >>"$KIT_ORG"
t "ship: from the date, a text without a Row: line is refused, even with an issue" 1 "required since 2026-12-01" sh "$tools/ship.sh" "docs: add rf3" "$F/b8"
printf 'No row.\n' >"$F/b9"
t "ship: from the date, the refusal tells how to say no row" 1 "Row: none, <reason>" sh "$tools/ship.sh" "docs: add rf3" "$F/b9"
printf '| `products.app.row_required_from` | 2027-01-01 |\n' >>"$KIT_ORG"
t "ship: before the date, no row and no issue is still refused" 1 "names no row and no issue" sh "$tools/ship.sh" "docs: add rf3" "$F/b9"
printf 'Closes #5\n' >"$F/b10"
t "ship: before the date, a text without a Row: line only warns" 0 "no 'Row: <ID>' line" sh "$tools/ship.sh" "docs: add rf3" "$F/b10"
t "ship: before the date the pull request is opened" 0 "SHIPPED demo/app#4" sh "$tools/ship.sh" "docs: add rf3" "$F/b10"
printf 'Row: AB01\r\nRow: AB02 part\r\n' >"$F/b11"
t "ship: a text with CRLF line ends is read" 0 "row AB02 (part)" sh "$tools/ship.sh" "docs: add rf3" "$F/b11"
printf 'Row: AB01 part, AB02\n' >"$F/b12"
t "ship: part applies to the ID before it only" 0 "row AB02 row AB01 (part)" sh "$tools/ship.sh" "docs: add rf3" "$F/b12"
t "ship: the record has AB01 as part and AB02 as done" 0 "rows=AB02 part=AB01" tail -1 "$STUB_DIR/pr/4/comments"
printf '| `products.app.row_required_from` | soon |\n' >>"$KIT_ORG"
t "ship: a date that is not YYYY-MM-DD is refused" 1 "row_required_from" sh "$tools/ship.sh" "docs: add rf3" "$F/b9"
git checkout -q main
# land follows the forms of the record
fx rf2
mkpr feat/rp "docs: add rp" "Row: AB01 part"; P=$PR; PH=$H; mark
t "land: a part row is marked part done" 0 "row AB01: part done" sh "$tools/land.sh" "$P" "$PH" --no-main-run
t "land: a part row is not Done in the list" 0 "Part done (2026-12-07): https://github.com/demo/app/pull/$P" grep '^| AB01' "$F/notes/gaps.md"
mkpr feat/rq "docs: add rq" "Row: AB01 part
Row: AB02"; P=$PR; PH=$H; mark
t "land: done and part rows of one record" 0 "row AB02: done" sh "$tools/land.sh" "$P" "$PH" --no-main-run
present "land: the other row is part done" "row AB01: part done"
t "land: the done row says Done" 0 "Done (2026-12-07)" grep '^| AB02' "$F/notes/gaps.md"
mkpr feat/rn "docs: add rn" "Row: none, a chore"; P=$PR; PH=$H; mark
t "land: 'none' marks nothing and says so" 0 "row none: nothing to mark" sh "$tools/land.sh" "$P" "$PH" --no-main-run
fx rf3
t "land: an issue linked to the row" 0 - sh "$tools/issue-for-row.sh" AB01
mkpr feat/ri "docs: add ri" "Row: AB01 part
Closes #1"; P=$PR; PH=$H; mark
t "land: a part row that its closed issue links stays part done" 0 "row AB01: part done" sh "$tools/land.sh" "$P" "$PH" --no-main-run
absent "land: the linked issue does not mark the part row done" "row AB01: done"
# Part-of: ships part of a row; the row and its issue stay open, and the text refers to the issue without closing it.
fx partof
t "partof: an issue linked to the row" 0 - sh "$tools/issue-for-row.sh" AB01
git checkout -q -b feat/po origin/main; echo po >po.txt; git add po.txt; git commit -q -m "docs: add po"
printf 'Part-of: AB01\nCloses #1\n' >"$F/bpc"
t "ship: Part-of with Closes for that row's issue is refused" 1 "ships part of row AB01 and closes its issue demo/app#1" sh "$tools/ship.sh" "docs: add po" "$F/bpc" --dry-run
printf 'Part-of: AB01\nRow: AB02\n' >"$F/bpd"
t "ship: a Part-of row is a part row of the record" 0 "row AB02 row AB01 (part)" sh "$tools/ship.sh" "docs: add po" "$F/bpd" --dry-run
printf 'Part-of: none\n' >"$F/bpn"
t "ship: Part-of: none names no row" 1 "names no row ID" sh "$tools/ship.sh" "docs: add po" "$F/bpn" --dry-run
printf 'Part-of: AB01\nRow: AB01\n' >"$F/bdp"
t "ship: a row named as done and as part is refused" 1 "as done and as part" sh "$tools/ship.sh" "docs: add po" "$F/bdp" --dry-run
git checkout -q main
mkpr feat/pr "docs: add pr" "Part-of: AB01
Refs #1"; P=$PR; PH=$H; mark
t "land: a Part-of row is marked part done" 0 "row AB01: part done" sh "$tools/land.sh" "$P" "$PH" --no-main-run
absent "land: a Part-of row is not done" "row AB01: done"
t "land: the Part-of row links the pull request" 0 "Part done (2026-12-07): https://github.com/demo/app/pull/$P" grep '^| AB01' "$F/notes/gaps.md"
t "land: the issue of a Part-of row stays open" 0 "OPEN" "$KIT_GH" issue view 1 -R demo/app --json state -q .state
# Where row IDs stay out of public text, "Part-of: #<n>" names the row by its issue.
fx partof-issue
printf '| `products.app.public_ids` | no |\n' >>"$KIT_ORG"
t "partof-issue: an issue linked to the row" 0 - sh "$tools/issue-for-row.sh" AB01
git checkout -q -b feat/pi origin/main; echo pi >pi.txt; git add pi.txt; git commit -q -m "docs: add pi"
printf 'Part-of: #1\nCloses #1\n' >"$F/bic"
t "ship: Part-of #n with Closes for that issue is refused" 1 "ships part of issue #1 and closes it" sh "$tools/ship.sh" "docs: add pi" "$F/bic" --dry-run
printf 'Part-of: #7\n' >"$F/bin"
"$KIT_GH" issue create -R demo/app -t second >/dev/null
sed 's#^| AB01 |\(.*\)| demo/app\#1 |#| AB01 |\1| demo/app\#1 demo/app\#2 |#' "$F/notes/gaps.md" >"$F/g2" && mv "${F:?}/g2" "${F:?}/notes/gaps.md"
printf 'Part-of: #1\nCloses #2\n' >"$F/bi2"
t "ship: Part-of #n with Closes for another issue of that row is refused" 1 "closes its issue demo/app#2" sh "$tools/ship.sh" "docs: add pi" "$F/bi2" --dry-run
t "ship: Part-of #n for an issue no row links is refused" 1 "which no row of" sh "$tools/ship.sh" "docs: add pi" "$F/bin" --dry-run
git checkout -q main
mkpr feat/pj "docs: add pj" "Part-of: #1
Refs #1"; P=$PR; PH=$H; mark
t "ship: the record names the part issue, no row ID" 0 "partissues=demo/app#1 " grep -h kit-ship "$STUB_DIR/pr/$P/comments"
t "land: the row of a Part-of issue is marked part done" 0 "row AB01: part done" sh "$tools/land.sh" "$P" "$PH" --no-main-run
absent "land: the row of a Part-of issue is not done" "row AB01: done"
t "land: the Part-of issue stays open" 0 "OPEN" "$KIT_GH" issue view 1 -R demo/app --json state -q .state
pa=AB # the prefix of the fixture: a sample row ID is put together here, so none stands in the file
# "Part of #<n>" links an issue that another person closes: the merge leaves it open and no row of it is done.
fx link
t "part of: an issue linked to the row" 0 - sh "$tools/issue-for-row.sh" "${pa}01"
git checkout -q -b feat/lk origin/main; echo lk >lk.txt; git add lk.txt; git commit -q -m "docs: add lk"
printf 'Part of #1\nCloses #1\n' >"$F/lk1"
t "ship: Part of and Closes for one issue are refused" 1 "'Part of' for issue demo/app#1" sh "$tools/ship.sh" "docs: add lk" "$F/lk1" --dry-run
printf 'Part of #1\nThis also fixes: demo/app#1.\n' >"$F/lk2"
t "ship: a closing word inside a line counts too" 1 "'Part of' for issue demo/app#1" sh "$tools/ship.sh" "docs: add lk" "$F/lk2" --dry-run
printf 'Part of #1\n' >"$F/lk3"
t "ship: a closing word in the title counts too" 1 "'Part of' for issue demo/app#1" sh "$tools/ship.sh" "docs: resolves #1" "$F/lk3" --dry-run
printf 'Part of #1\nCloses #10\n' >"$F/lk4"
t "ship: Closes for another issue is accepted" 0 "issue demo/app#10 issue demo/app#1 (part)" sh "$tools/ship.sh" "docs: add lk" "$F/lk4" --dry-run
printf 'Part of #9\n' >"$F/lk5"
t "ship: Part of alone names the work, and no row needs to link it" 0 "issue demo/app#9 (part)" sh "$tools/ship.sh" "docs: add lk" "$F/lk5" --dry-run
git commit -q --allow-empty -m "docs: more" -m "Closes #1"
t "ship: a closing word in a commit message counts too" 1 "'Part of' for issue demo/app#1" sh "$tools/ship.sh" "docs: add lk" "$F/lk3" --dry-run
git checkout -q main
mkpr feat/lm "docs: add lm" "Row: none, a revision
Part of #1"; P=$PR; PH=$H; mark
t "ship: the record holds the Part of issue as part, not as one to close" 0 "partissues=demo/app#1 issues=" grep -h kit-ship "$STUB_DIR/pr/$P/comments"
printf 'Row: none, a revision\nPart of #1\nCloses #1\n' >"$STUB_DIR/pr/$P/body"
t "land: a text that now closes a Part of issue is refused before the merge" 1 "'Part of' for issue demo/app#1, and a closing word closes it" sh "$tools/land.sh" "$P" "$PH" --no-main-run
printf 'Row: none, a revision\nPart of #1\n' >"$STUB_DIR/pr/$P/body"
cp "${STUB_DIR:?}/pr/$P/title" "${F:?}/title.keep"; echo "docs: resolves #1" >"$STUB_DIR/pr/$P/title"
t "land: a title edited after ship that closes a Part of issue is refused" 1 "says 'Part of' for issue demo/app#1" sh "$tools/land.sh" "$P" "$PH" --no-main-run
t "merge-when-green: it refuses the title by itself too" 1 "says 'Part of' for issue demo/app#1" sh "$tools/merge-when-green.sh" "$P" "$PH"
cp "${F:?}/title.keep" "${STUB_DIR:?}/pr/$P/title"; : >"$STUB_DIR/pr-commit-list-fails"
t "land: commit messages that cannot be read hold a Part of merge" 1 "could not read the commit messages" sh "$tools/land.sh" "$P" "$PH" --no-main-run
rm "${STUB_DIR:?}/pr-commit-list-fails"
# Opened by hand, with no ship record: a ready review alone, and a commit message that closes the issue.
mkpr_raw feat/lr "docs: fixes #1" "Part of #1"; R1=$PR; R1H=$H; mark
printf 'Verdict: ready\n\nRead.\n' >"$F/review"; "$KIT_GH" pr review "$R1" -R demo/app --comment --body-file "$F/review"
echo "docs: add lr" >"$STUB_DIR/pr/$R1/title"
t "land: with no ship record a commit message that closes a Part of issue is refused" 1 "says 'Part of' for issue demo/app#1" sh "$tools/land.sh" "$R1" "$R1H" --no-main-run
t "land: the Part of issue is still open after the refusals" 0 "OPEN" "$KIT_GH" issue view 1 -R demo/app --json state -q .state
t "land: the row of a Part of issue is marked part done" 0 "row ${pa}01: part done" sh "$tools/land.sh" "$P" "$PH" --no-main-run
absent "land: the row of a Part of issue is not done" "row ${pa}01: done"
absent "land: it does not say there was nothing to mark" "nothing to mark"
t "land: the Part of issue stays open" 0 "OPEN" "$KIT_GH" issue view 1 -R demo/app --json state -q .state
# Also when the other person closed the issue before land.sh ran, and the text names the row too.
mkpr feat/ln "docs: add ln" "Row: ${pa}01
Part of #1"; P=$PR; PH=$H; mark
"$KIT_GH" issue close 1 -R demo/app >/dev/null
t "land: a row whose Part of issue is closed already is still not marked done" 0 "row ${pa}01: part done" sh "$tools/land.sh" "$P" "$PH" --no-main-run
absent "land: a row named on a Row: line with a Part of issue is not done" "row ${pa}01: done"
sh "$tools/mark-row.sh" "${pa}01" "done" "no pull request: checked" >/dev/null
mkpr feat/lo "docs: add lo" "Row: none, a revision
Part of #1"; P=$PR; PH=$H; mark
t "land: a finished row is not rewritten to part done" 0 "row ${pa}01: finished already, left as it is" sh "$tools/land.sh" "$P" "$PH" --no-main-run
t "land: the finished row still says Done" 0 "| Done (" grep "^| ${pa}01" "$F/notes/gaps.md"

# the squash text
fx sq
mkpr feat/s1 "docs: add s1" "Row: AB01
Some text from the pull request."; S1=$PR; S1H=$H; mark
t "merge-when-green: by default the pull request merges as today" 0 "MERGED" sh "$tools/merge-when-green.sh" "$S1" "$S1H"
t "merge-when-green: by default the merge call has no --subject" 1 - grep -q -e '--subject' "$STUB_DIR/calls"
fx sq2
printf '| `products.app.neutral_squash` | yes |\n' >>"$KIT_ORG"
mkpr feat/s2 "docs: add s2" "Row: AB01
Some text from the pull request."; S2=$PR; S2H=$H; mark
t "merge-when-green: neutral_squash merges" 0 "MERGED" sh "$tools/merge-when-green.sh" "$S2" "$S2H"
t "merge-when-green: neutral_squash sends the title and an empty body" 0 "--subject docs: add s2 (#$S2) --body" grep -F -e "--subject docs: add s2 (#$S2) --body" "$STUB_DIR/calls"
t "merge-when-green: neutral_squash, the commit holds the title only" 0 "docs: add s2 (#$S2)" git --git-dir="$STUB_BARE" log -1 --format=%B main
t "merge-when-green: neutral_squash, no word of the pull request text in the commit" 1 - sh -c "git --git-dir=$STUB_BARE log -1 --format=%B main | grep -q 'Some text'"
fx sq3
printf '| `products.app.neutral_squash` | yes |\n' >>"$KIT_ORG"
mkpr feat/s3 "docs: add s3" "Row: AB01"; S3=$PR; S3H=$H; mark
t "land: neutral_squash lands" 0 "LANDED $S3" sh "$tools/land.sh" "$S3" "$S3H" --no-main-run
t "land: the merge call held the title and an empty body" 0 "--subject docs: add s3 (#$S3) --body" grep -F -e "--subject docs: add s3 (#$S3) --body" "$STUB_DIR/calls"
fx sq4
printf '| `products.app.neutral_squash` | maybe |\n' >>"$KIT_ORG"
mkpr feat/s4 "docs: add s4" "Row: AB01"; S4=$PR; S4H=$H; mark
t "merge-when-green: neutral_squash must be yes or no" 1 "neutral_squash" sh "$tools/merge-when-green.sh" "$S4" "$S4H"


# ---------------------------------------------------------------- several prefixes in one list
fx prefixes
cat >"$F/notes/gaps.md" <<'ROWS'
# Planned work

| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |
|---|---|---|---|---|---|---|---|
| A01 | One | P1 | S | x | none | none | Open (2026-12-01) |
| C03 | Three | P1 | S | x | none | none | Open (2026-12-01) |
| P09 | Nine | P1 | S | x | none | none | Open (2026-12-01) |
| PQ12 | Twelve | P1 | S | x | none | none | Open (2026-12-01) |
ROWS
sed 's#`products.app.prefix` | AB |#`products.app.prefix` | A,C,P,PQ |#' "$KIT_ORG" >"$F/org-many.md"
KIT_ORG="$F/org-many.md"; export KIT_ORG
t "prefixes: several prefixes and none given is refused and names them" 1 "several prefixes (A,C,P,PQ)" sh "$tools/next-id.sh" --peek
t "prefixes: the prefix A" 0 "A02" sh "$tools/next-id.sh" --peek --prefix A
t "prefixes: the prefix C" 0 "C04" sh "$tools/next-id.sh" --peek --prefix C
t "prefixes: P is not taken from PQ" 0 "P10" sh "$tools/next-id.sh" --peek --prefix P
t "prefixes: PQ counts its own numbers" 0 "PQ13" sh "$tools/next-id.sh" --peek --prefix PQ
t "prefixes: a prefix that is not in the list of the product is refused" 1 "not one of products.app.prefix (A,C,P,PQ)" sh "$tools/next-id.sh" --peek --prefix ZZ
grep -v 'products.app.prefix' "$F/ORGANIZATION.md" >"$F/org-nopre.md"
t "prefixes: a part of a prefix is not a prefix" 1 "not one of products.app.prefix" sh "$tools/next-id.sh" --peek --prefix Q
t "prefixes: a prefix with other characters is refused" 1 "not one to three capital letters" env KIT_ORG="$F/org-nopre.md" sh "$tools/next-id.sh" --peek --list "$F/notes/gaps.md" --prefix 'A.*'
t "prefixes: add-row with several prefixes needs --prefix" 1 "several prefixes" sh "$tools/add-row.sh" "No prefix"
t "prefixes: add-row writes the row with the prefix given" 0 "C04" sh "$tools/add-row.sh" "A new C row" --prefix C
t "prefixes: the row is in the list" 0 "| C04 | A new C row |" grep '^| C04' "$F/notes/gaps.md"
export KIT_ORG="$F/ORGANIZATION.md"
t "prefixes: one configured prefix still needs no flag" 0 "AB01" sh "$tools/next-id.sh" --peek
# ---------------------------------------------------------------- one product in several repositories
fx sibling
printf '| `products.app-cloud.repo` | demo/app-cloud |\n| `products.app-cloud.shares_list_with` | app |\n' >>"$KIT_ORG"
git remote set-url origin https://github.com/demo/app-cloud.git
t "sibling: the product is found from the address of the sibling repository" 0 "AB03" env -u KIT_PRODUCT sh "$tools/next-id.sh" --peek
t "sibling: the repository is its own" 0 "demo/app-cloud" env -u KIT_PRODUCT sh -c '. "$(dirname "$0")/lib.sh"; repo' "$tools/probe"
t "sibling: the list and prefix are the shared ones" 0 "row AB01: Done" env -u KIT_PRODUCT sh "$tools/mark-row.sh" AB01 "done" "https://github.com/demo/app-cloud/pull/3"
t "sibling: the row was written in the shared list" 0 "Done (2026-12-07): https://github.com/demo/app-cloud/pull/3" grep '^| AB01' "$F/notes/gaps.md"
t "sibling: another field is not shared" 0 "none" env -u KIT_PRODUCT sh -c '. "$(dirname "$0")/lib.sh"; pkey review_lines none' "$tools/probe"
printf '| `products.app-cloud.prefix` | CL |\n' >>"$KIT_ORG"
t "sibling: its own prefix wins over the shared one" 0 "CL01" env -u KIT_PRODUCT sh "$tools/next-id.sh" --peek
printf '| `products.app.columns` | 0,7 |\n' >>"$KIT_ORG"
printf '| AB05 | Seven cells | P2 | S | x | none | Open |\n' >>"$F/notes/gaps.md"
t "sibling: the columns are the shared ones too" 0 "AB05	open" env -u KIT_PRODUCT sh -c '. "$(dirname "$0")/lib.sh"; rows | grep ^AB05' "$tools/probe"
printf '| `products.app-cloud.shares_list_with` | nothere |\n' >>"$KIT_ORG"
t "sibling: a key that is not a product is refused" 1 "names nothere, but no products.nothere.repo" env -u KIT_PRODUCT sh "$tools/next-id.sh" --peek

# ---------------------------------------------------------------- the issue address inside the gap text
fx issuetext
cat >"$F/notes/gaps.md" <<'ROWS'
# Planned work

| ID | Gap | Priority | Size | Owner | Depends on | First step |
|---|---|---|---|---|---|---|
| AB01 | First gap. Issue: https://github.com/demo/app/issues/4 | P1 | S | x | none | Open (2026-12-01) |
| AB02 | Second gap, no issue | P1 | S | x | none | Open (2026-12-01) |
| AB03 | Third gap. Issue: https://github.com/demo/app/issues/6. More text | P1 | S | x | none | Done (2026-12-02): https://github.com/demo/app/pull/2 |
ROWS
printf '| `products.app.columns` | 0,7 |\n' >>"$KIT_ORG"
t "issue text: rows reads the address in the gap as owner/repo#n" 0 "AB01	open	demo/app#4" sh -c '. "$(dirname "$0")/lib.sh"; rows' "$tools/probe"
t "issue text: a gap with no address has an empty issue" 0 "AB02	open		Open" sh -c '. "$(dirname "$0")/lib.sh"; rows' "$tools/probe"
t "issue text: a full stop after the address is not part of it" 0 "AB03	done	demo/app#6	" sh -c '. "$(dirname "$0")/lib.sh"; rows' "$tools/probe"
t "issue text: a row that already links an issue opens none" 0 "already links demo/app#4" sh "$tools/issue-for-row.sh" AB01
t "issue text: a list with no issue cell does not open an issue it cannot record" 1 "has no issue cell" sh "$tools/issue-for-row.sh" AB02
t "issue text: nothing was opened" 1 - test -d "$STUB_DIR/issue/1"
mis 4 OPEN "AB01: First gap"
mis 6 OPEN "AB03: Third gap"
t "issue text: a done row whose issue is open is found through the text" 1 "done-row-open-issue AB03" sh "$tools/sync-check.sh"
absent "issue text: an open issue linked in the text is not reported as unlinked" "issue-without-row demo/app#4"
fx issuecell
sed -i.bak 's#| AB02 | Second gap | P2 | S | not assigned | none | none |#| AB02 | Second gap. Issue: https://github.com/demo/app/issues/9 | P2 | S | not assigned | none | demo/app\#3 |#' "$F/notes/gaps.md"
t "issue text: the issue cell wins over the text" 0 "AB02	open	demo/app#3" sh -c '. "$(dirname "$0")/lib.sh"; rows' "$tools/probe"

fx bodyrows
printf 'Row: A-MV1, AB02\nRow: ABCD-X1\n' >"$F/rowtext"
t "body_rows: a row ID with a hyphen is read, one with four letters is not" 0 "got=A-MV1,AB02," sh -c '. "$(dirname "$0")/lib.sh"; printf "got="; body_rows "$1" | tr "\n" ","' "$tools/probe" "$F/rowtext"
printf 'Row: Q42b, XY7\nRow: Q42ab\nRow: Q42B\nSee Q42a and PR12a and v2a in the text.\n' >"$F/rowtext2"
t "body_rows: one lowercase letter after the number is read; two letters, a capital and prose are not" 0 "got=Q42b,XY7,end" sh -c '. "$(dirname "$0")/lib.sh"; printf "got="; body_rows "$1" | tr "\n" ","; printf end' "$tools/probe" "$F/rowtext2"

# ---------------------------------------------------------------- what a posted review says decides
# rv <login> <state> <text> [<time>]: one more review of pull request $V on commit $RVC, in the form GitHub answers it.
rvn=0
rv() { rvn=$((rvn + 1)); jq -nc --arg l "$1" --arg s "$2" --arg b "$3" --arg t "${4-$(printf '2026-12-07T10:%02d:%02dZ' $((rvn / 60)) $((rvn % 60)))}" --arg c "$RVC" --argjson i "$rvn" \
  '{id: $i, user: {login: $l}, body: $b, state: $s, submitted_at: (if $t == "" then null else $t end), commit_id: $c}' >>"$STUB_DIR/pr/$V/reviews"; }
# norv: the pull request has no review again.
norv() { : >"$STUB_DIR/pr/$V/reviews"; }
landdry() { sh "$tools/land.sh" "$V" "$VH" --dry-run; }
mustread='| `products.app.require_review` | yes |'
fx verdict
mkdir -p "$STUB_DIR/perm"; echo write >"$STUB_DIR/perm/reviewer"; echo admin >"$STUB_DIR/perm/second"
mkpr feat/v1 "docs: add v1" "Row: AB01"; V=$PR; VH=$H; RVC=$H; mark
printf 'Verdict: not ready\n\nOne finding is open.\n' >"$F/rvno"; printf 'Verdict: ready\n\nRead.\n' >"$F/rvyes"
t "land: a small change with no review lands as before" 0 "would squash-merge" landdry
t "post-review: posts a verdict of not ready" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvno"
t "land: a verdict of not ready holds the change, also a small one that needs no review" 1 "a reader holds $VH (maintainer: not ready)" sh "$tools/land.sh" "$V" "$VH"
t "land: the held pull request is still open" 0 "OPEN" cat "$STUB_DIR/pr/$V/state"
t "land: the row of the held change is still open" 0 "Open (2026-12-01)" grep '^| AB01' "$F/notes/gaps.md"
printf '%s\n' "$mustread" >>"$KIT_ORG"
t "land: a verdict of not ready does not open the gate" 1 "(maintainer: not ready)" landdry
t "post-review: posts ready after not ready" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvyes"
t "land: ready after not ready by the same reader on the same head opens the gate" 0 "would squash-merge" landdry
norv; rv maintainer COMMENTED "Verdict: ready"; rv maintainer COMMENTED "Verdict: not ready"
t "land: not ready after ready by the same reader holds the change" 1 "(maintainer: not ready)" landdry
norv; rv reviewer COMMENTED "Verdict: not ready"; rv maintainer COMMENTED "Verdict: ready"; rv second APPROVED ""
t "land: one reader's not ready holds the change when two others said ready" 1 "(reviewer: not ready)" landdry
norv; rv maintainer COMMENTED "Verdict: ready" 2026-12-07T12:00:00Z; rv maintainer COMMENTED "Verdict: not ready" 2026-12-07T11:00:00Z
t "land: the newest review is the one with the latest time, not the last in the answer" 0 "would squash-merge" landdry
norv; rv maintainer COMMENTED "Verdict: ready after fixes"
t "land: ready after fixes holds the change" 1 "a reader holds $VH (maintainer: ready after fixes)" landdry
absent "land: a held dry run does not say that it would merge" "would squash-merge"
present "land: it says how the reader clears it" 'starts with the line "Verdict: ready"'
rv maintainer COMMENTED "Verdict: ready"
t "land: ready after ready after fixes by the same reader opens the gate" 0 "would squash-merge" landdry
norv; rv reviewer COMMENTED "Verdict: ready after fixes"; rv maintainer COMMENTED "Verdict: ready"
t "land: ready after fixes holds the change when another reader said ready" 1 "(reviewer: ready after fixes)" landdry
norv; rv maintainer COMMENTED "Verdict: ready"; rv maintainer COMMENTED "Verdict: ready after fixes"
t "land: ready after fixes takes back an earlier ready of the same reader" 1 "(maintainer: ready after fixes)" landdry
for s in CHANGES_REQUESTED DISMISSED PENDING; do
  norv; rv maintainer COMMENTED "Verdict: ready"; time=$([ "$s" = PENDING ] || echo 2026-12-07T12:00:00Z); rv reviewer "$s" "Verdict: ready" "$time"
  t "land: a newest review in the state $s holds the change" 1 "a reader holds $VH (reviewer: " landdry
done
norv; rv maintainer SOMETHING_NEW "Verdict: ready"
t "land: a review in a state land.sh does not know holds the change" 1 "a review in the state SOMETHING_NEW" landdry
norv; rv reviewer APPROVED ""
t "land: an approval without a verdict line opens the gate" 0 "would squash-merge" landdry
norv; rv reviewer APPROVED "Verdict: not ready"
t "land: an approval whose text says not ready holds the change" 1 "(reviewer: not ready)" landdry
norv; rv maintainer COMMENTED "Looks fine to me."
t "land: a comment without a verdict line does not open the gate" 1 "post an independent review on $VH" landdry
present "land: it says that a comment without a verdict line does not count" "1 review(s) on this head have no verdict line"
norv; rv maintainer COMMENTED "Verdict: not ready"; rv maintainer COMMENTED ""
t "land: an answer in a thread (an empty comment) does not take back a not ready" 1 "(maintainer: not ready)" landdry
norv; rv maintainer COMMENTED "Verdict: ready"; rv maintainer COMMENTED ""
t "land: an empty comment does not take back a ready" 0 "would squash-merge" landdry
for v in "**Verdict: not ready**" "## Verdict: NOT READY" "
Verdict: not ready" "verdict:  not  ready" "Verdict: not ready yet" "Verdict: ready, once the test is fixed" "$(printf 'Verdict: not ready\r\n\r\nMore.')"; do
  norv; rv maintainer COMMENTED "Verdict: ready"; rv maintainer COMMENTED "$v"
  t "land: a verdict written another way still holds the change: $v" 1 "a reader holds $VH (maintainer: " landdry
done
nb=$(printf '\302\240')
for v in '"Verdict: not ready"' "- Verdict: not ready" "1. Verdict: not ready" "## Review
Verdict: not ready" "${nb}Verdict: not ready" "Verdict:${nb}not${nb}ready" "I think this is not ready." "Sorry, NOT READY" "My verdict has changed, see below." "> Verdict: ready

No, the test is red." '"Verdict: ready"'; do
  norv; rv maintainer COMMENTED "Verdict: ready"; rv maintainer COMMENTED "$v"
  t "land: a text that speaks of a verdict and cannot be read holds the change: $v" 1 "a reader holds $VH (maintainer: " landdry
done
present "land: it says how the reader clears a text it cannot read" 'have the same reader post a new review on this head that starts with the line "Verdict: ready"'
rv maintainer COMMENTED "Verdict: ready"
t "land: the same reader clears it with a verdict" 0 "would squash-merge" landdry
for v in "I have not read this yet" "I have not read you" "Thanks, done." "Is it ready?"; do
  norv; rv maintainer COMMENTED "Verdict: ready"; rv maintainer COMMENTED "$v"
  t "land: a normal sentence is no word: $v" 0 "would squash-merge" landdry
done
norv; rv reviewer APPROVED "This is not ready, but go on."
t "land: an approval whose text speaks against it holds the change" 1 "(reviewer: a text that speaks" landdry
norv; rv maintainer COMMENTED "- **Verdict: ready**"
t "land: a verdict of ready in a list and in bold opens the gate" 0 "would squash-merge" landdry
# The reviews are read after the wait for the checks.
norv; rv maintainer COMMENTED "Verdict: ready"; cp "$STUB_DIR/pr/$V/reviews" "${F:?}/kept"; rv maintainer COMMENTED "Verdict: not ready"; tail -1 "$STUB_DIR/pr/$V/reviews" >"$STUB_DIR/checks-then-review"; cp "$F/kept" "${STUB_DIR:?}/pr/$V/reviews"
t "land: a not ready posted while it waits for the checks holds the change" 1 "(maintainer: not ready)" sh "$tools/land.sh" "$V" "$VH"
t "land: and nothing was merged" 0 "OPEN" cat "$STUB_DIR/pr/$V/state"
norv; rv maintainer COMMENTED "Verdict: ready" 2026-12-07T12:00:00Z; rv maintainer COMMENTED "Verdict: not ready" 2026-12-07T12:00:00Z
t "land: of two words in the same second the later review id counts (not ready)" 1 "(maintainer: not ready)" landdry
norv; rv maintainer COMMENTED "Verdict: not ready" 2026-12-07T12:00:00Z; rv maintainer COMMENTED "Verdict: ready" 2026-12-07T12:00:00Z
t "land: of two words in the same second the later review id counts (ready)" 0 "would squash-merge" landdry
sed -n 2p "$STUB_DIR/pr/$V/reviews" >"$F/swap"; sed -n 1p "$STUB_DIR/pr/$V/reviews" >>"$F/swap"; cp "$F/swap" "${STUB_DIR:?}/pr/$V/reviews"
t "land: the review id decides, not the order of the answer" 0 "would squash-merge" landdry
for o in "ready|not ready" "not ready|ready"; do
  norv; rv maintainer COMMENTED "Verdict: ${o%|*}" 2026-12-07T12:00:00Z; rv maintainer COMMENTED "Verdict: ${o#*|}" 2026-12-07T12:00:00Z
  jq -c 'del(.id)' "$STUB_DIR/pr/$V/reviews" >"$F/noid"; cp "$F/noid" "${STUB_DIR:?}/pr/$V/reviews"
  t "land: two words in the same second without ids have no order and hold the change ($o)" 1 "(maintainer: not ready)" landdry
done
norv; rv maintainer COMMENTED "Verdict: ready" 2026-12-07T12:00:00Z; rv maintainer COMMENTED "Thanks." 2026-12-07T12:00:00Z
t "land: a comment in the same second as a ready takes nothing back" 0 "would squash-merge" landdry
norv; rv maintainer COMMENTED "Verdict: ready"; echo "PENDING test" >"$STUB_DIR/checks-next"
t "land: a check that runs again after the reviews were read is a refusal, not a second wait" 1 "checks still running after 1 reads" sh "$tools/land.sh" "$V" "$VH"
H=$VH; mark
norv; rv maintainer COMMENTED "$(printf 'verdict: ready\r\n\r\nRead.')"
t "land: ready in other case and with CRLF line ends opens the gate" 0 "would squash-merge" landdry
norv; rv stranger COMMENTED "Verdict: not ready"; rv maintainer COMMENTED "Verdict: ready"
t "land: a not ready by a login without write permission holds nothing" 0 "would squash-merge" landdry
present "land: it says that the outside review does not count" "1 review(s) on this head are by logins without write permission"
norv; RVC=0000000000000000000000000000000000000000; rv maintainer COMMENTED "Verdict: not ready"; RVC=$VH; rv maintainer COMMENTED "Verdict: ready"
t "land: a not ready on an earlier head does not hold the new one" 0 "would squash-merge" landdry
norv; RVC=0000000000000000000000000000000000000000; rv maintainer COMMENTED "Verdict: ready"; RVC=$VH
t "land: a ready on an earlier head does not open the gate" 1 "post an independent review on $VH" landdry
# More than one page: 130 comments, then the verdict on the second page of a hundred.
norv; rv maintainer COMMENTED "Verdict: ready"; i=1; while [ $i -le 130 ]; do sed -n 1p "$STUB_DIR/pr/$V/reviews" | jq -c '.body = ""'; i=$((i + 1)); done >"$F/many"; cat "$F/many" >>"$STUB_DIR/pr/$V/reviews"
t "land: with 131 reviews the first one is read" 0 "would squash-merge" landdry
rv maintainer COMMENTED "Verdict: not ready" 2026-12-07T12:00:00Z
t "land: a not ready on the second page of reviews holds the change" 1 "(maintainer: not ready)" landdry
norv; RVC=0000000000000000000000000000000000000000; i=1; while [ $i -le 101 ]; do rv maintainer COMMENTED ""; i=$((i + 1)); done; RVC=$VH
t "post-review: reads its review back on the second page, after reviews of an earlier head" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvyes"
sed -i.bak '/require_review` | yes/d' "$KIT_ORG"
echo 2 >"$STUB_DIR/reviews-fail"
t "land: a second page that cannot be read is a refusal" 1 "NOT LANDED $V: cannot read the reviews" landdry
echo 1 >"$STUB_DIR/reviews-fail"
t "land: reviews that cannot be read are a refusal" 1 "NOT LANDED $V: cannot read the reviews" landdry
echo offline >"$STUB_DIR/reviews-fail"
t "land: no answer at all (no network) is a refusal, not a change without reviews" 1 "NOT LANDED $V: cannot read the reviews" landdry
rm "${STUB_DIR:?}/reviews-fail"
norv; printf '{"id":1,"user":{"login":"maintainer"},"body":"x","submitted_at":"2026-12-07T10:00:00Z","commit_id":"%s"}\n' "$VH" >"$STUB_DIR/pr/$V/reviews"
t "land: a review without a state is a refusal, not a review that says nothing" 1 "cannot read the reviews" landdry
norv; rv reviewer COMMENTED "Verdict: not ready"; : >"$STUB_DIR/perm-fails"
t "land: a reader whose permission cannot be read is a refusal, not a login without permission" 1 "cannot read the permission of reviewer" landdry
rm "${STUB_DIR:?}/perm-fails"; norv
mkdir -p "$STUB_DIR/pr-view-fails"
for k in additions deletions author comments; do
  : >"$STUB_DIR/pr-view-fails/$k"
  t "land: $k that cannot be read are a refusal that says so" 1 "NOT LANDED $V: cannot read the $k of the pull request" landdry
  rm "${STUB_DIR:?}/pr-view-fails/$k"
done
: >"$STUB_DIR/pr-files-fail"
t "land: files that cannot be read are a refusal that says so" 1 "NOT LANDED $V: cannot read the files of the pull request $V" landdry
rm "${STUB_DIR:?}/pr-files-fail"
: >"$STUB_DIR/pr-get-fails"
t "land: a count of changed files that cannot be read is a refusal that says so" 1 "NOT LANDED $V: cannot read the files of the pull request $V (no count of changed files)" landdry
rm "${STUB_DIR:?}/pr-get-fails"
: >"$STUB_DIR/pr-view-fails/body"
t "land: a text that cannot be read is a refusal, before the merge" 1 "NOT LANDED $V: cannot read the text of the pull request" landdry
rm "${STUB_DIR:?}/pr-view-fails/body"
t "land: and with every answer readable the same change passes" 0 "would squash-merge" landdry
mkdir -p "$STUB_DIR/pr-view-empty-once"
for k in additions deletions author; do
  : >"$STUB_DIR/pr-view-empty-once/$k"
  t "land: $k that answer empty once are read again" 0 "would squash-merge" landdry
done
mkdir -p "$STUB_DIR/pr-view-fails-once"
for k in comments body author; do
  : >"$STUB_DIR/pr-view-fails-once/$k"
  t "land: $k whose read fails once are read again" 0 "would squash-merge" landdry
done
: >"$STUB_DIR/pr-files-fail-once"
t "land: files whose read fails once are read again" 0 "would squash-merge" landdry
: >"$STUB_DIR/pr-get-fails-once"
t "land: a count of changed files whose read fails once is read again" 0 "would squash-merge" landdry
# A product can ask every pull request text and every ready verdict to name the skills the work read.
printf '| `products.app.require_skills_line` | yes |\n' >>"$KIT_ORG"
cp "${STUB_DIR:?}/pr/$V/body" "${F:?}/body.keep"; norv; rv maintainer COMMENTED "Verdict: ready"
t "land: require_skills_line holds a pull request text without a Skills read line" 1 'no line "Skills read: <names>"' landdry
printf '\nSkills read: review-code, waza\n' >>"$STUB_DIR/pr/$V/body"
t "land: and then a ready verdict without the line" 1 'a ready verdict without a line' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nSkills read: review-code')"
t "land: with the line in the text and in the verdict the change passes" 0 "would squash-merge" landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nSkills read:')"
t "land: a Skills read line that names nothing does not count" 1 'a ready verdict without a line' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nSkills read: **')"
t "land: a Skills read line of only bold marks names nothing" 1 'a ready verdict without a line' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n> Skills read: review-code')"
t "land: a quoted Skills read line does not count, as a quoted verdict does not" 1 'a ready verdict without a line' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: not ready\n\nSkills read: review-code')"
t "land: the line does not open a not ready" 1 "(maintainer: not ready)" landdry
cp "${F:?}/body.keep" "${STUB_DIR:?}/pr/$V/body"; cp "${STUB_DIR:?}/pr/$V/author" "${F:?}/author.keep"; echo 'dependabot[bot]' >"$STUB_DIR/pr/$V/author"
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nSkills read: review-code')"
t "land: a bot's pull request is refused before the reviews, whatever they say" 1 "NOT LANDED $V: pull request $V was opened by the bot dependabot[bot]" landdry
cp "${F:?}/author.keep" "${STUB_DIR:?}/pr/$V/author"
printf '| `products.app.require_skills_line` | maybe |\n' >>"$KIT_ORG"
t "land: require_skills_line other than yes or no stops the tool" 1 "require_skills_line is yes or no" landdry
sed -i.bak '/require_skills_line/d' "$KIT_ORG"; cp "${F:?}/body.keep" "${STUB_DIR:?}/pr/$V/body"; norv; rv maintainer COMMENTED "Verdict: ready"
t "land: without the setting neither line is asked for" 0 "would squash-merge" landdry

# ---------------------------------------------------------------- patterns grep cannot read
fx badpaths
mkpr feat/b1 "docs: add b1" "Row: AB01"; V=$PR; VH=$H; mark
printf '| `products.app.review_paths` | `^(file-` |\n' >>"$KIT_ORG"
t "land: a review_paths that is no valid pattern stops the tool" 1 "products.app.review_paths is not a valid pattern" sh "$tools/land.sh" "$V" "$VH"
t "land: nothing was merged" 0 "OPEN" cat "$STUB_DIR/pr/$V/state"
printf '| `products.app.review_paths` | `-b1` |\n' >>"$KIT_ORG"
t "land: a review_paths that starts with a hyphen is a pattern, not an option" 1 "it touches file-b1.txt" sh "$tools/land.sh" "$V" "$VH"
printf '| `products.app.review_paths` | `^nothing/` |\n' >>"$KIT_ORG"
t "land: a review_paths that matches nothing asks for no review" 0 "would squash-merge" landdry
fx badword
git checkout -q -b feat/w origin/main; echo a >a.txt; git add a.txt; git commit -q -m "scripts: add a"
t "check-commits: passes with valid private words" 0 "1 commits pass" sh "$tools/check-commits.sh"
printf '| `private.word.2` | `(unclosed` |\n' >>"$KIT_ORG"
t "check-commits: a private word that is no valid pattern fails, it does not pass in silence" 1 "private word private.word.2: not a valid regular expression" sh "$tools/check-commits.sh"
present "check-commits: it says in a line of its own that the privacy gate does not pass" "the privacy gate does not pass on"
mkdir -p "$F/kitdir"; printf '# a tool\n' >"$F/kitdir/x.sh"
t "check-kit: a private word that is no valid pattern is a hit" 1 "private.word.2 is not a valid regular expression" sh "$tools/check-kit.sh" "$F/kitdir"

# ---------------------------------------------------------------- the pull request of a row, with its repository
fx otherpr
mkpr feat/o1 "docs: add o1" "Row: none, a chore"; O=$PR; mark
sh "$tools/land.sh" "$O" "$H" >/dev/null 2>&1
printf 'Notes.\n\nRollback: undo it.\n' >"$F/notes-ok"
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"  # a test of the rows a release marks
for a in "AB11 github.com/other/thing/pull/$O." "AB12 github.com/Demo/App/pull/$O." "AB13 github.com/demo/app/pull/${O}7." "AB14 github.com/demo/app-cloud/pull/$O." "AB15 github.com/demo/app/pull/$O"; do
  printf '| %s | g | P1 | S | o | - | none | Done (2026-12-02): https://%s |\n' "${a%% *}" "${a#* }" >>"$F/notes/gaps.md"
done
t "release: releases" 0 "RELEASED v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok"
absent "release: a row of another repository with the same number is not marked" "row AB11"
present "release: the letter case of owner and repository does not matter" "row AB12: released"
absent "release: a longer number is another pull request" "row AB13"
absent "release: a repository whose name starts the same is another one" "row AB14"
present "release: an address at the very end of the cell counts" "row AB15: released"
fx otherpr-dot
sed -i.bak 's#demo/app |$#demo/a.p |#' "$KIT_ORG"
printf '| AB21 | g | P1 | S | o | - | none | Part done: https://github.com/demo/axp/pull/8 |\n' >>"$F/notes/gaps.md"
mpr 8 feat/x "Row: AB21"
t "sync-check: a dot in the repository name is a dot" 1 "open-row-merged-pr AB21" sh "$tools/sync-check.sh"
fx otherpr-sync
mpr 8 feat/x "Row: AB01"
sh "$tools/mark-row.sh" AB01 part "see https://github.com/other/thing/pull/8." >/dev/null
t "sync-check: the same number in another repository is not this pull request" 1 "open-row-merged-pr AB01" sh "$tools/sync-check.sh"
sh "$tools/mark-row.sh" AB01 part "see https://github.com/Demo/App/pull/8." >/dev/null
t "sync-check: the letter case of owner and repository does not matter" 0 "in sync" sh "$tools/sync-check.sh"

# ---------------------------------------------------------------- symbolic links in the privacy gate
fx links
t "gate: no symbolic link, no word about them" 0 "0 hits" sc
absent "gate: the count of links is not printed when there is none" "symbolic links"
ln -s "/Us""ers/carol/Secret Project Q/x" dangling; git add dangling
t "gate: the target text of a tracked link is read, also when it points to nothing" 1 "dangling (link target):1: home path" sc
present "gate: a private word in the target text" "dangling (link target):1: private word private.word.1"
present "gate: the links are counted" "1 of them symbolic links"
absent "gate: the target is not printed" "Secret Project"
git rm -q -f --cached dangling; rm -f dangling
mkdir "$F/Secret Project Q"; echo clean >"$F/Secret Project Q/f"
ln -s "../Secret Project Q/f" tofile; ln -s "../Secret Project Q" todir; git add tofile todir
t "gate: the target text of a link to a clean file" 1 "tofile (link target):1: private word private.word.1" sc
present "gate: the target text of a link to a folder" "todir (link target):1: private word private.word.1"
git rm -q -f --cached tofile todir; rm -f tofile todir
ln -s README.md fine; git add fine
t "gate: a link with a clean target passes" 0 "0 hits" sc

# ---------------------------------------------------------------- row IDs that stay private
fx noid
printf '| `products.app.public_ids` | no |\n| `products.app.require_review` | no |\n' >>"$KIT_ORG"
t "public_ids no: the issue of the row" 0 "issue demo/app#1" sh "$tools/issue-for-row.sh" AB01
nid() { git checkout -q -b "$1" origin/main; echo "$1" >"file-${1#*/}.txt"; git add "file-${1#*/}.txt"; git commit -q -m "docs: add ${1#*/}"; }
nid feat/i1
right="write 'Row: none, the public issue names the work'"
# The prefix of the samples below, built at run time so that the lines hold no sample ID of their own.
pa=AB; pl=ab
for x in "Row: ${pa}01" "Row: ${pa}01 part" "Row: none, a part of ${pa}01" "Row: none, a part of ${pl}01" "Row: none, see ${pa}01-x" "Row: none, see ${pa}01b" "Row: none, see ${pa}01x9" "Row: none, see x/${pa}01" "row: ${pa}01" "Text. Row: ${pa}01." "  Row: ${pa}01, ${pa}02"; do
  printf '%s\nCloses #1\n' "$x" >"$F/bid"
  t "ship: public_ids no refuses the line \"$x\" and names the right one" 1 "$right" sh "$tools/ship.sh" "docs: add i1" "$F/bid"
done
t "ship: nothing was pushed by the refusals" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/heads/feat/i1
cp "$F/notes/gaps.md" "${F:?}/gaps.keep"; printf '| Q42b | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
for x in "Row: Q42b" "Row: Q42b part" "Row: none, see Q42b"; do
  printf '%s\nCloses #1\n' "$x" >"$F/bid"
  t "ship: public_ids no refuses the line \"$x\" with a row ID that has a lowercase letter" 1 "$right" sh "$tools/ship.sh" "docs: add i1" "$F/bid"
done
cp "$F/gaps.keep" "${F:?}/notes/gaps.md"
printf 'Row: none, ABC01 and CAB01 are other words\n' >"$F/bid"
t "ship: public_ids no, a word that only starts or ends like a row ID is not one" 0 "would push" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
printf 'No row.\n' >"$F/bid"
t "ship: public_ids no, a text that names nothing is told the right line" 1 "'Row: none, the public issue names the work'" sh "$tools/ship.sh" "docs: add i1" "$F/bid"
printf 'Row: none, the public issue names the work\n\nCloses #1\n' >"$F/bid"
t "ship: public_ids no, the right line ships" 0 "SHIPPED demo/app#2" sh "$tools/ship.sh" "docs: add i1" "$F/bid"
t "ship: the record holds no row ID" 0 "rows= part= none=yes partissues= issues=demo/app#1" cat "$STUB_DIR/pr/2/comments"
V=2; VH=$(sha .); H=$VH; git checkout -q main; mark
t "land: the row that the closed issue links is marked done" 0 "row AB01: done" sh "$tools/land.sh" "$V" "$VH"
absent "land: it does not say that there is nothing to mark" "nothing to mark"
t "land: the row names the pull request" 0 "Done (2026-12-07): https://github.com/demo/app/pull/2" grep '^| AB01' "$F/notes/gaps.md"
t "sync-check: such a change is in sync" 0 "in sync" sh "$tools/sync-check.sh"
t "public_ids no: no call to GitHub held the row ID" 1 - grep -q AB01 "$STUB_DIR/calls"
sed 's/public_ids` | no |/public_ids` | yes |/' "$KIT_ORG" >"$KIT_ORG.yes"
git checkout -q feat/i1; git commit -q --allow-empty -m "docs: more"; git merge -q -s ours origin/main -m "docs: merge main"; printf 'Row: AB02\n' >"$F/bid"
t "ship: public_ids yes takes the row ID as before" 0 "row AB02" env KIT_ORG="$KIT_ORG.yes" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
t "ship: a private repository takes the row ID whatever public_ids says" 0 "row AB02" env KIT_VISIBILITY=private sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
t "ship: a visibility that cannot be read keeps the row ID out" 1 "$right" env KIT_VISIBILITY=weird sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
# A row ID anywhere in the text or the title, not only on a Row: line. The refusal names the line, never the ID.
for x in "Fixes the gap of ${pa}01." "See (${pa}02) for more" "${pa}01" "Split by hand: ${pa}01b." "Also x/${pa}01_y." "A future ${pa}977 too"; do
  printf 'Row: none, the public issue names the work\n\n%s\nCloses #1\n' "$x" >"$F/bid"
  t "ship: public_ids no refuses a row ID in the text: \"$x\"" 1 "the text holds a row ID (line 3)" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
  present "ship: the refusal of \"$x\" names the right line" "$right"
  absent "ship: the refusal of \"$x\" does not repeat the ID" "AB0"
done
printf 'Row: none, the public issue names the work\nCloses #1\n\nRead the notes.\nLast line, no line end: AB02' >"$F/bid"
t "ship: public_ids no refuses a row ID on the last line, with no line end" 1 "the text holds a row ID (line 5)" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
printf 'Row: none, the public issue names the work\nCloses #1\nAB01 and\nAB02\n' >"$F/bid"
t "ship: the refusal names every line that holds a row ID" 1 "the text holds a row ID (line 3,4)" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
printf 'Row: none, the public issue names the work\nCloses #1\n' >"$F/bid"
t "ship: public_ids no refuses a row ID in the title" 1 "the title holds a row ID" sh "$tools/ship.sh" "docs: add AB01 now" "$F/bid" --dry-run
absent "ship: the refusal of the title does not repeat the ID" "AB01"
printf 'Row: none, the public issue names the work\nCloses #1\n\nZQ12 is of another product; ABC01, ABx1, AB, CAB01, AB01x9 and AB-1 are other words.\n' >"$F/bid"
t "ship: public_ids no, words of another product and words that only start like a row ID pass" 0 "would push" sh "$tools/ship.sh" "docs: add ZQ12 and ABC1" "$F/bid" --dry-run
printf 'Row: none, the public issue names the work\nCloses #1\n\nSee Q42b and Q7.\n' >"$F/bid"
t "ship: a word with the prefix of an ID of another list is not refused" 0 "would push" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
printf '| Q42b | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
t "ship: a one-letter ID in the list counts, also when products.app.prefix names another" 1 "the text holds a row ID (line 4)" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
printf '| ZY03 | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
printf 'Row: none, the public issue names the work\nCloses #1\n\nSee ZY99.\n' >"$F/bid"
t "ship: the two-letter prefix of a row ID in the list counts, also for a number no row has" 1 "the text holds a row ID (line 4)" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
cp "$F/gaps.keep" "${F:?}/notes/gaps.md"
sed 's/prefix` | AB |/prefix` | AB,CD |/' "$KIT_ORG" >"$KIT_ORG.two"
printf 'Row: none, the public issue names the work\nCloses #1\n\nSee CD5.\n' >"$F/bid"
t "ship: every prefix of products.app.prefix counts" 1 "the text holds a row ID (line 4)" env KIT_ORG="$KIT_ORG.two" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
sed 's/prefix` | AB |/prefix` | AB,c.* |/' "$KIT_ORG" >"$KIT_ORG.bad"
t "ship: a prefix that is not one to three capital letters stops the check" 1 "the row-ID check cannot run" env KIT_ORG="$KIT_ORG.bad" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
printf 'Row: none, the public issue names the work\nCloses #1\n\nFixes the gap of AB01.\n' >"$F/bid"
t "ship: public_ids yes takes a row ID in the text" 0 "would push" env KIT_ORG="$KIT_ORG.yes" sh "$tools/ship.sh" "docs: add AB01" "$F/bid" --dry-run
t "ship: a private repository takes a row ID in the text" 0 "would push" env KIT_VISIBILITY=private sh "$tools/ship.sh" "docs: add AB01" "$F/bid" --dry-run
t "ship: a visibility that cannot be read keeps a row ID out of the text" 1 "the text holds a row ID (line 4)" env KIT_VISIBILITY=weird sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
# The same in a review: post-review.sh reads every line, the first and the last too.
printf 'Verdict: not ready\n\nRead by a session that did not write it. The gap of AB01 is open.\n' >"$F/rid"
t "post-review: public_ids no refuses a row ID in the review" 1 "the review holds a row ID (line 3)" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
absent "post-review: the refusal does not repeat the ID" "AB01"
present "post-review: nothing is posted" "nothing posted"
printf 'Verdict: not ready AB01\n\nRead.\n' >"$F/rid"
t "post-review: a row ID on the first line" 1 "the review holds a row ID (line 1)" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf 'Verdict: not ready\n\nRead.\nAB02' >"$F/rid"
t "post-review: a row ID on the last line, with no line end" 1 "the review holds a row ID (line 4)" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf 'Verdict: not ready\n\nRead. ZQ12 is of another product; ABC01, ABx1 and CAB01 are other words.\n' >"$F/rid"
t "post-review: words of another product and words that only start like a row ID pass" 0 "would post" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf 'Verdict: not ready\n\nRead. The gap of AB01 is open.\n' >"$F/rid"
t "post-review: public_ids yes takes a row ID" 0 "would post" env KIT_ORG="$KIT_ORG.yes" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
t "post-review: a private repository takes a row ID" 0 "would post" env KIT_VISIBILITY=private sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
# A lowercase letter right before the prefix makes another word; "arrow:" is no Row: line, so it does not turn on the
# stricter check (any letter case, anything but a digit ends the ID).
printf 'Verdict: not ready\n\nRead. xAB01 is another word.\narrow: ab01 and AB01x9 are other words.\n' >"$F/rid"
t "post-review: xAB01, and arrow: with ab01 and AB01x9, pass" 0 "would post" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf 'Verdict: not ready\n\nRead.\n(Row: ab01)\n' >"$F/rid"
t "post-review: a word Row: after a sign turns on the stricter check" 1 "the review holds a row ID (line 4)" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
# The prefixes of every product in the organization file count, not only this product's: an ID of another product's
# list must not reach public text either, a one-letter one too (W33). The words of id_words pass (MD5 under MD).
cp "${KIT_ORG:?}" "${KIT_ORG:?}.pre"
printf '| `products.ds.repo` | demo/ds |\n| `products.ds.prefix` | XY,MD |\n| `products.web.repo` | demo/web |\n| `products.web.prefix` | W, PQ |\n' >>"$KIT_ORG"
printf 'Row: none, the public issue names the work\nCloses #1\n\nThe token of XY12 lands here.\n' >"$F/bid"
t "ship: a row ID of another product in the text is refused" 1 "the text holds a row ID (line 4)" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
absent "ship: the refusal does not repeat the ID of another product" "XY12"
printf 'Row: none, the public issue names the work\nCloses #1\n' >"$F/bid"
t "ship: a row ID of another product in the title is refused" 1 "the title holds a row ID" sh "$tools/ship.sh" "docs: add PQ3 now" "$F/bid" --dry-run
t "ship: the own product's row ID in the title is still refused" 1 "the title holds a row ID" sh "$tools/ship.sh" "docs: add AB01 now" "$F/bid" --dry-run
printf 'Row: none, the public issue names the work\nCloses #1\n\nSHA-1, MD5, OP1, K8s, XYZ1, XY, xXY12 and W3C are ordinary words.\n' >"$F/bid"
t "ship: ordinary text passes with the prefixes of every product" 0 "would push" sh "$tools/ship.sh" "docs: add MD5" "$F/bid" --dry-run
t "ship: a one-letter row ID of another product in the title is refused" 1 "the title holds a row ID" sh "$tools/ship.sh" "docs: add W33" "$F/bid" --dry-run
printf 'Row: none, the public issue names the work\nCloses #1\n\nW125: the gap, and MD4.\n' >"$F/bid"
t "ship: a one-letter row ID of another product in the text is refused" 1 "the text holds a row ID (line 4)" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
git commit -q --allow-empty -m "docs: tidy" -m "Part of XY7."
printf 'Row: none, the public issue names the work\nCloses #1\n' >"$F/bid"
t "ship: a row ID of another product in a commit message is refused" 1 "holds a row ID (line 3)" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
absent "ship: the refusal of the commit does not repeat the ID" "XY7"
t "ship: a commit with a row ID passes where IDs are public" 0 "would push" env KIT_ORG="$KIT_ORG.yes" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
git commit -q --allow-empty -m "docs: tidy more" -m "Part of AB01."
t "ship: the own product's row ID in a commit message is refused" 1 "holds a row ID" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
git reset -q --hard HEAD~2
printf 'Verdict: not ready\n\nRead. The gap of XY12 is open.\n' >"$F/rid"
t "post-review: a row ID of another product in the review is refused" 1 "the review holds a row ID (line 3)" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf 'Verdict: not ready\n\nRead. MD5, OP1 and XYZ1 are ordinary words.\n' >"$F/rid"
t "post-review: ordinary text passes with the prefixes of every product" 0 "would post" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf '| `products.bad.prefix` | x.* |\n' >>"$KIT_ORG"
t "ship: a prefix of another product that is not one to three capital letters stops the check" 1 "products.bad.prefix holds" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
cp "${KIT_ORG:?}.pre" "${KIT_ORG:?}"
# One-letter prefixes count as whole words too (W33 of any product); the words of id_words in lib.sh pass, unless the
# list holds that very ID.
sed -e 's/prefix` | AB |/prefix` | A,C,K,V |/' -e "s#notes/gaps.md#notes/one.md#" "$KIT_ORG" >"$KIT_ORG.one"
printf '| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |\n|---|---|---|---|---|---|---|---|\n| C7 | g | P1 | S | o | - | none | Open |\n' >"$F/notes/one.md"
printf 'Verdict: not ready\n\nRead. K8s, A11y, MD5, P256, P1, xC2, C2x9 and CAB1 pass.\n' >"$F/rid"
t "post-review: one-letter prefixes, the known words and other words pass" 0 "would post" env KIT_ORG="$KIT_ORG.one" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf 'Verdict: not ready\n\nRead. K8s passes.\nThe gap of C7 is open.\n' >"$F/rid"
t "post-review: one-letter prefixes, an ID in the list is refused" 1 "the review holds a row ID (line 4)" env KIT_ORG="$KIT_ORG.one" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf 'Row: none, the public issue names the work\nCloses #1\n\nK8s and A11y pass; C7 does not.\n' >"$F/bid"
t "ship: one-letter prefixes, an ID in the list is refused" 1 "the text holds a row ID (line 4)" env KIT_ORG="$KIT_ORG.one" sh "$tools/ship.sh" "docs: add K8s" "$F/bid" --dry-run
printf 'Verdict: not ready\n\nRead. V2 and C99 are open.\n' >"$F/rid"
t "post-review: one-letter prefixes, an ID that no row has yet is refused" 1 "the review holds a row ID (line 3)" env KIT_ORG="$KIT_ORG.one" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf '| P1 | g | P1 | S | o | - | none | Open |\n' >>"$F/notes/one.md"; sed 's/prefix` | A,C,K,V |/prefix` | A,C,K,P,V |/' "$KIT_ORG.one" >"$KIT_ORG.onep"
printf 'Verdict: not ready\n\nRead. P1 is open.\n' >"$F/rid"
t "post-review: a known word that the list holds as an ID is refused" 1 "the review holds a row ID (line 3)" env KIT_ORG="$KIT_ORG.onep" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
# CSS row properties and identifiers: "grid-row:", "row-gap:" and "flex-row" do not switch to the looser Row: reading,
# and a token inside an identifier (after "_", "-", a letter or a digit) is no ID; "Row:", "rows:" and plain text still are.
sed 's/prefix` | A,C,K,V |/prefix` | F,XY |/' "$KIT_ORG.one" >"$KIT_ORG.css"
printf 'Verdict: not ready\n\nRead. .a { grid-row: xy2 / 3; } .xx-css-name_f8dd5650 { row-gap: 2px; } .flex-row:hover {}\nfoo-XY12 and foo_XY12 and aXY12.\nRows: none, see .xx_f8dd5650 and .yy-f8.\n' >"$F/rid"
t "post-review: grid-row, row-gap, a hashed class name and identifiers pass" 0 "would post" env KIT_ORG="$KIT_ORG.css" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
for l in 'Row: XY12' 'rows: xy12' '(XY12)' 'row XY12' 'Part-of: xy12'; do
  printf 'Verdict: not ready\n\n%s\n' "$l" >"$F/rid"
  t "post-review: \"$l\" holds a row ID" 1 "the review holds a row ID (line 3)" env KIT_ORG="$KIT_ORG.css" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
done
printf 'Row: none, the public issue names the work\nCloses #1\n\n.a { grid-row: 1; } .xx_f8dd5650 {}\n' >"$F/bid"
t "ship: grid-row and a hashed class name in the text pass" 0 - env KIT_ORG="$KIT_ORG.css" sh "$tools/ship.sh" "docs: add grid" "$F/bid" --dry-run
# Never blind: a list that cannot be read, and no prefix anywhere, stop the check.
sed "s#notes/gaps.md#notes/missing.md#" "$KIT_ORG" >"$KIT_ORG.nolist"
printf 'Verdict: not ready\n\nRead. The gap of AB01 is open.\n' >"$F/rid"
t "post-review: a list that cannot be read stops the check" 1 "the list of planned work cannot be read" env KIT_ORG="$KIT_ORG.nolist" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
sed -e '/prefix` | AB |/d' -e "s#notes/gaps.md#notes/empty.md#" "$KIT_ORG" >"$KIT_ORG.empty"
printf '| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |\n|---|---|---|---|---|---|---|---|\n' >"$F/notes/empty.md"
t "post-review: no prefix and no row ID in the list stops the check" 1 "the row-ID check has nothing to look for" env KIT_ORG="$KIT_ORG.empty" sh "$tools/post-review.sh" 2 "$F/rid" --dry-run
printf 'Row: none, the public issue names the work\nCloses #1\n' >"$F/bid"
t "ship: no prefix and no row ID in the list stops the check" 1 "the row-ID check has nothing to look for" env KIT_ORG="$KIT_ORG.empty" sh "$tools/ship.sh" "docs: add i1" "$F/bid" --dry-run
git checkout -q main

# ---------------------------------------------------------------- no ready review on the head
# By default every head needs a review that starts with "Verdict: ready", whatever the reason none is there.
fx noready
sed -i.bak '/require_review/d' "$KIT_ORG"
mkpr feat/nr "docs: add nr" "Row: AB01"; NR=$PR; NRH=$H; mark
printf 'Verdict: ready\n\nRead. Secret Project Q is named.\n' >"$F/rvp"
t "post-review: refuses a review with private text" 1 "private text" sh "$tools/post-review.sh" "$NR" "$F/rvp"
t "land: after a refused review, a small change with no ready review on its head is refused" 1 "NOT LANDED $NR: no ready review on $NRH" sh "$tools/land.sh" "$NR" "$NRH"
present "land: it says how to post one" 'post an independent review on'
t "land: nothing was merged without the review" 0 "OPEN" cat "$STUB_DIR/pr/$NR/state"
t "land: the row stays open" 0 "Open (2026-12-01)" grep '^| AB01' "$F/notes/gaps.md"
printf 'Verdict: ready\n\nRead by a session that did not write it.\n' >"$F/rvok"
sh "$tools/post-review.sh" "$NR" "$F/rvok" >/dev/null
: >"$STUB_DIR/reviews-empty"
t "land: reviews that answer empty are no ready review" 1 "NOT LANDED $NR: no ready review on $NRH" sh "$tools/land.sh" "$NR" "$NRH" --dry-run
rm "${STUB_DIR:?}/reviews-empty"
t "land: with the ready review read the same change lands" 0 "LANDED $NR" sh "$tools/land.sh" "$NR" "$NRH"
printf '| `products.app.require_review` | Yes |\n' >>"$KIT_ORG"
mkpr feat/nv "docs: add nv" "Row: AB02"; NV=$PR; NVH=$H; mark
t "land: a require_review other than yes or no stops the tool, it asks for no less" 1 "require_review is yes or no, not Yes" sh "$tools/land.sh" "$NV" "$NVH" --dry-run
printf '| `products.app.require_review` | no |\n' >>"$KIT_ORG"
t "land: with require_review no a small change lands without a review" 0 "would squash-merge" sh "$tools/land.sh" "$NV" "$NVH" --dry-run

# ---------------------------------------------------------------- reads of the checks that fail
fx readfail
mkpr feat/rf "docs: add rf" "Row: AB01"; RF=$PR; RFH=$H; mark
echo fail >"$STUB_DIR/checks-fail"
t "merge-when-green: a read of the checks that fails once is read again" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$RF" "$RFH" --dry-run
echo empty >"$STUB_DIR/checks-fail"
t "merge-when-green: an empty answer of the checks is read again" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$RF" "$RFH" --dry-run
printf 'fail\nempty\nfail\n' >"$STUB_DIR/checks-fail"
t "merge-when-green: checks that cannot be read in three reads are said so" 1 "could not read the checks of $RFH" sh "$tools/merge-when-green.sh" "$RF" "$RFH" --dry-run
present "merge-when-green: it says to try again" "try again"
absent "merge-when-green: a failed read is not called no checks" "no checks on"
rm -f "${STUB_DIR:?}/checks/$RFH"
t "merge-when-green: a head with no checks is still called so" 1 "no checks on $RFH" sh "$tools/merge-when-green.sh" "$RF" "$RFH" --dry-run
absent "merge-when-green: no checks is not a failed read" "could not read"
echo "PENDING test" >"$STUB_DIR/checks/$RFH"; : >"$STUB_DIR/checks-exit-8"
t "merge-when-green: a running check is waited for, also when gh exits 8 for it" 1 "checks still running after 3 reads" sh "$tools/merge-when-green.sh" "$RF" "$RFH" --dry-run
rm "${STUB_DIR:?}/checks-exit-8"; mark
mkdir -p "$STUB_DIR/pr-view-fails"
for k in headRefOid baseRefName isDraft; do
  : >"$STUB_DIR/pr-view-fails/$k"
  t "merge-when-green: a $k that cannot be read is said so" 1 "could not read the $k of pull request $RF" sh "$tools/merge-when-green.sh" "$RF" "$RFH" --dry-run
  rm "${STUB_DIR:?}/pr-view-fails/$k"
done
mkdir -p "$STUB_DIR/pr-view-empty-once"
for k in headRefOid baseRefName isDraft; do
  : >"$STUB_DIR/pr-view-empty-once/$k"
  t "merge-when-green: a $k that answers empty once is read again" 0 "would squash-merge" sh "$tools/merge-when-green.sh" "$RF" "$RFH" --dry-run
done
printf 'fail\nfail\nfail\n' >"$STUB_DIR/checks-fail"
t "land: checks that cannot be read are said so, not called no checks" 1 "NOT LANDED $RF: could not read the checks of $RFH" sh "$tools/land.sh" "$RF" "$RFH"
t "land: nothing was merged on a failed read" 0 "OPEN" cat "$STUB_DIR/pr/$RF/state"
echo fail >"$STUB_DIR/checks-fail"
t "land: a read of the checks that fails once is read again, and it lands" 0 "LANDED $RF" sh "$tools/land.sh" "$RF" "$RFH"

# ---------------------------------------------------------------- land closes what the text closes, and marks a row by all its issues
# A text changed to "Refs #n" after ship: the record bounds what is closed, the text can only take an issue out.
fx refsafter
t "land: a row with an issue, for a text changed after ship" 0 - sh "$tools/issue-for-row.sh" AB02
mkpr feat/ra "docs: add ra" "Closes #1"; L=$PR; LH=$H; mark
printf 'Refs #1\n' >"$STUB_DIR/pr/$L/body"
t "land: lands a change whose text now only refers to the issue" 0 "LANDED $L" sh "$tools/land.sh" "$L" "$LH"
present "land: it says the text no longer closes the issue" "issue demo/app#1: the text no longer closes it, not closed"
t "land: the issue the text only refers to stays open" 0 "OPEN" cat "$STUB_DIR/issue/1/state"
t "land: and its row stays open" 0 "Open (2026-12-01)" grep '^| AB02' "$F/notes/gaps.md"
t "land: no close call went out for it" 1 - grep -q "issue close 1" "$STUB_DIR/calls"
# A row that links an issue of another repository that stays open is part done, not done.
fx spans
mkdir -p "$STUB_DIR/other/other/thing"; echo OPEN >"$STUB_DIR/other/other/thing/9"
t "land: a row with an issue here" 0 - sh "$tools/issue-for-row.sh" AB02
sed -i.bak 's#| demo/app\#1 |#| demo/app\#1 other/thing\#9 |#' "$F/notes/gaps.md"
mkpr feat/sp "docs: add sp" "Closes #1"; L=$PR; LH=$H; mark
t "land: a row whose issue in another repository is open is marked part done" 0 "row AB02: part done (still open: other/thing#9)" sh "$tools/land.sh" "$L" "$LH" --no-main-run
absent "land: it is not marked done" "row AB02: done"
t "land: the row says Part done with the pull request and the open issue" 0 "Part done (2026-12-07): https://github.com/demo/app/pull/$L" grep '^| AB02' "$F/notes/gaps.md"
present "land: the row names the issue still open" "Still open: other/thing#9"
t "land: the issue here is closed" 0 "CLOSED" cat "$STUB_DIR/issue/1/state"
t "land: no close call went to the other repository" 1 - grep -q "issue close 9" "$STUB_DIR/calls"
fx spans-closed
mkdir -p "$STUB_DIR/other/other/thing"; echo CLOSED >"$STUB_DIR/other/other/thing/9"
t "land: a row with an issue here, the other one closed" 0 - sh "$tools/issue-for-row.sh" AB02
sed -i.bak 's#| demo/app\#1 |#| demo/app\#1 Other/Thing\#9 |#' "$F/notes/gaps.md"
mkpr feat/sc "docs: add sc" "Closes #1"; L=$PR; LH=$H; mark
t "land: a row whose issues are all closed is marked done" 0 "row AB02: done" sh "$tools/land.sh" "$L" "$LH" --no-main-run
fx spans-unread
t "land: a row with an issue here, the other one cannot be read" 0 - sh "$tools/issue-for-row.sh" AB02
sed -i.bak 's#| demo/app\#1 |#| demo/app\#1 other/thing\#9 |#' "$F/notes/gaps.md"
mkpr feat/su "docs: add su" "Closes #1"; L=$PR; LH=$H; mark
t "land: an issue whose state cannot be read keeps the row part done and exits 3" 3 "row AB02: part done (state unknown: other/thing#9)" sh "$tools/land.sh" "$L" "$LH" --no-main-run
fx spans-row
t "land: a row with an issue here that the text does not close" 0 - sh "$tools/issue-for-row.sh" AB01
mkpr feat/sr "docs: add sr" "Row: AB01"; L=$PR; LH=$H; mark
t "land: a row the text finishes, whose own issue stays open, is part done" 0 "row AB01: part done (still open: demo/app#1)" sh "$tools/land.sh" "$L" "$LH" --no-main-run
# A row whose issue cell holds two issues is found by either of them.
fx twocell
"$KIT_GH" issue create -R demo/app -t "AB02: one" >/dev/null; "$KIT_GH" issue create -R demo/app -t "AB02: two" >/dev/null
sed -i.bak 's#^| AB02 \(.*\)| none | Open#| AB02 \1| demo/app\#1, demo/app\#2 | Open#' "$F/notes/gaps.md"
mkpr feat/tc "docs: add tc" "$(printf 'Closes #1\nCloses #2')"; L=$PR; LH=$H; mark
t "land: a row whose issue cell holds two issues is marked when both are closed" 0 "row AB02: done" sh "$tools/land.sh" "$L" "$LH" --no-main-run
t "land: that row says Done" 0 "Done (2026-12-07): https://github.com/demo/app/pull/$L" grep '^| AB02' "$F/notes/gaps.md"
fx sync-otherrepo
printf '| AB09 | g | P1 | S | o | - | demo/app#5 other/thing#9 | Open |\n' >>"$F/notes/gaps.md"; mis 5 OPEN "Something"
t "sync-check: a row that links an issue of a repository no key names is never in sync" 2 "not read: other/thing (no key of the product names it)" sh "$tools/sync-check.sh"
present "sync-check: and the SUMMARY says NOT CHECKED" "SUMMARY demo/app: NOT CHECKED (not read: other/thing"
absent "sync-check: no in sync for it" "in sync"
# A product in several repositories: the issues and merged pull requests of every key that shares the list are read.
# sib <repo>: the stand-in folder of that repository; sis/spr: an issue and a merged pull request in it.
sib() { mkdir -p "$STUB_DIR/repos/$1/issue" "$STUB_DIR/repos/$1/pr"; }
sis() { d="$STUB_DIR/repos/$1/issue/$2"; mkdir -p "$d"; echo "$3" >"$d/state"; printf '%s\n' "$4" >"$d/title"; }
spr() { d="$STUB_DIR/repos/$1/pr/$2"; mkdir -p "$d"; printf '%s\n' "$3" >"$d/body"; }
fx sync-sibling
printf '| `products.app_cloud.repo` | demo/app-cloud |\n| `products.app_cloud.shares_list_with` | app |\n' >>"$KIT_ORG"
sib demo/app-cloud
printf '| AB09 | g | P1 | S | o | - | demo/app-cloud#5 | Done (2026-12-02): https://github.com/demo/app-cloud/pull/7 |\n' >>"$F/notes/gaps.md"
sis demo/app-cloud 5 CLOSED "AB09: g"; spr demo/app-cloud 7 "Closes #5"
t "sync-check: a row whose issue in a sibling repository is closed is in sync" 0 "SUMMARY demo/app: in sync" sh "$tools/sync-check.sh"
present "sync-check: and it says what of the sibling is not read" "for the 1 other repositories of the product only the issues and merged pull requests are read"
absent "sync-check: nothing is not read" "not read:"
sis demo/app-cloud 5 OPEN "AB09: g"
t "sync-check: a done row whose issue in a sibling repository is open" 1 "done-row-open-issue AB09: demo/app-cloud#5 is open" sh "$tools/sync-check.sh"
sis demo/app-cloud 5 CLOSED "AB09: g"; sis demo/app-cloud 6 OPEN "Nobody listed this"
t "sync-check: an open issue of a sibling repository that no row links" 1 "issue-without-row demo/app-cloud#6" sh "$tools/sync-check.sh"
rm -r "${STUB_DIR:?}/repos/demo/app-cloud/issue/6"
spr demo/app-cloud 8 "Some text"
t "sync-check: a merged pull request of a sibling repository that names no row" 1 "merged-pr-without-row demo/app-cloud#8" sh "$tools/sync-check.sh"
printf '| `products.app_cloud.since_pr` | 8 |\n' >>"$KIT_ORG"
t "sync-check: the since_pr of the sibling key counts for its pull requests" 0 "in sync" sh "$tools/sync-check.sh"
spr demo/app-cloud 9 "Closes #10"; sis demo/app-cloud 10 OPEN "AB02: Second gap"
sed -i.bak 's#^| AB02 \(.*\)| none | Open#| AB02 \1| demo/app-cloud\#10 | Open#' "$F/notes/gaps.md"
t "sync-check: a sibling pull request that closes the issue of an open row" 1 "open-row-merged-pr AB02: pull request demo/app-cloud#9 merged" sh "$tools/sync-check.sh"
: >"$STUB_DIR/repos/demo/app-cloud/fails"
t "sync-check: a sibling repository that cannot be read is never in sync" 2 "not read: demo/app-cloud (cannot read its issues or pull requests)" sh "$tools/sync-check.sh"
present "sync-check: and the SUMMARY says NOT CHECKED there too" "SUMMARY demo/app: NOT CHECKED"
absent "sync-check: never in sync then" " in sync"
fx sync-alsotwo
printf '| ZZ07 | g | P1 | S | o | - | demo/app#5, demo/app#6 | Open |\n' >"$F/notes/other.md"
printf '| `products.app.also_lists` | %s |\n' "$F/notes/other.md" >>"$KIT_ORG"
mis 5 OPEN "First"; mis 6 OPEN "Second"
t "sync-check: both issues of a row in an also_lists list whose issue cell holds two are known" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-bareaddr
printf '| AB09 | g Issue: https://github.com/demo/app/issues/5 https://github.com/demo/app/issues/6, https://github.com/other/thing/issues/7 | P1 | S | o | - | none | Open |\n' >>"$F/notes/gaps.md"
mis 5 OPEN "First"; mis 6 CLOSED "Second"
t "sync-check: a bare issue address right after an Issue: address is reported, with the row and the address" 1 "bare-issue-address AB09: https://github.com/demo/app/issues/6 follows an Issue: address without its own Issue: word" sh "$tools/sync-check.sh"
present "sync-check: and the next bare one too" "bare-issue-address AB09: https://github.com/other/thing/issues/7"
sed -i.bak 's#^| AB09 .*#| AB09 | g Issue: https://github.com/demo/app/issues/5 Issue: https://github.com/demo/app/issues/6, Issue: https://github.com/demo/app/issues/7 | P1 | S | o | - | none | Open |#' "$F/notes/gaps.md"; mis 7 CLOSED "Third"
t "sync-check: with its own Issue: word before each address the row is in sync" 0 "in sync" sh "$tools/sync-check.sh"
sed -i.bak 's#^| AB09 .*#| AB09 | g Issue: https://github.com/demo/app/issues/5, see https://github.com/demo/app/issues/6 for the history | P1 | S | o | - | none | Open |#' "$F/notes/gaps.md"
t "sync-check: an address in the prose after a word is no bare address" 0 "in sync" sh "$tools/sync-check.sh"
fx sync-nootherrepo
t "sync-check: with no such row the line does not say so" 0 "in sync" sh "$tools/sync-check.sh"
absent "sync-check: no word of other repositories" "other repositories"

# ---------------------------------------------------------------- the Skills read line, at ship and at land
fx shipskills
printf '| `products.app.require_skills_line` | yes |\n' >>"$KIT_ORG"
git checkout -q -b feat/sk origin/main; echo k >k.txt; git add k.txt; git commit -q -m "docs: add k"
printf 'Row: AB01\n' >"$F/sk0"
t "ship: require_skills_line refuses a text without a Skills read line, with the words of land" 1 'the text of the pull request has no line "Skills read: <names>" (products.app.require_skills_line is yes)' sh "$tools/ship.sh" "docs: add k" "$F/sk0"
t "ship: the refused text was not pushed" 1 - git --git-dir="$STUB_BARE" rev-parse -q --verify refs/heads/feat/sk
printf 'Row: AB01\n- Skills read: waza\n1. Skills read: waza\n> Skills read: waza\n' >"$F/sk1"
t "ship: a Skills read line that starts with - or a number, or is quoted, does not count" 1 'has no line "Skills read: <names>"' sh "$tools/ship.sh" "docs: add k" "$F/sk1" --dry-run
printf 'Row: AB01\nSkills read: `\n' >"$F/sk3"
t "ship: a Skills read line that names nothing does not count" 1 'has no line "Skills read: <names>"' sh "$tools/ship.sh" "docs: add k" "$F/sk3" --dry-run
printf '| `products.app.require_skills_line` | maybe |\n' >>"$KIT_ORG"
t "ship: require_skills_line other than yes or no stops the tool" 1 "require_skills_line is yes or no, not maybe" sh "$tools/ship.sh" "docs: add k" "$F/sk0" --dry-run
printf '| `products.app.require_skills_line` | no |\n' >>"$KIT_ORG"
t "ship: without the setting a text without the line ships" 0 "would push" sh "$tools/ship.sh" "docs: add k" "$F/sk0" --dry-run
printf '| `products.app.require_skills_line` | yes |\n' >>"$KIT_ORG"
printf 'Row: AB01\n\nSkills read: `review-code`, `waza`\n' >"$F/sk2"
t "ship: a Skills read line whose first name is in code marks ships" 0 "SHIPPED" sh "$tools/ship.sh" "docs: add k" "$F/sk2"
V=$(printf '%s\n' "$OUT" | sed -n 's/^SHIPPED [^#]*#\([0-9]*\) .*/\1/p'); VH=$(sha .); H=$VH; RVC=$VH; git checkout -q main; mark
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nSkills read: `review-code`')"
t "land: a Skills read line whose first name is in code marks counts, in the text and in the review" 0 "would squash-merge" landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n**Skills read:** `review-code`')"
t "land: and in bold, with a name in code marks" 0 "would squash-merge" landdry
for l in '- Skills read: `review-code`' '1. Skills read: review-code' 'Skills read: `'; do
  norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n%s' "$l")"
  t "land: a review line \"$l\" does not count" 1 'a ready verdict without a line' landdry
done
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nSkills read: review-code')"
printf 'Row: AB01\n\n- Skills read: `review-code`\n' >"$STUB_DIR/pr/$V/body"
t "land: a text whose only Skills read line is a list item is held" 1 'no line "Skills read: <names>"' landdry

# ---------------------------------------------------------------- the fix round: a read after the merge, a new head after ship
# A columns setting that cannot be read, met after the merge: land still says LANDED and that the list cannot be read.
fx badcols
mkpr feat/bc "docs: add bc" "Row: AB01"; L=$PR; LH=$H; mark
printf '| `products.app.columns` | x |\n' >>"$KIT_ORG"
t "land: a list that cannot be read after the merge is said so, and the landing is still reported" 3 "LANDED $L" sh "$tools/land.sh" "$L" "$LH" --no-main-run
present "land: it says the list cannot be read" "the list cannot be read: no row is marked"
# An empty Skills read line followed by text on a later line names nothing, in a review as in a text.
fx skillsblank
printf '| `products.app.require_skills_line` | yes |\n' >>"$KIT_ORG"
mkpr feat/sb "docs: add sb" "$(printf 'Row: AB01\n\nSkills read: waza')"; V=$PR; VH=$H; RVC=$H; mark
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nSkills read:\n\nnothing loaded')"
t "land: a review whose Skills read line is empty, with text on a later line, is held" 1 'a ready verdict without a line' landdry
printf 'Row: AB01\n\nSkills read:\n\nnothing loaded\n' >"$STUB_DIR/pr/$V/body"
t "land: a text whose Skills read line is empty, with text on a later line, is held" 1 'no line "Skills read: <names>"' landdry
# A commit pushed after ship: land asks for ship.sh again, ship.sh posts a record for the new head on the same pull request.
fx newhead
t "land: a row with an issue, for a head pushed after ship" 0 - sh "$tools/issue-for-row.sh" AB02
git checkout -q -b feat/nh origin/main; echo a >nh.txt; git add nh.txt; git commit -q -m "docs: add nh"
printf 'Closes #1\n' >"$F/body-nh"
sh "$tools/ship.sh" "docs: add nh" "$F/body-nh" >/dev/null 2>&1
echo b >>nh.txt; git commit -q -am "docs: fix nh"; git push -q origin feat/nh
L=2; LH=$(sha .); H=$LH; RVC=$LH; V=$L; VH=$LH; mark
printf 'Verdict: ready\n\nRead.\n' >"$F/rvnh"; sh "$tools/post-review.sh" "$L" "$F/rvnh" >/dev/null
printf '| `products.app.require_review` | yes |\n' >>"$KIT_ORG"
t "land: a head pushed after ship, with a record for an earlier head, is refused before the merge" 1 "NOT LANDED $L: the ship record is for an earlier head" sh "$tools/land.sh" "$L" "$LH"
present "land: it names the command that posts a record for this head" "run ship.sh again on the branch"
t "land: nothing was merged without a record for the head" 0 "OPEN" cat "$STUB_DIR/pr/$L/state"
t "ship: again on a branch with an open pull request posts a new record and says so" 0 "pull request #$L is open already: a new ship record for $LH" sh "$tools/ship.sh" "docs: add nh" "$F/body-nh"
present "ship: and opens no second pull request" "SHIPPED demo/app#$L"
t "land: with the new record the change lands and closes the issue" 0 "issue demo/app#1: closed by land" sh "$tools/land.sh" "$L" "$LH" --no-main-run
present "land: and marks the row" "row AB02: done"
git checkout -q main
# A read of the state after the merge call that fails or answers empty is said so, with its own exit code.
fx stateread
mkpr feat/st "docs: add st" "Row: AB01"; L=$PR; LH=$H; mark
mkdir -p "$STUB_DIR/pr-view-fails"; : >"$STUB_DIR/pr-view-fails/state"
t "merge-when-green: a failed read of the state after the merge says so and exits 3" 3 "could not read the state of pull request $L after the merge call" sh "$tools/merge-when-green.sh" "$L" "$LH"
absent "merge-when-green: it does not say not merged" "not merged"
t "merge-when-green: the merge went through" 0 "MERGED" cat "$STUB_DIR/pr/$L/state"
fx stateread2
mkpr feat/st2 "docs: add st2" "Row: AB01"; L=$PR; LH=$H; mark
mkdir -p "$STUB_DIR/pr-view-empty"; : >"$STUB_DIR/pr-view-empty/state"
t "land: an empty read of the state after the merge is NOT KNOWN, exit 4, never NOT LANDED" 4 "NOT KNOWN $L: could not read the state of pull request $L after the merge call" sh "$tools/land.sh" "$L" "$LH"
absent "land: it does not say NOT LANDED" "NOT LANDED"
rm "${STUB_DIR:?}/pr-view-empty/state"
t "land: run again once the state reads, it updates the plan" 0 "row AB01: done" sh "$tools/land.sh" "$L" "$LH" --no-main-run
fx stateread3
mkpr feat/st3 "docs: add st3" "Row: AB01"; L=$PR; LH=$H; mark
mkdir -p "$STUB_DIR/pr-view-empty"; : >"$STUB_DIR/pr-view-empty/mergeCommit"
t "merge-when-green: a merge commit that cannot be read after the merge says so and exits 3" 3 "could not read the merge commit of pull request $L" sh "$tools/merge-when-green.sh" "$L" "$LH"
# GitHub may not have the state or the merge commit yet right after the merge call: an empty answer is read again.
fx readlate
mkpr feat/rl "docs: add rl" "Row: AB01"; L=$PR; LH=$H; mark
mkdir -p "$STUB_DIR/pr-view-empty-once"; : >"$STUB_DIR/pr-view-empty-once/mergeCommit"
t "land: a merge commit that reads empty once after the merge is read again, and the change lands" 0 "LANDED $L" sh "$tools/land.sh" "$L" "$LH" --no-main-run
present "land: and the plan follows it" "row AB01: done"
fx readlate2
mkpr feat/rl2 "docs: add rl2" "Row: AB01"; L=$PR; LH=$H; mark
mkdir -p "$STUB_DIR/pr-view-empty-once"; : >"$STUB_DIR/pr-view-empty-once/state"
t "merge-when-green: a state that reads empty once after the merge is read again" 0 "MERGED" sh "$tools/merge-when-green.sh" "$L" "$LH"

# ---------------------------------------------------------------- the review gate: a review land would not count, a new head ship refuses, a product without CI
# post-review.sh holds a ready review to the rule land.sh holds it to, before it posts it.
fx rvskills
printf '| `products.app.require_skills_line` | yes |\n' >>"$KIT_ORG"
mkpr feat/rs "docs: add rs" "$(printf 'Row: AB01\n\nSkills read: waza')"; V=$PR; VH=$H; RVC=$H; mark
printf 'Verdict: ready\n\nRead.\n\n- Skills read: review-code\n' >"$F/rvlist"
t "post-review: a ready review whose Skills read line is a list item is refused before it is posted" 1 "write it as a line of its own: Skills read: <names>" sh "$tools/post-review.sh" "$V" "$F/rvlist"
present "post-review: it gives the reason" "a list item"
t "post-review: nothing was posted" 0 - test ! -s "$STUB_DIR/pr/$V/reviews"
printf 'Verdict: ready\n\nRead.\n\nSkills read: review-code\n' >"$F/rvline"
t "post-review: a ready review with the line of its own is posted" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvline"
t "land: and land.sh counts that review" 0 "would squash-merge" landdry
printf 'Verdict: not ready\n\nOne finding is open.\n' >"$F/rvnot"
t "post-review: a not ready review needs no Skills read line" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvnot"
sed -i.bak '/require_skills_line/d' "$KIT_ORG"
t "post-review: without the setting a list item does not stop the post" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvlist"
# The refusal for a head with only an older ship record points to the place in the docs that says the way past it.
fx shipagain
git checkout -q -b feat/sa origin/main; echo a >sa.txt; git add sa.txt; git commit -q -m "docs: add sa"
printf 'Row: AB01\n' >"$F/body-sa"; sh "$tools/ship.sh" "docs: add sa" "$F/body-sa" >/dev/null 2>&1
echo b >>sa.txt; git commit -q -am "docs: fix sa"; git push -q origin feat/sa; H=$(sha .); mark; git checkout -q main
t "land: a head with only an older record is refused" 1 "the ship record is for an earlier head" sh "$tools/land.sh" 1 "$H" --dry-run
present "land: it names where the docs say what to do when ship.sh refuses that head" 'docs/adopt.md, "When ship.sh refuses a new head"'
t "docs: that section is in docs/adopt.md" 0 - grep -qx '## When ship.sh refuses a new head' "$here/../../../docs/adopt.md"
t "docs: ship.sh points to it in its header" 0 - grep -q 'docs/adopt.md, "When ship.sh refuses a new head"' "$tools/ship.sh"
# products.<name>.ci = none: no CI checks; a ready review records the local gate on the head instead.
fx noci
mkpr feat/nc "docs: add nc" "Row: AB01"; V=$PR; VH=$H; RVC=$H
t "land: without the ci setting a head with no checks is refused as before" 1 "no checks on $VH" landdry
printf '| `products.app.ci` | none |\n' >>"$KIT_ORG"
t "land: with ci none a change with no review is refused, whatever its size" 1 "products.app.ci is none" landdry
norv; rv maintainer COMMENTED "Verdict: ready"
t "land: with ci none a ready review without a recorded local gate is held" 1 'a ready verdict without a line "Local gate: passed on <head sha>: <commands>"' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nLocal gate: passed on %s: sh tests/run.sh' "$(git rev-parse origin/main)")"
t "land: a local gate recorded on another head does not count" 1 'a ready verdict without a line "Local gate' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n- Local gate: passed on %s: sh tests/run.sh' "$VH")"
t "land: a local gate as a list item does not count" 1 'a ready verdict without a line "Local gate' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nLocal gate: passed on %s:' "$VH")"
t "land: a local gate that names no command does not count" 1 'a ready verdict without a line "Local gate' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nLocal gate: failed on %s: sh tests/run.sh' "$VH")"
t "land: a local gate that did not pass does not count" 1 'a ready verdict without a line "Local gate' landdry
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nLocal gate: passed on %s: sh tests/run.sh, shellcheck' "$VH")"
t "land: with ci none and the local gate on this head the change passes with no check" 0 "would squash-merge" landdry
t "merge-when-green: by itself with ci none it does not merge, land.sh does" 1 "products.app.ci is none" sh "$tools/merge-when-green.sh" "$V" "$VH"
t "merge-when-green: it merged nothing" 0 "OPEN" cat "$STUB_DIR/pr/$V/state"
printf 'Verdict: ready\n\nRead.\n' >"$F/rvnogate"
t "post-review: with ci none a ready review without the local gate is refused before it is posted" 1 "Local gate: passed on $VH: <commands>" sh "$tools/post-review.sh" "$V" "$F/rvnogate"
t "land: with ci none it lands and reads no run on main" 0 "LANDED $V" sh "$tools/land.sh" "$V" "$VH"
present "land: it says main has no CI to read" "main: no CI (products.app.ci is none)"
printf '| `products.app.ci` | None |\n' >>"$KIT_ORG"
t "land: a ci value other than none stops the tool" 1 "products.app.ci is none or not set, not None" landdry

# ---------------------------------------------------------------- the walk: a head that releases or deploys needs a recorded walk
# wpr <branch> <file> <text>: a pull request opened straight on the stand-in, whose one commit writes the text to the
# file; sets V, VH, RVC and H. wready: one ready review on it, with the lines given after the verdict.
wpr() {
  git checkout -q -b "$1" origin/main; mkdir -p "$(dirname "$2")"; printf '%s\n' "$3" >"$2"
  git add "$2"; git commit -q -m "docs: change $2"; git push -q origin "$1"
  printf 'Row: AB01\n' >"$F/wbody"
  url=$("$KIT_GH" pr create -R demo/app -H "$1" -B main -t "docs: change $2" -F "$F/wbody")
  V=${url##*/}; VH=$(sha .); RVC=$VH; H=$VH; mark; git checkout -q main
}
wready() { norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n%s' "${1-Read.}")"; }
walkline() { printf 'Walk: install, first run, update, uninstall; edge cases: empty, huge, offline, all passed on %s' "$1"; }
fx walk
printf '# Changelog\n\n## Unreleased\n\n- A change.\n\n## v0.1.0 - 2026-12-01\n\n- First.\n' >CHANGELOG.md
git add CHANGELOG.md; git commit -q -m "docs: changelog"; git push -q origin main
printf '| `products.app.deploy_paths` | `^deploy/`, `^site/wrangler\\.toml$` |\n' >>"$KIT_ORG"
# A head that triggers none: a small docs change passes without a walk.
wpr docs/plain notes.txt "plain"; wready
t "land: a head that neither releases nor deploys needs no walk" 0 "would squash-merge" landdry
# Trigger one: a release branch.
wpr release/v0-2-0 notes2.txt "release"; wready
t "land: a ready review without a walk on a release branch is held" 1 'a ready verdict without a line "Walk: <the flows walked and the edge cases> on <head sha>"' landdry
present "land: it names the release branch as the reason" "its branch release/v0-2-0 is a release branch"
present "land: it says the review has no walk line" 'it has no line "Walk:"'
wready "$(walkline "$VH")"
t "land: with the walk recorded on this head the release branch passes" 0 "would squash-merge" landdry
wready "$(walkline "$(git rev-parse origin/main)")"
t "land: a walk recorded on another head does not count" 1 'a ready verdict without a line "Walk:' landdry
present "land: it says the walk line is not on this head" "its \"Walk:\" line does not end in \"on $VH\""
wready "- $(walkline "$VH")"
t "land: a walk as a list item does not count" 1 'a ready verdict without a line "Walk:' landdry
present "land: it says the walk line is a list item" 'its "Walk:" line is a list item'
wready "> $(walkline "$VH")"
t "land: a quoted walk does not count" 1 'its "Walk:" line is quoted' landdry
wready "$(printf 'Walk: on %s' "$VH")"
t "land: a walk that names nothing before the head does not count" 1 'a ready verdict without a line "Walk:' landdry
present "land: it says the walk line names nothing" "its \"Walk:\" line names nothing before \"on $VH\""
wready "$(printf 'Walk: /en/privacy and /id/privacy at 1440 and 390 px, light and dark, all passed on %s' "$VH")"
t "land: a walk line that starts with a path counts" 0 "would squash-merge" landdry
wready "$(printf '## Walk: install, update; edge cases: empty, offline, all passed on %s' "$VH")"
t "land: a walk line written as a heading counts" 0 "would squash-merge" landdry
wready "$(printf '#### Walk: install, all passed on %s' "$VH")"
t "land: a walk line under four heading marks is held, and it says why" 1 'its "Walk:" line has a heading mark the walk does not take' landdry
present "land: it says the form that counts" "The form that counts is a line of its own: Walk: <the flows walked and the edge cases> on $VH"
# Trigger two: a change of a version heading of CHANGELOG.md.
sed 's/^## Unreleased$/## v0.2.0 - 2026-12-07/' CHANGELOG.md >"$F/cl-release"
wpr docs/cl-release CHANGELOG.md "$(cat "$F/cl-release")"; wready
t "land: a ready review without a walk on a change of a CHANGELOG.md version heading is held" 1 'a ready verdict without a line "Walk:' landdry
present "land: it names the changelog as the reason" "it changes a version heading of CHANGELOG.md"
wready "$(walkline "$VH")"
t "land: with the walk the changelog release passes" 0 "would squash-merge" landdry
sed 's/^- A change\.$/- A change.\n- Another change./' CHANGELOG.md >"$F/cl-entry"
wpr docs/cl-entry CHANGELOG.md "$(cat "$F/cl-entry")"; wready
t "land: a new entry under Unreleased in CHANGELOG.md needs no walk" 0 "would squash-merge" landdry
wpr docs/cl-big CHANGELOG.md "$(cat "$F/cl-entry")"; wready; : >"$STUB_DIR/files-no-patch"
t "land: a CHANGELOG.md whose patch GitHub does not give needs a walk" 1 "a patch GitHub does not give" landdry
rm "${STUB_DIR:?}/files-no-patch"
# Trigger three: a path of products.<name>.deploy_paths.
wpr docs/deploy deploy/app.conf "port 80"; wready
t "land: a ready review without a walk on a deploy path is held" 1 'a ready verdict without a line "Walk:' landdry
present "land: it names the deploy path" "it touches deploy/app.conf (products.app.deploy_paths)"
wready "$(walkline "$VH")"
t "land: with the walk the deploy change passes" 0 "would squash-merge" landdry
wpr docs/wrangler site/wrangler.toml "name = x"; wready
t "land: the second pattern of deploy_paths is read too" 1 "it touches site/wrangler.toml" landdry
wpr docs/deploy-near site/wrangler.toml.bak "name = x"; wready
t "land: a path the patterns do not match needs no walk" 0 "would squash-merge" landdry
# The settings and the reads.
wpr docs/deploy2 deploy/b.conf "port 81"; wready
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
t "land: require_walk no turns the walk check off" 0 "would squash-merge" landdry
printf '| `products.app.require_walk` | maybe |\n' >>"$KIT_ORG"
t "land: require_walk other than yes or no stops the tool" 1 "products.app.require_walk is yes or no, not maybe" landdry
printf '| `products.app.require_walk` | yes |\n' >>"$KIT_ORG"
: >"$STUB_DIR/pr-files-fail"
t "land: files that cannot be read for the walk check are a refusal" 1 "cannot read the files of the pull request" landdry
rm "${STUB_DIR:?}/pr-files-fail"
mkdir -p "$STUB_DIR/pr-view-empty"; : >"$STUB_DIR/pr-view-empty/headRefName"
t "land: a branch that cannot be read for the walk check is a refusal" 1 "cannot read the branch of the pull request" landdry
rm "${STUB_DIR:?}/pr-view-empty/headRefName"
printf '| `products.app.deploy_paths` | `^deploy/(` |\n' >>"$KIT_ORG"
t "land: a deploy_paths pattern grep cannot read stops the tool" 1 "products.app.deploy_paths is not a valid pattern" landdry
printf '| `products.app.deploy_paths` | `^deploy/` |\n' >>"$KIT_ORG"
# Every changed file is read: all pages of GitHub's list, counted against the pull request's changed_files.
SV=$V; SVH=$VH
git checkout -q -b docs/wide origin/main; mkdir -p d deploy; i=1; while [ $i -le 149 ]; do echo "$i" >"d/f$i.txt"; i=$((i + 1)); done
echo "port 82" >deploy/app.conf; git add d deploy; git commit -q -m "docs: a wide change"; git push -q origin docs/wide
printf 'Row: AB01\n' >"$F/wbody"
url=$("$KIT_GH" pr create -R demo/app -H docs/wide -B main -t "docs: a wide change" -F "$F/wbody")
V=${url##*/}; VH=$(sha .); RVC=$VH; H=$VH; mark; git checkout -q main; wready
t "land: a deploy path on the second page of 150 changed files needs a walk" 1 "it touches deploy/app.conf (products.app.deploy_paths)" landdry
wready "$(walkline "$VH")"
t "land: all 150 files over two pages are read and counted" 0 "would squash-merge" landdry
echo 151 >"$STUB_DIR/changed-files"
t "land: a count of changed files that differs from the list is a refusal" 1 "NOT LANDED $V: cannot read the files of the pull request $V: GitHub counts 151 changed files and listed 150" landdry
absent "land: the refusal comes from the first read of the files, not the walk check" "walk check"
printf 'Verdict: ready\n\nRead.\n\n%s\n' "$(walkline "$VH")" >"$F/rvwide"
t "post-review: a count of changed files that differs is a refusal of the walk check" 1 "GitHub counts 151 changed files and listed 150 for the walk check" sh "$tools/post-review.sh" "$V" "$F/rvwide"
echo 2999 >"$STUB_DIR/changed-files"
t "land: 2999 changed files are not refused for their number" 1 "GitHub counts 2999 changed files" landdry
absent "land: 2999 is under the limit of GitHub's list" "no more than 3000"
echo 3000 >"$STUB_DIR/changed-files"
t "land: 3000 changed files, where GitHub's list stops, are a refusal" 1 "changes 3000 files, and GitHub lists no more than 3000" landdry
rm "${STUB_DIR:?}/changed-files"
echo 2 >"$STUB_DIR/files-page-fails"
t "land: a page of the files that cannot be read is a refusal" 1 "NOT LANDED $V: cannot read the files of the pull request $V" landdry
absent "land: it says the read failed, not a count" "GitHub counts"
rm "${STUB_DIR:?}/files-page-fails"
: >"$STUB_DIR/pr-get-fails"
t "land: a count of changed files that cannot be read is a refusal" 1 "no count of changed files" landdry
rm "${STUB_DIR:?}/pr-get-fails"
V=$SV; VH=$SVH; RVC=$VH; H=$VH
# post-review.sh holds a ready review to the same rule before it posts it.
printf 'Verdict: ready\n\nRead.\n' >"$F/rvnowalk"
t "post-review: a ready review without a walk on a head that deploys is refused before it is posted" 1 "Walk: <the flows walked and the edge cases> on $VH" sh "$tools/post-review.sh" "$V" "$F/rvnowalk"
present "post-review: it says why the walk does not count" 'it has no line "Walk:"'
printf 'Verdict: ready\n\nRead.\n\nWalk: install on %s\n' "$(printf %s "$VH" | cut -c1-12)" >"$F/rvshort"
t "post-review: a walk on a short sha is refused, and it says why" 1 "does not end in \"on $VH\"" sh "$tools/post-review.sh" "$V" "$F/rvshort"
printf 'Verdict: ready\n\nRead.\n\nWalk: on %s\n' "$VH" >"$F/rvempty"
t "post-review: a walk that names nothing is refused, and it says why" 1 "names nothing before \"on $VH\"" sh "$tools/post-review.sh" "$V" "$F/rvempty"
printf 'Verdict: ready\n\nRead.\n\n- %s\n' "$(walkline "$VH")" >"$F/rvlist"
t "post-review: a walk as a list item is refused, and it says why" 1 "line is a list item" sh "$tools/post-review.sh" "$V" "$F/rvlist"
printf 'Verdict: ready\n\nRead.\n\nWalk: /en/privacy and /id/privacy at 1440 px, all passed on %s\n' "$VH" >"$F/rvpath"
t "post-review: a walk line that starts with a path is posted" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvpath"
printf 'Verdict: ready\n\nRead.\n\n## Walk: install and update, all passed on %s\n' "$VH" >"$F/rvheading"
t "post-review: a walk line written as a heading is posted" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvheading"
printf 'Verdict: ready\n\nRead.\n\n1. Walk: install, all passed on %s\n' "$VH" >"$F/rvnumber"
printf 'Verdict: ready\n\nRead.\n\n* Walk: install, all passed on %s\n' "$VH" >"$F/rvstar"
t "post-review: a walk line after a list mark * is refused as a list item" 1 'its "Walk:" line is a list item' sh "$tools/post-review.sh" "$V" "$F/rvstar"
printf 'Verdict: ready\n\nRead.\n\n#Walk: install, all passed on %s\n' "$VH" >"$F/rvnoblank"
t "post-review: a heading mark with no blank after it is refused, and it says why" 1 'its "Walk:" line has a heading mark the walk does not take' sh "$tools/post-review.sh" "$V" "$F/rvnoblank"
t "post-review: a numbered walk line is refused, and it says the form that counts" 1 "The form that counts is a line of its own: Walk: <the flows walked and the edge cases> on $VH" sh "$tools/post-review.sh" "$V" "$F/rvnumber"
printf 'Verdict: ready\n\nRead.\n\n%s\n' "$(walkline "$VH")" >"$F/rvwalk"
t "post-review: with the walk it is posted" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvwalk"
printf 'Verdict: not ready\n\nNo walk yet.\n' >"$F/rvwalknot"
t "post-review: a not ready review needs no walk" 0 "REVIEWED" sh "$tools/post-review.sh" "$V" "$F/rvwalknot"

# ---------------------------------------------------------------- the walk, round two: no review at all, more heading forms, the tag
# A head that releases needs a ready review with the walk also where require_review is no.
fx walknoreview
mkpr release/rn "docs: add rn" "Row: AB01"; V=$PR; VH=$H; RVC=$H; mark
t "land: with require_review no a release head with no review is refused" 1 "its branch release/rn is a release branch: a ready review records the walk" landdry
rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n%s' "$(walkline "$VH")")"
t "land: with a ready review that records the walk it passes" 0 "would squash-merge" landdry
# Other common forms of a version heading, and a changelog below the top folder.
fx walkheads
printf '# Changelog\n\n## Unreleased\n\n- A change.\n' >CHANGELOG.md; mkdir -p pkg; cp CHANGELOG.md pkg/CHANGELOG.md
git add CHANGELOG.md pkg/CHANGELOG.md; git commit -q -m "docs: changelogs"; git push -q origin main
for h in '## Version 0.3.0' '### 1.2.0' '## [1.2.3] - 2026-12-22' '## v1.2.3' '## 1.2.3 - 2026-12-22' '## [v1.2.3]'; do
  sed "s/^## Unreleased\$/$h/" CHANGELOG.md >"$F/cl-form"
  wpr "docs/form-$(printf '%s' "$h" | tr -c 'a-z0-9' '-')" CHANGELOG.md "$(cat "$F/cl-form")"; wready
  t "land: the changelog heading \"$h\" is a version heading" 1 "it changes a version heading of CHANGELOG.md" landdry
done
sed 's/^## Unreleased$/## v0.3.0/' pkg/CHANGELOG.md >"$F/cl-pkg"
wpr docs/pkg pkg/CHANGELOG.md "$(cat "$F/cl-pkg")"; wready
t "land: a version heading of a CHANGELOG.md below the top folder counts" 1 "it changes a version heading of pkg/CHANGELOG.md" landdry
sed 's/^## Unreleased$/## Notes 2026/' CHANGELOG.md >"$F/cl-notver"
wpr docs/notver CHANGELOG.md "$(cat "$F/cl-notver")"; wready
t "land: a heading that names no version is no release" 0 "would squash-merge" landdry
mkdir -p lower; printf '# Changelog\n\n## Unreleased\n\n- A change.\n' >lower/changelog.md
git add lower/changelog.md; git commit -q -m "docs: a lower-case changelog"; git push -q origin main
sed 's/^## Unreleased$/## v0.4.0/' lower/changelog.md >"$F/cl-lower"
wpr docs/lower lower/changelog.md "$(cat "$F/cl-lower")"; wready
t "land: a version heading of a changelog.md in lower case counts" 1 "it changes a version heading of lower/changelog.md" landdry
# release.sh: the tagged head needs a ready review that recorded the walk on the head of its pull request.
fx relwalk
mkdir -p "$STUB_DIR/perm"; echo read >"$STUB_DIR/perm/stranger"
printf 'Notes.\n\nRollback: undo it.\n' >"$F/notes-ok"
mkpr feat/rw "docs: add rw" "Row: AB01"; V=$PR; VH=$H; RVC=$H; mark
sh "$tools/land.sh" "$V" "$VH" --no-main-run >/dev/null 2>&1
echo "CI:completed:success" >"$STUB_DIR/runs/$(git --git-dir="$STUB_BARE" rev-parse main)"
t "release: a head whose pull request has no review with the walk is not tagged" 1 "no ready review of pull request #$V records the walk on its head $VH" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
present "release: it says the way out" "a release is one pull request; if it was split over several, rebase the last pull request onto the others, walk it again on its new head, and post the review with that Walk line"
rv maintainer COMMENTED "$(printf 'Verdict: not ready\n\n%s' "$(walkline "$VH")")"
t "release: a not ready review with the walk does not count" 1 "no ready review of pull request #$V" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rv stranger COMMENTED "$(printf 'Verdict: ready\n\n%s' "$(walkline "$VH")")"
t "release: a ready review with the walk by a login without write access does not count" 1 "no ready review of pull request #$V" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n%s' "$(walkline "$(git rev-parse origin/main)")")"
t "release: a walk recorded on another commit does not count" 1 "no ready review of pull request #$V" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
present "release: it says why the walk of that review does not count" "(the ready review of maintainer: its \"Walk:\" line does not end in \"on $VH\""
rv maintainer COMMENTED "$(printf 'Verdict: ready\n\nWalk: /en/privacy at 1440 px, all passed on %s' "$VH")"
t "release: a walk line that starts with a path counts" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
norv; rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n### Walk: install, all passed on %s' "$VH")"
t "release: a walk line written as a heading counts" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n%s' "$(walkline "$VH")")"
t "release: with a ready review that records the walk on the head the tag is made" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
# A squash merge that holds more than the walked head: main moved after the branch was made.
git pull -q origin main; mkpr feat/rw2 "docs: add rw2" "Row: AB01"; V=$PR; VH=$H; RVC=$H
echo other >other.txt; git add other.txt; git commit -q -m "docs: other change on main"; git push -q origin main
"$KIT_GH" pr merge "$V" -R demo/app --squash --match-head-commit "$VH"
echo "CI:completed:success" >"$STUB_DIR/runs/$(git --git-dir="$STUB_BARE" rev-parse main)"
rv maintainer COMMENTED "$(printf 'Verdict: ready\n\n%s' "$(walkline "$VH")")"
t "release: a merge that holds changes the walked head did not have is not tagged" 1 "holds changes the walked head $VH did not have" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
present "release: it says the way out" "a release is one pull request; if it was split over several, rebase the last pull request onto the others, walk it again on its new head, and post the review with that Walk line"
printf '| `products.app.require_walk` | maybe |\n' >>"$KIT_ORG"
t "release: require_walk other than yes or no stops the tool" 1 "products.app.require_walk is yes or no, not maybe" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
printf '| `products.app.require_walk` | yes |\n' >>"$KIT_ORG"
git pull -q origin main; git commit -q --allow-empty -m "docs: straight to main"; git push -q origin main
echo "CI:completed:success" >"$STUB_DIR/runs/$(git rev-parse HEAD)"
t "release: a head pushed straight to main is not tagged" 1 "is no squash merge of a pull request" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run
present "release: it says the way out" "a release is one pull request; if it was split over several, rebase the last pull request onto the others, walk it again on its new head, and post the review with that Walk line"
printf '| `products.app.require_walk` | no |\n' >>"$KIT_ORG"
t "release: require_walk no tags it" 0 "would tag v0.1.0" sh "$tools/release.sh" v0.1.0 "$F/notes-ok" --dry-run

echo "tools: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
