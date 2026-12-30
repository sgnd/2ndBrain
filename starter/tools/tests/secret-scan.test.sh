#!/bin/sh
# secret-scan.test.sh: secret-scan.sh against stand-ins for curl and gitleaks, written into a temporary folder. No
# request leaves the machine and no real gitleaks runs; the real scan runs only in CI.
# Usage: sh starter/tools/tests/secret-scan.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
# Needs: jq, tar, git. Ends with "secret-scan: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # the stand-ins hold their own $ in single quotes on purpose
set -u
# A CI run sets these for its own event; every case sets the ones it needs.
unset GITHUB_EVENT_NAME GITHUB_EVENT_PATH GITHUB_BASE_REF GITHUB_REF GITHUB_SHA
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
here=$(cd "$(dirname "$0")" && pwd) || exit 1
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-secret-scan-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1
trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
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
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }
# check <name> <command ...>: the command succeeds.
check() { name=$1; shift; if "$@"; then ok=$((ok + 1)); else fail "$name"; fi; }
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) fail "$1 (the output lacks \"$2\")" ;; esac; }

# The fake secret has no known shape, so no scan flags this file.
FAKE=obviously-fake-value-for-tests
mkdir "$T/pkg" "$T/stub" || exit 1
# A stand-in gitleaks: writes STUB_REPORT as its report, exits STUB_RC, and logs its arguments.
cat >"$T/pkg/gitleaks" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$STUB_DIR/gitleaks.calls"
# STUB_LOG: log an error line, in colour unless --no-color is given, as gitleaks does.
if [ -n "${STUB_LOG:-}" ]; then
  case " $* " in *" --no-color "*) echo '10:15PM ERR stand-in git failure' >&2 ;;
    *) printf '\033[90m10:15PM\033[0m \033[31mERR\033[0m stand-in git failure\n' >&2 ;; esac
fi
while [ $# -gt 0 ]; do case $1 in --report-path) cat "$STUB_REPORT" >"$2"; shift 2 ;; *) shift ;; esac; done
exit "$STUB_RC"
EOF
chmod +x "$T/pkg/gitleaks"
tar -czf "$T/stub/release.tar.gz" -C "$T/pkg" gitleaks || exit 1
# A stand-in curl: writes the stand-in release to -o, logs its arguments, never connects.
cat >"$T/stub/curl" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$STUB_DIR/curl.calls"
while [ $# -gt 0 ]; do case $1 in -o) cat "$STUB_DIR/release.tar.gz" >"$2"; shift 2 ;; *) shift ;; esac; done
EOF
chmod +x "$T/stub/curl"
export STUB_DIR="$T/stub" KIT_CURL="$T/stub/curl"
printf '[]\n' >"$T/clean.json"
printf '[{"RuleID":"generic-api-key","File":"app/config.txt","StartLine":7,"Commit":"1111111111111111","Secret":"%s","Match":"key=%s"}]\n' "$FAKE" "$FAKE" >"$T/found.json"
ss() { sh "$tools/secret-scan.sh" "$@"; }

# ---------------------------------------------------------------- usage
t "usage: one argument is refused" 2 "usage:" ss main
t "usage: a base that starts with a dash is refused" 2 "usage:" ss --output=x HEAD
t "usage: a range with two dots is refused" 2 "usage:" ss "a..b" HEAD
t "usage: no range and no pull request" 2 "no range" env -u GITHUB_EVENT_PATH -u GITHUB_BASE_REF sh "$tools/secret-scan.sh"

# ---------------------------------------------------------------- the download
t "download: a release whose checksum is not the pinned one is refused" 3 "refused:" env -u KIT_GITLEAKS sh "$tools/secret-scan.sh" main HEAD
check "download: the refused gitleaks never ran" [ ! -e "$STUB_DIR/gitleaks.calls" ]
check "download: the pinned release address was asked" grep -q 'releases/download/v8.30.1/gitleaks_8.30.1_' "$STUB_DIR/curl.calls"
check "download: curl runs with --fail" grep -q -- '--fail' "$STUB_DIR/curl.calls"

# ---------------------------------------------------------------- the scan
export KIT_GITLEAKS="$T/pkg/gitleaks"
t "scan: a clean range passes" 0 "no finding" env STUB_REPORT="$T/clean.json" STUB_RC=0 sh "$tools/secret-scan.sh" main HEAD
check "scan: gitleaks gets the range and --redact" grep -q -- 'main..HEAD --redact' "$STUB_DIR/gitleaks.calls"
check "scan: merge commits are diffed" grep -q -- '--log-opts=--diff-merges=first-parent main..HEAD ' "$STUB_DIR/gitleaks.calls"
check "scan: gitleaks runs without colour" grep -q -- ' --no-color ' "$STUB_DIR/gitleaks.calls"
t "scan: a finding fails" 1 "generic-api-key" env STUB_REPORT="$T/found.json" STUB_RC=1 sh "$tools/secret-scan.sh" main HEAD
present "scan: the file and line of the finding are printed" "app/config.txt:7"
absent "scan: the secret is never printed" "$FAKE"
t "scan: a gitleaks error with no report fails" 3 "no report" env STUB_REPORT=/nonexistent STUB_RC=2 sh "$tools/secret-scan.sh" main HEAD
t "scan: an error exit with an empty report fails" 3 "failed" env STUB_REPORT="$T/clean.json" STUB_RC=2 sh "$tools/secret-scan.sh" main HEAD
t "scan: a logged error with exit 0 and an empty report fails" 3 "ERR stand-in git failure" env STUB_LOG=1 STUB_REPORT="$T/clean.json" STUB_RC=0 sh "$tools/secret-scan.sh" main HEAD
absent "scan: a logged error is never a pass" "no finding"
printf '{"pull_request":{"base":{"sha":"%s"},"head":{"sha":"%s"}}}\n' aaaaaaa bbbbbbb >"$T/event.json"
t "scan: the range comes from the pull request event" 0 "aaaaaaa..bbbbbbb" env GITHUB_EVENT_PATH="$T/event.json" STUB_REPORT="$T/clean.json" STUB_RC=0 sh "$tools/secret-scan.sh"
t "scan: else from the base ref" 0 "origin/main..HEAD" env -u GITHUB_EVENT_PATH GITHUB_BASE_REF=main STUB_REPORT="$T/clean.json" STUB_RC=0 sh "$tools/secret-scan.sh"

# ---------------------------------------------------------------- a push
# A repository of three commits, the first one tagged in $T/tagged and no tag in $T/plain.
git init -q "$T/plain" || exit 1
for n in one two three; do
  git -C "$T/plain" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m "$n" || exit 1
done
first=$(git -C "$T/plain" rev-parse HEAD~2) || exit 1
second=$(git -C "$T/plain" rev-parse HEAD~1) || exit 1
third=$(git -C "$T/plain" rev-parse HEAD) || exit 1
git clone -q "$T/plain" "$T/tagged" && git -C "$T/tagged" tag v1.0.0 "$first" || exit 1
git clone -q --depth 1 "file://$T/plain" "$T/shallow" || exit 1
zero=0000000000000000000000000000000000000000
# push <repository> <ref> <sha> <before or -> [<name=value> ...]
push() {
  repo=$1; ref=$2; sha=$3; before=$4; shift 4
  if [ "$before" = - ]; then printf '{"repository":{"default_branch":"main"}}\n' >"$T/push.json"
  else printf '{"before":"%s","repository":{"default_branch":"main"}}\n' "$before" >"$T/push.json"; fi
  : >"$STUB_DIR/gitleaks.calls"
  (cd "$T/$repo" && env GITHUB_EVENT_NAME=push GITHUB_EVENT_PATH="$T/push.json" GITHUB_REF="$ref" GITHUB_SHA="$sha" \
    STUB_REPORT="$T/clean.json" STUB_RC=0 "$@" sh "$tools/secret-scan.sh")
}
# scanned <name> <range>: gitleaks got exactly this range.
scanned() { check "$1" grep -q -- "--log-opts=--diff-merges=first-parent $2 --redact" "$STUB_DIR/gitleaks.calls"; }
t "push: a branch push starts at before" 0 "no finding" push tagged refs/heads/main "$third" "$second"
scanned "push: before wins over an older tag" "$second..$third"
t "push: an all-zero before falls back to the tag" 0 "no finding" push tagged refs/heads/main "$third" "$zero"
scanned "push: the range starts at the previous tag" "v1.0.0..$third"
# A branch tagged with another name started no run; then main moves to it.
git -C "$T/tagged" tag spike "$second" || exit 1
t "push: a fast-forward over a tag that is not v*" 0 "no finding" push tagged refs/heads/main "$third" "$first"
scanned "push: the commits below that tag are read" "$first..$third"
t "push: a tag that is not v* is no fallback" 0 "no finding" push tagged refs/heads/main "$third" "$zero"
scanned "push: the fallback takes v* tags only" "v1.0.0..$third"
t "push: with no tag the base is before" 0 "no finding" push plain refs/heads/main "$third" "$second"
scanned "push: the range starts at before" "$second..$third"
t "push: with no tag and an all-zero before" 0 "no finding" push plain refs/heads/main "$third" "$zero"
scanned "push: an all-zero before scans the whole history" "$third"
t "push: with no tag and no before" 0 "no finding" push plain refs/heads/main "$third" -
scanned "push: a missing before scans the whole history" "$third"
t "push: a before that a forced push left behind" 0 "no finding" push plain refs/heads/main "$third" 1111111111111111111111111111111111111111
scanned "push: an absent before scans the whole history" "$third"
git -C "$T/tagged" tag v1.1.0 "$third" || exit 1
t "push: a tag push" 0 "no finding" push tagged refs/tags/v1.1.0 "$third" "$second"
scanned "push: a tag push starts at the v* tag before it, not at before" "v1.0.0..$third"
t "push: a malformed GITHUB_SHA is refused" 2 "not a commit sha" push plain refs/heads/main "--all" "$second"
t "push: a short GITHUB_SHA is refused" 2 "not a commit sha" push plain refs/heads/main abc1234 "$second"
t "push: a malformed before is refused" 2 "not a commit sha" push plain refs/heads/main "$third" "a..b"
check "push: a refused sha never reaches gitleaks" [ ! -s "$STUB_DIR/gitleaks.calls" ]
t "push: another branch has no range" 2 "no range" push plain refs/heads/topic "$third" "$second"
t "push: a shallow checkout is refused" 3 "shallow" push shallow refs/heads/main "$third" "$second"
t "push: a finding fails" 1 "generic-api-key" push tagged refs/heads/main "$third" "$second" STUB_REPORT="$T/found.json" STUB_RC=1
present "push: the commit of the finding is printed" "commit 111111111111"
absent "push: the secret is never printed" "$FAKE"

echo "secret-scan: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
