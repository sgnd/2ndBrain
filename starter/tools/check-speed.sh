#!/bin/sh
# check-speed.sh: the speed numbers of a page, always measured the same way, so two sites can be compared: one
# Lighthouse version and one profile, printed with each result.
# Usage: sh check-speed.sh <https://address>...     (http://127.0.0.1 or http://localhost for a local server)
#   The profile: mobile form factor, simulated throttling, the performance category only, 3 runs one second apart,
#   and the run with the median largest contentful paint is kept (its numbers are printed together).
#   Lighthouse must be exactly the version below, on the PATH or named by KIT_LIGHTHOUSE; the tool installs nothing.
#   A run is stopped after KIT_SPEED_LIMIT seconds (default 120) and fails. When the page redirects, the line names
#   the final address too.
#   Its Chrome is headless and gets --use-mock-keychain --password-store=basic, so it opens no keychain window.
# Needs: lighthouse, node. Exit: 0 every address measured, 1 a run failed, 2 usage error or another version.
set -eu
version=13.8.0
runs=3
usage() { echo "usage: sh check-speed.sh <https://address>..." >&2; exit 2; }
[ $# -gt 0 ] || usage
for u in "$@"; do
  case $u in *[[:space:]]*) usage ;; https://?*|http://127.0.0.1*|http://localhost*) ;; *) usage ;; esac
done
lh=${KIT_LIGHTHOUSE:-lighthouse}
have=$("$lh" --version 2>/dev/null) || have=none
[ "$have" = "$version" ] || { echo "check-speed: lighthouse $version is needed, found $have (npm install -g lighthouse@$version)" >&2; exit 2; }
T=$(mktemp -d "${TMPDIR:-/tmp}/check-speed.XXXXXX") || exit 1
trap 'rm -rf "${T:?}"' EXIT; trap 'exit 130' INT TERM
profile="lighthouse $version, mobile, simulated throttling, performance only, median of $runs runs by LCP"
echo "profile: $profile"
failed=0; first=1
for u in "$@"; do
  i=0; ok=1
  while [ "$i" -lt "$runs" ]; do
    i=$((i + 1))
    [ "$first" = 1 ] || sleep "${KIT_SPEED_WAIT:-1}"; first=0
    "$lh" "$u" --quiet --only-categories=performance --form-factor=mobile --throttling-method=simulate \
      --max-wait-for-load=45000 --chrome-flags="--headless=new --use-mock-keychain --password-store=basic" \
      --output=json --output-path="$T/run.$i.json" >"$T/log" 2>&1 </dev/null &
    run=$!; waited=0
    while kill -0 "$run" 2>/dev/null; do
      [ "$waited" -lt "${KIT_SPEED_LIMIT:-120}" ] || { kill "$run" 2>/dev/null || :; echo "stopped after $waited s" >>"$T/log"; break; }
      sleep 1; waited=$((waited + 1))
    done
    wait "$run" 2>/dev/null || { ok=0; break; }
  done
  # shellcheck disable=SC2016  # a node program
  if [ $ok = 1 ] && out=$(ASKED=$u node -e '
    const fs = require("fs")
    const runs = process.argv.slice(1).map((f) => {
      const r = JSON.parse(fs.readFileSync(f, "utf8"))
      const n = (id) => { const v = r.audits[id].numericValue; if (typeof v !== "number") throw new Error(id); return v }
      const score = r.categories.performance.score
      if (typeof score !== "number") throw new Error("score")
      const url = r.finalDisplayedUrl || r.finalUrl || ""
      return { url, score, fcp: n("first-contentful-paint"), lcp: n("largest-contentful-paint"), tbt: n("total-blocking-time"), cls: n("cumulative-layout-shift") }
    }).sort((a, b) => a.lcp - b.lcp)
    const m = runs[Math.floor(runs.length / 2)]
    const s = (ms) => (ms / 1000).toFixed(1) + " s"
    console.log(`score ${Math.round(m.score * 100)}, FCP ${s(m.fcp)}, LCP ${s(m.lcp)}, TBT ${Math.round(m.tbt)} ms, CLS ${m.cls.toFixed(2)}`)
    const asked = process.env.ASKED
    const final = m.url.replace(/[^!-~]/g, "")
    if (final && final !== asked && final !== asked + "/") console.log(final)
  ' "$T/run.1.json" "$T/run.2.json" "$T/run.3.json" 2>/dev/null); then
    final=$(printf '%s\n' "$out" | sed -n 2p)
    printf 'speed: %s: %s (%s)\n' "$u${final:+ (final address $final)}" "$(printf '%s\n' "$out" | sed -n 1p)" "$profile"
  else
    printf 'fail: speed: %s: a run gave no result: %s (%s)\n' "$u" "$(tail -n 1 "$T/log" | tr -cd '[:print:]' | cut -c1-200)" "$profile"
    failed=1
  fi
  rm -f "$T"/run.*.json
done
[ $failed = 0 ]
