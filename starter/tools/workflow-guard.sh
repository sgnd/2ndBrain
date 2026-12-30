#!/bin/sh
# workflow-guard.sh: a pre-push hook for a private CI repository whose only workflows sit on its default branch.
# GitHub runs a push workflow from the pushed commit, on any branch, so a branch that adds or changes a file under the
# root .github/ runs it on its first push, before any pull request or check inside a workflow can see it. This hook
# refuses that push. A change to the workflows goes on the default branch only, after a second reader.
# Install (once per checkout): cp workflow-guard.sh <checkout>/.git/hooks/pre-push && chmod +x <checkout>/.git/hooks/pre-push
#   This overwrites a pre-push hook that is already there, and has no effect when core.hooksPath points elsewhere.
# Usage (by Git): workflow-guard.sh <remote name> <remote address>, one line per ref on standard input
#   ("<local ref> <local sha> <remote ref> <remote sha>").
# It refuses a ref other than refs/heads/<default> whose tree differs from the tree of <remote>/<default> under .github/
# at the root (two trees compared, so a stale branch, an old commit, a tag or an orphan branch whose root .github/ is not
# the default branch's is refused too; merge the default branch first). Without <remote>/<default> every file under .github/ counts as a change. The
# default branch is GUARD_DEFAULT_BRANCH, else main. A deletion passes: it runs nothing. Files under .github/ in a
# subfolder (product/.github/) are plain files to GitHub and pass.
# It is a guard against a slip, not a lock: `git push --no-verify` skips it.
# Exit: 0 the push may go on, 1 refused.
set -eu
remote=${1:-origin}
main=${GUARD_DEFAULT_BRANCH:-main}
base=$(git rev-parse -q --verify "refs/remotes/$remote/$main^{commit}" 2>/dev/null || true)
rc=0
# shellcheck disable=SC2034  # the local ref and the remote sha are read to reach the fields after them
while read -r lref lsha rref rsha; do
  [ -n "${rref:-}" ] || continue
  [ -n "$(printf '%s' "$lsha" | tr -d 0)" ] || continue
  [ "$rref" = "refs/heads/$main" ] && continue
  if [ -n "$base" ]; then
    hit=$(git diff --name-only "$base" "$lsha" -- .github)
  else
    hit=$(git ls-tree -r --name-only "$lsha" -- .github)
  fi
  if [ -n "$hit" ]; then
    echo "workflow-guard: refused: $rref changes the root .github/ ($(printf '%s' "$hit" | head -n 3 | tr '\n' ' ')). Merge $main first; workflow changes go on $main only, after a second reader." >&2
    rc=1
  fi
done
exit "$rc"
