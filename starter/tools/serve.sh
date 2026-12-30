#!/bin/sh
# serve.sh: starts a dev, preview or test server so that it can always be stopped again, and stops it. A server started
# with "&" or nohup outlives the session that started it, and no one may stop it by number; this tool keeps the number.
# Usage:
#   sh serve.sh start <scratch dir> <port> [--check <path>] [--expect <text>] [--timeout <s>] -- <server command...>
#   sh serve.sh stop <scratch dir>
#   sh serve.sh status <scratch dir>
#   sh serve.sh run <scratch dir> <port> <check path> [--expect <text>] [--timeout <s>] -- <server command...> --client <client command...>
#   <scratch dir> is a folder of the caller's own (mktemp -d); it holds server.pid (the process group), server.id (the
#   start time and command of the group's first process), server.port and server.log (what the server prints). <port>
#   must be free: a port that answers already is refused.
#   start  runs the command in a process group of its own (setsid, else perl's setsid, else set -m), then waits up to
#          --timeout seconds (1 to 600, default 60) until the port answers: with --check <path> (starting with "/") an HTTP 200
#          on that path, else a TCP connect. --expect <text> must then be in the body of that answer: it proves the
#          server serves the build just made (it needs --check; "/" when not given). A server that never answers, or
#          answers without the text, is stopped and its last log lines are shown.
#   stop   checks that the group's first process still has the start time and command in server.id; when it does not
#          (it ended, or its number now belongs to another process) it refuses, removes the stale files and says so.
#          Then it sends TERM to the whole group, waits up to SERVE_STOP_WAIT seconds (0 to 600, default 5), sends KILL
#          to what is left and removes the files. It stops only the group this tool recorded, never a process found by
#          name. A child that calls setsid itself leaves the group and escapes stop; the warning below shows it when it
#          listens.
#   status says whether the recorded group runs and lists what listens on its port.
#   run    is start, then the client command, then stop, whatever happens (a trap on EXIT, INT and TERM). It exits
#          with the client's exit code. "--client" splits the server command from the client command, so either may
#          hold "--". A word of the client command may not hold a line break.
#   After stop and run, processes that still listen and whose working folder is inside the current git worktree (else
#   the current folder) are listed as a warning. That list and status's list need lsof; without it they say so.
# Needs: curl, kill, ps; nc or curl for the port; setsid, perl or a shell with set -m. Exit: 0 done (status: running),
# 1 failed (status: not running), 2 usage error; run: the client's code.
set -u

usage() { sed -n '4,8p' "$0" | sed 's/^# *//' >&2; exit 2; }
die() { echo "serve.sh: $*" >&2; exit 1; }

# port_open <port>: something accepts a TCP connect on 127.0.0.1:<port>.
port_open() {
  if command -v nc >/dev/null 2>&1; then nc -z 127.0.0.1 "$1" >/dev/null 2>&1; return; fi
  curl -s -o /dev/null --max-time 2 "http://127.0.0.1:$1/" >/dev/null 2>&1
  [ $? != 7 ]
}

# group_alive <pgid>: a process of that group exists.
group_alive() { kill -0 -"$1" 2>/dev/null; }

check_scratch() {
  [ -n "$1" ] && [ -d "$1" ] || die "the scratch folder '$1' does not exist; make one with mktemp -d"
}
check_port() {
  case $1 in ''|*[!0-9]*) die "the port '$1' is not a number" ;; esac
  [ "$1" -ge 1 ] && [ "$1" -le 65535 ] || die "the port '$1' is out of range"
}

# ident <pid>: the start time and command of a process, or nothing when it does not run.
ident() { ps -o lstart= -p "$1" 2>/dev/null && ps -o command= -p "$1" 2>/dev/null; }
record_id() { ident "$2" >"$1/server.id"; }
# ours <scratch> <pid>: the process still has the start time and command recorded in server.id.
ours() { now=$(ident "$2"); [ -n "$now" ] && [ -f "$1/server.id" ] && [ "$now" = "$(cat "$1/server.id")" ]; }
forget() { rm -f "$1/server.pid" "$1/server.id"; }

# read_pid <scratch>: prints the recorded group, or nothing.
read_pid() {
  [ -f "$1/server.pid" ] || return 0
  p=$(cat "$1/server.pid")
  case $p in ''|*[!0-9]*) die "$1/server.pid does not hold a number" ;; esac
  [ "$p" -gt 1 ] || die "$1/server.pid holds $p, which is no group of this tool"
  echo "$p"
}

# do_stop <scratch> [trusted]: "trusted" only from do_start, for the process it has just started.
do_stop() {
  sc=$1; pg=$(read_pid "$sc") || exit 1
  if [ -z "$pg" ]; then echo "serve.sh: no server recorded in $sc"; return 0; fi
  if [ "${2:-}" != trusted ]; then
    if ! ours "$sc" "$pg"; then
      forget "$sc"
      echo "serve.sh: refused: process $pg is not the server this tool started (it ended, or the number is in use again); removed the stale files and stopped nothing" >&2
      return 1
    fi
  fi
  # A process that has not made its group yet is stopped on its own first.
  if ! group_alive "$pg" && kill -0 "$pg" 2>/dev/null; then kill -TERM "$pg" 2>/dev/null; sleep 0.2; fi
  if group_alive "$pg"; then
    kill -TERM -"$pg" 2>/dev/null
    n=0; max=$((wait_s * 5))
    while group_alive "$pg" && [ "$n" -lt "$max" ]; do sleep 0.2; n=$((n + 1)); done
    if group_alive "$pg"; then kill -KILL -"$pg" 2>/dev/null; sleep 0.2; fi
    if group_alive "$pg"; then echo "serve.sh: group $pg still runs after KILL" >&2; return 1; fi
    echo "serve.sh: stopped group $pg"
  else
    echo "serve.sh: group $pg had already ended"
  fi
  forget "$sc"
}

# leftovers: lists listeners whose working folder is inside this worktree.
leftovers() {
  command -v lsof >/dev/null 2>&1 || { echo "serve.sh: lsof is not installed, so listeners left in this worktree are not checked"; return 0; }
  root=$(git rev-parse --show-toplevel 2>/dev/null) || root=$(pwd -P)
  for p in $(lsof -nP -iTCP -sTCP:LISTEN -t 2>/dev/null | sort -u); do
    cwd=$(lsof -a -p "$p" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -n 1)
    case $cwd in "$root"|"$root"/*)
      echo "serve.sh: warning: process $p still listens, working in $cwd: $(ps -o command= -p "$p" 2>/dev/null)" ;;
    esac
  done
}

listeners() {
  command -v lsof >/dev/null 2>&1 || { echo "serve.sh: lsof is not installed, so listeners on port $1 are not listed"; return 0; }
  out=$(lsof -nP -iTCP:"$1" -sTCP:LISTEN 2>/dev/null)
  if [ -n "$out" ]; then printf '%s\n' "$out"; else echo "serve.sh: nothing listens on port $1"; fi
}

# do_start <scratch> <port> <check path or empty> <expect or empty> <timeout> <command...>
do_start() {
  sc=$1 port=$2 path=$3 expect=$4 timeout=$5; shift 5
  [ $# -gt 0 ] || usage
  pg=$(read_pid "$sc") || exit 1
  if [ -n "$pg" ] && ours "$sc" "$pg"; then die "a server of this folder runs already (group $pg); stop it first"; fi
  forget "$sc"
  if port_open "$port"; then die "port $port is taken already; pick another port"; fi
  : >"$sc/server.log" || die "cannot write $sc/server.log"
  if command -v setsid >/dev/null 2>&1; then
    setsid "$@" </dev/null >>"$sc/server.log" 2>&1 &
  elif command -v perl >/dev/null 2>&1; then
    perl -MPOSIX -e 'POSIX::setsid(); exec { $ARGV[0] } @ARGV or die "cannot run $ARGV[0]: $!\n"' "$@" </dev/null >>"$sc/server.log" 2>&1 &
  else
    set -m; "$@" </dev/null >>"$sc/server.log" 2>&1 & set +m
  fi
  pg=$!
  echo "$pg" >"$sc/server.pid"; echo "$port" >"$sc/server.port"
  # The group exists only once the new process has made it; until then only the process does.
  n=0; while ! group_alive "$pg" && kill -0 "$pg" 2>/dev/null && [ "$n" -lt 50 ]; do sleep 0.1; n=$((n + 1)); done
  record_id "$sc" "$pg"
  n=0; max=$((timeout * 5)); ready=0; why="it never answered on port $port within $timeout seconds"
  while [ "$n" -lt "$max" ]; do
    if ! group_alive "$pg"; then why="it ended before it answered"; break; fi
    if [ -n "$path" ]; then
      code=$(curl -s -o "$sc/check.body" -w '%{http_code}' --max-time 2 "http://127.0.0.1:$port$path" 2>/dev/null)
      if [ "$code" = 200 ]; then
        if [ -z "$expect" ] || grep -qF -- "$expect" "$sc/check.body"; then ready=1
        else why="the answer on $path does not hold the expected text, so it serves another build"; fi
        break
      fi
    elif port_open "$port"; then ready=1; break
    fi
    sleep 0.2; n=$((n + 1))
  done
  rm -f "$sc/check.body"
  # Recorded again once it answers: by then a wrapper such as sh -c has made way for the server with exec.
  if [ "$ready" = 1 ]; then record_id "$sc" "$pg"; echo "serve.sh: started group $pg on port $port (log: $sc/server.log)"; return 0; fi
  echo "serve.sh: the server failed: $why. Its last log lines:" >&2
  tail -n 20 "$sc/server.log" | sed 's/^/    /' >&2
  do_stop "$sc" trusted >&2
  return 1
}

# parse_opts: reads --check, --expect and --timeout up to "--"; sets path, expect, timeout and shifted.
parse_opts() {
  shifted=0
  while [ $# -gt 0 ]; do
    case $1 in
      --) shifted=$((shifted + 1)); return 0 ;;
      --check) [ $# -ge 2 ] || usage; path=$2 ;;
      --expect) [ $# -ge 2 ] || usage; expect=$2 ;;
      --timeout) [ $# -ge 2 ] || usage; timeout=$2 ;;
      *) echo "serve.sh: unknown option '$1'" >&2; usage ;;
    esac
    shift 2; shifted=$((shifted + 2))
  done
  usage
}
check_opts() {
  case $timeout in ''|*[!0-9]*) die "the timeout '$timeout' is not a whole number of seconds" ;; esac
  [ "${#timeout}" -le 3 ] && [ "$timeout" -ge 1 ] && [ "$timeout" -le 600 ] || die "the timeout '$timeout' is not between 1 and 600 seconds"
  if [ -n "$expect" ] && [ -z "$path" ]; then path=/; fi
  case $path in ''|/*) ;; *) die "the check path '$path' does not start with /" ;; esac
}

[ $# -ge 2 ] || usage
cmd=$1; sc=$2; shift 2
check_scratch "$sc"
sc=$(cd "$sc" && pwd -P)
path=''; expect=''; timeout=60
wait_s=${SERVE_STOP_WAIT:-5}
case $wait_s in ''|*[!0-9]*) die "SERVE_STOP_WAIT '$wait_s' is not a whole number of seconds" ;; esac
[ "${#wait_s}" -le 3 ] && [ "$wait_s" -le 600 ] || die "SERVE_STOP_WAIT '$wait_s' is not between 0 and 600 seconds"
case $cmd in
  start)
    [ $# -ge 1 ] || usage
    port=$1; shift; check_port "$port"
    parse_opts "$@"; shift "$shifted"; check_opts
    do_start "$sc" "$port" "$path" "$expect" "$timeout" "$@" ;;
  stop)
    [ $# -eq 0 ] || usage
    do_stop "$sc"; rc=$?; leftovers; exit "$rc" ;;
  status)
    [ $# -eq 0 ] || usage
    pg=$(read_pid "$sc") || exit 1
    port=$(cat "$sc/server.port" 2>/dev/null)
    if [ -n "$pg" ] && ours "$sc" "$pg"; then echo "serve.sh: running, group $pg, port ${port:-unknown}"; rc=0
    else echo "serve.sh: not running"; rc=1; fi
    [ -z "$port" ] || listeners "$port"
    exit "$rc" ;;
  run)
    [ $# -ge 2 ] || usage
    port=$1 path=$2; shift 2; check_port "$port"
    [ -n "$path" ] || die "run needs a check path, such as /"
    parse_opts "$@"; shift "$shifted"; check_opts
    # The first "--client" splits the server command from the client command; both may hold "--". The client's words
    # go to a file, one per line (so a word may not hold a line break), the server's stay in "$@".
    i=0; for a in "$@"; do [ "$a" = --client ] && break; i=$((i + 1)); done
    [ "$i" -gt 0 ] && [ "$i" -lt $(($# - 1)) ] || die "run needs a server command, then --client, then a client command"
    : >"$sc/client.args" || exit 1
    n=$#; j=0
    for a in "$@"; do
      j=$((j + 1))
      if [ "$j" -le "$i" ]; then set -- "$@" "$a"; elif [ "$j" -gt $((i + 1)) ]; then printf '%s\n' "$a" >>"$sc/client.args"; fi
    done
    shift "$n"
    trap 'do_stop "$sc"; leftovers' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    do_start "$sc" "$port" "$path" "$expect" "$timeout" "$@" || exit 1
    # Rebuild the client command from the file and run it.
    set --
    while IFS= read -r a || [ -n "$a" ]; do set -- "$@" "$a"; done <"$sc/client.args"
    rm -f "$sc/client.args"
    "$@"; rc=$?
    exit "$rc" ;;
  *) usage ;;
esac
