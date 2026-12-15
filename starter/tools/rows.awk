# rows.awk: reads a list of planned work (docs/planned-work.md has the format) and prints one line per row,
# tab separated: ID, state, issue cell, status cell, line number, gap.
# The row is | ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |. A list with other cells sets
# -v icol=<n> -v scol=<n>: the number of the issue cell and of the status cell, counting the ID cell as 1
# (products.<name>.columns, "7,8" by default). icol 0 means the list has no issue cell: the issue is then
# empty here and rows are linked to issues in another way. The default is read by lib.sh, not here.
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
  if (scol == "") scol = 8
  if (icol == "") icol = 7
  if (n < scol + 1 || (n == scol + 1 && trim(f[n]) == "")) next
  st = trim(f[scol + 1]); gsub(SOH, "|", st); gap = trim(f[3]); gsub(SOH, "|", gap)
  iss = (icol > 0) ? trim(f[icol + 1]) : ""
  printf "%s\t%s\t%s\t%s\t%d\t%s\n", id, state(st), iss, st, NR, gap
}
