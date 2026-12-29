#!/bin/sh
# git-stub.sh: a stand-in for git, used by the kit's tests through PATH (a folder whose git runs this file). It hands
# every call to the real git (GIT_REAL) except where a knob in STUB_DIR says otherwise, and writes each push it is asked
# for as one line in STUB_DIR/git-pushes. Knobs (any file): git-push-fails (a push fails and pushes nothing),
# git-push-timeout (a push takes place, then fails once as on a time-out; the file goes), git-push-says (every push
# first prints the text of the file on standard error, as a remote prints the rule of a ruleset), git-tag-elsewhere
# ("git tag -a <name> -m <text> <commit>" tags the parent of that commit, as a slip of the commit would),
# git-ls-remote-empty (ls-remote answers nothing, as a remote that did not take the push would).
set -eu
D=${STUB_DIR:?}; G=${GIT_REAL:?}
case ${1:-} in
  push)
    printf '%s\n' "$*" >>"$D/git-pushes"
    [ ! -e "$D/git-push-says" ] || cat "$D/git-push-says" >&2
    if [ -e "$D/git-push-fails" ]; then echo "fatal: unable to access the remote: Operation timed out" >&2; exit 128; fi
    if [ -e "$D/git-push-timeout" ]; then
      "$G" "$@"; rm "${D:?}/git-push-timeout"; echo "fatal: the remote end hung up unexpectedly" >&2; exit 128
    fi ;;
  ls-remote) [ ! -e "$D/git-ls-remote-empty" ] || exit 0 ;;
  tag)
    if [ -e "$D/git-tag-elsewhere" ] && [ "${2:-}" = -a ] && [ $# = 6 ]; then exec "$G" tag -a "$3" -m "$5" "$6~1"; fi ;;
esac
exec "$G" "$@"
