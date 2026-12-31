#!/bin/sh
# shellcheck disable=SC2016  # check takes a test as text, expanded when it runs
# serve.test.sh: serve.sh against a small stand-in server (python3 -m http.server on 127.0.0.1), on ports picked free.
# Usage: sh starter/tools/tests/serve.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: python3 and curl (without either it says "skip" and exits 0), sed. Ends with "serve: N cases as expected,
# M not". Exit 0 when every case went as expected. Every server it starts is stopped by its recorded group at the end.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-serve-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1
cleanup() {
  for f in "$T"/*/server.pid; do [ -f "$f" ] && kill -KILL -"$(cat "$f")" 2>/dev/null; done
  for f in "$T"/*/child.pid; do [ -f "$f" ] && kill -KILL "$(cat "$f")" 2>/dev/null; done
  rm -rf "${T:?}"
}
trap 'cleanup; one_run_end' EXIT; trap 'exit 130' INT TERM
for c in python3 curl; do
  command -v "$c" >/dev/null 2>&1 || { echo "serve: skip, $c is not installed"; exit 0; }
done
ok=0; bad=0; OUT=
fail() { bad=$((bad + 1)); echo "FAIL: $1"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; }
# t <name> <want exit> <want text or -> <command ...>
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); rc=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$rc" = "$want" ] && { [ "$text" = - ] || [ "$has" = 1 ]; }; then ok=$((ok + 1))
  else fail "$name (exit $rc, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi
}
check() { if eval "$2"; then ok=$((ok + 1)); else fail "$1"; fi; }
S() { sh "$tools/serve.sh" "$@"; }
freeport() { python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])'; }
answers() { curl -s -o /dev/null --max-time 2 "http://127.0.0.1:$1/"; [ $? != 7 ]; }
alive() { kill -0 -"$1" 2>/dev/null; }
mkdir "$T/www"; echo "build-abc123" >"$T/www/index.html"
WEB='exec python3 -m http.server --bind 127.0.0.1 --directory "$1" "$2"'

# 1. start, status, stop.
mkdir "$T/a"; p=$(freeport)
t "start answers with the build" 0 "started group" S start "$T/a" "$p" --check / --expect build-abc123 --timeout 20 -- sh -c "$WEB" sh "$T/www" "$p"
pg=$(cat "$T/a/server.pid" 2>/dev/null)
check "start records the group" '[ -n "$pg" ] && alive "$pg"'
check "start records the port" '[ "$(cat "$T/a/server.port" 2>/dev/null)" = "$p" ]'
t "status says it runs" 0 "running, group $pg, port $p" S status "$T/a"
# 2. A busy port is refused, and the first server is untouched.
mkdir "$T/b"
t "a busy port is refused" 1 "port $p is taken" S start "$T/b" "$p" --timeout 5 -- sh -c "$WEB" sh "$T/www" "$p"
check "the refused start records no group" '[ ! -f "$T/b/server.pid" ]'
t "a second start in the same folder is refused" 1 "runs already" S start "$T/a" "$(freeport)" -- sleep 1
check "the first server still runs" 'alive "$pg"'
t "stop stops it" 0 "stopped group $pg" S stop "$T/a"
check "after stop the group is gone" '! alive "$pg"'
check "after stop the port is free" '! answers "$p"'
check "stop removes the PID file" '[ ! -f "$T/a/server.pid" ]'
t "status after stop says not running" 1 "not running" S status "$T/a"
t "stop again says nothing is recorded" 0 "no server recorded" S stop "$T/a"

# 3. A server that never answers fails, shows its log and leaves nothing running.
mkdir "$T/c"; p=$(freeport)
t "a server that never answers fails" 1 "never answered" S start "$T/c" "$p" --timeout 2 -- sh -c 'echo stand-in log line; exec sleep 300'
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) fail "$1 (the output lacks \"$2\")" ;; esac; }
present "the failure shows the server's log" "stand-in log line"
check "the silent server leaves no PID file" '[ ! -f "$T/c/server.pid" ]'
check "the silent server leaves no sleep behind" '! ps -A -o command= | grep -q "^sleep 300$"'
# A server that answers with another build fails too.
mkdir "$T/d"; p=$(freeport)
t "another build is refused" 1 "another build" S start "$T/d" "$p" --expect build-zzz --timeout 20 -- sh -c "$WEB" sh "$T/www" "$p"
check "the wrong build leaves the port free" '! answers "$p"'

# 4. run stops the server when the client fails, and passes the client's exit code.
mkdir "$T/e"; p=$(freeport)
t "run passes a failed client's code" 3 "stopped group" S run "$T/e" "$p" / --timeout 20 -- sh -c "$WEB" sh "$T/www" "$p" --client sh -c 'curl -sf "http://127.0.0.1:$1/" | grep -q build-abc123 && exit 3' sh "$p"
check "run leaves the port free" '! answers "$p"'
check "run leaves no PID file" '[ ! -f "$T/e/server.pid" ]'
mkdir "$T/f"; p=$(freeport)
t "run with a client that passes exits 0" 0 - S run "$T/f" "$p" / --timeout 20 -- sh -c "$WEB" sh "$T/www" "$p" --client curl -sf -o /dev/null "http://127.0.0.1:$p/"
t "run without a client is refused" 1 "client command" S run "$T/f" "$p" / -- sleep 1 --client
# The server command and the client command may each hold "--". The example of docs/adopt.md, with a stand-in npm.
mkdir "$T/bin" "$T/i"; p=$(freeport)
cat >"$T/bin/npm" <<EOF2
#!/bin/sh
# Stand-in: "npm run preview -- --port N" serves the build folder, "npm run test:browser" reads the page.
case "\$*" in
  "run preview -- --port "*) exec python3 -m http.server --bind 127.0.0.1 --directory "$T/www" "\$5" ;;
  "run test:browser -- --strict") curl -sf "http://127.0.0.1:$p/" | grep -q build-abc123 ;;
  *) echo "npm stand-in: unknown \$*" >&2; exit 9 ;;
esac
EOF2
chmod 755 "$T/bin/npm"
t "run with the docs example" 0 "stopped group" env PATH="$T/bin:$PATH" sh "$tools/serve.sh" run "$T/i" "$p" / --expect build-abc123 --timeout 20 -- npm run preview -- --port "$p" --client npm run test:browser -- --strict
check "the docs example leaves the port free" '! answers "$p"'

# 5. The whole group is stopped, a child process included.
mkdir "$T/g"; p=$(freeport)
t "start with a child" 0 "started group" S start "$T/g" "$p" --timeout 20 -- sh -c 'sleep 300 & echo $! >"$1/child.pid"; exec python3 -m http.server --bind 127.0.0.1 --directory "$1/../www" "$2"' sh "$T/g" "$p"
# shellcheck disable=SC2034  # read by the checks below
child=$(cat "$T/g/child.pid" 2>/dev/null)
check "the child runs" '[ -n "$child" ] && kill -0 "$child" 2>/dev/null'
t "stop the group" 0 "stopped group" S stop "$T/g"
check "the child is stopped with the group" '! kill -0 "$child" 2>/dev/null'
# A server that ignores TERM is killed.
mkdir "$T/h"; p=$(freeport)
t "start a server that ignores TERM" 0 "started group" S start "$T/h" "$p" --timeout 20 -- sh -c 'trap "" TERM; exec python3 -m http.server --bind 127.0.0.1 --directory "$1" "$2"' sh "$T/www" "$p"
pg=$(cat "$T/h/server.pid" 2>/dev/null)
t "stop kills it" 0 "stopped group" env SERVE_STOP_WAIT=1 sh "$tools/serve.sh" stop "$T/h"
check "the TERM-proof group is gone" '! alive "$pg"'

# 5b. A stale PID file never stops a process this tool did not start.
mkdir "$T/j"; sleep 300 & other=$!; echo "$other" >"$T/j/child.pid"
echo "$other" >"$T/j/server.pid"
t "stop with another process's number refuses" 1 "refused" S stop "$T/j"
check "the other process survives stop" 'kill -0 "$other" 2>/dev/null'
check "the stale files are removed" '[ ! -f "$T/j/server.pid" ]'
echo "$other" >"$T/j/server.pid"; printf '0\nThu Jan  1 00:00:00 1970\n' >"$T/j/server.id"
t "stop with a start time that differs refuses" 1 "refused" S stop "$T/j"
check "the other process survives a wrong start time" 'kill -0 "$other" 2>/dev/null'
echo "$other" >"$T/j/server.pid"
t "status with another process's number says not running" 1 "not running" S status "$T/j"
kill "$other" 2>/dev/null; wait "$other" 2>/dev/null

# 5c. A wrapper that starts the server and exits: the group lives on in its child, and stop stops it.
mkdir "$T/k"; p=$(freeport)
t "start through a wrapper that exits" 0 "started group" S start "$T/k" "$p" --check / --timeout 20 -- sh -c 'python3 -m http.server --bind 127.0.0.1 --directory "$1" "$2" >/dev/null 2>&1 & echo $! >"$3/child.pid"' sh "$T/www" "$p" "$T/k"
# shellcheck disable=SC2034  # read by the checks below
kid=$(cat "$T/k/child.pid" 2>/dev/null); pg=$(cat "$T/k/server.pid" 2>/dev/null)
check "the wrapper has exited" '! kill -0 "$pg" 2>/dev/null'
check "a fast wrapper leaves only the start moment" '[ "$(grep -c . "$T/k/server.id" 2>/dev/null)" = 1 ]'
t "status sees the group through its child" 0 "running" S status "$T/k"
t "stop stops the group of an exited wrapper" 0 "stopped group $pg" S stop "$T/k"
check "the server child is stopped" '! kill -0 "$kid" 2>/dev/null'
check "the wrapper's port is free" '! answers "$p"'
# The wrapper had ended before its start time was saved, and another process got its number: stop must not kill it.
mkdir "$T/m"; sleep 300 & other=$!; echo "$other" >"$T/m/child.pid"
echo "$other" >"$T/m/server.pid"; echo $(( $(date +%s) - 100 )) >"$T/m/server.id"
t "stop refuses a live number with no saved start time" 1 "had ended before its start time was saved" S stop "$T/m"
check "the process with the reused number survives" 'kill -0 "$other" 2>/dev/null'
echo "$other" >"$T/m/server.pid"; echo $(( $(date +%s) - 100 )) >"$T/m/server.id"
t "status says not running for it" 1 "not running" S status "$T/m"
kill "$other" 2>/dev/null; wait "$other" 2>/dev/null
# A group member that started before the recorded moment is not stopped, and the files stay.
mkdir "$T/l"
perl -MPOSIX -e 'POSIX::setsid(); my $k = fork; if (!$k) { exec "sleep", "300" } open my $f, ">", $ARGV[0]; print $f "$k\n"; close $f' "$T/l/child.pid" &
pg=$!; wait "$pg"
old=$(cat "$T/l/child.pid" 2>/dev/null)
echo "$pg" >"$T/l/server.pid"; echo $(( $(date +%s) + 100 )) >"$T/l/server.id"
t "stop refuses a member older than the record" 1 "kept the files" S stop "$T/l"
present "the refusal lists the member" "$old"
check "the older member survives" 'kill -0 "$old" 2>/dev/null'
check "the files stay" '[ -f "$T/l/server.pid" ] && [ -f "$T/l/server.id" ]'
kill "$old" 2>/dev/null

# 6. Usage and bad input.
t "no arguments is a usage error" 2 "Usage:" S
t "a missing scratch folder is refused" 1 "does not exist" S stop "$T/none"
t "a port that is no number is refused" 1 "not a number" S start "$T/a" 80x -- sleep 1
t "a check path without / is refused" 1 "does not start with /" S start "$T/a" "$(freeport)" --check x -- sleep 1
t "a timeout over 600 is refused" 1 "between 1 and 600" S start "$T/a" "$(freeport)" --timeout 601 -- sleep 1
t "a timeout of 0 is refused" 1 "between 1 and 600" S start "$T/a" "$(freeport)" --timeout 0 -- sleep 1
t "a stop wait that is no number is refused" 1 "SERVE_STOP_WAIT" env SERVE_STOP_WAIT=x sh "$tools/serve.sh" stop "$T/a"
t "a stop wait over 600 is refused" 1 "between 0 and 600" env SERVE_STOP_WAIT=601 sh "$tools/serve.sh" stop "$T/a"
echo junk >"$T/a/server.pid"
t "a PID file that is no number stops it" 1 "does not hold a number" S stop "$T/a"
rm -f "${T:?}/a/server.pid"

echo "serve: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
