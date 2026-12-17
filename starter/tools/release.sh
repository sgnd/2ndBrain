#!/bin/sh
# release.sh: tags the default branch and writes its release entry, then marks the released rows.
# Usage: sh release.sh <vX.Y.Z> <notes file> [<asset file> ...] [--dry-run]
#   Run it in a checkout of the repository; it refuses when origin is another GitHub repository than the product's.
# It refuses:
#   - a version that is not vX.Y.Z, that exists already, or that is not above the newest vX.Y.Z tag;
#     a major version (v1.0.0 and up, or a new major) unless KIT_MAJOR_YES names that version
#     (KIT_MAJOR_YES=v2.0.0), the person's yes for this version only;
#   - notes that are empty or have no line starting "Rollback:" (how to undo this release);
#   - in a public repository, notes that hold private text (the privacy gate);
#   - a head of origin/<default branch> whose CI runs are not all finished and green (a green pull request run
#     is not enough).
# With assets, it writes checksums.txt (SHA-256) and attaches it with them. The assets are the files you name, from
# your disk: nothing ties them to the tagged commit, so build them from that commit first.
# If the entry cannot be written after the tag was pushed, the tool says so and how to recover (a tag without an
# entry is also what sync-check.sh reports as tag-without-release). The release title is the tag alone.
# Then each row marked done with a pull request of this repository that this release brings is marked "Released" (the
# address is compared with its owner and repository, in any letter case: a shared list holds rows of other repositories).
# Needs: git, gh, sha256sum or shasum. Exit: 0 released, 1 refused or failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
v=; notes=; assets=
for a in "$@"; do
  case $a in --dry-run) dry=1 ;; -*) echo "usage: sh release.sh <vX.Y.Z> <notes file> [<asset> ...] [--dry-run]" >&2; exit 2 ;;
    *) if [ -z "$v" ]; then v=$a; elif [ -z "$notes" ]; then notes=$a; else assets="$assets $a"; fi ;; esac
done
[ -n "$notes" ] || { echo "usage: sh release.sh <vX.Y.Z> <notes file> [<asset> ...] [--dry-run]" >&2; exit 2; }
printf '%s' "$v" | grep -qE '^v[0-9]+\.[0-9]+\.[0-9]+$' || die "the version is vX.Y.Z, not $v"
[ -s "$notes" ] || die "the notes file $notes is empty"
grep -qE '^Rollback: *[^ ]' "$notes" || die "the notes have no line 'Rollback: <how to undo this release>'"
R=$(repo); b=$(branch)
need_origin
[ "$(visibility)" != public ] || private_check "$notes"
git fetch -q --tags origin
tags=$(git ls-remote --tags origin | sed -n 's#.*refs/tags/\(v[0-9]*\.[0-9]*\.[0-9]*\)$#\1#p' | sort -t. -k1.2,1n -k2,2n -k3,3n)
printf '%s\n' "$tags" | grep -qx "$v" && die "the tag $v exists already"
prev=$(printf '%s\n' "$tags" | sed '/^$/d' | tail -1)
if [ -n "$prev" ]; then
  top=$(printf '%s\n%s\n' "$prev" "$v" | sort -t. -k1.2,1n -k2,2n -k3,3n | tail -1)
  [ "$top" = "$v" ] && [ "$v" != "$prev" ] || die "$v is not above the newest tag $prev"
fi
major=${v#v}; major=${major%%.*}; pmajor=${prev#v}; pmajor=${pmajor%%.*}
if [ "$major" -ge 1 ] && [ "$major" != "${pmajor:-0}" ] && [ "${KIT_MAJOR_YES:-}" != "$v" ]; then
  die "$v is a major release: it needs the person's yes for this version (KIT_MAJOR_YES=$v for this one run)"
fi
target=$(git rev-parse "origin/$b")
runs=$(kit_gh run list -R "$R" --branch "$b" --commit "$target" --json name,status,conclusion -q '.[] | "\(.name | gsub("[ :]"; "-")):\(.status):\(.conclusion)"' | tr '\n' ' ')
[ -n "$runs" ] || die "no CI run on $b at $target: no tag"
printf '%s\n' "$runs" | tr ' ' '\n' | sed '/^$/d' | grep -vqE ':completed:(success|skipped|neutral)$' &&
  die "CI on $b at $target is not all finished and green: $runs"
for f in $assets; do [ -f "$f" ] || die "no asset $f"; done
if [ "$dry" = 1 ]; then echo "dry-run: would tag $v at $target and write its release entry with${assets:- no} assets"; exit 0; fi

T=$(mktemp -d "${TMPDIR:-/tmp}/kit-release.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
files=
if [ -n "$assets" ]; then
  for f in $assets; do
    if command -v sha256sum >/dev/null 2>&1; then s=$(sha256sum "$f" | cut -d' ' -f1); else s=$(shasum -a 256 "$f" | cut -d' ' -f1); fi
    printf '%s  %s\n' "$s" "$(basename "$f")" >>"$T/checksums.txt"
  done
  files="$assets $T/checksums.txt"
fi
git tag -a "$v" -m "$v" "$target"
git push -q origin "refs/tags/$v"
# shellcheck disable=SC2086  # the asset list is words on purpose
kit_gh release create "$v" -R "$R" --title "$v" --notes-file "$notes" --verify-tag $files >/dev/null ||
  die "the tag $v is on origin but the release entry failed. Write the entry by hand: gh release create $v -R $R --title $v --notes-file $notes --verify-tag$files. Or, with the person's yes, take the tag back: git push origin :refs/tags/$v and git tag -d $v"
kit_gh release view "$v" -R "$R" --json tagName -q .tagName | grep -qx "$v" || die "the release entry of $v cannot be read back"
echo "tag $v at $target, release entry written$( [ -z "$assets" ] || echo ", with checksums.txt")"

# The rows this release brings: pull requests merged since the previous tag, "(#n)" in the squash subjects.
range=$target; [ -z "$prev" ] || range="$prev..$target"
for n in $(git log --format=%s "$range" | sed -n 's/.*(#\([0-9][0-9]*\))$/\1/p'); do
  for id in $(rows | awk -F'\t' -v n="$n" -v R="$R" 'BEGIN { r = tolower(R); gsub(/[.]/, "[.]", r) }
    $2 == "done" && tolower($4) ~ ("github[.]com/" r "/pull/" n "([^0-9]|$)") { print $1 }'); do
    sh "$kit_dir/mark-row.sh" "$id" released "$v." >/dev/null && echo "row $id: released in $v"
  done
done
echo "RELEASED $v"
