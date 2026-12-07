# rows.awk: reads a list of planned work (docs/planned-work.md has the format) and prints one line per row,
# tab separated: ID, state, issue cell, status cell, line number, gap.
# The row is | ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |.
# The state comes from the first word of the status cell, because mark-row.sh writes the newest state first:
#   done: Done Released Merged Shipped Fixed; dropped: Dropped Closed Superseded; deferred: Deferred;
#   anything else (Open, Part done, Started) is open.
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function state(s,   w) {
  w = tolower(trim(s)); sub(/^[*_`]+/, "", w); sub(/[^a-z].*$/, "", w)
  if (w ~ /^(done|released|merged|shipped|fixed)$/) return "done"
  if (w ~ /^(dropped|closed|superseded)$/) return "dropped"
  if (w == "deferred") return "deferred"
  return "open"
}
BEGIN { SOH = sprintf("%c", 1) }
/^\|/ {
  line = $0; gsub(/\\\|/, SOH, line)
  n = split(line, f, "|")
  id = trim(f[2]); gsub(/[*`]/, "", id)
  if (id !~ /^[A-Z][A-Z]?[A-Z]?[0-9]+$/) next
  last = (trim(f[n]) == "") ? n - 1 : n
  if (last < 9) next
  st = trim(f[last]); gsub(SOH, "|", st); gap = trim(f[3]); gsub(SOH, "|", gap)
  printf "%s\t%s\t%s\t%s\t%d\t%s\n", id, state(st), trim(f[8]), st, NR, gap
}
