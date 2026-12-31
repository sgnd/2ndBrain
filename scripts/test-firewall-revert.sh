#!/bin/sh
# test-firewall-revert.sh: runs the fw-try block of skills/run-servers/references/edge-firewall-tls-proxy.md, exactly
# as written there, in throwaway Linux containers with nftables, iptables and ufw, and checks every failure case.
# Usage: sh scripts/test-firewall-revert.sh [<case name> ...]   (no name: every case)
#   FW_TRY_DOC=<file> reads the block from another copy of the reference, to prove that a broken script fails a case.
# Needs: docker that runs Linux containers, and network for the first image build. Changes nothing outside the
# containers; each case gets a new one, removed at the end. The workflow firewall-revert.yml runs it on a pull request
# that changes the reference or this file; it is no part of checks.yml, as it fetches an image and packages. Exit: 0 every case as expected, 1 a case failed, 2 setup.
set -eu
cd "$(dirname "$0")/.."
doc=${FW_TRY_DOC:-skills/run-servers/references/edge-firewall-tls-proxy.md}   # FW_TRY_DOC: a broken copy, to prove a case fails
T=$(mktemp -d) || exit 2
trap 'rm -rf "${T:?}"' EXIT
awk '/<!-- fw-try begins/ { on = 1; next } on && /^```sh$/ { code = 1; next } code && /^```$/ { exit } code { print }' \
  "$doc" >"$T/fw-try"
[ -s "$T/fw-try" ] || { echo "test-firewall-revert: no fw-try block in $doc" >&2; exit 2; }

image=fw-try-test:debian13
printf 'FROM debian:13-slim\nRUN apt-get update -qq && apt-get install -y -qq --no-install-recommends nftables iptables ufw procps util-linux >/dev/null && rm -rf /var/lib/apt/lists/*\n' >"$T/Dockerfile"
docker build -q -t "$image" "$T" >/dev/null || { echo "test-firewall-revert: image build failed" >&2; exit 2; }

# The cases run inside the container, as root, with the script at /root/fw-try.
cat >"$T/cases.sh" <<'EOF'
set -u
F="sh /root/fw-try"
wait_gone() { n=0; while [ -d /run/fw-try/decided ] && ! grep -q restored /run/fw-try/outcome 2>/dev/null && [ $n -lt 20 ]; do sleep 1; n=$((n+1)); done; }
case $1 in
nft-reverts)
  nft add table inet keepme; before=$(nft list ruleset)
  $F start nft 2 >/dev/null || exit 1
  nft add table inet probe
  sleep 4
  [ "$(nft list ruleset)" = "$before" ] && $F status | grep -q restored ;;
nft-confirm-keeps)
  $F start nft 3 >/dev/null || exit 1
  nft add table inet probe
  $F confirm | grep -q confirmed || exit 1
  ! ps -e -o args | grep -q '[_]fire' || exit 1
  sleep 5
  nft list tables | grep -q probe && [ ! -d /run/fw-try ] ;;
confirm-after-fire)
  $F start nft 1 >/dev/null || exit 1
  nft add table inet probe
  sleep 3
  $F confirm >/tmp/out; rc=$?
  [ $rc = 2 ] && grep -q 'already ran' /tmp/out && ! nft list tables | grep -q probe && [ ! -d /run/fw-try ] ;;
race)
  # confirm at about the moment the revert fires: the result is one or the other, never both, never neither
  i=0; while [ $i -lt 15 ]; do
    $F start nft 1 >/dev/null || exit 1
    nft add table inet probe
    sleep 0.9$((i % 3))
    $F confirm >/tmp/out; rc=$?
    if [ $rc = 0 ]; then nft list tables | grep -q probe || exit 1; nft delete table inet probe
    elif [ $rc = 2 ]; then nft list tables | grep -q probe && exit 1
    else exit 1; fi
    [ ! -d /run/fw-try ] || exit 1
    sleep 1.2; nft list tables | grep -q probe && exit 1
    i=$((i+1))
  done ;;
second-start-refused)
  $F start nft 5 >/dev/null || exit 1
  $F start nft 5 2>/tmp/err && exit 1
  grep -q 'a change is armed' /tmp/err && $F confirm >/dev/null ;;
unread-result-refuses-start)
  $F start nft 1 >/dev/null || exit 1
  sleep 3
  $F start nft 5 2>/dev/null && exit 1
  $F status | grep -q 'read it with' ;;
session-drop)
  # the shell that armed it is killed with its whole process group, as a dropped SSH session is
  setsid sh -c '/bin/sh /root/fw-try start nft 2 >/dev/null; nft add table inet probe; sleep 30' &
  sleep 1; kill -HUP -$! || exit 1; sleep 0.2; kill -KILL -$! 2>/dev/null
  sleep 4
  ! nft list tables | grep -q probe && $F status | grep -q restored ;;
iptables-reverts)
  # compared by what filters: rules, own chains and any policy that is not ACCEPT (an empty table left by the
  # nf_tables backend, all ACCEPT, filters nothing)
  norm() { "$1" | sed 's/ \[[0-9]*:[0-9]*\]$//' | grep -E '^-A |^:' | grep -v -E '^:[A-Z]+ ACCEPT$'; }
  iptables -N KEEPME; before=$(norm iptables-save); before6=$(norm ip6tables-save)
  $F start iptables 2 >/dev/null || exit 1
  iptables -A INPUT -p tcp --dport 2222 -j DROP; ip6tables -A INPUT -p tcp --dport 2222 -j DROP
  sleep 4
  [ "$(norm iptables-save)" = "$before" ] && [ "$(norm ip6tables-save)" = "$before6" ] && echo "$before" | grep -q KEEPME ;;
ufw-default-policy)
  ufw --force enable >/dev/null 2>&1; ufw allow 22/tcp >/dev/null
  pol=$(cat /etc/default/ufw); rules=$(cat /etc/ufw/user.rules)
  $F start ufw 2 >/dev/null || exit 1
  ufw default allow incoming >/dev/null; ufw allow 8080/tcp >/dev/null
  sleep 5
  [ "$(cat /etc/default/ufw)" = "$pol" ] && [ "$(cat /etc/ufw/user.rules)" = "$rules" ] && ufw status | grep -q '^Status: active' ;;
ufw-was-inactive)
  ufw --force disable >/dev/null 2>&1
  $F start ufw 2 >/dev/null || exit 1
  ufw --force enable >/dev/null 2>&1
  sleep 5
  ufw status | grep -q '^Status: inactive' ;;
nft-unloadable)
  # an iptables-nft rule with an xt match that nft cannot print back: start must refuse, not arm a revert that fails
  iptables -A INPUT -p tcp --dport 2222 -m recent --name probe --rcheck -j DROP || exit 1
  $F start nft 5 2>/tmp/err && exit 1
  grep -q 'use the iptables backend' /tmp/err && [ ! -d /run/fw-try ] &&
    $F start iptables 1 >/dev/null && sleep 3 && $F confirm >/dev/null; [ $? = 2 ] ;;
confirm-unknown)
  # the timer took the lock but never reported (killed, or a restore that hangs): confirm must not say the rules are back
  $F start nft 30 >/dev/null || exit 1
  kill -TERM "-$(cat /run/fw-try/timer.pid)"; mkdir /run/fw-try/decided; echo fired > /run/fw-try/outcome
  $F confirm >/tmp/out 2>&1; rc=$?
  [ $rc = 1 ] && ! grep -q 'rules are back' /tmp/out && grep -q unknown /tmp/out && [ -f /run/fw-try/saved.nft ] ;;
nft-unreadable)
  # nft itself cannot list the rules: start refuses with the plain message, not the iptables hint
  mkdir -p /tmp/bin && printf '#!/bin/sh\n[ "$1" = list ] && exit 1\nexec /usr/sbin/nft "$@"\n' > /tmp/bin/nft && chmod +x /tmp/bin/nft
  PATH=/tmp/bin:$PATH $F start nft 5 2>/tmp/err && exit 1
  grep -q 'could not save the nft rules' /tmp/err && ! grep -q 'iptables backend' /tmp/err && [ ! -d /run/fw-try ] ;;
start-from-stdin)
  sh -s start nft 5 < /root/fw-try 2>/tmp/err && exit 1
  grep -q 'run it from a file' /tmp/err && [ ! -d /run/fw-try ] ;;
bad-input)
  $F start pf 5 2>/dev/null && exit 1
  $F start nft 1m 2>/dev/null && exit 1
  $F confirm 2>/dev/null && exit 1
  [ ! -d /run/fw-try ] ;;
*) echo "no case $1"; exit 3 ;;
esac
EOF

all="nft-reverts nft-confirm-keeps confirm-after-fire race second-start-refused unread-result-refuses-start session-drop iptables-reverts ufw-default-policy ufw-was-inactive nft-unloadable nft-unreadable confirm-unknown start-from-stdin bad-input"
[ $# -gt 0 ] && all=$*
pass=0; fail=0
for c in $all; do
  # The files go in on stdin: Docker on a Mac does not see a folder under /tmp, and a mount of it looks empty.
  if COPYFILE_DISABLE=1 tar -C "$T" -cf - fw-try cases.sh | docker run --rm -i --cap-add NET_ADMIN --cap-add NET_RAW "$image" \
       sh -c "mkdir /t && tar -C /t -xf - 2>/dev/null && cp /t/fw-try /root/fw-try && chmod 700 /root/fw-try && sh /t/cases.sh $c" \
       >"$T/$c.log" 2>&1; then
    echo "as expected: $c"; pass=$((pass + 1))
  else
    echo "NOT as expected: $c"; sed 's/^/    /' "$T/$c.log"; fail=$((fail + 1))
  fi
done
echo "test-firewall-revert: $pass cases as expected, $fail not"
[ "$fail" = 0 ]
