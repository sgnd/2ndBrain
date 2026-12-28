#!/bin/sh
# mkdir-stub.sh: a stand-in for mkdir, used by the kit's tests as "mkdir" first on PATH. It answers as uutils coreutils
# before 0.11 does (the mkdir of Ubuntu 26.04): it checks that the path is free, makes it, and when making it fails
# but the path is a folder by then (another process made it in between), it exits 0. So two processes can both be told
# they made the same folder. -p goes to the real mkdir.
[ "${1:-}" = -p ] && { shift; PATH=$STUB_REAL_PATH exec mkdir -p "$@"; }
[ -e "$1" ] && { echo "mkdir: $1: File exists" >&2; exit 1; }
PATH=$STUB_REAL_PATH mkdir "$1" 2>/dev/null && exit 0
[ -d "$1" ] && exit 0
exit 1
