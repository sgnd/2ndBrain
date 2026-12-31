#!/bin/sh
# runner-install.test.sh: runner-install.sh against stand-ins for uname, id, date, curl, sudo, getent, useradd, userdel,
# chown and the runner's own config.sh and svc.sh, written below. Nothing leaves the machine and nothing outside a
# temporary folder is touched: the runner user's home is a folder in it.
# Usage: sh starter/tools/tests/runner-install.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/.
# Needs: awk, sed, tar, cksum, and sha256sum or shasum. Ends with "runner-install: N cases as expected, M not". Exit 0
# when every case went as expected.
# shellcheck disable=SC2016  # the stand-ins are written as text; their variables expand when they run
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-runner-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
ok=0; bad=0; OUT=
fail() { bad=$((bad + 1)); echo "FAIL: $1"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; }
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) fail "$1 (the output lacks \"$2\")"; printf '%s\n' "$OUT" | sed 's/^/    /' ;; esac; }
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }
called() { if grep -qF -e "$2" "$S/calls" 2>/dev/null; then ok=$((ok + 1)); else fail "$1 (no call \"$2\")"; sed 's/^/    called: /' "$S/calls" 2>/dev/null; fi; }
not_called() { if grep -qE -e "$2" "$S/calls" 2>/dev/null; then fail "$1 (a call matches \"$2\")"; grep -E -e "$2" "$S/calls" | sed 's/^/    /'; else ok=$((ok + 1)); fi; }

mkdir "$T/tools" || exit 1
sed "s|^unitdir=/etc/systemd/system\$|unitdir=$T/s/systemd/system|" "$tools/runner-install.sh" >"$T/tools/runner-install.sh" || exit 1
grep -q "^unitdir=$T/s/systemd/system\$" "$T/tools/runner-install.sh" || { echo "FAIL: the unit folder line of runner-install.sh was not found"; exit 1; }
tools=$T/tools
TOKEN=AAAtokenForTheTest_123456789xyz
S=$T/s; B=$T/bin; mkdir -p "$S" "$B"
# The stand-ins. Each writes one line to $S/calls. STUB_ARCH, STUB_OS and STUB_UID choose what uname and id say.
stub() { printf '#!/bin/sh\n%s\n' "$2" >"$B/$1"; chmod 755 "$B/$1"; }
stub uname 'case $1 in -s) echo "${STUB_OS:-Linux}" ;; -m) echo "${STUB_ARCH:-x86_64}" ;; esac'
stub id 'if [ "$1" = -nG ]; then echo "${STUB_GROUPS:-ghrunner}"; else echo "${STUB_UID:-0}"; fi'
stub chmod 'echo "chmod $*" >>"$S/calls"'
stub date 'echo 1767225600'   # 2026-01-01T00:00:00Z
stub curl 'echo "curl $*" >>"$S/calls"; o=; for a; do case $p in -o) o=$a ;; esac; p=$a; u=$a; done
case $u in *"releases?per_page="*) f=$S/list.json ;; */releases/tags/v*) f=$S/rel-${u##*/v}.json ;; */download/*) f=$S/tarball ;; *) exit 22 ;; esac
[ -f "$f" ] || exit 22; cat "$f" >"$o"'
stub sudo 'echo "sudo $*" >>"$S/calls"; if [ "$1" = -n ]; then case ${STUB_SUDO:-no} in no) echo "User ghrunner is not allowed to run sudo on box."; exit 1 ;; may) echo "User ghrunner may run the following commands on box:" ;; local) echo "Benutzer ghrunner darf sudo nicht ausführen." ;; err) exit 1 ;; esac; exit 0; fi; [ "$1" = -u ] || exit 0; shift 2; case $1 in --preserve-env=*) shift ;; esac; exec "$@"'
stub getent '[ -f "$S/user" ] && echo "ghrunner:x:999:999::$S/h:$(cat "$S/user")"'
stub useradd 'echo "useradd $*" >>"$S/calls"; echo /usr/sbin/nologin >"$S/user"; mkdir -p "$S/h"'
stub userdel 'echo "userdel $*" >>"$S/calls"'
stub systemctl 'echo "systemctl $*" >>"$S/calls"; [ ! -e "$S/systemctl-fails" ]'
# fuser: busy for as many reads as $S/busy says (then free); pgrep finds nothing; ps names the holder.
stub fuser 'echo "fuser $*" >>"$S/calls"; n=$(cat "$S/busy" 2>/dev/null || echo 0); [ "$n" -gt 0 ] || exit 1; echo $((n - 1)) >"$S/busy"; echo " 8796"'
stub pgrep 'echo "pgrep $*" >>"$S/calls"; n=$(cat "$S/pg" 2>/dev/null || echo 0); [ "$n" -gt 0 ] || exit 1; echo $((n - 1)) >"$S/pg"; echo 4242'
stub ps 'echo unattended-upgr'
stub sleep 'echo "sleep $*" >>"$S/calls"'
stub kill 'echo "kill $*" >>"$S/calls"'
stub rm 'case $* in *lock*) echo "rm $*" >>"$S/calls"; exit 0 ;; esac; case $* in *systemd*) echo "rm $*" >>"$S/calls"; exit 0 ;; esac; exec /bin/rm "$@"'
stub chown 'echo "chown $*" >>"$S/calls"'
stub sha256sum 'if command -v shasum >/dev/null; then shasum -a 256 "$@"; else PATH=/usr/bin:/bin exec sha256sum "$@"; fi'
# The runner release: config.sh writes its arguments, and a checksum of the token it got (never the token).
mkdir -p "$T/pkg"
# config.sh: config-fails fails it; config-404 fails it as GitHub's 404 does; pool-other registers into another group.
# On a registration it writes .runner with the group it got (Default without --runnergroup), as the real one does.
cat >"$T/pkg/config.sh" <<'EOF'
#!/bin/sh
echo "config.sh $*" >>"$S/calls"
[ ! -e "$S/config-fails" ] || exit 1
printf %s "${ACTIONS_RUNNER_INPUT_TOKEN:-}" | cksum >"$S/token-sum"
if [ -e "$S/config-404" ]; then
  echo "Http response code: NotFound from 'POST https://api.github.com/actions/runner-registration' (sent: $ACTIONS_RUNNER_INPUT_TOKEN)"; exit 1
fi
first=${1:-}
g=Default; while [ $# -gt 0 ]; do [ "$1" != --runnergroup ] || g=$2; shift; done
[ ! -e "$S/pool-other" ] || g=Other
[ ! -e "$S/pool-case" ] || g=$(printf '%s' "$g" | tr '[:lower:]' '[:upper:]')
[ ! -e "$S/pool-empty" ] || g=
if [ "$first" != remove ]; then
  if [ -e "$S/pool-spaced" ]; then printf '{\n  "agentName" : "x",\n  "poolName" : "%s"\n}\n' "$g" >.runner
  else printf '{"agentName": "x", "poolName": "%s"}\n' "$g" >.runner; fi; : >.credentials; : >.credentials_rsaparams
fi
echo "Runner successfully added"
EOF
printf '#!/bin/sh\necho "svc.sh $* token=${ACTIONS_RUNNER_INPUT_TOKEN:+set}" >>"$S/calls"\n[ ! -e "$S/svc-fails" ]\n' >"$T/pkg/svc.sh"
mkdir -p "$T/pkg/bin"; printf '#!/bin/sh\necho "installdependencies.sh" >>"$S/calls"\necho "dependencies installed"\n[ ! -e "$S/deps-fail" ]\n' >"$T/pkg/bin/installdependencies.sh"
chmod 755 "$T/pkg/config.sh" "$T/pkg/svc.sh" "$T/pkg/bin/installdependencies.sh"
(cd "$T/pkg" && tar -czf "$S/tarball" config.sh svc.sh bin) || exit 1
SUM=$("$B/sha256sum" "$S/tarball" | cut -d' ' -f1)
want_sum=$(printf %s "$TOKEN" | cksum)
# release <version> <sha line or ->: the notes of one release.
release() { printf '{"tag_name": "v%s", "body": "notes\\r\\n<!-- BEGIN SHA linux-x64 -->%s<!-- END SHA linux-x64 -->\\r\\n<!-- BEGIN SHA linux-arm64 -->%s<!-- END SHA linux-arm64 -->"}\n' "$1" "$2" "$2" >"$S/rel-$1.json"; }
# The list: 2.2.5 is exactly 14 days old and the newest that may be taken; the others are too new, a prerelease or a draft.
cat >"$S/list.json" <<'EOF'
[{"tag_name": "v2.2.6", "draft": false, "prerelease": false, "published_at": "2025-12-18T00:00:01Z", "body": "x \"tag_name\": \"v9.9.9\""},
{"tag_name":"v2.4.0","draft":false,"prerelease":true,"published_at":"2025-12-02T00:00:00Z"},
{"tag_name": "v2.3.0", "draft": true, "prerelease": false, "published_at": null},
{"tag_name": "v2.3.1", "draft": true, "prerelease": false, "published_at": "2025-12-10T00:00:00Z"},
{"tag_name": "v2.2.5", "draft": false, "prerelease": false, "published_at": "2025-12-18T00:00:00Z"},
{"tag_name": "v2.1.0", "draft": false, "prerelease": false, "published_at": "2025-11-02T00:00:00Z"}]
EOF
release 2.2.5 "$SUM"; release 2.1.0 "$SUM"
release 2.0.0 "$(printf '%064d' 0)"
printf '{"tag_name": "v1.9.0", "body": "<!-- BEGIN SHA linux-arm64 -->%s<!-- END SHA linux-arm64 -->"}\n' "$SUM" >"$S/rel-1.9.0.json"

reset() { rm -rf "${S:?}/h" "${S:?}/systemd"; rm -f "${S:?}/calls" "${S:?}/user" "${S:?}/token-sum" "${S:?}/svc-fails" "${S:?}/systemctl-fails" "${S:?}/deps-fail" "${S:?}/config-fails" "${S:?}/busy" "${S:?}/pg" "${S:?}/config-404" "${S:?}/pool-other" "${S:?}/pool-case" "${S:?}/pool-empty" "${S:?}/pool-spaced"; : >"$S/calls"; }
# go <stdin text> <args ...>: runs the script with the stand-ins first on PATH; sets OUT and RC.
go() { input=$1; shift; reset
  OUT=$(printf '%s' "$input" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" "$@" 2>&1); RC=$?; }
rc() { if [ "$RC" = "$2" ]; then ok=$((ok + 1)); else fail "$1 (exit $RC, wanted $2)"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi; }
ans() { printf 'https://github.com/acme/app\nbox-1\ndevice-test\n%s\n' "$TOKEN"; }

# Usage.
go "" --bogus; rc "an unknown argument is a usage error" 2
go "" --version 2.x; rc "--version takes X.Y.Z only" 1

# The machine: Linux on x64 or arm64.
STUB_ARCH=armv7l; export STUB_ARCH; go "$(ans)" --dry-run; rc "armv7l is refused" 1; present "armv7l names the reason" "not supported"
STUB_ARCH=aarch64; go "$(ans)" --version 1.9.0 --dry-run; rc "aarch64 is taken as arm64" 0; present "arm64 tarball" "linux-arm64-1.9.0"
unset STUB_ARCH
STUB_OS=Darwin; export STUB_OS; go "$(ans)" --dry-run; rc "another system is refused" 1; present "Linux only" "Linux only"; unset STUB_OS

# The address.
for u in http://github.com/acme https://github.com/ https://github.com/acme/ https://github.com/acme/app/x \
  https://gitlab.com/acme https://github.com/-acme 'https://github.com/acme/..' 'https://github.com/ac me' \
  https://github.com.evil.example/acme 'https://github.com@evil.example/acme' 'https://github.com/acme/app;id'; do
  go "$(printf '%s\nbox\nlbl\n' "$u")" --dry-run; rc "address refused: $u" 1; present "address refused: $u names it" "not an organization or repository address"
done
for u in https://github.com/acme https://github.com/acme/app.web https://github.com/a-b/c_d; do
  go "$(printf '%s\nbox\nlbl\nlab\n' "$u")" --dry-run; rc "address taken: $u" 0
done
go "$(printf 'https://github.com/acme\nbad name\nlbl\n')" --dry-run; rc "a runner name with a space is refused" 1
go "$(printf 'https://github.com/acme\nbox\nci,,cd\n')" --dry-run; rc "an empty label is refused" 1

# The 14-day pick: the newest release that is no draft, no prerelease and at least 14 days old.
go "$(ans)" --dry-run; rc "dry run with the pick" 0
present "the pick is 2.2.5, exactly 14 days old" "runner 2.2.5 for linux-x64"
called "the pick reads the list of releases" "releases?per_page=30"
go "$(ans)" --version 2.1.0 --dry-run; rc "--version is used as given" 0; present "--version 2.1.0" "runner 2.1.0"
not_called "--version reads no list" "per_page"
cp "$S/list.json" "${T:?}/list.keep"
printf '[{"tag_name": "v3.0.0", "draft": false, "prerelease": false, "published_at": "2025-12-30T00:00:00Z"}]\n' >"$S/list.json"
go "$(ans)" --dry-run; rc "no release old enough stops it" 1; present "no release old enough names it" "14 days old"
printf '%s\n' '[{"tag_name": "v2.9.0", "draft": true, "prerelease": false, "published_at": "2025-12-15T00:00:00Z"},' \
  '{"tag_name": "v2.8.0", "draft": false, "prerelease": true, "published_at": "2025-12-14T00:00:00Z"},' \
  '{"tag_name": "v2.1.0", "draft": false, "prerelease": false, "published_at": "2025-11-02T00:00:00Z"}]' >"$S/list.json"
go "$(ans)" --dry-run; rc "an older draft and prerelease are passed over" 0; present "the pick skips a draft and a prerelease" "runner 2.1.0 for"
cp "$T/list.keep" "${S:?}/list.json"

# --dry-run changes nothing: no download of the runner, no sudo, no user, no folder, no config.sh, no service.
STUB_UID=1000; export STUB_UID; go "$(ans)" --dry-run; unset STUB_UID
rc "a dry run as a plain user works" 0; present "a dry run says what it would do" "would run: useradd"
not_called "a dry run downloads no runner" "download"
not_called "a dry run calls no sudo, useradd, chown, config.sh or svc.sh" "^(sudo|useradd|userdel|chown|config.sh|svc.sh)"
if [ ! -e "$S/h" ] && [ ! -e "$S/user" ]; then ok=$((ok + 1)); else fail "a dry run made a user or a folder"; fi
absent "a dry run never asks for the token" "Registration token"

# The checksum: a mismatch or a missing value stops before anything is installed.
go "$(ans)" --version 2.0.0; rc "a checksum mismatch stops it" 1; present "mismatch named" "SHA-256 mismatch"
not_called "a mismatch makes no user and runs no config.sh" "^(useradd|config.sh|svc.sh)"
go "$(ans)" --version 1.9.0; rc "no checksum for this machine stops it" 1; present "missing checksum named" "no SHA-256 for linux-x64"
not_called "a missing checksum downloads nothing" "download"
go "$(ans)" --version 1.8.0; rc "a release that cannot be read stops it" 1

# A plain user is sent through sudo once, with the reason.
STUB_UID=1000; export STUB_UID; go "$(ans)" --version 2.1.0; unset STUB_UID
present "sudo is explained" "root is needed"; called "the script runs itself again with sudo" "sudo sh "

# The install, and the token: never in any output, never an argument, never in a file.
go "$(ans)"; rc "the install" 0
absent "the token is not in the output" "$TOKEN"
not_called "the token is no argument of any call" "$TOKEN"
called "config.sh gets the asked values" "config.sh --unattended --url https://github.com/acme/app --name box-1 --labels device-test --work _work"
if [ "$(cat "$S/token-sum" 2>/dev/null)" = "$want_sum" ]; then ok=$((ok + 1)); else fail "config.sh got the token through ACTIONS_RUNNER_INPUT_TOKEN"; fi
if grep -rqF -e "$TOKEN" "$T"; then fail "a file holds the token"; else ok=$((ok + 1)); fi
called "the user has no login shell" "useradd --system --create-home --home-dir"; called "nologin" "--shell /usr/sbin/nologin ghrunner"
called "the service runs as the user" "svc.sh install ghrunner"; called "the service starts" "svc.sh start"
present "the remove command is printed" "sudo sh runner-install.sh remove"
called "the dependencies are installed as root" "installdependencies.sh"
first() { grep -nE "^$1" "$S/calls" | head -n 1 | cut -d: -f1; }
if [ "$(first installdependencies)" -lt "$(first useradd)" ]; then ok=$((ok + 1)); else fail "the dependencies come before the user"; fi
called "the home is closed to others" "chmod 700 $S/h"
not_called "svc.sh never gets the token" "^svc.sh .*token=set"
if [ -x "$S/h/actions-runner/config.sh" ] && [ -x "$S/h/actions-runner/bin/installdependencies.sh" ]; then ok=$((ok + 1)); else fail "the runner files are in the user's folder"; fi
reset; : >"$S/deps-fail"; OUT=$(printf '%s' "$(ans)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "a failed dependency install stops it" 1; present "dependency failure named" "installdependencies.sh failed"
absent "a failed dependency install never asks for the token" "Registration token"
not_called "a failed dependency install makes no user" "^(useradd|config.sh)"
reset; echo /usr/sbin/nologin >"$S/user"
for m in may local err; do
  reset; echo /usr/sbin/nologin >"$S/user"
  OUT=$(printf '%s' "$(ans)" | STUB_SUDO=$m PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
  rc "sudo answer '$m' refuses an existing user" 1; present "sudo answer '$m' is named" "could not confirm that user 'ghrunner' has no sudo rights"
done
called "sudo is asked in the C locale without a prompt" "sudo -n -l -U ghrunner"
reset; echo /usr/sbin/nologin >"$S/user"
OUT=$(printf '%s' "$(ans)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "sudo's not-allowed text lets an existing user through" 0
for g in sudo wheel docker disk shadow kvm; do
  reset; echo /usr/sbin/nologin >"$S/user"
  OUT=$(printf '%s' "$(ans)" | STUB_GROUPS="ghrunner $g" PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
  rc "an existing user in group $g is refused" 1; present "group $g named" "in the group '$g'"
done
go "$(ans)"; printf '[Unit]\n' >"$S/h/actions-runner/.runner"
OUT=$(printf '%s' "$(ans)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "a second install over a set-up runner is refused" 1; present "second install named" "already set up"
reset; echo /bin/bash >"$S/user"; OUT=$(printf '%s' "$(ans)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" --version 2.1.0 2>&1); RC=$?
rc "an existing user with a login shell is refused" 1; present "a login user is named" "has a login shell"
go "$(printf 'https://github.com/acme/app\nbox\nlbl\nshort\n')"; rc "a value that is no token is refused" 1; absent "the refused value is not echoed" "short"
not_called "a refused token runs no config.sh" "^config.sh"

# Remove: the service goes, the runner is deregistered with a hidden token, the user only after a yes.
setup() { reset; echo /usr/sbin/nologin >"$S/user"; mkdir -p "$S/h/actions-runner"; cp "$T/pkg/config.sh" "$T/pkg/svc.sh" "${S:?}/h/actions-runner/"; echo actions.runner.acme-app.box-1.service >"$S/h/actions-runner/.service"
  unit "$S/h/actions-runner"; }
# unit <runner folder> [<user> [<name>]]: the unit file svc.sh would have written for a runner in that folder.
unit() { mkdir -p "$S/systemd/system"; printf '[Service]\nExecStart=%s/runsvc.sh\nUser=%s\nWorkingDirectory=%s\n' "$1" "${2:-ghrunner}" "$1" >"$S/systemd/system/actions.runner.${3:-acme-app.box-1}.service"; }
setup; OUT=$(printf '%s\nyes\n' "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?
rc "remove with yes" 0; absent "remove never shows the token" "$TOKEN"; not_called "the removal token is no argument" "$TOKEN"
called "the service stops" "systemctl stop actions.runner.acme-app.box-1.service"; called "the service is disabled" "systemctl disable actions.runner.acme-app.box-1.service"
called "the unit file goes" "$(printf 'rm -f %s' "$S/systemd/system/actions.runner.acme-app.box-1.service")"; called "systemd reloads" "systemctl daemon-reload"
not_called "remove runs no svc.sh" "^svc.sh"; called "the runner is deregistered" "config.sh remove"
if [ "$(cat "$S/token-sum" 2>/dev/null)" = "$want_sum" ]; then ok=$((ok + 1)); else fail "config.sh remove got the token through its input variable"; fi
called "the user goes after a yes" "userdel -r ghrunner"
setup; OUT=$(printf '%s\nno\n' "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?
rc "remove with no" 0; not_called "the user stays without a yes" "^userdel"; present "what stays is said" "kept: user"
setup; printf '#!/bin/sh\necho "svc.sh $*" >>"$S/calls"\n' >"$S/h/actions-runner/svc.sh"; printf 'x; touch /tmp/owned\n' >"$S/h/actions-runner/.service"
OUT=$(printf '%s\nno\n' "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?
rc "a .service with no unit name: the runner's unit is found" 0; present "the search is said" "names no service"
called "a bad .service: the found unit stops" "systemctl stop actions.runner.acme-app.box-1.service"
not_called "a bad .service runs no svc.sh and nothing it names" "^svc.sh|owned"
rmservice() { rm -f "${S:?}/h/actions-runner/.service"; }
removing() { OUT=$(printf '%s\nno\n' "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?; }
setup; rmservice; removing
rc "a deleted .service: the runner's unit is found" 0; called "the found unit is stopped" "systemctl stop actions.runner.acme-app.box-1.service"
called "the found unit file goes" "$(printf 'rm -f %s' "$S/systemd/system/actions.runner.acme-app.box-1.service")"
setup; rmservice; rm -rf "${S:?}/systemd"; removing
rc "remove with no service at all" 0; present "none found is said" "no service of this runner was found"; called "no service: still deregisters" "config.sh remove"
not_called "no service: no systemctl" "^systemctl"
setup; rmservice; unit /srv/other/actions-runner ghrunner acme-app.box-1; unit /srv/x/actions-runner ghrunner other.box; removing
rc "only another runner's unit: none found" 0; present "another runner's unit is not taken" "no service of this runner was found"
not_called "another runner's unit is not touched" "^(systemctl|rm )"
setup; rmservice; unit "$S/h/actions-runner" ghrunner acme-app.box-2; removing
rc "two units of this runner are refused" 1; present "the count is said" "2 services belong"
present "both are listed" "actions.runner.acme-app.box-2.service"; not_called "with two, nothing is stopped" "^(systemctl|rm )"
for other in "/srv/other/actions-runner" "$S/h/actions-runner-two" "$S/h/actions-runner:root"; do
  setup; case $other in *:root) unit "${other%:root}" root ;; *) unit "$other" ;; esac
  OUT=$(printf '%s\nno\n' "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?
  rc "a unit of another runner is refused ($other)" 1; present "another unit is named ($other)" "Remove that service by hand"
  not_called "another unit is not touched ($other)" "^(systemctl|rm )"
done
setup; rm -f "${S:?}/systemd/system/actions.runner.acme-app.box-1.service"
OUT=$(printf '%s\nno\n' "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?
rc "a missing unit file is refused" 1; not_called "a missing unit file runs no systemctl" "^systemctl"
setup; : >"$S/systemctl-fails"; OUT=$(printf '%s\nno\n' "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?
rc "remove after a partial install" 0; present "a service that does not stop is said" "did not stop"
called "remove goes on to deregister" "config.sh remove"
setup; : >"$S/config-fails"; for f in .runner .credentials .credentials_rsaparams; do : >"$S/h/actions-runner/$f"; done
OUT=$(printf '%s\nyes\n' "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?
rc "a failed deregistration ends with a refusal" 1; present "GitHub is named" "delete the runner in GitHub"
absent "no removal is claimed" "runner-install: removed"
if [ ! -e "$S/h/actions-runner/.runner" ] && [ ! -e "$S/h/actions-runner/.credentials" ] && [ ! -e "$S/h/actions-runner/.credentials_rsaparams" ]; then ok=$((ok + 1)); else fail "a failed deregistration deletes the local credentials"; fi
called "the user question is still asked" "userdel -r ghrunner"
reset; OUT=$(printf '' | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" remove 2>&1); RC=$?
rc "remove with no runner stops" 1

# The package manager: wait while it is busy, stop at the limit, never touch the lock or the process.
for v in 1x 08 010 1000 -1; do go "" --apt-wait "$v"; rc "--apt-wait refuses $v" 1; present "--apt-wait $v is named" "takes whole minutes"; done
go "$(ans)" --apt-wait 0 --dry-run; rc "--apt-wait 0 is taken" 0
# A machine without fuser: the same stand-ins and every command of the system on PATH, but no fuser.
N=$T/nofuser; mkdir "$N" || exit 1
for f in /usr/bin/* /bin/* "$B"/*; do n=${f##*/}; [ "$n" = fuser ] || ln -sf "$f" "$N/$n"; done
reset; echo 2 >"$S/pg"; OUT=$(printf '%s' "$(ans)" | PATH="$N" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "no fuser: a busy package manager found by name, then free" 0
present "no fuser: the wait is shown" "the system is installing updates (process 4242 (unattended-upgr)); waiting, 10 s of 15 min"
called "no fuser: the process names are read" "pgrep -x apt|apt-get|dpkg|unattended-upgr"
not_called "no fuser: fuser is not called" "^fuser"
if [ "$(grep -c '^sleep 10$' "$S/calls")" = 2 ]; then ok=$((ok + 1)); else fail "no fuser: two waits of 10 s"; fi
reset; echo 3 >"$S/busy"; OUT=$(printf '%s' "$(ans)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "a busy package manager that frees up: the install goes on" 0
present "the wait is shown" "the system is installing updates (process 8796 (unattended-upgr)); waiting, 20 s of 15 min"
if [ "$(grep -c '^sleep 10$' "$S/calls")" = 3 ]; then ok=$((ok + 1)); else fail "three waits of 10 s"; fi
called "the locks are read" "fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock /var/lib/apt/lists/lock"
reset; echo 999 >"$S/busy"; OUT=$(printf '%s' "$(ans)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" --apt-wait 1 2>&1); RC=$?
rc "a package manager busy past the limit stops it" 1
present "the limit is said plainly" "the system is still installing updates (process 8796 (unattended-upgr)) after 1 min; wait until it ends and run this again; do not remove the lock file"
if [ "$(grep -c '^sleep 10$' "$S/calls")" = 6 ]; then ok=$((ok + 1)); else fail "six waits of 10 s in one minute"; fi
not_called "no lock is removed and no process stopped" "^(rm|kill) "
not_called "a busy package manager runs no dependency install and makes no user" "^(installdependencies|useradd)"
absent "a busy package manager never asks for the token" "Registration token"
# The token comes after the dependencies and the user.
go "$(ans)"; rc "the install, for the order" 0
pos() { printf '%s\n' "$OUT" | awk -v s="$1" '{ i = index($0, s); if (i) { print NR * 100000 + i; exit } }'; }
if [ "$(pos 'dependencies installed')" -lt "$(pos 'Registration token')" ]; then ok=$((ok + 1)); else fail "the token is asked after the dependencies"; fi
if [ "$(first useradd)" -lt "$(first config.sh)" ]; then ok=$((ok + 1)); else fail "the user is made before the registration"; fi

# The runner group, for an organization address.
org() { printf 'https://github.com/acme\nbox-1\ndevice-test\n%s\n%s\n' "$1" "$TOKEN"; }
go "$(org 'home lab')"; rc "an organization runner with a group" 0
present "the group is asked" "Runner group"
called "the group is passed" "--runnergroup home lab --work _work"
present "the group is read back" "GitHub put the runner in the group 'home lab'"
go "$(org 'home lab')" --dry-run; rc "a dry run asks the group" 0; present "a dry run: group" "Runner group"
absent "a dry run never asks for the token" "Registration token"; present "a dry run shows the group" "--runnergroup home lab"
for g in '' ' lab' 'lab ' 'a/b' 'x;id'; do
  go "$(printf 'https://github.com/acme\nbox\nlbl\n%s\nend\n' "$g")" --dry-run; rc "group refused: '$g'" 1; present "group refused: '$g' named" "not a runner group name"
done
for g in Default default DEFAULT; do
  go "$(printf 'https://github.com/acme\nbox\nlbl\n%s\nyes\n' "$g")" --dry-run; rc "$g is refused without the phrase" 1
  present "$g: why" "may serve every repository of the organization, public ones too"; present "$g: stopped" "was not confirmed"
done
go "$(printf 'https://github.com/acme\nbox-1\nlbl\nDefault\nI understand Default may serve every repository\n%s\n' "$TOKEN")"
rc "Default with the phrase" 0; called "Default is passed" "--runnergroup Default"
go "$(ans)"; rc "a repository runner" 0; present "a repository address skips the group" "runner groups apply to organizations only"
absent "a repository runner is asked no group" "Runner group"; not_called "a repository runner passes no group" "--runnergroup"
go "$(org 'home lab')"; present "the group is to be checked in GitHub" "check in GitHub that group 'home lab' lists only the repositories this device should serve"
creds_gone() { if [ ! -e "$S/h/actions-runner/.runner" ] && [ ! -e "$S/h/actions-runner/.credentials" ] && [ ! -e "$S/h/actions-runner/.credentials_rsaparams" ]; then ok=$((ok + 1)); else fail "$1: the credentials are deleted"; fi; }
# A wrong group, removal token given: deregistered, credentials gone, no service.
reset; : >"$S/pool-other"; OUT=$(printf '%s\n%s\n' "$(org lab)" "$TOKEN" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "another group read back stops it" 1; present "the other group is named" "registered in the group 'Other', not 'lab'"
not_called "another group: no service" "^svc.sh"; called "another group: deregistered with the token" "config.sh remove"
creds_gone "another group"; absent "another group: deregistered, so GitHub is not named" "still listed in GitHub"; absent "another group: no token shown" "$TOKEN"
# A wrong group, Enter at the removal token: no deregistration, credentials gone, GitHub named.
reset; : >"$S/pool-other"; OUT=$(printf '%s\n\n' "$(org lab)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "another group, skipped" 1; not_called "skipped: no deregistration" "config.sh remove"; creds_gone "skipped"
present "skipped: GitHub is named" "still listed in GitHub: delete it there"; not_called "skipped: no service" "^svc.sh"
# An invalid removal token counts as skipped; credentials still go.
reset; : >"$S/pool-other"; OUT=$(printf '%s\nshort\n' "$(org lab)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "an invalid removal token" 1; present "invalid: skipped" "that is not a token; skipped"; absent "invalid: not echoed" "short"
not_called "invalid: no deregistration" "config.sh remove"; creds_gone "invalid token"; present "invalid: GitHub named" "still listed in GitHub"
# End of input at that prompt (as when it is cut off): credentials still go.
reset; : >"$S/pool-other"; OUT=$(printf '%s' "$(org lab)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "end of input at the removal prompt" 1; creds_gone "end of input"; not_called "end of input: no service" "^svc.sh"
# A signal at that prompt (TERM; a background job ignores INT): the exit path still deletes them. The script waits on
# a pipe that stays open, and gets the signal once it asks for the removal token.
reset; : >"$S/pool-other"; mkfifo "$T/in" || exit 1
PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" <"$T/in" >"$T/out" 2>&1 &
pid=$!
exec 3>"$T/in"; printf '%s\n' "$(org lab)" >&3
n=0; until grep -q "To deregister it now" "$T/out" 2>/dev/null || [ "$n" -ge 100 ]; do sleep 0.1; n=$((n + 1)); done
kill -TERM "$pid"; wait "$pid"; RC=$?; exec 3>&-; rm -f "${T:?}/in"
rc "a signal at the removal prompt (the trap exits 130)" 130; creds_gone "a signal at the removal prompt"
# No group in the settings: the same as a wrong one.
reset; : >"$S/pool-empty"; OUT=$(printf '%s\n\n' "$(org lab)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "an empty group read back stops it" 1; present "empty group said" "do not name its group"; not_called "empty group: no service" "^svc.sh"; creds_gone "empty group"
# JSON spacing around the colon is read.
reset; : >"$S/pool-spaced"; OUT=$(printf '%s' "$(org lab)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "poolName with spaces around the colon" 0; present "spaced: the group is read" "GitHub put the runner in the group 'lab'"
# Another letter case is the same group, printed as GitHub spells it.
reset; : >"$S/pool-case"; OUT=$(printf '%s' "$(org lab)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "the group in another letter case" 0; present "GitHub's spelling is printed" "GitHub put the runner in the group 'LAB'"; called "case: the service" "svc.sh start"
# A failed registration.
reset; : >"$S/config-404"; OUT=$(printf '%s' "$(org lab)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "a 404 from GitHub stops it" 1
present "config.sh's own output is shown" "runner-registration"
present "the 404 is said plainly" "the token does not belong to this address, or it is older than one hour"
present "what is left is said" "left on this machine: the user 'ghrunner' and the runner files"; present "again is safe" "Running this script again is safe"
absent "the 404 output holds no token" "$TOKEN"; present "a token in config.sh output is cut out" "(sent: [token])"; not_called "a 404: no service" "^svc.sh"
reset; : >"$S/config-fails"; OUT=$(printf '%s' "$(org lab)" | PATH="$B:$PATH" S="$S" sh "$tools/runner-install.sh" 2>&1); RC=$?
rc "another failed registration stops it" 1; absent "another failure is not called a 404" "older than one hour"; present "another failure: what is left" "left on this machine"

echo "runner-install: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
