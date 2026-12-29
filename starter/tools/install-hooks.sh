#!/bin/sh
# install-hooks.sh: installs the kit's pre-push hook (pre-push.sh) in the checkout of a public repository.
# Usage: sh install-hooks.sh [--dry-run]   (run it inside the checkout; start-branch.sh runs it too)
# The hook goes to the hooks folder Git uses (git rev-parse --git-path hooks), which every worktree of the checkout
# shares, so one install covers them all. It is a two-line script that runs pre-push.sh of this kit folder.
#   - Every remote of the checkout is read (remote_public in lib.sh: the real host after insteadOf and SSH aliases;
#     GitHub says the visibility, the organization file can only make it stricter, an unreadable visibility or host
#     counts as public). When none is public, no hook is installed.
#   - A pre-push hook that is there already and is not the kit's is kept: it is renamed pre-push.kit-chained, and
#     pre-push.sh runs it after its own checks. When pre-push.kit-chained exists too, it stops rather than overwrite one.
#   - Run again, it rewrites the kit's hook in place (after the kit folder moved, for example).
#   - A hooks folder inside the checkout (core.hooksPath set to a tracked folder) is refused: the hook would become a
#     file of the repository. Call pre-push.sh from your own hook there instead.
# A hook can be skipped with `git push --no-verify`: privacy-sweep.sh --unshipped is the backstop.
# Exit: 0 installed or not needed, 1 failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
for a in "$@"; do
  case $a in --dry-run) dry=1 ;; *) echo "usage: sh install-hooks.sh [--dry-run]" >&2; exit 2 ;; esac
done
top=$(git_here rev-parse --show-toplevel 2>/dev/null) || die "not inside a git checkout"
# Every remote counts, not only origin: one public remote (or one whose host cannot be resolved) is enough.
R=
for rm_ in $(git remote); do
  for u in $(git remote get-url --all "$rm_" 2>/dev/null) $(git remote get-url --push --all "$rm_" 2>/dev/null); do
    if remote_public "$u"; then R=$rm_; break 2; fi
  done
done
[ -n "$R" ] || { say "no remote here is public: no hook needed"; exit 0; }
hooks=$(git_here rev-parse --git-path hooks)
case $hooks in /*) ;; *) hooks=$(pwd)/$hooks ;; esac
gd=$(git_here rev-parse --git-common-dir); case $gd in /*) ;; *) gd=$(pwd)/$gd ;; esac
hp="$(cd "$hooks" 2>/dev/null && pwd -P)/"
case $hp in "$(cd "$gd" && pwd -P)/"*) ;; "$(cd "$top" && pwd -P)/"*) die "the hooks folder $hooks is inside the checkout (core.hooksPath): add 'sh $kit_dir/pre-push.sh \"\$@\"' to your own pre-push hook there" ;;
esac
h=$hooks/pre-push
if [ -f "$h" ] && ! grep -q '^# kit-pre-push$' "$h"; then
  [ ! -e "$h.kit-chained" ] || die "$h is not the kit's hook, and $h.kit-chained exists already: merge them by hand"
  run mv "$h" "$h.kit-chained"
  say "kept the earlier pre-push hook as $h.kit-chained: pre-push.sh runs it after its own checks"
fi
if [ "$dry" = 1 ]; then echo "dry-run: would write $h"; exit 0; fi
mkdir -p "$hooks"
q=$(printf '%s' "$kit_dir/pre-push.sh" | sed "s/'/'\\\\''/g")
printf '#!/bin/sh\n# kit-pre-push\nexec sh '\''%s'\'' "$@"\n' "$q" >"$h.kit-new"
chmod +x "$h.kit-new"
mv "$h.kit-new" "$h"
say "installed the pre-push hook (the remote $R is public) in $h"
