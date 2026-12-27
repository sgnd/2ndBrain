#!/bin/sh
# runner-install.sh: puts one self-hosted GitHub Actions runner on this Linux machine (x64 or arm64), run by its own
# system user with no sudo rights and no login shell, as a systemd service. The guide: docs/runner-install.md.
# Usage: sh runner-install.sh [install|remove] [--version X.Y.Z] [--apt-wait <minutes>] [--dry-run]
#   install (default): asks the organization or repository address, the runner name, the labels and the registration
#     token (hidden). Downloads the runner release (--version, or the newest release published at least 14 days ago),
#     checks its SHA-256 against the value in that release's notes, makes the user, registers, starts the service.
#   remove: stops and removes the service, deregisters the runner (asks a removal token, hidden), and removes the user
#     and its folder only after a yes.
#   --apt-wait: how long to wait while the system's package manager is busy (updates installing), default 15 minutes.
#     It never removes a lock and never stops a process.
#   The registration token is asked last, right before the registration, so a slow or failed step before it never
#   uses up the token (it works for one hour).
#   --dry-run: asks the questions (not the token), picks the release, prints each step it would take, and changes nothing.
# A token is read from the keyboard only, never from an argument, a variable or a file, and is never printed. It reaches
# config.sh through its input variable ACTIONS_RUNNER_INPUT_TOKEN, so it never shows in a process list.
# Needs: Linux with systemd, curl, tar, sha256sum, useradd, sudo (it asks once for root). Exit: 0 done, 1 refused or
# failed, 2 usage error.
set -eu
user=ghrunner
gh=https://github.com
api=https://api.github.com
src=actions/runner
min_age_days=14
unitdir=/etc/systemd/system

die() { echo "runner-install: $*" >&2; exit 1; }
usage() { echo "usage: sh runner-install.sh [install|remove] [--version X.Y.Z] [--apt-wait <minutes>] [--dry-run]" >&2; exit 2; }
cmd=install; version=; dry=; apt_wait=15
while [ $# -gt 0 ]; do
  case $1 in
    install|remove) cmd=$1; shift ;;
    --version) [ $# -ge 2 ] || usage; version=$2; shift 2 ;;
    --apt-wait) [ $# -ge 2 ] || usage; apt_wait=$2; shift 2 ;;
    --dry-run) dry=1; shift ;;
    *) usage ;;
  esac
done
printf '%s\n' "$apt_wait" | grep -qE '^(0|[1-9][0-9]{0,2})$' || die "--apt-wait takes whole minutes, such as 15"
[ -z "$version" ] || printf '%s\n' "$version" | grep -qE '^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,6}$' || die "--version takes X.Y.Z, such as 2.330.0"

# This machine: Linux on x64 or arm64 only.
[ "$(uname -s)" = Linux ] || die "this script is for Linux only"
case $(uname -m) in x86_64|amd64) arch=x64 ;; aarch64|arm64) arch=arm64 ;; *) die "machine type $(uname -m) is not supported (x64 or arm64 only)" ;; esac

# Root is needed to make the user and the service. Ask once, through sudo, and say why. A dry run needs no root.
if [ -z "$dry" ] && [ "$(id -u)" != 0 ]; then
  echo "runner-install: root is needed to make the user '$user' and the systemd service. sudo asks for your password once."
  exec sudo sh "$0" "$cmd" ${version:+--version "$version"} --apt-wait "$apt_wait"
fi

T=; wipe=
# On any exit: echo back on, the temporary folder gone, and, when wipe names a runner folder, its credentials gone.
trap 'stty echo 2>/dev/null || true; [ -z "$T" ] || rm -rf "${T:?}"
  [ -z "$wipe" ] || rm -f "${wipe:?}/.runner" "${wipe:?}/.credentials" "${wipe:?}/.credentials_rsaparams"' EXIT
trap 'exit 130' INT TERM HUP
run() { if [ -n "$dry" ]; then echo "would run: $*"; else "$@"; fi; }
# as_user <command ...>: runs the command as the runner user. Only this call gets the token, in its environment.
as_user() {
  if [ -n "$dry" ]; then echo "would run: sudo -u $user $*"; return 0; fi
  ACTIONS_RUNNER_INPUT_TOKEN=$tok sudo -u "$user" --preserve-env=ACTIONS_RUNNER_INPUT_TOKEN "$@"
}
ask() { printf '%s: ' "$1" >&2; IFS= read -r REPLY || [ -n "$REPLY" ] || die "no answer to: $1"; }
# ask_secret <prompt> [optional]: reads a line with echo off into tok (with "optional", an empty answer is allowed), which is not exported; the trap above sets echo back on any exit.
tok=
ask_secret() {
  printf '%s (hidden): ' "$1" >&2
  if [ -t 0 ]; then stty -echo; fi
  IFS= read -r tok || true
  if [ -t 0 ]; then stty echo; fi
  echo >&2
  [ -n "$tok" ] || [ "${2:-}" != optional ] || return 0
  printf '%s\n' "$tok" | grep -qE '^[A-Za-z0-9_-]{20,200}$' && return 0
  [ "${2:-}" = optional ] || die "that is not a token (letters, digits, - and _ only)"
  tok=; echo "runner-install: that is not a token; skipped"
}
home_of() { getent passwd "$user" | cut -d: -f6; }
# in_dir <command ...>: runs the command in the runner folder (a dry run only prints it).
in_dir() { if [ -n "$dry" ]; then "$@"; else (cd "$dir" && "$@"); fi; }

if [ "$cmd" = remove ]; then
  home=$(home_of) || true
  [ -n "$home" ] && [ -d "$home/actions-runner" ] || die "no runner of user '$user' on this machine"
  dir=$home/actions-runner
  [ -n "$dry" ] || ask_secret "Removal token (GitHub, Settings, Actions, Runners, the runner, Remove)"
  # Nothing in this folder runs as root here: a job could have changed any file in it. The unit name in .service is
  # read as data and must have the form svc.sh writes; systemctl does the rest. A unit counts as this runner's only
  # when it runs as this user from this folder; another runner's unit is left alone.
  ours() { [ -f "$1" ] && grep -qx "User=$user" "$1" &&
    awk -v d="$dir" '$0 == "WorkingDirectory=" d || index($0, "ExecStart=" d "/") == 1 { f = 1 } END { exit !f }' "$1"; }
  unit=
  [ ! -f "$dir/.service" ] || unit=$(head -n 1 "$dir/.service" | tr -d '\r')
  if printf '%s\n' "$unit" | grep -qE '^actions\.runner\.[A-Za-z0-9._-]+\.service$'; then
    ours "$unitdir/$unit" || die "$unitdir/$unit is missing or is not the service of the runner in $dir: stopped. Remove that service by hand."
  else
    # .service is gone or holds no unit name (a job can delete or change it): look for this runner's unit instead.
    echo "runner-install: note: $dir/.service names no service; looking in $unitdir"
    unit=; found=0
    for f in "$unitdir"/actions.runner.*.service; do
      ours "$f" || continue
      found=$((found + 1)); unit=${f##*/}; echo "  found: $f"
    done
    [ "$found" -le 1 ] || die "$found services belong to the runner in $dir (listed above): stopped. Remove them by hand."
  fi
  if [ -n "$unit" ]; then
    unitfile=$unitdir/$unit
    run systemctl stop "$unit" || echo "runner-install: note: the service did not stop (it may not be running); going on"
    run systemctl disable "$unit" || echo "runner-install: note: the service was not disabled; going on"
    run rm -f "$unitfile"
    run systemctl daemon-reload || echo "runner-install: note: systemctl daemon-reload failed; going on"
  else
    echo "runner-install: note: no service of this runner was found (a half-finished install); going on"
  fi
  registered=1
  if ! in_dir as_user ./config.sh remove; then
    registered=
    for f in .runner .credentials .credentials_rsaparams; do run rm -f "${dir:?}/$f"; done
    echo "runner-install: GitHub did not confirm the removal. The runner's settings and credentials on this machine are deleted;"
    echo "  delete the runner in GitHub too: Settings, Actions, Runners, the runner, Remove."
  fi
  tok=
  ask "Remove the user '$user' and its folder $home too? Type yes"
  if [ "$REPLY" = yes ]; then run userdel -r "$user"; else echo "kept: user '$user' and $home"; fi
  [ -n "$registered" ] || die "the runner is still listed in GitHub: delete it there"
  echo "runner-install: removed"
  exit 0
fi

# The questions, each checked before it is used.
ask "Organization or repository address (https://github.com/<org> or https://github.com/<org>/<repo>)"
url=$REPLY
case $url in */.|*/..) die "not an organization or repository address: $url" ;; esac
printf '%s\n' "$url" | grep -qE '^https://github\.com/[A-Za-z0-9]([A-Za-z0-9-]{0,37}[A-Za-z0-9])?(/[A-Za-z0-9_.-]{1,100})?$' ||
  die "not an organization or repository address: $url"
ask "Runner name (letters, digits, . _ -)"
name=$REPLY
printf '%s\n' "$name" | grep -qE '^[A-Za-z0-9._-]{1,64}$' || die "not a runner name: $name"
ask "Labels, comma-separated (a real-device test runner gets its own label, never a CI or CD one)"
labels=$REPLY
printf '%s\n' "$labels" | grep -qE '^[A-Za-z0-9._-]{1,64}(,[A-Za-z0-9._-]{1,64}){0,19}$' || die "not a list of labels: $labels"
# The runner group: only an organization has them. Without one, GitHub puts the runner in "Default", which may serve
# every repository of the organization, public ones too.
group=
case ${url#https://github.com/} in
  */*) echo "runner-install: runner groups apply to organizations only; a repository runner gets none, so no group is asked" ;;
  *)
    ask "Runner group (it must exist first, limited to the repositories that need it)"
    group=$REPLY
    printf '%s\n' "$group" | grep -qE '^[A-Za-z0-9._-]([A-Za-z0-9 ._-]{0,78}[A-Za-z0-9._-])?$' ||
      die "not a runner group name (letters, digits, spaces, . _ -; no space at either end): $group"
    if [ "$(printf '%s' "$group" | tr '[:upper:]' '[:lower:]')" = default ]; then
      echo "runner-install: the group Default may serve every repository of the organization, public ones too."
      ask "To use it anyway, type: I understand Default may serve every repository"
      [ "$REPLY" = "I understand Default may serve every repository" ] || die "the group Default was not confirmed: stopped. Ask the owner for a group of its own."
    fi ;;
esac

# The release: the one asked, or the newest that is not a draft or prerelease and is at least 14 days old.
T=$(mktemp -d) || exit 1
fetch() { curl -fsSL --proto '=https' --tlsv1.2 --max-time 300 -o "$1" "$2" || die "could not download $2"; }
if [ -z "$version" ]; then
  fetch "$T/list.json" "$api/repos/$src/releases?per_page=30"
  cutoff=$(( $(date -u +%s) - min_age_days * 86400 ))
  # One line per release: "published_at tag draft prerelease"; published_at as seconds since 1970 (UTC).
  version=$(grep -oE '"(tag_name|draft|prerelease|published_at)": ?("[^"]*"|true|false|null)' "$T/list.json" | awk -v cut="$cutoff" '
    function secs(s,  y, m, d, a) { y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
      if (m <= 2) { y--; m += 12 }   # days from the civil date, then seconds
      a = 365 * y + int(y / 4) - int(y / 100) + int(y / 400) + int((153 * (m - 3) + 2) / 5) + d - 719469
      return a * 86400 + substr(s, 12, 2) * 3600 + substr(s, 15, 2) * 60 + substr(s, 18, 2) }
    function done() { if (tag ~ /^"v[0-9]+\.[0-9]+\.[0-9]+"$/ && dr == "false" && pr == "false" && pub != "" && secs(pub) <= cut && secs(pub) > best) { best = secs(pub); pick = tag } }
    { k = $0; sub(/^"/, "", k); sub(/".*/, "", k); v = $0; sub(/^"[^"]*": ?/, "", v) }
    k == "tag_name" { done(); tag = v; dr = pr = pub = "" }
    k == "draft" { dr = v } k == "prerelease" { pr = v } k == "published_at" { gsub(/"/, "", v); pub = (v == "null" ? "" : v) }
    END { done(); gsub(/"|v/, "", pick); print pick }')
  [ -n "$version" ] || die "no release of $src is $min_age_days days old or more"
fi
echo "runner-install: runner $version for linux-$arch"
fetch "$T/release.json" "$api/repos/$src/releases/tags/v$version"
sum=$(grep -oE "BEGIN SHA linux-$arch -->[0-9a-f]{64}" "$T/release.json" | head -n 1 | sed 's/.*-->//') || true
[ -n "$sum" ] || die "the notes of release $version hold no SHA-256 for linux-$arch: stopped"
file=actions-runner-linux-$arch-$version.tar.gz

if [ -n "$dry" ]; then
  echo "would download: $gh/$src/releases/download/v$version/$file and check SHA-256 $sum"
else
  fetch "$T/$file" "$gh/$src/releases/download/v$version/$file"
  got=$(sha256sum "$T/$file" | cut -d' ' -f1)
  [ "$got" = "$sum" ] || die "SHA-256 mismatch for $file (got $got, release notes say $sum): stopped, nothing installed"
  echo "runner-install: SHA-256 matches the release notes"
fi

# pm_busy: prints the process that holds the package manager (apt and dpkg locks, or a running dnf or yum), or
# nothing. It only reads: no lock is taken, removed or broken.
pm_busy() {
  if command -v fuser >/dev/null 2>&1; then
    p=$(fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock /var/lib/apt/lists/lock 2>/dev/null | tr -s ' \t' '\n' | grep -E '^[0-9]+$' | head -n 1) || true
  else
    p=$(pgrep -x 'apt|apt-get|dpkg|unattended-upgr' 2>/dev/null | head -n 1) || true
  fi
  [ -n "$p" ] || p=$(pgrep -x 'dnf|yum' 2>/dev/null | head -n 1) || true
  [ -z "$p" ] || printf '%s (%s)\n' "$p" "$(ps -o comm= -p "$p" 2>/dev/null || echo unknown)"
}
# Wait while the package manager is busy, with a line every 10 seconds, up to --apt-wait minutes.
if [ -z "$dry" ]; then
  waited=0; limit=$((apt_wait * 60))
  while busy=$(pm_busy) && [ -n "$busy" ]; do
    [ "$waited" -lt "$limit" ] || die "the system is still installing updates (process $busy) after $apt_wait min; wait until it ends and run this again; do not remove the lock file"
    echo "runner-install: the system is installing updates (process $busy); waiting, $waited s of $apt_wait min"
    sleep 10; waited=$((waited + 10))
  done
fi

# Unpack in the temporary folder and install what the runner needs from the system (ICU and others) as root,
# before any user is made, so a failure here leaves no user behind.
run mkdir -p "$T/runner"
run tar -xzf "$T/$file" -C "$T/runner"
run "$T/runner/bin/installdependencies.sh" || die "the runner's installdependencies.sh failed: nothing else was changed"

# The user, the files, the registration, the service.
home=/home/$user
if getent passwd "$user" >/dev/null; then
  home=$(home_of)
  case $(getent passwd "$user" | cut -d: -f7) in */nologin|*/false) ;; *) die "user '$user' exists and has a login shell: it is not one this script made" ;; esac
  for g in $(id -nG "$user"); do
    case $g in sudo|wheel|admin|docker|lxd|adm|disk|shadow|kvm) die "user '$user' exists and is in the group '$g': it is not one this script made" ;; esac
  done
  # Fail closed: only sudo's own "not allowed" text passes. Its exit code is not read: older sudo exits non-zero then too.
  out=$(LC_ALL=C LANGUAGE=C sudo -n -l -U "$user" 2>&1) || true
  case $out in *"is not allowed to run sudo"*) ;; *) die "could not confirm that user '$user' has no sudo rights: it is not one this script made" ;; esac
  [ ! -e "$home/actions-runner/.runner" ] || die "a runner is already set up for user '$user': run 'sh runner-install.sh remove' first"
  echo "runner-install: user '$user' exists; using it"
else
  run useradd --system --create-home --home-dir "$home" --shell /usr/sbin/nologin "$user"
  [ -n "$dry" ] || home=$(home_of)
fi
[ -n "$home" ] || die "user '$user' has no home folder"
dir=$home/actions-runner
run chmod 700 "$home"
run mkdir -p "$dir"
run cp -R "$T/runner/." "${dir:?}"
run chown -R "$user:" "$home"
[ -z "$group" ] || echo "runner-install: check in GitHub that group '$group' lists only the repositories this device should serve"
[ -n "$dry" ] || ask_secret "Registration token (GitHub, Settings, Actions, Runners, New self-hosted runner)"
# config.sh's own output is shown, with the token cut out should it ever appear there.
rc=0
out=$(in_dir as_user ./config.sh --unattended --url "$url" --name "$name" --labels "$labels" ${group:+--runnergroup "$group"} --work _work 2>&1) || rc=$?
while [ -n "$tok" ]; do case $out in *"$tok"*) out=${out%%"$tok"*}"[token]"${out#*"$tok"} ;; *) break ;; esac; done
tok=
[ -z "$out" ] || printf '%s\n' "$out"
if [ "$rc" != 0 ]; then
  case $out in *runner-registration*) case $out in *404*|*NotFound*)
    echo "runner-install: the token does not belong to this address, or it is older than one hour: make a new one for exactly this address" ;; esac ;; esac
  echo "runner-install: left on this machine: the user '$user' and the runner files in $dir; no service. Running this script again is safe."
  die "the registration failed: stopped"
fi
# Read the group back from the runner's own settings (.runner, written by config.sh just now). No token is needed.
if [ -z "$dry" ] && [ -n "$group" ]; then
  # An unreadable or missing .runner gives no group, which stops below like a wrong one.
  got=$(grep -oE '"poolName"[[:space:]]*:[[:space:]]*"[^"]*"' "$dir/.runner" 2>/dev/null | head -n 1 | sed 's/^"poolName"[[:space:]]*:[[:space:]]*"//; s/"$//') || true
  lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
  if [ -n "$got" ] && [ "$(lower "$got")" = "$(lower "$group")" ]; then
    echo "runner-install: GitHub put the runner in the group '$got'"
  else
    # A wrong or unknown group: no service. The runner is still registered; offer to take it off GitHub now, then
    # delete its credentials so nothing on this machine can bring it online.
    if [ -n "$got" ]; then echo "runner-install: the runner was registered in the group '$got', not '$group'"
    else echo "runner-install: the runner's settings do not name its group, so it cannot be checked"; fi
    [ -n "$dry" ] || wipe=$dir
    ask_secret "To deregister it now, a removal token (GitHub, Settings, Actions, Runners, the runner, Remove); Enter skips" optional
    dereg=
    if [ -n "$tok" ] && in_dir as_user ./config.sh remove; then dereg=1; fi
    tok=
    for f in .runner .credentials .credentials_rsaparams; do run rm -f "${dir:?}/$f"; done
    wipe=
    echo "runner-install: the runner's settings and credentials on this machine are deleted; no service was installed."
    [ -n "$dereg" ] || echo "runner-install: the runner is still listed in GitHub: delete it there (Settings, Actions, Runners, the runner, Remove)."
    die "the runner group could not be confirmed: stopped before the service"
  fi
fi
# svc.sh runs as root here, safe only because its files came from the checked tarball a moment ago and no job has run
# yet. remove never runs it.
in_dir run ./svc.sh install "$user"
in_dir run ./svc.sh start

in_group=; [ -z "$group" ] || in_group=" in the group '$group'"
echo "runner-install: ${dry:+(dry run) }runner '$name' with labels '$labels'$in_group runs as user '$user' from $dir"
echo "To remove it: sudo sh runner-install.sh remove   (it asks for a removal token from the same GitHub page)"
