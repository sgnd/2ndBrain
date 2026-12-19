# rows.awk: reads a list of planned work (docs/planned-work.md has the format) and prints one line per row,
# tab separated: ID, state, issue cell, status cell, line number, gap.
# An ID is read in the ID cell only: one to three capital letters (a hyphen and one to three more may follow), digits,
# and at most one lowercase letter last (AB12, A-MV1, Q42b; the last form is a row split by hand).
# The row is | ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |. A list with other cells sets
# -v icol=<n> -v scol=<n>: the number of the issue cell and of the status cell, counting the ID cell as 1
# (products.<name>.columns, "7,8" by default). icol 0 means the list has no issue cell. The default is read by
# lib.sh, not here. When the issue cell is missing, empty, "none" or "-", the issue is read from the gap text, from
# the first "Issue: https://github.com/<owner>/<repo>/issues/<n>" in it, and printed as <owner>/<repo>#<n>.
# When the gap text names none, the status cell is read the same way. A real issue cell always wins over the text.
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
function gapissue(g,   t, a) {
  if (!match(g, /[Ii]ssue: *https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/issues\/[0-9]+/)) return iss
  t = substr(g, RSTART, RLENGTH); sub(/^[Ii]ssue: */, "", t)
  split(t, a, "/")
  return a[4] "/" a[5] "#" a[7]
}
BEGIN { SOH = sprintf("%c", 1) }
/^\|/ {
  line = $0; gsub(/\\\|/, SOH, line)
  n = split(line, f, "|")
  id = trim(f[2]); gsub(/[*`]/, "", id)
  if (id !~ /^[A-Z][A-Z]?[A-Z]?(-[A-Z][A-Z]?[A-Z]?)?[0-9]+[a-z]?$/) next
  if (scol == "") scol = 8
  if (icol == "") icol = 7
  if (n < scol + 1 || (n == scol + 1 && trim(f[n]) == "")) next
  st = trim(f[scol + 1]); gsub(SOH, "|", st); gap = trim(f[3]); gsub(SOH, "|", gap)
  iss = (icol > 0) ? trim(f[icol + 1]) : ""
  if (iss == "" || iss == "none" || iss == "-") iss = gapissue(gap)
  if (iss == "" || iss == "none" || iss == "-") iss = gapissue(st)
  printf "%s\t%s\t%s\t%s\t%d\t%s\n", id, state(st), iss, st, NR, gap
}
