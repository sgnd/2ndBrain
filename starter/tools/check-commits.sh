#!/bin/sh
# check-commits.sh: checks the commits of a branch before they leave the machine.
# Usage: sh check-commits.sh [<range>]      (default: origin/<default branch>..HEAD)
#   The default range refuses when origin is another GitHub repository than the product's; a range you name is read as it is.
# For each commit:
#   - author and committer are org.author ("Name <email>"); a committer "GitHub <noreply@github.com>" is fine;
#   - the subject matches products.<name>.subject_pattern, else org.subject_pattern (default "<area>: <what>" or
#     "<area>(<scope>): <what>", for example "docs: add the install page", "feat(site): add a page"), or is the
#     subject of a release ("Release v1.2.0"), and has at most 72 characters; no "fixup!", "squash!" or "WIP". One
#     more exception to the subject rule: a
#     merge of the default branch into the branch (git's own "Merge branch 'main' into ..." or "Merge remote-tracking
#     branch 'origin/main' into ..."), the way a pushed branch moves its base without a rebase. It is known by its
#     shape, not its text: two parents, the second reachable from origin/<default branch> and the first not. A merge
#     of any other branch keeps the subject rule. The author, committer and privacy checks still apply to it.
#     land.sh squash-merges, so such a merge commit never reaches the default branch as it is;
#   - in a public repository, the message holds no private text (the privacy gate, check-private.sh).
# Reads only. Exit: 0 every commit passes, 1 one fails (each failure is printed), 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
[ $# -le 1 ] || { echo "usage: sh check-commits.sh [<range>]" >&2; exit 2; }
[ $# -gt 0 ] || need_origin
range=${1:-origin/$(branch)..HEAD}
author=$(org org.author)
pattern=$(pkey subject_pattern "")
[ -n "$pattern" ] || pattern=$(org org.subject_pattern '^[a-z][a-z0-9/-]*([(][a-z0-9._/-]+[)])?: [^ ]')
release='^Release v[0-9]+[.][0-9]+[.][0-9]+(-[0-9A-Za-z.-]+)?( [(]#[0-9]+[)])?$'
# base: the merges of the default branch into the branch (see above), by full hash, one per line.
base=; def=origin/$(branch)
for c in $(git rev-list --merges "$range"); do
  # shellcheck disable=SC2046  # the hashes split on blanks on purpose
  set -- $(git rev-list --parents -n 1 "$c")
  [ $# -eq 3 ] || continue
  git merge-base --is-ancestor "$3" "$def" 2>/dev/null || continue
  git merge-base --is-ancestor "$2" "$def" 2>/dev/null && continue
  base="$base $c"
done
bad=$(git log --format='%H%x09%an <%ae>%x09%cn <%ce>%x09%s%x09%h' "$range" | KIT_WHO=$author KIT_PAT=$pattern KIT_REL=$release KIT_BASE=$base awk -F'\t' '
  BEGIN { who = ENVIRON["KIT_WHO"]; pat = ENVIRON["KIT_PAT"]; rel = ENVIRON["KIT_REL"]; n = split(ENVIRON["KIT_BASE"], b, " "); for (i = 1; i <= n; i++) isbase[b[i]] = 1 }
  {
    h = $1; $1 = $5
    if ($2 != who) print $1 ": author is " $2 ", not " who
    if ($3 != who && $3 != "GitHub <noreply@github.com>") print $1 ": committer is " $3 ", not " who
    if (h in isbase) next
    if ($4 !~ pat && $4 !~ rel) print $1 ": the subject does not match " pat ": " $4
    if (length($4) > 72) print $1 ": the subject is longer than 72 characters"
    if ($4 ~ /^(fixup!|squash!)/ || $4 ~ /(^|[^A-Za-z])WIP([^A-Za-z]|$)/) print $1 ": a fixup, squash or WIP commit: fold it in first"
  }')
n=$(git rev-list --count "$range")
[ "$n" -gt 0 ] || die "no commits in $range"
if [ "$(visibility)" = public ]; then
  sh "$kit_dir/check-private.sh" --no-files --commits "$range" >/dev/null 2>&1 ||
    bad="$bad
the privacy gate does not pass on $range:
$(sh "$kit_dir/check-private.sh" --no-files --commits "$range" 2>&1 | grep -v '^check-private: [0-9]' || true)"
fi
bad=$(printf '%s\n' "$bad" | sed '/^$/d')
if [ -n "$bad" ]; then printf '%s\n' "$bad" >&2; die "$n commits read, some fail: fix them before you push"; fi
say "$n commits pass"
