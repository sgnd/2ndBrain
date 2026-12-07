#!/bin/sh
# fill-template.sh: writes a copy of a template with every {{key}} replaced by that key's value in
# ORGANIZATION.md (for example {{org.short_name}}). It stops, and writes nothing, when a key has no value.
# Usage: sh fill-template.sh <template> <output file>     (the output file must not exist yet)
# It never overwrites a file. Needs: awk. Exit: 0 written, 1 failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
[ $# -eq 2 ] || { echo "usage: sh fill-template.sh <template> <output file>" >&2; exit 2; }
in=$1; out=$2
[ -f "$in" ] || die "no template $in"
[ ! -e "$out" ] || die "$out exists already: the tool never overwrites"
vals=$(mktemp "${TMPDIR:-/tmp}/kit-fill.XXXXXX"); res=$(mktemp "${TMPDIR:-/tmp}/kit-fill.XXXXXX")
trap 'rm -f "$vals" "$res"' EXIT; trap 'exit 130' INT TERM
org_all >"$vals"
[ -s "$vals" ] || die "no values: $(org_file) is missing or holds no rows"
if awk -F'\t' 'FNR == NR { v[$1] = $2; next }
  { t = $0
    while (match(t, /\{\{[a-z][a-z0-9_.-]*\}\}/)) {
      k = substr(t, RSTART + 2, RLENGTH - 4)
      if (!(k in v)) { print k > "/dev/stderr"; bad = 1 }
      t = substr(t, RSTART + RLENGTH) } }
  END { exit bad }' "$vals" "$in" 2>"$res"; then :; else
  die "the template names keys that have no value in $(org_file): $(tr '\n' ' ' <"$res")"
fi
awk -F'\t' 'FNR == NR { v[$1] = $2; next }
  { t = $0; o = ""
    while (match(t, /\{\{[a-z][a-z0-9_.-]*\}\}/)) {
      k = substr(t, RSTART + 2, RLENGTH - 4)
      o = o substr(t, 1, RSTART - 1) v[k]; t = substr(t, RSTART + RLENGTH) }
    print o t }' "$vals" "$in" >"$res"
cat "$res" >"$out"
say "wrote $out"
