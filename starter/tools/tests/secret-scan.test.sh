#!/bin/sh
# secret-scan.test.sh: secret-scan.sh against stand-ins for curl and gitleaks, written into a temporary folder. No
# request leaves the machine. The last part runs a real gitleaks of the pinned version, on temporary repositories
# only: the one KIT_GITLEAKS names (another version, or none there, is a failure), else the one on PATH; without
# either that part is skipped, with a line that says so.
# Usage: sh starter/tools/tests/secret-scan.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
# Needs: jq, tar, git. Ends with "secret-scan: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # the stand-ins hold their own $ in single quotes on purpose
set -u
# A CI run sets these for its own event; every case sets the ones it needs.
unset GITHUB_EVENT_NAME GITHUB_EVENT_PATH GITHUB_BASE_REF GITHUB_REF GITHUB_SHA GITLEAKS_CONFIG GITLEAKS_CONFIG_TOML
given=${KIT_GITLEAKS:-}; unset KIT_GITLEAKS
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-secret-scan-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1
trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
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
# A stand-in gitleaks: writes STUB_REPORT as its report, exits STUB_RC, and logs its arguments and the two config
# variables. A run with --exit-code 0 is the check of .gitleaks.toml: it writes STUB_SAMPLES and exits STUB_SAMPLES_RC.
cat >"$T/pkg/gitleaks" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$STUB_DIR/gitleaks.calls"
echo "config variables: ${GITLEAKS_CONFIG-}${GITLEAKS_CONFIG_TOML-}" >>"$STUB_DIR/gitleaks.calls"
case " $* " in *" --exit-code 0 "*) STUB_REPORT=$STUB_SAMPLES; STUB_RC=${STUB_SAMPLES_RC:-0} ;; esac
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
t "download: --get refuses it too" 3 "refused:" ss --get "$T/got"
check "download: --get then writes nothing" [ ! -e "$T/got" ]

# ---------------------------------------------------------------- the scan
export KIT_GITLEAKS="$T/pkg/gitleaks"
t "scan: a clean range passes" 0 "no finding" env STUB_REPORT="$T/clean.json" STUB_RC=0 sh "$tools/secret-scan.sh" main HEAD
check "scan: gitleaks gets the range and --redact" grep -q -- 'main..HEAD --redact' "$STUB_DIR/gitleaks.calls"
check "scan: merge commits are diffed" grep -q -- '--log-opts=--text --diff-merges=first-parent main..HEAD ' "$STUB_DIR/gitleaks.calls"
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
  git -C "$T/plain" -c user.name=t -c user.email=t commit -q --allow-empty -m "$n" || exit 1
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
scanned() { check "$1" grep -q -- "--log-opts=--text --diff-merges=first-parent $2 --redact" "$STUB_DIR/gitleaks.calls"; }
t "push: a branch push with an older v* tag" 0 "no finding" push tagged refs/heads/main "$third" "$second"
scanned "push: it starts at that tag, so a push whose run was dropped is read" "refs/tags/v1.0.0..$third"
t "push: an all-zero before falls back to the tag" 0 "no finding" push tagged refs/heads/main "$third" "$zero"
scanned "push: the range starts at the previous tag" "refs/tags/v1.0.0..$third"
# A branch tagged with another name started no run; then main moves to it.
git -C "$T/tagged" tag spike "$second" || exit 1
t "push: a fast-forward over a tag that is not v*" 0 "no finding" push tagged refs/heads/main "$third" "$first"
scanned "push: the commits below that tag are read" "refs/tags/v1.0.0..$third"
# v1.1.0 sits above before: its own push may have had no scan, so the commits below it are read.
git clone -q "$T/plain" "$T/above" && git -C "$T/above" tag v1.1.0 "$second" || exit 1
t "push: a fast-forward over a v* tag" 0 "no finding" push above refs/heads/main "$third" "$first"
scanned "push: a v* tag above before does not shorten the range" "$first..$third"
git -C "$T/above" tag v1.0.0 "$first" || exit 1
t "push: a fast-forward over a v* tag, with an older one" 0 "no finding" push above refs/heads/main "$third" "$first"
scanned "push: the tag at or behind before is taken, not the newer one" "refs/tags/v1.0.0..$third"
t "push: a tag that is not v* is no fallback" 0 "no finding" push tagged refs/heads/main "$third" "$zero"
scanned "push: the fallback takes v* tags only" "refs/tags/v1.0.0..$third"
t "push: with no tag the base is before" 0 "no finding" push plain refs/heads/main "$third" "$second"
scanned "push: the range starts at before" "$second..$third"
t "push: with no tag and an all-zero before" 0 "no finding" push plain refs/heads/main "$third" "$zero"
scanned "push: an all-zero before scans the whole history" "$third"
t "push: with no tag and no before" 0 "no finding" push plain refs/heads/main "$third" -
scanned "push: a missing before scans the whole history" "$third"
t "push: a before that a forced push left behind" 0 "no finding" push plain refs/heads/main "$third" 1111111111111111111111111111111111111111
scanned "push: an absent before scans the whole history" "$third"
git clone -q "$T/plain" "$T/plus" && git -C "$T/plus" tag v1.0.0+b1 "$first" || exit 1
t "push: a tag with build metadata" 0 "no finding" push plus refs/heads/main "$third" "$zero"
scanned "push: the range starts at the tag with a plus sign" "refs/tags/v1.0.0+b1..$third"
git -C "$T/tagged" branch v1.0.0 "$third" || exit 1
t "push: a branch with the name of the tag" 0 "no finding" push tagged refs/heads/main "$third" "$second"
scanned "push: the tag is named in full" "refs/tags/v1.0.0..$third"
git -C "$T/tagged" tag v1.1.0 "$third" || exit 1
t "push: a tag push" 0 "no finding" push tagged refs/tags/v1.1.0 "$third" "$second"
scanned "push: a tag push starts at the v* tag before it, not at before" "refs/tags/v1.0.0..$third"
t "push: a malformed GITHUB_SHA is refused" 2 "not a commit sha" push plain refs/heads/main "--all" "$second"
t "push: a short GITHUB_SHA is refused" 2 "not a commit sha" push plain refs/heads/main abc1234 "$second"
t "push: a malformed before is refused" 2 "not a commit sha" push plain refs/heads/main "$third" "a..b"
check "push: a refused sha never reaches gitleaks" [ ! -s "$STUB_DIR/gitleaks.calls" ]
t "push: another branch has no range" 2 "no range" push plain refs/heads/topic "$third" "$second"
t "push: a shallow checkout is refused" 3 "shallow" push shallow refs/heads/main "$third" "$second"
t "push: a finding fails" 1 "generic-api-key" push tagged refs/heads/main "$third" "$second" STUB_REPORT="$T/found.json" STUB_RC=1
present "push: the commit of the finding is printed" "commit 111111111111"
absent "push: the secret is never printed" "$FAKE"

# ---------------------------------------------------------------- the repository's own config
# A repository whose second commit adds .gitleaks.toml and whose third adds .gitleaksignore.
git init -q "$T/config" || exit 1
save() { git -C "$T/config" add -A && git -C "$T/config" -c user.name=t -c user.email=t commit -q --allow-empty -m "$1" || exit 1; }
save one; root=$(git -C "$T/config" rev-parse HEAD) || exit 1
printf '[extend]\nuseDefault = true\n' >"$T/config/.gitleaks.toml"; save two
printf '# none\n' >"$T/config/.gitleaksignore"; save three
prev=$(git -C "$T/config" rev-parse HEAD) || exit 1
save four
# The samples are kx/n1 to kx/n3; any rule may find one.
printf '[{"RuleID":"own","File":"kx/n1"},{"RuleID":"own","File":"kx/n2"},{"RuleID":"own","File":"kx/n3"}]\n' >"$T/all.json"
printf '[{"RuleID":"own","File":"kx/n1"},{"RuleID":"own","File":"kx/n3"}]\n' >"$T/two.json"
# conf <samples report> <base> [<name=value> ...]: a scan of <base>..HEAD with stand-ins and a clean real report.
conf() {
  samples=$1; from=$2; shift 2
  : >"$STUB_DIR/gitleaks.calls"
  (cd "$T/config" && env STUB_SAMPLES="$samples" STUB_REPORT="$T/clean.json" STUB_RC=0 "$@" sh "$tools/secret-scan.sh" "$from" HEAD)
}
t "config: every sample found, then the scan runs" 0 "no finding" conf "$T/all.json" "$prev"
check "config: gitleaks ran with the file on the samples first" [ "$(grep -c -- '--config .gitleaks.toml .*--exit-code 0' "$STUB_DIR/gitleaks.calls")" = 1 ]
check "config: the scan of the range gets the same file" grep -q -- '--config .gitleaks.toml --log-opts' "$STUB_DIR/gitleaks.calls"
check "config: then on the range" grep -q -- "$prev..HEAD --redact" "$STUB_DIR/gitleaks.calls"
absent "config: a range that leaves the files alone has no line for the reader" "for the reader"
t "config: a sample that is not found stops the run" 3 "not found for: aws-access-token" conf "$T/two.json" "$prev"
present "config: the refusal says the right form" "useDefault = true"
check "config: the range is not scanned then" [ "$(grep -c -- "$prev..HEAD" "$STUB_DIR/gitleaks.calls")" = 0 ]
t "config: a check that fails stops the run" 3 "check of .gitleaks.toml failed" conf "$T/all.json" "$prev" STUB_SAMPLES_RC=1
t "config: a check with no report stops the run" 3 "not found for: github-pat aws-access-token private-key" conf /nonexistent "$prev"
t "config: a range that changes both files says so and passes" 0 "skips: .gitleaks.toml .gitleaksignore" conf "$T/all.json" "$root"
t "config: the two variables are set by the caller" 0 "no finding" conf "$T/all.json" "$prev" GITLEAKS_CONFIG=/other.toml GITLEAKS_CONFIG_TOML=x
check "config: neither reaches gitleaks" [ "$(grep -c '^config variables: $' "$STUB_DIR/gitleaks.calls")" = 2 ]
mkdir "$T/objects" || exit 1
t "config: a caller with an object folder of its own" 0 "no finding" conf "$T/all.json" "$prev" GIT_OBJECT_DIRECTORY="$T/objects"
check "config: the samples are not written there" [ -z "$(find "$T/objects" -type f)" ]
last=$(git -C "$T/config" rev-parse HEAD) || exit 1
printf '[extend]\nuseDefault = true\n' >"$T/config/base.toml"; save five
printf '[extend]\npath = "base.toml"\n' >"$T/config/.gitleaks.toml"
t "config: a range that changes the extended file says so" 0 "skips: base.toml" conf "$T/all.json" "$last"
for form in 'extend.path = "base.toml"' "extend = { useDefault = false, path = 'base.toml' }" '"extend"."path" = "base.toml"' \
  '[ "extend" ]\n"path" = """base.toml"""'; do
  printf '%b\n' "$form" >"$T/config/.gitleaks.toml"
  t "config: the extended file is known from: $form" 0 "skips: base.toml" conf "$T/all.json" "$last"
done
printf '[[rules]]\npath = "base.toml"\n' >"$T/config/.gitleaks.toml"
t "config: the path of a rule is no extended file" 0 "no finding" conf "$T/all.json" "$last"
absent "config: so it gets no line for the reader" "for the reader"

# ---------------------------------------------------------------- names chosen in the branch
printf '%s\n' '[{"RuleID":"::warning::r","File":"a\n::error::x ##[error]y","StartLine":1,"Commit":"1111111111111111"}]' >"$T/names.json"
t "names: a finding with control characters" 1 "a?::error::x" env STUB_REPORT="$T/names.json" STUB_RC=1 sh "$tools/secret-scan.sh" main HEAD
check "names: no line starts a workflow command" [ "$(printf '%s\n' "$OUT" | grep -c '^ *::')" = 0 ]
absent "names: nor does the older form inside a line" "##["

# ---------------------------------------------------------------- a real gitleaks
version=$(sed -n 's/^version=//p' "$tools/secret-scan.sh")
real=${given:-$(command -v gitleaks)}
[ -z "$real" ] || [ "$("$real" version 2>/dev/null)" = "$version" ] || real=
if [ -z "$real" ] && [ -n "$given" ]; then fail "real: KIT_GITLEAKS is not a gitleaks $version"
elif [ -z "$real" ]; then echo "secret-scan: skipped: the cases with a real gitleaks (no gitleaks $version on PATH)"
else
  # A repository whose last commit adds a made-up token, put together here so that no scan flags this file.
  git init -q "$T/real" || exit 1
  git -C "$T/real" -c user.name=t -c user.email=t commit -q --allow-empty -m one || exit 1
  one=$(git -C "$T/real" rev-parse HEAD) || exit 1
  TOKEN=$(printf '%s_%s' ghp m4Tz8Wc1Yb6Qf3Xj9Rk2Nv7Hd5Ls0Gp4Ea8U)
  printf '%s\n' "$TOKEN" >"$T/real/app.txt"
  git -C "$T/real" add app.txt && git -C "$T/real" -c user.name=t -c user.email=t commit -q -m two || exit 1
  # real <config text> [<name=value> ...]: a scan of the last commit with this .gitleaks.toml in the folder.
  real() {
    printf '%b' "$1" >"$T/real/.gitleaks.toml"; shift
    (cd "$T/real" && env KIT_GITLEAKS="$real" "$@" sh "$tools/secret-scan.sh" "$one" HEAD)
  }
  good='[extend]\nuseDefault = true\n'
  t "real: the default rules find the token" 1 "github-pat  app.txt:1" real "$good"
  absent "real: the token is never printed" "$TOKEN"
  t "real: a narrow allowlist passes the check, and the token is found" 1 "github-pat  app.txt:1" real "${good}[[allowlists]]\npaths = ['''^docs/sample\\\\.txt\$''']\n"
  t "real: a config with only an allowlist" 3 "not found for: github-pat aws-access-token private-key" real "[allowlist]\npaths = ['''^docs/''']\n"
  t "real: useDefault = false" 3 "not found for: github-pat aws-access-token private-key" real '[extend]\nuseDefault = false\n'
  t "real: a rule in disabledRules" 3 "not found for: github-pat" real "${good}disabledRules = [\"github-pat\"]\n"
  t "real: an allowlist for every path" 3 "not found for: github-pat aws-access-token private-key" real "${good}[allowlist]\npaths = ['''.*''']\n"
  t "real: a config that does not parse" 3 "check of .gitleaks.toml failed" real 'broken ['
  printf '[allowlist]\npaths = ["x"]\n' >"$T/other.toml"
  t "real: GITLEAKS_CONFIG does not change the rules" 1 "github-pat" real "$good" GITLEAKS_CONFIG="$T/other.toml"
  t "real: an extended file that is missing, with the reason" 3 "open missing.toml" real '[extend]\npath = "missing.toml"\n'
  t "real: an allowlist for common sample names passes the check" 1 "github-pat  app.txt:1" real "${good}[[allowlists]]\npaths = ['''samples/''', '''private-key''']\n"
  t "real: a rule of its own in the place of a default one" 1 "own-token  app.txt:1" real "${good}disabledRules = [\"github-pat\"]\n[[rules]]\nid = \"own-token\"\nregex = '''gh[pousr]_[0-9A-Za-z]{36}'''\n"
  # gitleaks takes this file before the .toml when it looks by itself, and reads it as TOML.
  printf '[allowlist]\npaths = [".*"]\n' >"$T/real/.gitleaks.json"
  t "real: a .gitleaks.json beside the file is not read" 1 "github-pat  app.txt:1" real "$good"
  rm -f "${T:?}/real/.gitleaks.toml"
  rm -f "${T:?}/real/.gitleaks.json"
  t "real: GITLEAKS_CONFIG_TOML does not either, without a file" 1 "github-pat" sh -c 'cd "$1" && KIT_GITLEAKS=$2 GITLEAKS_CONFIG_TOML="[allowlist]" sh "$3" "$4" HEAD' - "$T/real" "$real" "$tools/secret-scan.sh" "$one"
  # A last commit that marks every file as binary and adds a file whose name holds a newline.
  two=$(git -C "$T/real" rev-parse HEAD) || exit 1
  printf '* -diff\n' >"$T/real/.gitattributes"
  printf '%s\n' "$TOKEN" >"$T/real/$(printf 'b\n::error::c')"
  git -C "$T/real" add -A && git -C "$T/real" -c user.name=t -c user.email=t commit -q -m three || exit 1
  t "real: a file that git treats as binary is read" 1 "github-pat  b?::error::c:1" sh -c 'cd "$1" && KIT_GITLEAKS=$2 sh "$3" "$4" HEAD' - "$T/real" "$real" "$tools/secret-scan.sh" "$two"
fi

echo "secret-scan: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
