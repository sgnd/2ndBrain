# now.awk: the rules of now-page.sh for one project. It reads the front page (index.md) of the project and prints
# lines of three kinds, each starting with a letter and a tab:
#   R<TAB>a row of the table of projects
#   W<TAB>a row of the table of what waits for the owner (only when something waits)
#   X<TAB>a problem, as a sentence
# Variables: name, folder (the project's folder, relative to the workspace, for the link and the messages),
# link (the target of the link, already encoded), changed (the day of the newest commit that touched the project's
# notes other than its front page, or empty), today (YYYY-MM-DD; a section may be dated up to a day later). The "## Now" section is the part of the page from that heading to the
# next "## " heading. A field is a line "- Name: text" and runs until the next such line; a wrapped line is joined.
# Only the text of the page is read. The caller sets LC_ALL=C: lengths are counted by character below.
BEGIN {
  FS = "\n"
  need[1] = "State"; need[2] = "Next"; need[3] = "Waits for the owner"
  shown = name; gsub(/[|\[\]]/, "/", shown)
  target = "[" shown "](" link ")"
}
{ sub(/\r$/, "") }
$0 ~ /^## Now[ \t]*$/ { if (++nowheads > 1) twice = 1 }
!insec && !done && $0 ~ /^## Now[ \t]*$/ { insec = 1; found = 1; next }
insec && /^## / { insec = 0; done = 1 }
insec {
  if ($0 ~ /^(<<<<<<<|=======$|>>>>>>>)/) conflict = 1
  if (match($0, /^- [A-Z][A-Za-z ]+:/)) {
    key = substr($0, 3, RLENGTH - 3)
    val = substr($0, RLENGTH + 1)
    if (key in seen) twicekey[key] = 1
    seen[key] = 1
    f[key] = trim(val)
  } else if (key != "" && trim($0) != "") {
    t = trim($0); sub(/^[- ]+/, "", t)
    f[key] = f[key] " " t
  }
}
END {
  if (!found) {
    print "X\tNO NOW SECTION: " folder "/index.md"
    print "R\t| " target " | not written yet | |"
    exit
  }
  if (twice) print "X\tTWO NOW SECTIONS: " folder "/index.md"
  if (conflict) print "X\tCONFLICT MARKERS in the Now section: " folder "/index.md"
  for (k in twicekey) print "X\tFIELD TWICE: " folder "/index.md: " k
  day = f["Updated"]
  if (!validday(day)) print "X\tNO DATE in the Now section: " folder "/index.md"
  else if (today != "" && (day "") > (nextday(today) "")) print "X\tFUTURE DAY: " folder "/index.md says " day ", today is " today
  else if (changed != "" && (changed "") > (day "")) print "X\tSTALE: " folder "/index.md says " day ", its notes changed on " changed
  for (i = 1; i <= 3; i++) if (f[need[i]] == "") print "X\tNO '" need[i] "' in the Now section: " folder "/index.md"
  # The day cell as the others: text after the date may hold links, whose targets would break on this page.
  shownday = day == "" ? "" : cell(day, 220)
  print "R\t| " target " | " cell(f["Next"], 220) " | " shownday " |"
  w = f["Waits for the owner"]
  if (w != "" && tolower(w) !~ /^nothing([.]|$| *[(])/) print "W\t| " target " | " cell(w, 400) " |"
}
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
# A day written YYYY-MM-DD that exists in the calendar.
function validday(d,   y, m, dd, dim) {
  if (d !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) return 0
  y = substr(d, 1, 4) + 0; m = substr(d, 6, 2) + 0; dd = substr(d, 9, 2) + 0
  if (m < 1 || m > 12 || dd < 1) return 0
  dim = substr("312831303130313130313031", 2 * m - 1, 2) + 0
  if (m == 2 && (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0))) dim = 29
  return dd <= dim
}
# The day after a valid day.
function nextday(d,   y, m, dd, dim) {
  y = substr(d, 1, 4) + 0; m = substr(d, 6, 2) + 0; dd = substr(d, 9, 2) + 0
  dim = substr("312831303130313130313031", 2 * m - 1, 2) + 0
  if (m == 2 && (y % 4 == 0 && (y % 100 != 0 || y % 400 == 0))) dim = 29
  if (++dd > dim) { dd = 1; if (++m > 12) { m = 1; y++ } }
  return sprintf("%04d-%02d-%02d", y, m, dd)
}
# The number of characters of a UTF-8 text (the bytes that continue a character are not counted).
function chars(s) { gsub(/[\200-\277]/, "", s); return length(s) }
# One short table cell: link texts without their targets, a pipe turned into a slash, cut at a word. The whole text
# is on the front page.
function cell(s, most,   a, lt, k, run, w, n, out, e) {
  while (match(s, /\[[^]]*\]\([^)]+\)/)) {
    lt = substr(s, RSTART + 1, index(substr(s, RSTART), "]") - 2)
    s = substr(s, 1, RSTART - 1) lt substr(s, RSTART + RLENGTH)
  }
  gsub(/\|/, "/", s); s = trim(s)
  if (chars(s) > most) {
    n = split(s, a, " "); out = ""; e = 0
    for (k = 1; k <= n; k++) {
      e = (k == 1 ? 0 : e + 1) + chars(a[k])
      if (e >= most) break
      out = (k == 1 ? "" : out " ") a[k]
    }
    if (out == "") out = a[1]
    sub(/[,;:(]+$/, "", out)
    s = out
    if (gsub(/`/, "`", out) % 2) s = s "` ..."; else s = s " ..."
  }
  return s == "" ? "not said" : s
}
