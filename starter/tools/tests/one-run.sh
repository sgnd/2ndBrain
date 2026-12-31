# shellcheck shell=sh
# one-run.sh: one test run at a time for each user of a machine, whatever the worktree. A test file starts many short
# processes, and several files at once take the whole machine. Each test file, and check-kit.sh for its full run, sources this
# file at its start and calls one_run_end in its EXIT trap (a trap set later replaces the one set here).
#   - Another run holds the lock: one line on stderr (its pid, file, age and lock) and exit 75. KIT_TEST_WAIT=<seconds>
#     waits up to that long first.
#   - A test started by a test belongs to the same run: KIT_TEST_RUN names the holder, and it counts only while that
#     process is alive and an ancestor of this one.
#   - A holder that is dead, or whose pid now belongs to another process (the start time differs), blocks nobody.
#     When ps gives no answer, a pid that still runs counts as the holder.
#   - CI=true: no lock. A lock that cannot be made (no write access, no ps) or that another account made: it says so
#     and the test runs.
# The lock is a symbolic link that points to no file; its text is "<pid> <start time> <epoch seconds> <file>".
# A text of another form is no holder. KIT_TEST_LOCK sets another path, for the tests of this file.
# Needs: ps, ln, ls, readlink, awk.
one_run_uid=$(id -u)
one_run_lock=${KIT_TEST_LOCK:-/tmp/kit-test-run.$one_run_uid}
one_run_mine=; one_run_why="cannot make $one_run_lock"

one_run_end() {
  [ -n "$one_run_mine" ] || return 0
  [ "$(readlink "$one_run_lock" 2>/dev/null)" != "$one_run_mine" ] || rm -f "${one_run_lock:?}" || :
}
# one_run_start <pid>: its start time as one word, in UTC so that two sessions read the same; empty when it is gone.
one_run_start() { LC_ALL=C TZ=UTC0 ps -o lstart= -p "$1" 2>/dev/null | awk '{ $1 = $1; gsub(/[ :]/, "-"); print }'; }
# one_run_alive "<pid> <start time> ...": that same process still runs.
one_run_alive() {
  one_run_p=${1%% *}; one_run_s=${1#* }; one_run_s=${one_run_s%% *}
  case $one_run_p in ''|0*|*[!0-9]*) return 1 ;; esac
  [ -n "$one_run_s" ] || return 1
  one_run_is=$(one_run_start "$one_run_p")
  if [ -n "$one_run_is" ]; then [ "$one_run_is" = "$one_run_s" ]; else kill -0 "$one_run_p" 2>/dev/null; fi
}
# one_run_form "<text>": the text has the form of a lock. It sets one_run_since and one_run_file; no other process is
# needed, so a machine that can start none does not make a good text look wrong.
one_run_form() {
  case $1 in *[[:cntrl:]]*) return 1 ;; *' '*' '*' /'*) ;; *) return 1 ;; esac
  one_run_file=${1#* * }; one_run_since=${one_run_file%% *}; one_run_file=${one_run_file#* }
  case ${1%% *} in ''|0*|*[!0-9]*) return 1 ;; esac
  case $one_run_since in ''|*[!0-9]*) return 1 ;; esac
  case $one_run_file in /*) ;; *) return 1 ;; esac
}
one_run_ancestor() {
  ps -A -o pid= -o ppid= | awk -v a="$1" -v p="$$" '{ up[$1] = $2 }
    END { while (p > 0 && (p in up) && n++ < 1000) { if (p == a) { found = 1; break }; p = up[p] }; exit !(found || NR == 0) }'
}
one_run_say() { printf '%s\n' "one-run: ${0##*/} $1" >&2; }

# one_run_take: 0 when this process holds the lock, 1 when no lock can be made; ends the test when another run holds it.
one_run_take() {
  one_run_t0=$(date +%s); one_run_tries=0; one_run_said=
  while [ "$one_run_tries" -lt 10 ]; do
    [ ! -e "$one_run_lock" ] || [ -L "$one_run_lock" ] || return 1
    ln -sn "$one_run_mine" "$one_run_lock" 2>/dev/null && return 0
    one_run_held=$(readlink "$one_run_lock" 2>/dev/null) || one_run_held=
    # shellcheck disable=SC2012  # only the owner is read, and find has no short form that prints it everywhere
    one_run_owner=$(ls -ldn "$one_run_lock" 2>/dev/null | awk '{ print $3 }')
    if [ -n "$one_run_owner" ] && [ "$one_run_owner" != "$one_run_uid" ]; then
      one_run_why="$one_run_lock belongs to another account"; return 1
    fi
    if [ -n "$one_run_held" ] && one_run_form "$one_run_held" && one_run_alive "$one_run_held"; then
      one_run_now=$(date +%s)
      one_run_age=$(awk -v a="$one_run_now" -v b="$one_run_since" 'BEGIN { printf "%d", a - b }')
      one_run_who="pid ${one_run_held%% *} has run $one_run_file for $one_run_age s (lock $one_run_lock)"
      if [ $((one_run_now - one_run_t0)) -ge "${KIT_TEST_WAIT:-0}" ]; then
        one_run_say "did not start: $one_run_who. One test run at a time: KIT_TEST_WAIT=<seconds> waits for it"
        exit 75
      fi
      [ -n "$one_run_said" ] || one_run_say "waits up to $KIT_TEST_WAIT s: $one_run_who"
      one_run_said=1; one_run_tries=0; sleep 1
      continue
    fi
    one_run_tries=$((one_run_tries + 1))
    [ -n "$one_run_held" ] || continue   # just released, or no write access: the tries tell which
    # A dead holder. Only the process that makes the second link removes the lock, and only when it still is that
    # one: without it, two starts could each remove a lock, the second one the new lock of the first. That can still
    # happen when a start is killed while it holds the second link and two others then come at the same moment.
    if ln -sn "$$ $one_run_me" "$one_run_lock.sweep" 2>/dev/null; then
      [ "$(readlink "$one_run_lock" 2>/dev/null)" != "$one_run_held" ] || rm -f "${one_run_lock:?}" 2>/dev/null || :
      rm -f "${one_run_lock:?}.sweep" 2>/dev/null || :
    else
      one_run_held=$(readlink "$one_run_lock.sweep" 2>/dev/null) || one_run_held=
      if [ -n "$one_run_held" ] && ! one_run_alive "$one_run_held"; then rm -f "${one_run_lock:?}.sweep" 2>/dev/null || :; else sleep 1; fi
    fi
  done
  return 1
}

if [ "${CI:-}" != true ] &&
   ! { [ -n "${KIT_TEST_RUN:-}" ] && one_run_alive "$KIT_TEST_RUN" && one_run_ancestor "${KIT_TEST_RUN%% *}"; }; then
  case ${KIT_TEST_WAIT:-0} in *[!0-9]*) one_run_say "did not start: KIT_TEST_WAIT is a number of seconds"; exit 2 ;; esac
  one_run_me=$(one_run_start "$$")
  one_run_mine="$$ $one_run_me $(date +%s) $(cd "$(dirname "$0")" && pwd | LC_ALL=C tr -d '[:cntrl:]')/${0##*/}"
  trap one_run_end EXIT; trap 'exit 130' INT TERM
  if [ -z "$one_run_me" ] || ! one_run_take; then
    one_run_mine=
    one_run_say "runs without the lock of one test run at a time: $one_run_why"
  fi
  KIT_TEST_RUN="$$ $one_run_me"; export KIT_TEST_RUN
fi
