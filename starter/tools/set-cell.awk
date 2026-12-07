# set-cell.awk: changes one cell of one row of a list of planned work and prints the whole file.
# -v id=<row ID> -v cell=issue|status; the new text is in the environment variable KIT_VALUE.
#   status: the new text goes first and the old status follows after "Earlier:", so the newest state leads;
#   issue:  the new text replaces the issue cell.
# Exit 3 when the row is not found exactly once (the output is then not used).
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function unesc(s,   out, i) { out = ""; while ((i = index(s, SOH)) > 0) { out = out substr(s, 1, i - 1) "\\|"; s = substr(s, i + 1) } return out s }
BEGIN { SOH = sprintf("%c", 1) }
/^\|/ {
  line = $0; gsub(/\\\|/, SOH, line)
  n = split(line, f, "|")
  rid = trim(f[2]); gsub(/[*`]/, "", rid)
  if (rid == id) {
    hits++
    last = (trim(f[n]) == "") ? n - 1 : n
    new = ENVIRON["KIT_VALUE"]; gsub(/\|/, SOH, new)
    if (cell == "status") { old = trim(f[last]); f[last] = " " new (old == "" ? "" : " Earlier: " old) " " }
    else f[8] = " " new " "
    out = f[1]; for (i = 2; i <= n; i++) out = out "|" f[i]
    $0 = unesc(out)
  }
}
{ print }
END { exit (hits == 1 ? 0 : 3) }
