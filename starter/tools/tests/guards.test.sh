#!/bin/sh
# guards.test.sh: the test files must stop when a folder they work in is empty or missing, never run on. A test that
# does "rm -rf $W" or "cp -R $skel/. $W" with an empty variable removes or copies the root of the disk. Two checks:
#   1. by reading: in every file of tests/, a line that makes a temporary folder or a folder with "cd" at the top of
#      the file ends in "|| exit", and every argument of rm, cp and mv that starts with a variable is "${name:?}"
#      (a variable that is empty or unset stops the line) and never a bare $name;
#   1a. every test file is run by a workflow of .github/workflows/ (skipped for a copy of the tools without one);
#   1b. every mutation line of breakage.test.sh names a text that is in its tool exactly once, so no mutation is
#      stale (a text that is gone mutates nothing) or lands on another line than the one meant;
#   2. by running: each test file is started with a folder that does not exist (as its tools folder, and as TMPDIR),
#      with stand-ins for rm, cp and mv first on PATH. The stand-ins only write down what they were called with and
#      do nothing, so the proof can touch no file. Each file must stop with exit 1 and call none of them.
# Usage: sh starter/tools/tests/guards.test.sh [<tools folder>]
# Needs: awk, grep. Ends with "guards: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-guards-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1
trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
ok=0; bad=0
fail() { bad=$((bad + 1)); echo "FAIL: $1"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; }
pass() { ok=$((ok + 1)); }
# The patterns of bad rm, cp and mv arguments: a bare $name at the start of a quoted argument of rm or mv, of the
# last argument of cp (the one that is written), and of any argument of cp -R (an empty source there copies the root
# of the disk); and a variable with no quotes. The source of a plain cp of one file may start with a bare variable.
# Every line read starts with "file:line: ", so no pattern needs ^ in a group: BSD grep reads (^|x) unlike GNU grep.
copyall='[^A-Za-z_./-]cp +-[A-Za-z]*[Rr][A-Za-z]*( +("[^"]*"|[^ ;&|)"]+))* +"\$[A-Za-z0-9_]'
bare='[^A-Za-z_./-](rm|mv)( +-[A-Za-z]+)*( +"[^"]*")* +"\$[A-Za-z0-9_]|[^A-Za-z_./-]cp( +-[A-Za-z]+)*( +("[^"]*"|[^ ;&|)"]+))* +"\$[A-Za-z0-9_][^"]*" *([;&|)]|$)'
unquoted='[^A-Za-z_./-](rm|cp|mv)( +-[A-Za-z]+)*( +[^ ;&|)]*)* +\$[A-Za-z0-9_{]'
# code: the lines of the test files that are code (no comment, no mutation text), as "file:line: text".
for f in "$tools"/tests/*.sh; do
  [ "${f##*/}" = guards.test.sh ] || awk '!/^[ \t]*(#|mutate )/ { print FILENAME ":" FNR ": " $0 }' "$f"
done >"$T/code"
if [ -s "$T/code" ]; then pass; else fail "the test files were found"; fi

# 1. By reading.
hits=$(grep -E '=\$\(mktemp ' "$T/code" | grep -v '|| exit' || true)
if [ -z "$hits" ]; then pass; else fail "a mktemp that does not stop the run when it fails"; printf '%s\n' "$hits" | sed 's/^/    /'; fi
hits=$(grep -E ': (here|tools|skel)=\$\(cd ' "$T/code" | grep -vE '\|\| (exit 1|skel=)' || true)
if [ -z "$hits" ]; then pass; else fail "a folder found with cd that does not stop the run when it is missing"; printf '%s\n' "$hits" | sed 's/^/    /'; fi
hits=$(grep -E "$bare|$copyall" "$T/code" || true)
if [ -z "$hits" ]; then pass; else fail "an rm, cp or mv argument that starts with a bare variable (write the :? form)"; printf '%s\n' "$hits" | sed 's/^/    /'; fi
hits=$(grep -E "$unquoted" "$T/code" || true)
if [ -z "$hits" ]; then pass; else fail "an rm, cp or mv argument that is a variable with no quotes"; printf '%s\n' "$hits" | sed 's/^/    /'; fi
# The patterns find what they should: these lines are the forms they must refuse.
cat >"$T/bad" <<'EOF'
x: rm -rf "$W"
x: a >"$F/swap"; cp "$F/swap" "$STUB_DIR/pr/$V/reviews"
x: jq -c 'del(.id)' "$S/r" >"$F/noid"; cp "$F/noid" "$STUB_DIR/pr/$V/reviews"
x: cp -R "$a" "${b:?}"
x: cp -R "${a:?}" "$b/c"
x: mv "${a:?}" $b
x: mv "$a" "${b:?}"
x: cp -R "$skel/." "${W:?}"
x: cp -R "$tools"/. "${W:?}/t"
x: cp -r "${a:?}" "${b:?}" "$c"
x: W=$(mktemp -d "$X")
EOF
n=$(grep -cE "$bare|$copyall|$unquoted" "$T/bad")
if [ "$n" = 10 ]; then pass; else fail "the patterns refuse the ten bad rm, cp and mv forms (found $n)"; fi
n=$(grep -E '=\$\(mktemp ' "$T/bad" | grep -vc '|| exit')
if [ "$n" = 1 ]; then pass; else fail "the pattern refuses a mktemp with no guard"; fi

# 1a. No test file is left out of CI.
wf=$tools/../../.github/workflows
if [ -d "$wf" ]; then
  hits=$(for f in "$tools"/tests/*.test.sh; do cat "$wf"/*.yml | grep -qE "^[^#]*sh starter/tools/tests/${f##*/}( |$)" || echo "${f##*/}"; done)
  if [ -z "$hits" ]; then pass; else fail "a test file that no workflow runs"; printf '%s\n' "$hits" | sed 's/^/    /'; fi
fi
out=$(KIT_SHARD=3/2 sh "$tools/tests/breakage.test.sh" none-such 2>&1); rc=$?
case $rc:$out in 2:*"KIT_SHARD is <i>/<n>"*) pass ;; *) fail "breakage.test.sh refuses a KIT_SHARD that is no part (exit $rc: $out)" ;; esac

# 1b. The mutation lines: each old text is in its tool exactly once. now.awk holds the leap day rule twice, the same
# line in two functions; the mutation changes the first, as breakage.test.sh does.
mutate() {
  c=$(OLD=$2 awk 'BEGIN { o = ENVIRON["OLD"] } { s = $0; while ((i = index(s, o)) > 0) { c++; s = substr(s, i + length(o)) } } END { print c + 0 }' "$mt/$1" 2>/dev/null) || c="no file"
  case "$1:$c:$2" in "now.awk:2:if (m == 2 && (y % 4 == 0") return 0 ;; esac
  [ "$c" = 1 ] || printf '%s: %s times: %s\n' "$1" "$c" "$2"
}
grep '^mutate ' "$tools/tests/breakage.test.sh" >"$T/mut.sh"
mt=$tools
# shellcheck disable=SC1091  # a file the test writes
hits=$(. "$T/mut.sh")
if [ -s "$T/mut.sh" ] && [ -z "$hits" ]; then pass; else fail "a mutation line whose text is not in its tool exactly once"; printf '%s\n' "$hits" | sed 's/^/    /'; fi
printf '%s\n' "mutate a.sh 'gone' 'x' \"stale\"" "mutate a.sh 'twice' 'x' \"twice\"" "mutate b.sh 'x' 'y' \"no file\"" >"$T/mutbad.sh"
mkdir "$T/mt"; printf 'twice twice\n' >"$T/mt/a.sh"
mt=$T/mt
# shellcheck disable=SC1091  # a file the test writes
hits=$(. "$T/mutbad.sh")
if [ "$(printf '%s\n' "$hits" | grep -c .)" = 3 ]; then pass; else fail "the mutation check refuses a missing text, a text found twice and a missing tool (found: $hits)"; fi

# 2. By running, with stand-ins that do nothing.
mkdir "$T/bin" "$T/nows"
for c in rm cp mv; do
  printf '#!/bin/sh\necho "%s $*" >>"%s/calls"\nexit 0\n' "$c" "$T" >"$T/bin/$c"; chmod 755 "$T/bin/$c"
done
# run <name> <command ...>: the command must exit 1 and call no stand-in.
run() {
  name=$1; shift; : >"$T/calls"
  out=$(PATH="$T/bin:$PATH" "$@" 2>&1); rc=$?
  if [ "$rc" = 1 ] && [ ! -s "$T/calls" ]; then pass
  else fail "$name (exit $rc)"; sed 's/^/    called: /' "$T/calls"; printf '%s\n' "$out" | sed 's/^/    /'; fi
}
for f in "$tools"/tests/*.test.sh; do
  n=${f##*/}
  [ "$n" = guards.test.sh ] && continue
  run "$n: an unusable TMPDIR stops it" env TMPDIR="$T/none" sh "$f"
  case $n in
    bug.test.sh|check-lang.test.sh|check-live.test.sh|check-pages.test.sh|land.test.sh|layout.test.sh|links.test.sh|neutral.test.sh|now-page.test.sh|one-run.test.sh|push-guard.test.sh|runner-install.test.sh|serve.test.sh|sweep.test.sh|tools.test.sh|update.test.sh)
      run "$n: a tools folder that does not exist stops it" sh "$f" "$T/none" ;;
  esac
done
run "layout.test.sh: a tools folder with no workspace beside it stops it" sh "$tools/tests/layout.test.sh" "$T/nows"

echo "guards: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
