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
#   - with products.<name>.require_walk yes (the default), a head of origin/<default branch> that is no squash merge of
#     a pull request, that holds other changes than the head of that pull request (its tree differs: main moved before
#     the merge), or whose pull request has no ready review with a line "Walk: <...> on <its head sha>" (the walk of
#     every real user flow and the edge-case list), by you or a login with write access.
# With assets, it writes checksums.txt (SHA-256) and attaches it with them. The assets are the files you name, from
# your disk: nothing ties them to the tagged commit, so build them from that commit first.
# If the entry cannot be written after the tag was pushed, the tool says so and how to recover (a tag without an
# entry is also what sync-check.sh reports as tag-without-release). The release title is the tag alone.
# Then each row marked done with a pull request of this repository that this release brings is marked "Released" (the
# address is compared with its owner and repository, in any letter case: a shared list holds rows of other repositories).
# The release entry is read back up to three times, KIT_READ_WAIT seconds apart (read_again in lib.sh).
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
# The walk: with products.<name>.require_walk yes (the default) the tagged commit is the squash merge of a pull request
# ("(#n)" at the end of its subject, the merge commit GitHub names for it) whose head has a review that starts with
# "Verdict: ready" and records the walk on that head ("Walk: <the flows walked and the edge cases> on <head sha>"), by
# you or by a login with write access.
rw=$(pkey require_walk yes)
case $rw in yes|no) ;; *) die "products.$(product).require_walk is yes or no, not $rw" ;; esac
if [ "$rw" = yes ]; then
  wn=$(git log -1 --format=%s "$target" | sed -n 's/.*(#\([0-9][0-9]*\))$/\1/p')
  [ -n "$wn" ] || die "the head of $b ($target) is no squash merge of a pull request (no \"(#n)\" at the end of its subject), so no recorded walk can be read: release a head that land.sh merged, or set products.$(product).require_walk to no"
  wm=$(kit_gh pr view "$wn" -R "$R" --json mergeCommit -q .mergeCommit.oid) || wm=
  [ "$wm" = "$target" ] || die "pull request #$wn is not merged as $target (GitHub says: ${wm:-nothing}): no recorded walk can be read"
  wh=$(kit_gh pr view "$wn" -R "$R" --json headRefOid -q .headRefOid) || wh=
  printf '%s' "$wh" | grep -qE '^[0-9a-f]{40}([0-9a-f]{24})?$' || die "cannot read the head of pull request #$wn: no recorded walk can be read"
  # The walk covers the tagged code only when the merge holds the head and nothing else: the same tree.
  git cat-file -e "$wh^{commit}" 2>/dev/null || git fetch -q origin "$wh" 2>/dev/null ||
    die "cannot fetch the head $wh of pull request #$wn: no recorded walk can be read"
  [ "$(git rev-parse "$target^{tree}")" = "$(git rev-parse "$wh^{tree}")" ] ||
    die "the tagged commit $target holds changes the walked head $wh did not have (main moved before pull request #$wn merged): merge main into the branch, walk it again and land it"
  # shellcheck disable=SC2016  # a jq filter, not a shell text
  wl=$(kit_gh api "repos/$R/pulls/$wn/reviews?per_page=100" --paginate -q '.[] | select(.commit_id == "'"$wh"'")
    | select((.body // "") | gsub("\r"; "") | (split("\n") | map(select(test("[^ ]"))) | .[0] // "" | test("^verdict: *ready$"; "i"))
      and test("(^|\n)'"$(walk_line_re "$wh")"'"; "i")) | .user.login') || die "cannot read the reviews of pull request #$wn"
  me=$(kit_login); ok=
  for l in $wl; do
    if [ "$l" = "$me" ]; then ok=1; break; fi
    case $(kit_gh api "repos/$R/collaborators/$l/permission" -q .permission 2>/dev/null) in admin|maintain|write) ok=1; break ;; esac
  done
  [ -n "$ok" ] || die "no ready review of pull request #$wn records the walk on its head $wh: post one with a line \"Walk: <the flows walked and the edge cases> on $wh\" (post-review.sh), or set products.$(product).require_walk to no"
fi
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
entry() { kit_gh release view "$v" -R "$R" --json tagName -q .tagName 2>/dev/null | grep -qx "$v"; }
read_again entry || die "the release entry of $v cannot be read back"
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
