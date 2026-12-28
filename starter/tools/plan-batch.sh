#!/bin/sh
# plan-batch.sh: proposes batches of open rows of a product's list of planned work. It only reads.
# Usage: sh plan-batch.sh <product>
# A batch is rows that touch the same files or the same part, planned as one worker brief and one pull request that
# closes all their issues. Two open rows join when their gap texts name the same file (a word with a "/" or a file
# ending such as ".sh", compared by its last part, so "tools/land.sh" and "land.sh" meet) or start with the same part
# word ("vpn: ..."); rows that meet through a third row join too. A row whose gap names security or a refactor is
# never batched: a security fix ships apart from public work, a refactor is its own pull request.
# Output, one line each: "batch: <IDs> (shared: <files and parts>)", "alone: <ID> (<why>)", then "single: <IDs>"
# (open rows that share nothing). It cannot see the size of the work: a batch of more than about 400 changed lines
# becomes a stack (docs/adopt.md, "Batches and stacks"). Exit: 0 printed, 1 the list cannot be read, 2 usage error.
set -eu
case $#:${1-} in 1:-*|1:) bad=1 ;; 1:*) bad= ;; *) bad=1 ;; esac
[ -z "$bad" ] || { echo "usage: sh plan-batch.sh <product>" >&2; exit 2; }
KIT_PRODUCT=$1; export KIT_PRODUCT
. "$(dirname "$0")/lib.sh"
out=$(rows) || exit 1
printf '%s\n' "$out" | awk -F'\t' '
  function find(x) { while (up[x] != x) x = up[x]; return x }
  $2 == "open" && $1 != "" {
    id = $1; g = $6; n++; ids[n] = id; up[id] = id
    if (tolower(g) ~ /(^|[^a-z])(security|refactor[a-z]*)([^a-z]|$)/) { alone[id] = (tolower(g) ~ /security/) ? "security" : "refactor"; next }
    keys = ""
    if (match(g, /^[ `*]*[A-Za-z][A-Za-z0-9-]*:/)) { p = tolower(substr(g, RSTART, RLENGTH)); gsub(/[ `*:]/, "", p); keys = keys " part:" p }
    c = split(g, w, /[ \t,;()]+/)
    for (i = 1; i <= c; i++) {
      t = w[i]; gsub(/[`*"'\'']/, "", t); sub(/[.:]+$/, "", t)
      if (t ~ /^https?:/ || (t !~ /\// && t !~ /\.[a-z][a-z0-9]*$/) || t !~ /^[A-Za-z0-9_.\/-]+$/ || t ~ /^[0-9.]+$/) continue
      sub(/^.*\//, "", t); if (t != "") keys = keys " " t
    }
    m = split(keys, k, " ")
    for (i = 1; i <= m; i++) {
      if (k[i] in owner) { a = find(owner[k[i]]); b = find(id); if (a != b) up[b] = a } else owner[k[i]] = id
      if (!((id, k[i]) in seen)) { seen[id, k[i]] = 1; rk[id] = rk[id] " " k[i] }
    }
  }
  END {
    for (i = 1; i <= n; i++) { id = ids[i]; if (id in alone) continue; r = find(id); size[r]++; mem[r] = mem[r] " " id }
    for (i = 1; i <= n; i++) {
      id = ids[i]; if ((id in alone) || find(id) != id || size[id] < 2) continue
      sh = ""; split(mem[id], ms, " ")
      for (j in ms) { m = split(rk[ms[j]], k, " "); for (q = 1; q <= m; q++) cnt[id SUBSEP k[q]]++ }
      for (j in ms) { m = split(rk[ms[j]], k, " "); for (q = 1; q <= m; q++) if (cnt[id SUBSEP k[q]] > 1 && index(" " sh " ", " " k[q] " ") == 0) sh = sh (sh == "" ? "" : " ") k[q] }
      print "batch:" mem[id] " (shared: " sh ")"
    }
    for (i = 1; i <= n; i++) if (ids[i] in alone) print "alone: " ids[i] " (" alone[ids[i]] ": never batched)"
    s = ""; for (i = 1; i <= n; i++) { id = ids[i]; if (!(id in alone) && size[find(id)] == 1) s = s " " id }
    if (s != "") print "single:" s
  }'
