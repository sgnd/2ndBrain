# rows.awk: reads a list of planned work (docs/planned-work.md has the format) and prints one line per row,
# tab separated: ID, state, issue cell, status cell, line number, gap, issue links, marking links (land.sh marks a row
# only by these: those of the issue cell or the gap text, else, for an open row only, of the status cell).
# An ID is read in the ID cell only: one to three capital letters (a hyphen and one to three more may follow), digits,
# and at most one lowercase letter last (AB12, A-MV1, Q42b; the last form is a row split by hand).
# The row is | ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |. A list with other cells sets
# -v icol=<n> -v scol=<n>: the number of the issue cell and of the status cell, counting the ID cell as 1
# (products.<name>.columns, "7,8" by default). icol 0 means the list has no issue cell. The default is read by
# lib.sh, not here. When the issue cell is missing, empty, "none" or "-", the issue is read from the gap text, from
# the first "Issue: https://github.com/<owner>/<repo>/issues/<n>" in it, and printed as <owner>/<repo>#<n>.
# The status cell is read the same way, and its links are those of the row too. A real issue cell always wins over the text.
# The last field holds every issue the row links, separated by spaces, as <owner>/<repo>#<n>: all those of the
# issue cell when it holds a value, else all the addresses of the gap text and of the status cell. A row may link several.
# A pipe inside a cell that is not written \| makes more cells than the table has (its delimiter line says how
# many): the gap text then ends at that pipe. For such a row, and only when nothing else names an issue, the
# addresses are read from the whole row. A row with as many cells as its table is read as before.
# The state comes from the first word of the status cell, because mark-row.sh writes the newest state first:
#   done: Done Released Merged Shipped Fixed; dropped: Dropped Closed Superseded; deferred: Deferred;
#   anything else (Open, Part done, Started) is open. "Folded into <ID>" says the work lives on in that row: folded
#   while that row is open or deferred, else folded-lost (no such row, or it is finished or folded itself).
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function state(s,   w) {
  w = tolower(trim(s)); sub(/^[*_`]+/, "", w); sub(/[^a-z].*$/, "", w)
  if (w ~ /^(done|released|merged|shipped|fixed)$/) return "done"
  if (w ~ /^(dropped|closed|superseded)$/) return "dropped"
  if (w == "deferred") return "deferred"
  if (w == "folded") return "folded"
  return "open"
}
# textlinks: every "Issue: https://github.com/<owner>/<repo>/issues/<n>" of a text, as <owner>/<repo>#<n>, in order.
function textlinks(g,   t, a, out) {
  out = ""
  while (match(g, /[Ii]ssue: *https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/issues\/[0-9]+/)) {
    t = substr(g, RSTART, RLENGTH); g = substr(g, RSTART + RLENGTH); sub(/^[Ii]ssue: */, "", t)
    split(t, a, "/")
    out = out (out == "" ? "" : " ") a[4] "/" a[5] "#" a[7]
  }
  return out
}
# celllinks: every <owner>/<repo>#<n> of an issue cell, in order.
function celllinks(c,   out) {
  out = ""
  while (match(c, /[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+#[0-9]+/)) {
    out = out (out == "" ? "" : " ") substr(c, RSTART, RLENGTH); c = substr(c, RSTART + RLENGTH)
  }
  return out
}
# both: the links of a, then those of b that a does not hold (letter case ignored, as GitHub names have none).
function both(a, b,   n, p, i) {
  n = split(b, p, " ")
  for (i = 1; i <= n; i++) if (index(" " tolower(a) " ", " " tolower(p[i]) " ") == 0) a = a (a == "" ? "" : " ") p[i]
  return a
}
function first(l) { sub(/ .*/, "", l); return l }
BEGIN { SOH = sprintf("%c", 1) }
/^\|/ {
  line = $0; gsub(/\\\|/, SOH, line)
  n = split(line, f, "|")
  # The delimiter line under the header gives the number of cells of the table that follows.
  cells = n - 1 - (trim(f[n]) == "")
  if (line ~ /^\|[ \t]*:?-+[ \t]*:?[ \t]*\|/) { width = cells; next }
  id = trim(f[2]); gsub(/[*`]/, "", id)
  if (id !~ /^[A-Z][A-Z]?[A-Z]?(-[A-Z][A-Z]?[A-Z]?)?[0-9]+[a-z]?$/) next
  if (scol == "") scol = 8
  if (icol == "") icol = 7
  if (n < scol + 1 || (n == scol + 1 && trim(f[n]) == "")) next
  st = trim(f[scol + 1]); gsub(SOH, "|", st); gap = trim(f[3]); gsub(SOH, "|", gap); gsub(/\t/, " ", gap)
  cell = (icol > 0) ? trim(f[icol + 1]) : ""
  iss = cell; links = ""
  if (cell == "" || cell == "none" || cell == "-") {
    links = textlinks(gap); mark = links
    links = both(links, textlinks(st))
    # A link of the status cell marks only an open row (part done is open), and only when the gap text names none.
    if (mark == "" && state(st) == "open") mark = textlinks(st)
    # A pipe in a cell that is not written \| splits the row into more cells than its table has, so the gap text
    # ends early and the cells after it are shifted: the address is then read from the whole row.
    if (links == "" && width > 0 && cells > width) { all = line; gsub(SOH, "|", all); links = textlinks(all); mark = links }
    if (links != "") iss = first(links)
  } else { links = celllinks(cell); mark = links }
  # The lines are printed at the end: the row a folded row names may come after it.
  count++; ids[count] = id; states[count] = state(st); rest[count] = sprintf("%s\t%s\t%d\t%s\t%s\t%s", iss, st, NR, gap, links, mark)
  if (!(id in known)) known[id] = states[count]
  if (states[count] == "folded") {
    t = st; sub(/^[*_` ]*[A-Za-z]+[*_` ]+([Ii]nto[*_` ]+)?[\[]?/, "", t); sub(/[^A-Z0-9a-z-].*$/, "", t); into[count] = t
  }
}
END {
  for (i = 1; i <= count; i++) {
    s = states[i]
    if (s == "folded" && known[into[i]] != "open" && known[into[i]] != "deferred") s = "folded-lost"
    printf "%s\t%s\t%s\n", ids[i], s, rest[i]
  }
}
