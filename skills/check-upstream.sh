#!/bin/sh
# Says which source of the skill library has moved since the commit we reviewed.
# Read-only: it asks each repository for the newest commit of its default branch
# (git ls-remote) and compares it with skills/upstream.json. It downloads no file,
# installs nothing and runs nothing from a source.
# Usage: sh skills/check-upstream.sh
# Needs: git, python3.
set -u
here=$(cd "$(dirname "$0")" && pwd)
list=$(python3 - "$here/upstream.json" <<'PY'
import json, sys
for s in json.load(open(sys.argv[1]))["sources"]:
    print(s["repository"], s["url"], s["commit"], s["reviewed"])
PY
) || { echo "check-upstream: cannot read upstream.json" >&2; exit 2; }
moved=0; same=0; failed=0
echo "$list" | {
  while read -r repo url pin reviewed; do
    [ -n "$repo" ] || continue
    head=$(GIT_TERMINAL_PROMPT=0 git ls-remote "$url" HEAD 2>/dev/null | cut -f1)
    if [ -z "$head" ]; then
      printf 'UNREACHABLE  %s\n' "$repo"; failed=$((failed + 1))
    elif [ "$head" = "$pin" ]; then
      same=$((same + 1))
    else
      printf 'MOVED        %s  reviewed %s at %.12s, now %.12s  %s/compare/%.12s...%.12s\n' "$repo" "$reviewed" "$pin" "$head" "$url" "$pin" "$head"
      moved=$((moved + 1))
    fi
  done
  echo "moved: $moved, unchanged: $same, unreachable: $failed"
  echo "A source that moved is reviewed again (skill review-a-skill) before its pin is changed."
}
