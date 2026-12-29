#!/bin/sh
# pre-push.sh: the pre-push hook of a checkout of a public repository. install-hooks.sh installs a hook that runs it;
# Git runs that hook before every push, with the remote name and address as arguments and one line per ref on
# standard input ("<local ref> <local sha> <remote ref> <remote sha>").
# Usage (by Git): sh pre-push.sh <remote name> <remote address>
# Where the remote points is resolved first (remote_where in lib.sh: url.*.insteadOf, and an SSH host alias through
# `ssh -G`). A remote that is a GitHub repository repo_visibility calls public (GitHub says so, the organization file
# says so, or GitHub cannot be read), or whose host cannot be resolved to a known one, is checked. It refuses:
#   - any ref named archive/ (refs/heads/archive/..., refs/tags/archive/...) or under refs/archive/: archive work goes
#     to the private archive repository (archive.repo), through archive-push.sh;
#   - any ref the kit did not name for this one push. ship.sh, release.sh and archive-push.sh push through push_marked
#     (lib.sh): it writes "<sha> <remote ref>" to a file in a folder of its own and names that file in KIT_PUSH for the
#     one push. Only a ref line whose local sha and remote ref are in that file passes; extra refs that push.followTags,
#     a push refspec or mirror add are refused like any other. A bare KIT_PUSH=1, exported or not, is no marker.
# A deletion of a ref passes: it publishes nothing. A local path and a known host that is not GitHub are not checked.
# Then it runs the hook that was there before install-hooks.sh (pre-push.kit-chained in the same hooks folder), with
# the same arguments and input; that hook's refusal is a refusal too.
# It is a guard against a slip, not a lock: `git push --no-verify` skips every hook, and anyone can write a marker file.
# The backstop is privacy-sweep.sh --unshipped, which lists the branches of a public repository the kit did not push.
# Exit: 0 the push may go on, 1 refused.
set -eu
. "$(dirname "$0")/lib.sh"
url=${2:-${1:-}}
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-prepush.XXXXXX") || exit 1; trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
cat >"$T/refs"
R=$(remote_where "$url"); R=${R#* }
marker=
case ${KIT_PUSH:-} in /*) [ -f "$KIT_PUSH" ] && marker=$KIT_PUSH ;; esac
if [ -n "$url" ] && remote_public "$url"; then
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
    { [ -n "$marker" ] && grep -qxF "$lsha $rref" "$marker"; } || {
      echo "$kit_name: refused: $R is public, and this push of $rref was not named by a kit tool for this push. Push a branch with ship.sh, a tag with release.sh; work that is not ready goes to $where" >&2
      exit 1; }
  done <"$T/refs"
fi
chained=$(git rev-parse --git-path hooks/pre-push.kit-chained 2>/dev/null || true)
if [ -n "$chained" ] && [ -x "$chained" ]; then
  "$chained" "$@" <"$T/refs" || { echo "$kit_name: refused by the earlier pre-push hook ($chained)" >&2; exit 1; }
fi
exit 0
