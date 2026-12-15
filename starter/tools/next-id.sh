#!/bin/sh
# next-id.sh: prints the next free row ID of the list of planned work. Take it right before you write the row.
# Usage: sh next-id.sh [--list <file>] [--prefix <letters>]
#   Defaults: products.<product>.list and products.<product>.prefix in ORGANIZATION.md.
# Reads only. Warns on stderr when one ID is on two rows.
# Needs: a POSIX shell, awk, sed, sort. Exit: 0 printed an ID, 1 failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
list=; prefix=
while [ $# -gt 0 ]; do
  case $1 in
    --list) list=${2:?}; shift 2 ;;
    --prefix) prefix=${2:?}; shift 2 ;;
    *) echo "usage: sh next-id.sh [--list <file>] [--prefix <letters>]" >&2; exit 2 ;;
  esac
done
[ -n "$list" ] || list=$(list_file)
[ -n "$prefix" ] || prefix=$(pkey prefix)
[ -f "$list" ] || die "no list at $list"
columns >/dev/null  # stops with a sentence when products.<name>.columns is not valid
ids=$(rows "$list" | cut -f1)
dup=$(printf '%s\n' "$ids" | sed '/^$/d' | sort | uniq -d | tr '\n' ' ')
[ -z "$dup" ] || echo "$kit_name: one ID is on two rows: $dup" >&2
max=$(printf '%s\n' "$ids" | sed -n "s/^$prefix\([0-9][0-9]*\)$/\1/p" | sort -n | tail -1)
[ -n "$max" ] || max=00
w=${#max}; [ "$w" -ge 2 ] || w=2
# expr, not $(( )): a number such as 09 must stay decimal, and POSIX arithmetic reads it as octal.
# shellcheck disable=SC2003
printf "%s%0${w}d\n" "$prefix" "$(expr "$max" + 1)"
