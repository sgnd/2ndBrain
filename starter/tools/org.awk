# org.awk: reads the tables of ORGANIZATION.md.
# A table row whose first cell is a key (lowercase words joined by dots, with or without backticks) gives that
# key the text of its second cell. Backticks around a value are removed; "\|" in a value is a "|".
# With -v want=<key> it prints that key's value (the last row wins); with no want it prints every key and
# value, separated by a tab, in the order of the file.
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
BEGIN { SOH = sprintf("%c", 1) }
/^\|/ {
  line = $0; gsub(/\\\|/, SOH, line)
  n = split(line, f, "|")
  if (n < 4) next
  k = trim(f[2]); gsub(/`/, "", k)
  if (k !~ /^[a-z][a-z0-9_-]*(\.[a-z0-9_-]+)+$/) next
  v = trim(f[3]); gsub(SOH, "|", v)
  if (v ~ /^`.*`$/) v = substr(v, 2, length(v) - 2)
  if (!(k in val)) order[++cnt] = k
  val[k] = v
}
END {
  if (want != "") { if (want in val) print val[want]; exit }
  for (i = 1; i <= cnt; i++) printf "%s\t%s\n", order[i], val[order[i]]
}
