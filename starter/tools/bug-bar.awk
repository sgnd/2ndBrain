# bug-bar.awk: the bar table of bug-count.sh for one product (its rules are in the header of bug-count.sh).
# Input: "<product>\t<repository>\t<key>\t<state>\t<createdAt>\t<closedAt>\t<number>\t<labels, comma separated>".
# -v h=<product> -v bar=<products.<h>.bug_bar> -v plats=<products.<h>.platforms> -v dels=<products.<h>.deliverables> -v delset=<1 when it is set>
#   -v unread=<repositories of h not read whole>.
# Prints the rows of that product; exits 1 with a message on stderr when the bar cannot be read.
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function add(list, n) { return list == "" ? "#" n : list ", #" n }
function verdict(d, b,   o) {
  if (high[d] + med[d] > 0 || low[d] > b) return "over"
  if (nosev[d] != "") return "unknown (no severity: " nosev[d] ")"
  return "under"
}
BEGIN {
  FS = "\t"; np = split("macos windows linux android ios", P, " ")
  for (i = 1; i <= np; i++) isplat[P[i]] = 1
  n = split(bar, item, ",")
  for (i = 1; i <= n; i++) {
    w = split(trim(item[i]), x, /[ \t]+/)
    if (w == 2 && x[1] ~ /^(cli|site|cloud)$/ && x[2] ~ /^[0-9]+$/) { lim[x[1]] = x[2] + 0; continue }
    if (w == 4 && x[1] == "app" && x[2] ~ /^[0-9]+$/ && x[3] == "per" && x[4] == "platform") { lim["app"] = x[2] + 0; continue }
    if (w == 3 && x[1] == "app" && (x[2] in isplat) && x[3] ~ /^[0-9]+$/) { plim[x[2]] = x[3] + 0; continue }
    print "\"" trim(item[i]) "\" is not of the form \"cli 5, app 5 per platform, app ios 3, site 3, cloud 5\"" > "/dev/stderr"; bad = 1; exit 1
  }
  m = split(plats, y, ",")
  for (i = 1; i <= m; i++) {
    p = trim(y[i]); if (p == "") continue
    if (!(p in isplat)) { print "products." h ".platforms names \"" p "\", not one of macos, windows, linux, android, ios" > "/dev/stderr"; bad = 1; exit 1 }
    built["app " p] = 1
  }
  m = split(dels, y, ",")
  for (i = 1; i <= m; i++) {
    w = split(trim(y[i]), x, /[ \t]+/); if (w == 0) continue
    if (w > 2 || x[1] !~ /^(cli|site|cloud)$/ || (w == 2 && x[2] != "rc")) {
      print "products." h ".deliverables names \"" trim(y[i]) "\", not of the form \"cli, site rc, cloud\" (an app is in platforms)" > "/dev/stderr"; bad = 1; exit 1 }
    built[x[1]] = 1; if (w == 2) rc[x[1]] = 1
  }
  hasapp = ("app" in lim); for (p in plim) hasapp = 1
}
$1 != h || toupper($4) != "OPEN" { next }
{
  nl = split($8, lab, ","); nd = 0; sev = ""; rank = 0; delete pl; delete dl; npl = 0; ar = 0
  for (i = 1; i <= nl; i++) {
    l = tolower(trim(lab[i]))
    if (l ~ /^deliverable: *(cli|app|site|cloud)$/) { sub(/^deliverable: */, "", l); if (!(l in dl)) { dl[l] = 1; nd++ } }
    else if (l ~ /^severity: *(high|medium|low)$/) {
      sub(/^severity: */, "", l); r = (l == "high") ? 3 : (l == "medium") ? 2 : 1
      if (r > rank) { rank = r; sev = l } }
    else if (l ~ /^platform: */) { sub(/^platform: */, "", l); if (l in isplat) { pl[l] = 1; npl++ } }
    else if (l ~ /^area: *(pay|sign-in|plan)$/) ar = 1
  }
  if (nd == 0) {
    name = $2; sub(/^.*\//, "", name); name = tolower(name)
    if ($3 ~ /[_-]site$/ || name ~ /-site$/) d = "site"
    else if (name ~ /-apps$/) d = "app"
    else if (name ~ /-cloud$/) d = "cloud"
    else d = "cli"
    dl[d] = 1
  }
  for (d in dl) one(d, $7)
}
# one <deliverable> <number>: counts the bug of the current line for that deliverable.
function one(d, num,   p) {
  if (d == "app" ? !hasapp : !(d in lim)) { out = add(out, num " (" d ", no bar)"); return }
  # Cloud: a high, medium or unlabelled bug counts whatever its area; a low one only with area pay, sign-in or plan.
  if (d == "cloud" && !ar && sev == "low") { out = add(out, num " (cloud low, no area: pay, sign-in or plan)"); return }
  if (d == "app") {
    if (npl == 0) { noplat = add(noplat, num); return }
    for (p in pl) bump("app " p, sev, num)
  } else bump(d, sev, num)
}
function bump(k, s, num) {
  if (s == "high") high[k]++; else if (s == "medium") med[k]++; else if (s == "low") low[k]++
  else nosev[k] = add(nosev[k], num)
  seen[k] = 1
}
# row: prints one row. A deliverable or platform that is not released yet (deliverables set, but it is not in them)
# is "not released yet", whatever its bugs. Else a verdict that is not over becomes unknown when the deliverables are
# not set or a repository of the product was not read whole; one that exists only as a release candidate gets
# " (rc only)".
function row(label, k, b, v) {
  if (delset && !(k in built)) v = "not released yet"
  else if (v != "over") {
    if (!delset) v = "unknown (deliverables not set)"
    else if (unread != "") v = "unknown (repo not read: " unread ")"
  }
  if (k in rc) v = v " (rc only)"
  printf "| %s | %s | %d | %d | %d | %s | %s |\n", h, label, high[k], med[k], low[k], b, v
}
END {
  if (bad) exit 1
  if ("cli" in lim) row("cli", "cli", lim["cli"], verdict("cli", lim["cli"]))
  if (hasapp) for (i = 1; i <= np; i++) {
    p = P[i]; k = "app " p; b = (p in plim) ? plim[p] : (("app" in lim) ? lim["app"] : "")
    if (b == "") {
      # A platform with no bar of its own: its bugs still get a row, never dropped.
      if (!(k in seen)) continue
      v = (high[k] + med[k] > 0) ? "over" : "unknown (no bar for this platform)"
      row("app " p, k, "-", v); continue
    }
    v = verdict(k, b)
    if (v != "over" && noplat != "") v = "unknown (no platform: " noplat ")"
    row("app " p, k, b, v)
  }
  if ("site" in lim) row("site", "site", lim["site"], verdict("site", lim["site"]))
  if ("cloud" in lim) row("cloud", "cloud", lim["cloud"], verdict("cloud", lim["cloud"]))
  if (out != "") printf "%s: outside the bar: %s\n", h, out
}
