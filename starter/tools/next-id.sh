#!/bin/sh
# next-id.sh: prints the next free row ID of the list of planned work and reserves it, so a second take before the
# row is written gets the next one. Take it right before you write the row.
# Usage: sh next-id.sh [--list <file>] [--prefix <letters>] [--peek]
#   --peek prints the ID the next take would get and reserves nothing.
#   A product with several prefixes (products.<name>.prefix = A,C,PQ) needs --prefix.
#   Defaults: products.<product>.list and products.<product>.prefix in ORGANIZATION.md.
# A reservation is an empty folder <ID> in .<list file name>.ids/ beside the list: beside it, because every session
#   that writes this list sees that folder, and an empty folder is not seen by Git. mkdir makes it, so of two
#   sessions at once only one gets an ID; the other takes the next number. The next take is
#   max(list, reserved) + 1. A reservation goes when the list holds its ID (add-row.sh removes its own at once),
#   and expires after KIT_ID_HOLD minutes (default 60) when its row was never written.
# mkdir alone does not decide who got a number: some mkdir (uutils coreutils before 0.11, on Ubuntu 26.04) exits 0
#   when another process made the folder a moment before. So a take first makes a claim file .<ID>.claim with the
#   shell's noclobber, which the shell opens with O_EXCL, checks the folder under that claim, and removes the claim
#   at once. The clearing step takes the same claim before it removes a folder.
# Writes only the reservation folder. Warns on stderr when one ID is on two rows.
# Needs: a POSIX shell, awk, sed, sort, find, mkdir. Exit: 0 printed an ID, 1 failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
list=; prefix=; peek=0
while [ $# -gt 0 ]; do
  case $1 in
    --list) list=${2:?}; shift 2 ;;
    --prefix) prefix=${2:?}; shift 2 ;;
    --peek) peek=1; shift ;;
    *) echo "usage: sh next-id.sh [--list <file>] [--prefix <letters>] [--peek]" >&2; exit 2 ;;
  esac
done
[ -n "$list" ] || list=$(list_file)
# products.<name>.prefix is one prefix ("AB") or several, separated by commas ("A,C,PQ"). With several, the one for
# a new row is named with --prefix; --prefix must then be one of them.
configured=$(pkey prefix "")
if [ -z "$prefix" ]; then
  [ -n "$configured" ] || configured=$(pkey prefix)
  case $configured in
    *,*) die "this list has several prefixes ($configured): say which one with --prefix" ;;
  esac
  prefix=$configured
elif [ -n "$configured" ]; then
  case ",$configured," in *",$prefix,"*) ;; *) die "the prefix $prefix is not one of products.$(product).prefix ($configured)" ;; esac
fi
case $prefix in
  [A-Z]|[A-Z][A-Z]|[A-Z][A-Z][A-Z]) ;;
  *) die "the prefix $prefix is not one to three capital letters" ;;
esac
[ -f "$list" ] || die "no list at $list"
columns >/dev/null  # stops with a sentence when products.<name>.columns is not valid
ids=$(rows "$list" | cut -f1)
dup=$(printf '%s\n' "$ids" | sed '/^$/d' | sort | uniq -d | tr '\n' ' ')
[ -z "$dup" ] || echo "$kit_name: one ID is on two rows: $dup" >&2
# The number is the digits. One lowercase letter after them (Q42b, a row split by hand) is not part of the number:
# Q42b holds the number 42, so 42 is not given again, and this tool never makes such an ID.
max=$(printf '%s\n' "$ids" | sed -n "s/^$prefix\([0-9][0-9]*\)[a-z]\{0,1\}$/\1/p" | sort -n | tail -1)
[ -n "$max" ] || max=00
w=${#max}; [ "$w" -ge 2 ] || w=2
held=$(id_holds "$list")
hold=${KIT_ID_HOLD:-60}
case $hold in ''|*[!0-9]*) die "KIT_ID_HOLD is $hold, not a number of minutes" ;; esac
# claim <ID>: only one take at a time decides about that ID (made with O_EXCL); unclaim <ID> ends it.
claim() { (set -C; : >"$held/.$1.claim") 2>/dev/null; }
unclaim() { rm -f "$held/.$1.claim"; }
# gone <ID>: the list holds the ID, or its reservation is older than the hold time.
gone() { printf '%s\n' "$ids" | grep -qx "$1" || [ -n "$(find "$held/$1" -prune -mmin +"$hold" 2>/dev/null)" ]; }
# Clear what the list now holds, and what is older than the hold time, each under its claim, checked again there:
# another take may have reserved that ID afresh in between. A claim left by a take that died goes after the hold time.
if [ -d "$held" ]; then
  for d in "$held"/*/; do
    [ -d "$d" ] || continue
    r=${d%/}; r=${r##*/}
    gone "$r" || continue
    claim "$r" || continue
    if [ -d "$held/$r" ] && gone "$r"; then rmdir "$held/$r" 2>/dev/null || true; fi
    unclaim "$r"
  done
  for c in "$held"/.*.claim; do
    if [ -f "$c" ] && [ -n "$(find "$c" -prune -mmin +"$hold" 2>/dev/null)" ]; then rm -f "$c"; fi
  done
fi
# The highest reserved number counts like a number in the list.
if [ -d "$held" ]; then
  r=$(for d in "$held"/*/; do [ -d "$d" ] && d=${d%/} && printf '%s\n' "${d##*/}"; done | sed -n "s/^$prefix\([0-9][0-9]*\)$/\1/p" | sort -n | sed -n '$p')
  # shellcheck disable=SC2003
  [ -z "$r" ] || [ "$(expr "$r" + 0)" -le "$(expr "$max" + 0)" ] || max=$r
fi
# expr, not $(( )): a number such as 09 must stay decimal, and POSIX arithmetic reads it as octal.
# shellcheck disable=SC2003
n=$(expr "$max" + 1)
if [ "$peek" = 1 ]; then printf "%s%0${w}d\n" "$prefix" "$n"; exit 0; fi
mkdir -p "$held" || die "cannot make $held"
tries=0
while :; do
  id=$(printf "%s%0${w}d" "$prefix" "$n")
  if claim "$id"; then
    if [ ! -d "$held/$id" ] && mkdir "$held/$id" 2>/dev/null; then unclaim "$id"; printf '%s\n' "$id"; exit 0; fi
    unclaim "$id"
  fi
  # Another session took this one, or is taking it, between the read and the claim: take the next.
  tries=$((tries + 1)); [ "$tries" -lt 1000 ] || die "cannot reserve an ID in $held"
  # shellcheck disable=SC2003
  n=$(expr "$n" + 1)
done
