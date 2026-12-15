# convert-links.awk: turns wiki-style links and embeds into relative Markdown links. Run by convert-links.sh.
# Input: two lists of paths from the notes folder (run from inside it), one path per line: every file, then the
# Markdown files to read. With -v dry=1 nothing is written. A changed
# file is written to <tmpdir>/<n> (-v tmpdir=<folder>) and named on a line "C<TAB><n><TAB><file>"; a link with no note on a
# line "U<TAB><file>:<line><TAB><text>"; the totals on "N<TAB><links><TAB><plain><TAB><files>".
# Rules: fenced code and inline code are skipped; a character class such as [[:alpha:]] is not a link; spaces in a
# path become %20; an alias after "|" (or "\|" inside a table) is the link text; "#heading" becomes an anchor of
# lower case words joined by hyphens; a link whose note does not exist, whose name is ambiguous, or whose name
# holds ( ) # or % becomes plain text and is listed.
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function dirof(p) { if (index(p, "/") == 0) return ""; sub(/\/[^\/]*$/, "", p); return p }
function basename(p) { sub(/^.*\//, "", p); return p }
function lcase(s) { return tolower(s) }
function slug(h,   i, ch) {
  h = lcase(trim(h))
  for (i = 1; i <= length(PUNCT); i++) { ch = substr(PUNCT, i, 1); while ((k = index(h, ch)) > 0) h = substr(h, 1, k - 1) substr(h, k + 1) }
  gsub(/ /, "-", h)
  return h
}
# norm: removes "." and ".." parts.
function norm(p,   n, a, i, out, m) {
  n = split(p, a, "/"); m = 0
  for (i = 1; i <= n; i++) {
    if (a[i] == "" || a[i] == ".") continue
    if (a[i] == ".." && m > 0) { m--; continue }
    out[++m] = a[i]
  }
  p = ""
  for (i = 1; i <= m; i++) p = p (i > 1 ? "/" : "") out[i]
  return p
}
function relpath(from, to,   fa, ta, nf, nt, i, c, r) {
  nf = from == "" ? 0 : split(from, fa, "/"); nt = split(to, ta, "/")
  c = 0
  while (c < nf && c < nt - 1 && fa[c + 1] == ta[c + 1]) c++
  r = ""
  for (i = c + 1; i <= nf; i++) r = r "../"
  for (i = c + 1; i <= nt; i++) r = r ta[i] (i < nt ? "/" : "")
  return r
}
function common(a, b,   x, y, n, i, c) {
  n = split(a, x, "/"); split(b, y, "/"); c = 0
  for (i = 1; i <= n; i++) { if (x[i] != y[i]) break; c++ }
  return c
}
# find: the note a link names, as a path in the folder; "" when there is none, "?" when it is ambiguous.
function find(t, dir,   c, i, k, e, cand, n, best, cnt, pick, key, tl, suffix, kk) {
  t = norm(t)
  if (t == "") return ""
  e[1] = ""; e[2] = ".md"
  for (i = 1; i <= 2; i++) {
    for (k = 1; k <= 2; k++) {
      c = (k == 1 && dir != "") ? norm(dir "/" t e[i]) : norm(t e[i])
      if (c in have) return c
      if (lcase(c) in low) return low[lcase(c)]
    }
  }
  key = lcase(basename(t)); tl = lcase(t)
  n = split(byname[key], cand, "\n"); best = -1; cnt = 0; pick = ""
  for (i = 1; i <= n; i++) {
    if (cand[i] == "") continue
    if (index(t, "/")) {
      suffix = lcase(cand[i])
      if (suffix != tl && suffix != tl ".md" && !endswith(suffix, "/" tl) && !endswith(suffix, "/" tl ".md")) continue
    }
    kk = common(dir, dirof(cand[i]))
    if (kk > best) { best = kk; cnt = 1; pick = cand[i] } else if (kk == best) cnt++
  }
  if (cnt == 0) return ""
  return cnt == 1 ? pick : "?"
}
function endswith(s, x) { return length(s) >= length(x) && substr(s, length(s) - length(x) + 1) == x }
function is_image(p) { return lcase(p) ~ /\.(png|jpe?g|gif|svg|webp)$/ }
function load(path,   b) {
  have[path] = 1; low[lcase(path)] = path
  b = lcase(basename(path)); byname[b] = byname[b] "\n" path
  if (b ~ /\.md$/) { sub(/\.md$/, "", b); byname[b] = byname[b] "\n" path }
}
# one link: returns the text that replaces [[...]] or ![[...]]
function convert(embed, inner, file, ln,   parts, i, target, alias, anchor, r, shown, link, dir, name) {
  i = index(inner, "\\|")
  if (i) { alias = trim(substr(inner, i + 2)); target = trim(substr(inner, 1, i - 1)) }
  else if ((i = index(inner, "|"))) { alias = trim(substr(inner, i + 1)); target = trim(substr(inner, 1, i - 1)) }
  else { alias = ""; target = trim(inner) }
  anchor = ""
  if ((i = index(target, "#"))) { anchor = trim(substr(target, i + 1)); target = trim(substr(target, 1, i - 1)) }
  if (target == "") {
    nlinks++; changed = 1
    return "[" (alias != "" ? alias : anchor) "](#" slug(anchor) ")"
  }
  dir = dirof(file)
  r = find(target, dir)
  name = basename(target); sub(/\.md$/, "", name)
  shown = alias != "" ? alias : name (anchor != "" ? " > " anchor : "")
  if (r == "" || r == "?" || r ~ /[()#%]/) {
    nplain++; changed = 1
    printf "U\t%s:%d\t%s\n", file, ln, "[[" inner "]] " (r == "?" ? "names more than one note" : r == "" ? "has no note" : "the name holds a character that cannot be written in a link")
    return shown
  }
  link = relpath(dir, r); gsub(/ /, "%20", link)
  if (anchor != "" && substr(anchor, 1, 1) != "^") link = link "#" slug(anchor)
  nlinks++; changed = 1
  if (embed && is_image(r)) return "![" (alias != "" && alias !~ /^[0-9]+$/ ? alias : basename(r)) "](" link ")"
  return "[" shown "](" link ")"
}
function segment(seg, file, ln,   out, inner, tok, cls) {
  out = ""
  while (match(seg, /!?\[\[[^][]+\]\]/)) {
    tok = substr(seg, RSTART, RLENGTH)
    out = out substr(seg, 1, RSTART - 1)
    seg = substr(seg, RSTART + RLENGTH)
    inner = tok; sub(/^!?\[\[/, "", inner); sub(/\]\]$/, "", inner)
    if (inner ~ /^(:[A-Za-z]+:|\.[A-Za-z]+\.|=[A-Za-z]+=)$/) out = out tok
    else out = out convert(substr(tok, 1, 1) == "!", inner, file, ln)
  }
  return out seg
}
function flush(   i) {
  if (!changed) return
  nfiles++
  if (!dry) {
    tmp = tmpdir "/" nfiles
    printf "" > tmp
    for (i = 1; i <= nl; i++) print buf[i] > tmp
    close(tmp)
  }
  printf "C\t%d\t%s\n", nfiles, cur
}
# span_end: for a code span that opens with a run of backticks at position p, the position after the closing run
# of the same length; 0 when it never closes (then the backtick is plain text).
function span_end(line, p,   n, i, m, rest, base) {
  n = 0
  while (substr(line, p + n, 1) == "`") n++
  i = p + n
  while (i <= length(line)) {
    if (substr(line, i, 1) != "`") { i++; continue }
    m = 0
    while (substr(line, i + m, 1) == "`") m++
    if (m == n) return i + m
    i += m
  }
  return 0
}
# one file: read line by line with getline, so a name with a space needs no care
function process(path,   p, q, r, line, s, mark, out, fence, ln) {
  cur = path; nl = 0; changed = 0; fence = ""; ln = 0
  while ((getline line < path) > 0) {
    ln++
    s = line; sub(/^[ \t]*/, "", s); mark = substr(s, 1, 3)
    if (mark != "```" && mark != "~~~") mark = ""
    if (fence != "") { if (mark == fence) fence = ""; buf[++nl] = line; continue }
    if (mark != "") { fence = mark; buf[++nl] = line; continue }
    out = ""
    while ((p = index(line, "`")) > 0) {
      q = span_end(line, p)
      if (q == 0) {
        r = 0; while (substr(line, p + r, 1) == "`") r++
        out = out segment(substr(line, 1, p - 1), path, ln) substr(line, p, r); line = substr(line, p + r); continue
      }
      out = out segment(substr(line, 1, p - 1), path, ln) substr(line, p, q - p)
      line = substr(line, q)
    }
    buf[++nl] = out segment(line, path, ln)
  }
  close(path)
  flush()
}
BEGIN { PUNCT = "!\"#$%&'()*+,./:;<=>?@[\\]^`{|}~" }
FNR == NR { load($0); next }
{ process($0) }
END { printf "N\t%d\t%d\t%d\n", nlinks, nplain, nfiles }
