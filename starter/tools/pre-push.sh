#!/bin/sh
# pre-push.sh: the pre-push hook of a checkout of a public repository. install-hooks.sh installs a hook that runs it;
# Git runs that hook before every push, with the remote name and address as arguments and one line per ref on
# standard input ("<local ref> <local sha> <remote ref> <remote sha>").
# Usage (by Git): sh pre-push.sh <remote name> <remote address>
# When the remote is a github.com repository that repo_visibility (lib.sh) calls public (GitHub says so, the
# organization file says so, or GitHub cannot be read), it refuses:
#   - any ref named archive/ (refs/heads/archive/..., refs/tags/archive/...) or under refs/archive/: archive work goes
#     to the private archive repository (archive.repo), through archive-push.sh;
#   - any push that does not come from a kit tool: ship.sh and release.sh set KIT_PUSH=1 for their push, after their
#     checks. A plain `git push` has no marker.
# A deletion of a ref passes: it publishes nothing. A remote that is no github.com address (a local path, another host)
# is not checked. Then it runs the hook that was there before install-hooks.sh (pre-push.kit-chained in the same hooks
# folder), with the same arguments and input; that hook's refusal is a refusal too.
# It is a guard against a slip, not a lock: `git push --no-verify` skips every hook, and anyone can set KIT_PUSH=1.
# The backstop is privacy-sweep.sh --unshipped, which lists the branches of a public repository the kit did not push.
# Exit: 0 the push may go on, 1 refused.
set -eu
. "$(dirname "$0")/lib.sh"
url=${2:-${1:-}}
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-prepush.XXXXXX") || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
cat >"$T/refs"
case $url in *github.com[:/]*) R=$(printf '%s\n' "$url" | sed -E 's#^.*github\.com[:/]##; s#\.git$##; s#/$##') ;; *) R= ;; esac
# A visibility that cannot be worked out stops the hook (set -e): a refusal, never a skip.
vis=private
[ -z "$R" ] || vis=$(repo_visibility "$R")
if [ "$vis" != private ] && [ "$vis" != internal ]; then
  A=$(org archive.repo "" 2>/dev/null || true)
  where="the private archive repository${A:+ $A} under refs/archive/<owner>-<repo>/<branch>: sh $kit_dir/archive-push.sh <branch>"
  # shellcheck disable=SC2034  # the local ref and the remote sha are read to reach the fields after them
  while read -r lref lsha rref rsha; do
    [ -n "$rref" ] || continue
    [ -n "$(printf '%s' "$lsha" | tr -d 0)" ] || continue
    case $rref in
      refs/archive/*|refs/heads/archive/*|refs/tags/archive/*)
        echo "$kit_name: refused: $rref is an archive name, and $R is public. Archive work goes to $where" >&2; exit 1 ;;
    esac
    [ "${KIT_PUSH:-}" = 1 ] || {
      echo "$kit_name: refused: $R is public, and this push of $rref did not come through the kit. Push a branch with ship.sh, a tag with release.sh; work that is not ready goes to $where" >&2
      exit 1; }
  done <"$T/refs"
fi
chained=$(git rev-parse --git-path hooks/pre-push.kit-chained 2>/dev/null || true)
if [ -n "$chained" ] && [ -x "$chained" ]; then
  "$chained" "$@" <"$T/refs" || { echo "$kit_name: refused by the earlier pre-push hook ($chained)" >&2; exit 1; }
fi
exit 0
