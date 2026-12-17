# layout.awk: the rules of check-kit.sh --layout. Reads lines "<type><TAB><path>" and prints one hit per line,
# "<path>: <rule>". Type d is a folder, f a file, x a folder or file the workspace names itself in .layout-extra:
# neither it nor anything under it is a hit. Paths are relative to the workspace. Nothing but names is read.
# The shape is written in docs/layout-owners-products.md; the word lists below are the same lists.
BEGIN {
  FS = "\t"
  list("work notes raw-archive", top)
  list("personal business clients", group)
  list("inbox tools audits machine", worktop)
  list("minutes inbox ideas trash", notestop)
  list("rules memory skills home", machine)
  list("handover operations research plans audits", shared)
  list("planned-work plans research pre-mortem archive", kind)
  list("README.md AGENTS.md CLAUDE.md MEMORY.md PROJECT.md OPERATIONS.md", caps)
  NAME = "name must be lower case with hyphens, no blanks or underscores"
  LOOSE = "only index.md may sit here: put the file in a folder of its kind"
}
function list(s, set,   a, n, i) { n = split(s, a, " "); for (i = 1; i <= n; i++) set[a[i]] = 1 }
function badname(nm) { return nm !~ /^[a-z0-9][a-z0-9.-]*$/ && !(nm in caps) }
function emit(path, msg,   q, i) {
  q = path
  while (q != "") {
    if (q in extra) return
    i = match(q, /\/[^\/]*$/)
    if (!i) break
    q = substr(q, 1, i - 1)
  }
  print path ": " msg
}
$1 == "x" { extra[$2] = 1; next }
{
  t = $1; path = $2; n = split(path, p, "/"); name = p[n]
  if (t == "l") { files[path] = 1; emit(path, "a symbolic link is not checked: use a real folder or file"); next }
  if (t == "d") dirs[path] = 1
  else {
    files[path] = 1
    if (name ~ /\.md$/) { d = path; sub(/\/[^\/]*$/, "", d); hasmd[d] = 1 }
  }
  if (n == 1) { if (t == "d" && !(name in top)) emit(path, "unknown top-level folder (allowed: work, notes, raw-archive)"); next }
  if (p[1] == "notes") {
    if (n == 2 && t == "d" && !(name in notestop) && !(name in group)) emit(path, "unknown folder here (allowed: minutes, inbox, ideas, trash, personal, business, clients)")
    if (p[2] in group) {
      # E is the depth of what sits directly in the owner: a product, a shared folder or index.md. The group
      # personal has no owner level: its products sit directly in it. A note is one level below a kind (a shared
      # folder: one level below it); what is inside a note's own folder keeps its names.
      E = (p[2] == "personal") ? 3 : 4
      lim = (n > E && (p[E] in shared)) ? E + 1 : E + 2
      if (n <= lim && (t == "d" || name ~ /\.md$/) && badname(name)) emit(path, NAME)
      if (t == "f" && n >= 3 && n <= E && name != "index.md") emit(path, LOOSE)
      if (n == E + 1 && !(p[E] in shared)) {
        if (t == "f" && name != "index.md") emit(path, LOOSE)
        if (t == "d" && !(name in kind)) emit(path, "unknown kind in a product (allowed: planned-work, plans, research, pre-mortem, archive)")
      }
    } else if (n <= 3 && (t == "d" || name ~ /\.md$/) && badname(name)) emit(path, NAME)
  } else if (p[1] == "work") {
    if (n == 2 && t == "d" && !(name in worktop) && !(name in group)) emit(path, "unknown folder here (allowed: inbox, tools, audits, machine, personal, business, clients)")
    if (p[2] in group) { if (n >= 3 && n <= ((p[2] == "personal") ? 3 : 4) && badname(name)) emit(path, NAME) }
    else if (p[2] == "machine") {
      if (n == 3 && t == "d" && !(name in machine)) emit(path, "unknown folder here (allowed: rules, memory, skills, home)")
      if (n == 4 && t == "f" && (p[3] == "rules" || p[3] == "memory") && badname(name)) emit(path, NAME)
    }
  }
}
END {
  for (d in dirs) {
    if (substr(d, 1, 6) != "notes/" || d == "notes/trash") continue
    depth = split(d, q, "/")
    if (q[2] in group) E = (q[2] == "personal") ? 3 : 4; else E = 2
    if ((depth <= E || (d in hasmd)) && !((d "/index.md") in files)) emit(d, "no index.md in this folder")
  }
}
