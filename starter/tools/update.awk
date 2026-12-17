# update.awk: the decisions of update.sh, one per file of a kit skill. Input: tab-separated tables of "<path>\t<hash>",
# the path relative to the skills folder. -v kitf=<kit> -v recf=<record> -v locf=<local copy> -v hist=<1 when the kit has git history> -v histf=<paths whose
# local hash equals an earlier version in the kit's history> -v cap=<files named per line, default 4>.
# Output lines, tab separated:
#   P <path> <install|replace|remove> <1 when the skill is new here, else 0>   what update.sh does to a file
#   E <path> <edited|both|deleted|added|clash>  what it leaves alone: the person changed it, or it cannot be proven
#                                       untouched (the name differs only in case from another file)
#   N <skill>                           a skill of the person's own has the name of a kit skill: nothing is written there
#   R <path> <hash>                     the new record
#   T <skill> <text>                    one line per skill that is not level (update.sh --check)
#   G <skill>                           a skill that left the kit and is still here: the record remembers it by a line of its own
#   C <skills in the kit> <skills not level>
# A name clash: the record does not know the skill here, and no file of it equals the kit's or any earlier version.
# Rules per file: kit = what the kit holds now, rec = the hash recorded at the last install, loc = the copy here.
#   loc equals kit: level. loc equals rec (or an earlier kit version): untouched, so it follows the kit.
#   Anything else is the person's change and is never overwritten or deleted.
BEGIN { FS = "\t"; if (cap == "") cap = 4 }
function skill(d) { return substr(d, 1, index(d, "/") - 1) }
function rest(d) { return substr(d, index(d, "/") + 1) }
function note(sk, cat, d) {
  if (n[sk, cat]++ < cap) lst[sk, cat] = lst[sk, cat] (n[sk, cat] > 1 ? ", " : "") rest(d)
}
function list(sk, cat,   s) {
  s = lst[sk, cat]
  if (n[sk, cat] > cap) s = s " and " (n[sk, cat] - cap) " more"
  return s
}
function part(sk, cat, label) { if (n[sk, cat] > 0) txt = txt (txt == "" ? "" : "; ") label ": " list(sk, cat) }
FILENAME == kitf { K[$1] = $2; inkit[skill($1)] = 1; next }
FILENAME == recf { R[$1] = $2; next }
FILENAME == locf { L[$1] = $2; next }
FILENAME == histf { H[$1] = 1; next }
END {
  for (d in K) U[d]
  for (d in R) U[d]
  for (d in L) { U[d]; nloc[skill(d)]++ }
  for (d in R) hasrec[skill(d)] = 1
  for (d in L) {                                # a skill of the person's own with a kit skill's name
    sk = skill(d)
    if ((sk in inkit) && !(sk in hasrec) && ((d in K && L[d] == K[d]) || (d in H))) known[sk] = 1
  }
  # Needs the kit's history to tell: a download has none, so there a difference simply counts as edited.
  if (hist == 1) for (sk in inkit) if (sk != "_library" && (nloc[sk] > 0) && !(sk in hasrec) && !(sk in known)) nameclash[sk] = 1
  for (d in L) { lc = tolower(d); nl[lc]++; lname[lc] = d }
  for (d in K) { lc = tolower(d); if ((lc in lname) && lname[lc] != d) clashlc[lc] = 1 }
  for (lc in nl) if (nl[lc] > 1) clashlc[lc] = 1    # names that differ only in case, with something on disk
  for (d in U) {
    sk = skill(d); k = (d in K); r = (d in R); l = (d in L); lc = tolower(d)
    if (!(sk in inkit)) {                       # the skill left the kit: reported, never touched
      if (l) { gone[sk] = 1; if (r) nrec[d] = R[d] }   # a hash only where the tool installed it
      continue
    }
    if (sk in nameclash) continue
    if (lc in clashlc) {                        # cannot be proven: a file system that ignores case would mix them
      if (k || l) { E[d] = "clash"; if (r) nrec[d] = R[d] }
      continue
    }
    if (nloc[sk] == 0) {                        # no copy here at all: install every file
      if (k) { P[d] = "install"; nrec[d] = K[d]; nfresh[sk]++ }
      continue
    }
    if (k) {
      if (!l) {
        if (r) { E[d] = (K[d] == R[d]) ? "deleted" : "both"; nrec[d] = R[d] }
        else { P[d] = "install"; nrec[d] = K[d] }
      } else if (L[d] == K[d]) nrec[d] = K[d]
      else if (r) {
        if (L[d] == R[d]) { P[d] = "replace"; nrec[d] = K[d] }
        else if (K[d] == R[d]) { E[d] = "edited"; nrec[d] = R[d] }
        else { E[d] = "both"; nrec[d] = R[d] }
      } else if (d in H) { P[d] = "replace"; nrec[d] = K[d] }
      else E[d] = "edited"
    } else if (l) {                             # the kit dropped this file
      if (r) { if (L[d] == R[d]) P[d] = "remove"; else { E[d] = "edited"; nrec[d] = R[d] } }
      else if (d in H) P[d] = "remove"
      else E[d] = "added"
    }
  }
  for (d in P) {
    sk = skill(d); print "P\t" d "\t" P[d] "\t" (nfresh[sk] > 0 ? 1 : 0)
    if (nfresh[sk] == 0) note(sk, "behind", d)
  }
  for (d in E) {
    sk = skill(d); print "E\t" d "\t" E[d]
    if (E[d] == "clash") note(sk, "clash", d)
    else if (E[d] == "added") note(sk, "add", d)
    else if (E[d] == "both") note(sk, "both", d)
    else note(sk, "edit", d)
  }
  for (d in nrec) print "R\t" d "\t" nrec[d]
  skills = 0; bad = 0
  for (sk in inkit) {
    if (sk != "_library") skills++
    if (sk in nameclash) { print "N\t" sk; print "T\t" sk "\tname clash (a skill of yours has this name, or every file of your copy of the kit skill was edited; nothing is written there: rename yours, or leave the kit skill out with org.skills_skip)"; bad++; continue }
    if (nloc[sk] == 0) { print "T\t" sk "\tmissing (not installed)"; bad++; continue }
    nb = n[sk, "behind"]; ne = n[sk, "edit"]; nx = n[sk, "both"]; na = n[sk, "add"]; nc = n[sk, "clash"]
    if (nb + ne + nx + na + nc == 0) continue
    state = (nc > 0) ? "clash" : (nx > 0 || (nb > 0 && ne > 0)) ? "both" : ne > 0 ? "edited" : nb > 0 ? "behind" : "extra"
    txt = ""
    part(sk, "clash", "name differs only in case, kept: rename or move your file")
    part(sk, "behind", "kit changed, copy untouched")
    part(sk, "edit", "edited here")
    part(sk, "both", "changed in the kit and here")
    part(sk, "add", "file added here")
    print "T\t" sk "\t" state " (" txt ")"; bad++
  }
  for (sk in gone) { print "G\t" sk; print "T\t" sk "\tgone from the kit (kept: delete or rename the folder yourself)"; bad++ }
  print "C\t" skills "\t" bad
}
