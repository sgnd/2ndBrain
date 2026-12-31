#!/bin/sh
# one-run.test.sh: one-run.sh, the lock that lets one test run at a time start: a second start, waiting, a test in a
# test, signals, dead holders, starts at the same moment, no write access and CI. Every start here uses a lock of its
# own in the temporary folder, never the real one.
# Usage: sh starter/tools/tests/one-run.test.sh [<tools folder>]
# Needs: perl, ps. Ends with "one-run: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # the text in single quotes is for the shell that a case starts
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-one-run-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1
trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
ok=0; bad=0
# is <name> <expected> <found>; has <name> <pattern> <text>
is() { if [ "$2" = "$3" ]; then ok=$((ok + 1)); else bad=$((bad + 1)); echo "FAIL: $1 (expected \"$2\", found \"$3\")"; fi; }
has() { case $3 in *"$2"*) ok=$((ok + 1)) ;; *) bad=$((bad + 1)); echo "FAIL: $1 (no \"$2\" in \"$3\")" ;; esac; }
# until_true <command ...>: waits up to 30 seconds.
until_true() { i=0; until "$@"; do i=$((i + 1)); [ "$i" -lt 300 ] || return 1; sleep 0.1; done; }

# A small test file: it prints "ran", then runs its arguments, then holds on while the file $HOLD exists.
mkdir "$T/kit" "$T/bin"
D=$(cd "$T/kit" && pwd) || exit 1; L=$T/lock; P=$D/part.test.sh
cp "$tools/tests/one-run.sh" "${D:?}/one-run.sh"
cat >"$P" <<'END'
here=$(cd "$(dirname "$0")" && pwd) || exit 1
. "$here/one-run.sh"
trap 'echo own >>"$here/own"; one_run_end' EXIT; trap 'exit 130' INT TERM
echo ran
[ $# = 0 ] || "$@"
[ -z "${HOLD:-}" ] || { echo $$ >"$HOLD"; while [ -e "$HOLD" ]; do sleep 0.1; done; }
END
unset KIT_TEST_RUN KIT_TEST_WAIT HOLD
CI=; KIT_TEST_LOCK=$L; export CI KIT_TEST_LOCK
go() { out=$(sh "$P" "$@" 2>&1); rc=$?; }
hold() { HOLD=$T/hold sh "$P" >/dev/null 2>&1 & h=$!; until_true test -s "$T/hold" || echo "FAIL: the holder did not start"; }
drop() { rm -f "${T:?}/hold"; wait "$h"; }
gone() { if [ -L "$L" ]; then echo there; else echo gone; fi; }

go readlink "$L"
is "a free lock: the test runs" 0 "$rc"
has "a free lock: it is held during the run" "$P" "$out"
is "a free lock: it is gone after the run" gone "$(gone)"
is "the trap of the file itself still runs" own "$(cat "$D/own")"

hold
go
is "a second start is refused with a code of its own" 75 "$rc"
is "a second start prints one line" 1 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
has "the line names the pid" "pid $h " "$out"
has "the line names the file" "$P for " "$out"
has "the line names the lock" "(lock $L)" "$out"
has "the line says how to wait" "KIT_TEST_WAIT=<seconds>" "$out"
is "a refused start leaves the lock" there "$(gone)"
out=$(KIT_TEST_WAIT=1 sh "$P" 2>&1); rc=$?
is "a wait that runs out is refused" 75 "$rc"
out=$(KIT_TEST_WAIT=soon sh "$P" 2>&1); rc=$?
is "a wait that is no number is a usage error" 2 "$rc"
out=$(KIT_TEST_RUN="$(readlink "$L")" sh "$P" 2>&1); rc=$?
is "the variable of a run that is no ancestor does not count" 75 "$rc"
out=$(CI=true sh "$P" 2>&1); rc=$?
is "in CI a held lock stops nothing" "0 ran" "$rc $out"
out=$(sh "$tools/check-kit.sh" 2>&1); rc=$?
is "the full run of check-kit.sh is refused too" 75 "$rc"
out=$(sh "$tools/check-kit.sh" --notes "$D" 2>&1); rc=$?
is "check-kit.sh --notes needs no lock" 0 "$rc"
out=$(sh "$tools/check-kit.sh" --layout "$T/none" 2>&1); rc=$?
is "check-kit.sh --layout needs no lock" "1 there" "$rc $(gone)"

# Stand-ins: a ps that fails for the holder, and an id that says this start is of another account than the lock.
mkdir "$T/ps" "$T/id"; real=$(command -v ps)
printf '#!/bin/sh\ncase "$*" in *"-p %s") exit 1 ;; esac\nexec "%s" "$@"\n' "$h" "$real" >"$T/ps/ps"
printf '#!/bin/sh\necho 99999\n' >"$T/id/id"; chmod 755 "$T/ps/ps" "$T/id/id"
out=$(PATH="$T/ps:$PATH" sh "$P" 2>&1); rc=$?
is "a ps that fails does not make a live holder dead" "75 there" "$rc $(gone)"
out=$(PATH="$T/id:$PATH" sh "$P" 2>&1); rc=$?
is "a lock of another account stops nothing and stays" "0 ran there" "$rc $(printf '%s\n' "$out" | tail -n 1) $(gone)"
has "a lock of another account: it says so" "$L belongs to another account" "$out"
KIT_TEST_WAIT=60 sh "$P" >"$T/waited" 2>&1 & w=$!
until_true grep -q waits "$T/waited"; drop; wait "$w"; rc=$?
is "a waiting start runs when the holder ends" "0 ran" "$rc $(tail -n 1 "$T/waited")"
is "the lock is gone after both" gone "$(gone)"

# A test in a test, with stand-ins for rm, cp and mv as in guards.test.sh: the inner start calls none of them.
for c in rm cp mv; do printf '#!/bin/sh\necho "%s $*" >>"%s/calls"\n' "$c" "$T" >"$T/bin/$c"; chmod 755 "$T/bin/$c"; done
go sh -c 'PATH="$1:$PATH" sh "$2"; readlink "$3"' sh "$T/bin" "$P" "$L"
is "a test started by a test runs" "0 2" "$rc $(printf '%s\n' "$out" | grep -c '^ran$')"
has "the inner test leaves the lock of the outer one" "$P" "$out"
is "the inner start removes and writes nothing" no "$(if [ -e "$T/calls" ]; then echo yes; else echo no; fi)"
out=$(KIT_TEST_RUN="$$ Thu-Jan-1" sh "$P" readlink "$L" 2>&1)
has "the variable of a dead run does not count, also when an ancestor has its pid now" "$P" "$out"

# Signals. perl sets INT back to its default: a shell cannot catch a signal that was ignored when it started.
for s in INT TERM; do
  perl -e '$SIG{INT} = "DEFAULT"; exec @ARGV' sh "$P" sh -c 'kill -"$1" "$PPID"; sleep 1' sh "$s" >/dev/null 2>&1; rc=$?
  is "$s ends the test and removes the lock" "130 gone" "$rc $(gone)"
done
hold; kill -KILL "$h"; wait "$h" 2>/dev/null; rm -f "${T:?}/hold"
is "a killed holder leaves its lock" there "$(gone)"
go
is "a dead holder blocks nobody" "0 ran gone" "$rc $out $(gone)"
ln -s "$$ Thu-Jan-1-00-00-00-1970 1 /old/part.test.sh" "$L"
go
is "a pid that another process has now blocks nobody" "0 ran gone" "$rc $out $(gone)"

# The text of the lock: one with a control character is no holder and is never printed; the rest is printed as it is.
esc=$(printf '\033'); me=$(one_run_start $$)
ln -s "$$ $me 1 /new/${esc}[31m.test.sh" "$L"
go
is "a text with a control character is no holder" "0 ran gone" "$rc $out $(gone)"
ln -s "$$ $me 08 /new/\\033[31m.test.sh" "$L"
go
is "an age with a zero in front is read" 75 "$rc"
has "a backslash in the text is printed as it is" 'has run /new/\033[31m.test.sh for 1' "$out"
rm -f "${L:?}"

# A dead holder's lock that another start replaces just before this one removes it: the stand-in for ln does that.
mkdir "$T/ln"; real=$(command -v ln)
cat >"$T/ln/ln" <<END
#!/bin/sh
case "\$*" in *.sweep) rm -f "${L:?}"; "$real" -s "$$ $(one_run_start $$) 1 /new/part.test.sh" "$L" ;; esac
exec "$real" "\$@"
END
chmod 755 "$T/ln/ln"; ln -s "99999999 Thu-Jan-1 1 /old/part.test.sh" "$L"
out=$(PATH="$T/ln:$PATH" sh "$P" 2>&1); rc=$?
is "a lock that is new by now is not removed as a dead one" "75 there" "$rc $(gone)"
rm -f "${L:?}"

# Six starts at the same moment, on a free lock and on the lock of a dead holder: the one that got it holds on until
# the five others have ended.
for kind in free dead; do
  [ "$kind" = free ] || ln -s "99999999 Thu-Jan-1 1 /old/part.test.sh" "$L"
  mkdir "$T/$kind"
  for i in 1 2 3 4 5 6; do
    ( HOLD=$T/hold sh "$P" >/dev/null 2>&1; echo $? >"$T/$kind/$i" ) &
  done
  until_true sh -c '[ "$(cat "$1"/* 2>/dev/null | grep -c 75)" = 5 ]' sh "$T/$kind"
  rm -f "${T:?}/hold"; wait
  is "six starts at once, $kind lock: one runs" "0 75 75 75 75 75" "$(sort -n "$T/$kind"/* | tr '\n' ' ' | sed 's/ $//')"
  is "six starts at once, $kind lock: nothing is left" gone "$(if [ -L "$L.sweep" ]; then echo sweep; else gone; fi)"
done

out=$(KIT_TEST_LOCK="$T/none/lock" sh "$P" 2>&1); rc=$?
is "a lock that cannot be made: the test runs" "0 ran" "$rc $(printf '%s\n' "$out" | tail -n 1)"
has "a lock that cannot be made: it says so" "without the lock" "$out"

# Every test file and check-kit.sh takes the lock and gives it back.
for f in "$tools"/tests/*.test.sh "$tools/check-kit.sh"; do
  is "${f##*/} sources one-run.sh and ends with one_run_end" yes \
    "$(grep -qE '^(\[.*\|\| )?\. ".*/one-run\.sh"$' "$f" && grep -qE "^([^#']*; )?trap '[^']*; one_run_end' EXIT" "$f" && echo yes)"
done

echo "one-run: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
