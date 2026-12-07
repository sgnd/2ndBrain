# lib.sh: helpers shared by the kit tools. Each tool sources it; it is never run by itself.
# Every organization-specific value comes from ORGANIZATION.md (a copy of ../ORGANIZATION.example.md),
# read by org.awk. No tool holds a name, an address or a repository of its own.
# Settings for tests and for one run: KIT_ORG (the organization file), KIT_PRODUCT (the product key),
# KIT_GH (the command that stands in for gh), KIT_VISIBILITY (public or private), KIT_DATE (YYYY-MM-DD),
# KIT_WAIT (seconds between two reads of a check, default 30), KIT_TRIES (reads before giving up, default 120).
# shellcheck shell=sh

kit_name=${0##*/}
kit_dir=$(cd "$(dirname "$0")" && pwd)
dry=0

die() { echo "$kit_name: $*" >&2; exit 1; }
say() { echo "$kit_name: $*"; }
today() { printf '%s\n' "${KIT_DATE:-$(date +%Y-%m-%d)}"; }

# The one function that talks to GitHub. Tests point KIT_GH at a stub.
kit_gh() { "${KIT_GH:-gh}" "$@"; }

# run <command ...>: runs a command that changes something; in a dry run it only prints it.
run() { if [ "$dry" = 1 ]; then echo "dry-run: $*"; else "$@"; fi; }

org_file() {
  if [ -n "${KIT_ORG:-}" ]; then printf '%s\n' "$KIT_ORG"; return 0; fi
  top=$(git rev-parse --show-toplevel 2>/dev/null || true)
  if [ -n "$top" ] && [ -f "$top/ORGANIZATION.md" ]; then printf '%s\n' "$top/ORGANIZATION.md"; return 0; fi
  printf '%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}/2ndbrain/ORGANIZATION.md"
}

# org_all: every key and value of the organization file, tab separated.
org_all() { f=$(org_file); [ -f "$f" ] && awk -f "$kit_dir/org.awk" "$f"; return 0; }

# org <key> [default]: the value of one key. Without a default, a missing key stops the tool with a sentence
# that names the key and the file.
org() {
  f=$(org_file); v=
  [ -f "$f" ] && v=$(awk -v want="$1" -f "$kit_dir/org.awk" "$f")
  if [ -n "$v" ]; then printf '%s\n' "$v"; return 0; fi
  if [ $# -ge 2 ]; then printf '%s\n' "$2"; return 0; fi
  [ -f "$f" ] || die "no organization file at $f: copy ORGANIZATION.example.md there and fill it in, or set KIT_ORG"
  die "the key $1 is missing in $f: add a row for it (ORGANIZATION.example.md shows each key)"
}

# product: the product key of the current repository, found by its origin address in products.<name>.repo.
product() {
  if [ -n "${KIT_PRODUCT:-}" ]; then printf '%s\n' "$KIT_PRODUCT"; return 0; fi
  url=$(git remote get-url origin 2>/dev/null) || die "no origin remote here: set KIT_PRODUCT"
  r=$(printf '%s\n' "$url" | sed -E 's#^.*github\.com[:/]##; s#\.git$##')
  p=$(org_all | awk -F'\t' -v r="$r" '$1 ~ /^products\.[^.]+\.repo$/ && $2 == r { split($1, a, "."); print a[2]; exit }')
  [ -n "$p" ] || die "no products.<name>.repo row says $r in $(org_file): add it, or set KIT_PRODUCT"
  printf '%s\n' "$p"
}

# pkey <field> [default]: products.<product>.<field>.
pkey() { p=$(product) || exit 1; if [ $# -ge 2 ]; then org "products.$p.$1" "$2"; else org "products.$p.$1"; fi; }

repo() { pkey repo; }
branch() { pkey branch main; }
list_file() { pkey list; }

# visibility: public or private. KIT_VISIBILITY, then products.<name>.visibility, then GitHub.
visibility() {
  if [ -n "${KIT_VISIBILITY:-}" ]; then printf '%s\n' "$KIT_VISIBILITY"; return 0; fi
  v=$(pkey visibility "")
  [ -n "$v" ] || v=$(kit_gh repo view "$(repo)" --json visibility -q .visibility | tr '[:upper:]' '[:lower:]')
  printf '%s\n' "$v"
}

# ids_public: yes when the row IDs of this product may appear on its public pages (products.<name>.public_ids).
ids_public() { [ "$(visibility)" != public ] || [ "$(pkey public_ids yes)" = yes ]; }

# rows: one line per row of the list: ID, state, issue cell, status cell, line number, gap (tab separated).
rows() { awk -f "$kit_dir/rows.awk" "${1:-$(list_file)}"; }

# body_rows <file> and body_issues <file> <owner/repo>: what a pull request text names.
# A row is named on a line "Row: AB12" (several IDs may follow); an issue on a line
# "Closes #12", "Fixes owner/repo#12", "Refs https://github.com/owner/repo/issues/12".
body_rows() {
  grep -iE '^Row:' "$1" | sed -E 's/^[Rr][Oo][Ww]: *//' | tr ',;. ' '\n\n\n\n' |
    grep -E '^[A-Z][A-Z]?[A-Z]?[0-9]+$' || true
}
body_issues() {
  grep -iE '^(closes|fixes|resolves|refs) +' "$1" | awk -v R="$2" '{
    t = $2
    if (t ~ /^https:\/\/github\.com\/[^\/]+\/[^\/]+\/issues\/[0-9]/) { split(t, a, "/"); t = a[4] "/" a[5] "#" a[7] }
    else if (t ~ /^#[0-9]/) t = R t
    sub(/[^0-9]+$/, "", t)
    if (t ~ /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+#[0-9]+$/) print t }'
}

# private_check <file ...>: the privacy gate on text that is about to go to a public page.
private_check() { sh "$kit_dir/check-private.sh" --no-files --file "$@" >/dev/null 2>&1 || {
  sh "$kit_dir/check-private.sh" --no-files --file "$@" >&2 || true
  die "private text in what would be public: see the lines above"; }; }

# set_cell <ID> <issue|status> <text> [list]: writes one cell of one row; refuses when the row is not there once
# or the file changed meanwhile. In a dry run it prints the new row instead.
set_cell() {
  l=${4:-$(list_file)}
  [ -f "$l" ] || die "no list at $l"
  new=$(mktemp "${TMPDIR:-/tmp}/kit-row.XXXXXX")
  before=$(cksum <"$l")
  if ! KIT_VALUE=$3 awk -v id="$1" -v cell="$2" -f "$kit_dir/set-cell.awk" "$l" >"$new"; then
    rm -f "$new"; die "row $1 is not in $l exactly once: nothing written"
  fi
  if [ "$dry" = 1 ]; then echo "dry-run: row $1 would read:"; grep -E "^\| *\**$1\** *\|" "$new"; rm -f "$new"; return 0; fi
  [ "$(cksum <"$l")" = "$before" ] || { rm -f "$new"; die "$l changed while writing: nothing written, try again"; }
  cat "$new" >"$l"; rm -f "$new"
}
