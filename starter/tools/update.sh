#!/bin/sh
# update.sh: brings the copies of the kit's skills in your own skills folder level with the kit, and says when they are not.
# Your workspace holds COPIES of the skills. This tool compares them with the kit checkout (org.kit_dir) and a record
# it keeps in the skills folder (.kit-version: the kit commit, one hash per file as installed, the templates last read).
#
# Usage: sh update.sh [--check | --diff | --templates-read] [--dry-run] [--any-branch]
#   (no option)        installs a skill that is missing and updates a file that is untouched since the record.
#                      A file the person changed is never overwritten or deleted: it is named, with the command that shows
#                      the difference. A skill that left the kit is reported, never deleted. Skills of your own, which
#                      are not in the kit, are never touched or reported.
#   --check            changes nothing. One line per skill that is not level (behind, edited, both, missing, gone from the
#                      kit, file added here), a line per template that changed since you last read it, and the
#                      record when it is missing or out of date. Exit 0 level, 1 not level, 2 could not read or usage.
#   --diff             changes nothing; prints, per skill an update would change, the full difference between the version
#                      you have and the kit's (git diff from the recorded commit). Read it before you update: an agent
#                      will obey this text. --check and --dry-run print the command that shows it.
#   --templates-read   records the current AGENTS.example.md and CLAUDE.example.md as read. Templates are never
#                      overwritten: compare them with your own files first (the --check line shows the command).
#   --dry-run          prints what would happen and writes nothing.
#   --any-branch       allows a kit checkout that is not on its default branch.
# Settings in ORGANIZATION.md: org.skills_dir (the folder that holds your skills; required), org.kit_dir (the starter
# folder of the kit checkout; required), org.skills_skip (kit skills to leave out, separated by commas; optional; it also
# silences a skill that left the kit). The file is the one KIT_ORG names, or the one in your configuration folder
# (~/.config/2ndbrain/). One at the top of the repository the tool is run in is refused, because it may be somebody
# else's. Every run prints which file it used, on the error stream.
# The record (the same folder) also installs the library files (README, SPEC, SOURCES, upstream.json, LICENSES) into
# _library/, so the licences travel with the text. A hand-written _library/COMMIT is left alone: the record replaces it.
# The rule behind every choice: when the tool cannot PROVE that a file is untouched, it keeps the file, says so and
# exits 1. A file is replaced or deleted only when its hash equals the recorded one (or an earlier kit version), is
# hashed again right before the change, and its name matches nothing else apart from case. So no backup is needed:
# whatever the tool overwrites is text that Git already keeps in the kit.
# Safe by construction: it never pulls and makes no network call (it says when the checkout is behind its upstream as
# last fetched, and on a tag it names the newest tag, not git pull); it refuses a kit checkout with uncommitted changes
# in skills/ (the record names a real commit) or off its default branch; it refuses a symlink anywhere inside a skill folder and never writes outside the skills folder;
# every file is written beside the target and renamed, so an interrupted run leaves whole files and a rerun finishes.
# Without git history (a download) a difference counts as edited, and the tool says so.
# Needs: git (for a checkout), awk, sed, find, one of sha256sum, shasum or openssl. Exit: 0 done, 1 refused or failed
# (--check: 1 not level), 2 usage error (--check also 2 for a refusal).
set -eu
. "$(dirname "$0")/lib.sh"
tab=$(printf '\t')
mode=update; any_branch=0
usage() { echo "usage: sh update.sh [--check | --diff | --templates-read] [--dry-run] [--any-branch]" >&2; exit 2; }
for a in "$@"; do
  case $a in
    --check) [ "$mode" = update ] || usage; mode=check ;;
    --diff) [ "$mode" = update ] || usage; mode='diff' ;;
    --templates-read) [ "$mode" = update ] || usage; mode=templates ;;
    --dry-run) dry=1 ;;
    --any-branch) any_branch=1 ;;
    *) usage ;;
  esac
done
if [ "$dry" = 1 ] && { [ "$mode" = check ] || [ "$mode" = diff ]; }; then usage; fi
sc=1; if [ "$mode" = check ] || [ "$mode" = diff ]; then sc=2; fi
fail() { echo "$kit_name: $*" >&2; exit "$sc"; }
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-update.XXXXXX"); cur=; lock=
cleanup() { [ -z "$cur" ] || rm -f "$cur"; [ -z "$lock" ] || rmdir "$lock" 2>/dev/null || true; rm -rf "$T"; }
trap cleanup EXIT; trap 'exit 130' INT TERM

# shellcheck disable=SC2088  # "~/" is matched as text on purpose: a value read from the file is not expanded
home_path() { case $1 in "~/"*) printf '%s\n' "$HOME/${1#"~/"}" ;; *) printf '%s\n' "$1" ;; esac; }
sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

if command -v sha256sum >/dev/null 2>&1; then HC=sha256sum
elif command -v shasum >/dev/null 2>&1; then HC="shasum -a 256"
elif command -v openssl >/dev/null 2>&1; then HC="openssl dgst -sha256 -r"
else fail "needs sha256sum, shasum or openssl to compare files"; fi
# hs: the SHA-256 of standard input. hf <file>: of a file (read through standard input, so no name needs care).
# shellcheck disable=SC2086
hs() { _o=$($HC) || return 1; _o=${_o%% *}; printf '%s\n' "${_o#\\}"; }
hf() { hs <"$1"; }
# fh <path> ...: "path TAB hash" for every file under the paths (the paths as given, without a leading ./), hashed in
# batches by one command. A file that cannot be hashed is never skipped: when the number hashed differs from the number
# found, each file is tried alone and the ones that fail go to $T/problems, so the caller refuses.
# shellcheck disable=SC2086
fh() {
  find "$@" -name '*
*' | while IFS= read -r _l; do echo "$_l (a line break in the name)" >>"$T/problems"; done
  find "$@" -type f ! -name .DS_Store ! -name '*.kit-update-tmp' >"$T/fh.list" || echo "$* (cannot be listed)" >>"$T/problems"
  _found=$(wc -l <"$T/fh.list" | tr -d ' ')
  if find "$@" -type f ! -name .DS_Store ! -name '*.kit-update-tmp' -exec $HC {} + >"$T/fh.raw" 2>/dev/null \
     && [ "$(wc -l <"$T/fh.raw" | tr -d ' ')" = "$_found" ] && ! grep -q '^[\\]' "$T/fh.raw"; then
    awk '{ p = substr($0, 67); sub(/^\.\//, "", p); print p "\t" substr($0, 1, 64) }' "$T/fh.raw"
  else
    while IFS= read -r _f; do
      if _h=$(hf "$_f"); then _p=${_f#./}; printf '%s\t%s\n' "$_p" "$_h"; else echo "$_f (cannot be read)" >>"$T/problems"; fi
    done <"$T/fh.list"
  fi
}

# ---- the settings
# Only your own organization file decides where skills come from and go to. One at the top of the repository the tool is
# run in is refused, tracked or not: an unpacked archive, a link or an ignored file can bring one as well as a commit. This
# refusal only tells you; what protects is that KIT_ORG is set here, so lib.sh never looks at the repository.
if [ -z "${KIT_ORG:-}" ]; then
  here=$(org_here); KIT_ORG=$(org_home)
  [ -z "$here" ] || fail "refused: $here is in the repository you are in, and that file would choose what is installed as your skills. Run this from another folder to use $KIT_ORG, or, if you wrote that file yourself, name it: KIT_ORG=$(sq "$here")"
fi
echo "$kit_name: organization file: $KIT_ORG" >&2
sd_raw=$(org org.skills_dir) || exit "$sc"
kd_raw=$(org org.kit_dir) || exit "$sc"
skip_raw=$(org org.skills_skip "") || exit "$sc"
sd_raw=$(home_path "$sd_raw"); kd_raw=$(home_path "$kd_raw")
case $sd_raw in /*) ;; *) fail "org.skills_dir is \"$sd_raw\": write an absolute path" ;; esac
case $kd_raw in /*) ;; *) fail "org.kit_dir is \"$kd_raw\": write an absolute path" ;; esac
[ -d "$sd_raw" ] || fail "org.skills_dir is $sd_raw, which is no folder: create it first, the tool never makes it"
[ -d "$kd_raw" ] || fail "org.kit_dir is $kd_raw, which is no folder: it is the starter folder of your checkout of the kit"
sd=$(cd "$sd_raw" && pwd -P)
kd=$(cd "$kd_raw" && pwd -P)
root=$(cd "$kd/.." && pwd -P)
[ -f "$kit_dir/update.awk" ] || fail "update.awk is missing beside update.sh ($kit_dir): the tool cannot decide anything without it"
[ -d "$root/skills" ] || fail "no skills/ folder beside $kd: org.kit_dir must be the starter folder of a checkout of the kit"
case "$sd/" in "$root/skills/"*) fail "org.skills_dir is the kit's own skills folder: it must be a folder of your own" ;; esac
starter_rel=${kd#"$root"/}
rec=$sd/.kit-version
[ ! -L "$rec" ] || fail "$rec is a symlink: the tool refuses to write through one"
: >"$T/skip.txt"
printf '%s\n' "$skip_raw" | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$' >"$T/skip.txt" || true
while IFS= read -r s; do
  case $s in _library) fail "org.skills_skip names _library: the licences always travel with the text" ;; */*|.*|*..*) fail "org.skills_skip names \"$s\": write skill names only" ;; esac
done <"$T/skip.txt"

# ---- the kit checkout: a real, clean commit on its default branch
have_git=0; commit=none; tag=
if [ -e "$root/.git" ]; then
  command -v git >/dev/null 2>&1 || fail "$root is a checkout of the kit but git is not installed here: without it the tool cannot tell a clean checkout from a changed one"
  top=$(git -C "$root" rev-parse --show-toplevel 2>/dev/null) || fail "git cannot read the checkout at $root: the tool will not treat it as a download"
  [ "$(cd "$top" && pwd -P)" = "$root" ] || fail "$root has a .git that is not the top of its own repository: not supported"
  have_git=1
fi
behind_note=
if [ "$have_git" = 1 ]; then
  git -C "$root" status --porcelain --untracked-files=all -- skills "$starter_rel/AGENTS.example.md" "$starter_rel/CLAUDE.example.md" >"$T/dirty" 2>/dev/null || fail "git status failed in $root"
  [ ! -s "$T/dirty" ] || fail "the kit checkout $root has uncommitted changes in skills/ or the templates: the record must name a real commit. Commit or discard them first"
  commit=$(git -C "$root" rev-parse HEAD 2>/dev/null) || fail "the kit checkout $root has no commit yet"
  tag=$(git -C "$root" describe --tags --exact-match HEAD 2>/dev/null || true)
  cur_branch=$(git -C "$root" symbolic-ref -q --short HEAD 2>/dev/null || true)
  def_branch=$(git -C "$root" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || true); def_branch=${def_branch#origin/}
  if [ -z "$def_branch" ]; then
    if git -C "$root" show-ref --verify -q refs/heads/main; then def_branch=main; else def_branch=master; fi
  fi
  if [ "$any_branch" = 0 ] && [ "$cur_branch" != "$def_branch" ]; then
    fail "the kit checkout is on ${cur_branch:-a detached commit}, not on its default branch $def_branch: check $def_branch out, or give --any-branch"
  fi
  nb=$(git -C "$root" rev-list --count "HEAD..origin/$def_branch" 2>/dev/null || echo 0)
  [ "${nb:-0}" -eq 0 ] || behind_note="the kit checkout is $nb commits behind origin/$def_branch as last fetched: run git -C $(sq "$root") pull, then this again"
  # On a tag or a commit there is no branch to pull.
  if [ -n "$behind_note" ] && [ -z "$cur_branch" ]; then
    behind_note="the kit checkout is at ${tag:-a commit}, not on a branch, and $nb commits behind origin/$def_branch as last fetched: run git -C $(sq "$root") fetch --tags, check out the newest tag (the first line of git -C $(sq "$root") tag -l 'v*' --sort=-v:refname), then this again with --any-branch"
  fi
fi

# ---- the kit's files: <path in the skills folder> TAB <path in the kit>
if [ "$have_git" = 1 ]; then git -C "$root" -c core.quotePath=false ls-files -- skills >"$T/kit.list" || fail "git ls-files failed in $root"
else (cd "$root" && find skills -type f) >"$T/kit.list" || fail "cannot list $root/skills"; fi
if grep -q '["\\]' "$T/kit.list"; then fail "a file name in the kit's skills/ holds a quote or a backslash: not supported"; fi
awk -v skip="$T/skip.txt" 'BEGIN { while ((getline l < skip) > 0) sk[l] = 1 }
  { p = $0; if (substr(p, 1, 7) != "skills/") next
    r = substr(p, 8); i = index(r, "/")
    if (i == 0) { if (r == "README.md" || r == "SPEC.md" || r == "SOURCES.md" || r == "upstream.json") print "_library/" r "\t" p; next }
    nm = substr(r, 1, i - 1)
    if (nm == "LICENSES") { print "_library/" r "\t" p; next }
    if (nm ~ /^[._]/) next
    cnt++; all[cnt] = r; who[cnt] = nm; src[cnt] = p
    if (r == nm "/SKILL.md") has[nm] = 1 }
  END { for (i = 1; i <= cnt; i++) if ((who[i] in has) && !(who[i] in sk)) print all[i] "\t" src[i] }' "$T/kit.list" >"$T/kit.map" || fail "awk failed on the kit's file list"
[ -s "$T/kit.map" ] || fail "no skills found in $root/skills: org.kit_dir must be the starter folder of a checkout of the kit"
: >"$T/problems"
(cd "$root" && fh skills) >"$T/kit.hashes"
if [ -s "$T/problems" ]; then fail "the kit holds a file the tool cannot read or compare ($(head -1 "$T/problems")): nothing was changed"; fi
awk -F'\t' 'FNR == NR { h[$1] = $2; next } { if ($2 in h) print $1 "\t" h[$2]; else print $2 > "/dev/stderr" }' "$T/kit.hashes" "$T/kit.map" >"$T/kit.tsv" 2>"$T/kit.missing" || fail "awk failed on the kit's files"
if [ -s "$T/kit.missing" ]; then fail "the kit holds a symlink or a file that cannot be read at $(head -1 "$T/kit.missing"): not installed"; fi
cut -d/ -f1 "$T/kit.tsv" | LC_ALL=C sort -u >"$T/kitskills.txt" || fail "sort failed"
sed -n 's#^skills/\([^/]*\)/SKILL\.md$#\1#p' "$T/kit.list" >"$T/kitall.txt"
srcof() {
  case $1 in
    _library/LICENSES/*) printf 'skills/LICENSES/%s\n' "${1#_library/LICENSES/}" ;;
    _library/*) printf 'skills/%s\n' "${1#_library/}" ;;
    *) printf 'skills/%s\n' "$1" ;;
  esac
}

# ---- one run at a time
take_lock() {
  [ "$dry" = 0 ] || return 0
  lock=$sd/.kit-update.lock
  if ! mkdir "$lock" 2>/dev/null; then
    _lk=$lock; lock=
    if [ -d "$_lk" ]; then fail "another update.sh seems to be running ($_lk exists): wait for it, or remove that folder if none is"; fi
    fail "cannot make the lock folder $_lk: is $sd writable?"
  fi
}
case $mode in update|templates) take_lock ;; esac

# ---- the record
: >"$T/rec.all"; : >"$T/tmpl.tsv"; have_rec=0; : >"$T/rec.gone"
if [ -e "$rec" ]; then
  [ -f "$rec" ] || fail "$rec is not a file"
  if grep -q "$(printf '\r')" "$rec"; then fail "the record $rec is damaged: it holds CR line ends (a Git setting such as autocrlf changed it). Restore it, or delete it and the next run reads the folder as a first run"; fi
  have_rec=1
  awk 'function bad(m) { printf "line %d: %s\n", NR, m > "/dev/stderr"; exit 1 }
    /^#/ || /^[ \t]*$/ { next }
    /^commit / { next }
    /^gone [^\/]+$/ { p = substr($0, 6); if (p == "." || p == "..") bad("gone " p); print "G\t" p; next }
    /^tag [^ ]+$/ { next }
    /^template [^ ]+ [0-9a-f]+ [^ ]+$/ { if (length($3) != 64) bad("template hash"); print "T\t" $2 "\t" $3 "\t" $4; next }
    /^file / {
      h = substr($0, 6, 64); p = substr($0, 71)
      if (length(h) != 64 || h !~ /^[0-9a-f]+$/ || substr($0, 70, 1) != " " || p == "") bad("file entry")
      if (p ~ /^\// || p !~ /\//) bad("path " p)
      m = split(p, a, "/"); for (i = 1; i <= m; i++) if (a[i] == "" || a[i] == "." || a[i] == "..") bad("path " p)
      print "F\t" p "\t" h; next }
    { bad("unknown line") }' "$rec" >"$T/rec.parsed" || fail "the record $rec is damaged (the line is named above): repair it or delete it, and the next run reads the folder as a first run"
  awk -F'\t' '$1 == "F" { print $2 "\t" $3 }' "$T/rec.parsed" >"$T/rec.all"
  awk -F'\t' '$1 == "G" { print $2 }' "$T/rec.parsed" >"$T/rec.gone"
  awk -F'\t' '$1 == "T" { print $2 "\t" $3 "\t" $4 }' "$T/rec.parsed" >"$T/tmpl.tsv"
fi
# Skipped skills keep their record lines untouched; the rest is compared.
grep -xFf "$T/skip.txt" "$T/rec.gone" >"$T/gone.skipped" || true
grep -vxFf "$T/skip.txt" "$T/rec.gone" >"$T/rec.gone.left" || true
mv -f "$T/rec.gone.left" "$T/rec.gone"
awk -F'\t' -v skip="$T/skip.txt" 'BEGIN { while ((getline l < skip) > 0) sk[l] = 1 }
  { n = $1; sub(/\/.*/, "", n); if (n in sk) print > "'"$T/rec.skipped"'"; else print > "'"$T/rec.tsv"'" }' "$T/rec.all"
[ -f "$T/rec.tsv" ] || : >"$T/rec.tsv"; [ -f "$T/rec.skipped" ] || : >"$T/rec.skipped"

# ---- templates: hashes now against the record
tpl_names="AGENTS.example.md CLAUDE.example.md"
: >"$T/tmpl.now"
for t in $tpl_names; do
  [ -f "$kd/$t" ] || continue
  printf '%s\t%s\n' "$t" "$(hf "$kd/$t")" >>"$T/tmpl.now"
done
tmpl_lines() {   # prints the template lines of --check and update; sets tmpl_changed
  tmpl_changed=0
  while IFS="$tab" read -r t h; do
    old=$(awk -F'\t' -v n="$t" '$1 == n { print $2 "\t" $3 }' "$T/tmpl.tsv")
    if [ -z "$old" ]; then
      say "template $t: no version recorded. After you compared it with your file: sh $(sq "$kit_dir/update.sh") --templates-read"
    elif [ "${old%%"$tab"*}" != "$h" ]; then
      tmpl_changed=$((tmpl_changed + 1)); oc=${old#*"$tab"}
      say "template $t: changed since you last read it (commit $(printf '%s' "$oc" | cut -c1-7))"
      if [ "$oc" != none ] && [ "$have_git" = 1 ]; then echo "    see the difference: git -C $(sq "$root") diff $oc HEAD -- $(sq "$starter_rel/$t")"
      else echo "    no earlier version to show: compare the template with your file by hand"; fi
      echo "    after you compared and took what you want: sh $(sq "$kit_dir/update.sh") --templates-read"
    fi
  done <"$T/tmpl.now"
}

if [ "$mode" = templates ]; then
  [ "$have_rec" = 1 ] || fail "no record at $rec yet: run update.sh once first, then --templates-read"
  awk -F'\t' 'FNR == NR { now[$1] = $2; next } !($1 in now) { print "template " $1 " " $2 " " $3 }' "$T/tmpl.now" "$T/tmpl.tsv" >"$T/tmpl.keep"
  { grep -v '^template ' "$rec" || true; cat "$T/tmpl.keep"
    while IFS="$tab" read -r t h; do echo "template $t $h $commit"; done <"$T/tmpl.now"; } | LC_ALL=C sort >"$T/new.rec"
  if cmp -s "$T/new.rec" "$rec"; then say "templates: already recorded as read"; exit 0; fi
  if [ "$dry" = 1 ]; then say "dry-run: would record $(wc -l <"$T/tmpl.now" | tr -d ' ') templates as read"; exit 0; fi
  cur=$rec.kit-update-tmp; cat "$T/new.rec" >"$cur"; mv -f "$cur" "$rec"; cur=
  say "recorded the templates as read at commit $(printf '%s' "$commit" | cut -c1-7)"
  exit 0
fi

# ---- the local copies: kit skills, skills the record knows, and skills the kit once had
: >"$T/gonehist.txt"
# once_kit <skill>: the kit's history holds a skill of this name.
once_kit() {
  [ "$have_git" = 1 ] || return 1
  git -C "$root" log -1 --format=%H -- "skills/$1/SKILL.md" >"$T/log" || fail "git log failed in $root"
  [ -s "$T/log" ]
}
if [ "$have_git" = 1 ] && [ "$have_rec" = 0 ]; then
  for p in "$sd"/*; do
    [ -d "$p" ] || continue
    n=${p##*/}
    [ "$n" != _library ] || continue
    if grep -qxF -e "$n" "$T/kitall.txt"; then continue; fi
    once_kit "$n" || continue
    if grep -qxF -e "$n" "$T/skip.txt"; then printf '%s\n' "$n" >>"$T/gone.skipped"; else printf '%s\n' "$n" >>"$T/gonehist.txt"; fi
  done
fi
cut -d/ -f1 "$T/rec.skipped" | cat - "$T/gone.skipped" "$T/kitall.txt" >"$T/known.txt"
while IFS= read -r s; do
  if [ "$s" = _library ] || grep -qxF -e "$s" "$T/known.txt" || once_kit "$s"; then continue; fi
  echo "$kit_name: note: org.skills_skip names $s, which is not a skill of the kit" >&2
done <"$T/skip.txt"
{ cat "$T/kitskills.txt"; cut -d/ -f1 "$T/rec.tsv"; cat "$T/rec.gone" "$T/gonehist.txt"; } | LC_ALL=C sort -u >"$T/names.txt" || fail "sort failed"
: >"$T/loc.tsv"; : >"$T/problems"; : >"$T/stale"; comm_note=0
while IFS= read -r nm; do
  p=$sd/$nm
  if [ -L "$p" ]; then echo "$nm (a symlink)" >>"$T/problems"; continue; fi
  [ -e "$p" ] || continue
  if [ ! -d "$p" ]; then echo "$nm (not a folder)" >>"$T/problems"; continue; fi
  find "$p" -type l | while IFS= read -r l; do echo "${l#"$sd"/} (a symlink)" >>"$T/problems"; done || true
  find "$p" -type f -name '*.kit-update-tmp' >>"$T/stale"
  (cd "$sd" && fh "./$nm") >"$T/loc.one"
  awk -F'\t' '$1 != "_library/COMMIT"' "$T/loc.one" >>"$T/loc.tsv"
done <"$T/names.txt"
if [ -s "$T/problems" ]; then
  while IFS= read -r l; do echo "$kit_name: refused: $sd/${l#"$sd"/}" >&2; done <"$T/problems"
  fail "the skills folder holds a symlink or a file the tool cannot read or compare: nothing was changed. A file that cannot be proven untouched is never replaced. Replace each symlink with a real file, or make the file readable"
fi
[ ! -f "$sd/_library/COMMIT" ] || comm_note=1

# ---- earlier versions of a file in the kit's history: a first run reads an old copy as untouched
: >"$T/hist.tsv"
awk -F'\t' -v kitf="$T/kit.tsv" -v recf="$T/rec.tsv" 'BEGIN { while ((getline l < kitf) > 0) { split(l, a, "\t"); K[a[1]] = a[2] }
    while ((getline l < recf) > 0) { split(l, a, "\t"); R[a[1]] = 1 } }
  { if (!($1 in R) && K[$1] != $2) print }' "$T/loc.tsv" >"$T/cand.tsv" || fail "awk failed on the local files"
hist_note=
if [ -s "$T/cand.tsv" ]; then
  if [ "$have_git" = 1 ]; then
    if [ "$(git -C "$root" rev-parse --is-shallow-repository 2>/dev/null || true)" = true ]; then hist_note="the kit checkout is a shallow clone: older versions of a file are only known as far back as it reaches"; fi
    while IFS="$tab" read -r dst lh; do
      src=$(srcof "$dst")
      git -C "$root" log --full-history --format=%H -- "$src" >"$T/log" || fail "git log failed in $root"
      while IFS= read -r c; do
        git -C "$root" cat-file -e "$c:$src" 2>/dev/null || continue
        [ "$(git -C "$root" cat-file blob "$c:$src" | hs)" = "$lh" ] && { printf '%s\n' "$dst" >>"$T/hist.tsv"; break; }
        :
      done <"$T/log"
    done <"$T/cand.tsv"
  else hist_note="no git history here (a download of the kit): a file that differs from the kit counts as edited"; fi
fi

# ---- decide (to a file, so that a failure is seen and never read as "level")
awk -v hist="$have_git" -v kitf="$T/kit.tsv" -v recf="$T/rec.tsv" -v locf="$T/loc.tsv" -v histf="$T/hist.tsv" -f "$kit_dir/update.awk" \
  "$T/kit.tsv" "$T/rec.tsv" "$T/loc.tsv" "$T/hist.tsv" >"$T/out.raw" || fail "update.awk failed: nothing was decided and nothing was changed"
grep -q "^C$tab" "$T/out.raw" || fail "update.awk gave no verdict: nothing was decided and nothing was changed"
LC_ALL=C sort "$T/out.raw" >"$T/out.tsv" || fail "sort failed"
# The record as it would be written.
{ echo "# Written by update.sh: the kit commit, one hash per installed file, the templates last read. Do not edit."
  echo "commit $commit"; [ -z "$tag" ] || echo "tag $tag"
  awk -F'\t' '$1 == "R" { print "file " $3 " " $2 } $1 == "G" { print "gone " $2 }' "$T/out.tsv"
  awk -F'\t' '{ print "file " $2 " " $1 }' "$T/rec.skipped"
  sed 's/^/gone /' "$T/gone.skipped"
  awk -F'\t' '{ print "template " $1 " " $2 " " $3 }' "$T/tmpl.tsv"; } >"$T/new.unsorted" || fail "cannot build the record"
LC_ALL=C sort "$T/new.unsorted" >"$T/new.rec" || fail "sort failed"
grep -E '^(file|gone) ' "$T/new.rec" >"$T/new.files" || true
if [ "$have_rec" = 1 ]; then grep -E '^(file|gone) ' "$rec" | LC_ALL=C sort >"$T/old.files" || true; else : >"$T/old.files"; fi
rec_ok=0; if [ "$have_rec" = 1 ] && cmp -s "$T/new.files" "$T/old.files"; then rec_ok=1; fi
nkit=$(awk -F'\t' '$1 == "C" { print $2 }' "$T/out.tsv"); nbad=$(awk -F'\t' '$1 == "T" { n++ } END { print n + 0 }' "$T/out.tsv")
nplan_unproven=$(awk -F'\t' '($1 == "E" && $3 == "clash") || $1 == "N" { n++ } END { print n + 0 }' "$T/out.tsv")
[ -z "$hist_note" ] || [ "$have_rec" = 1 ] || echo "$kit_name: note: $hist_note"

# Where to read a change before it is applied: derived from the same plan the update executes (the P lines), so
# what is shown is what is written: each planned file, your copy first and the kit's second.
awk -F'\t' '$1 == "P" { n = $2; sub(/\/.*/, "", n); print n "\t" $2 "\t" $3 "\t" $4 }' "$T/out.tsv" >"$T/changes.tsv" || fail "awk failed"
cut -f1,4 "$T/changes.tsv" | LC_ALL=C sort -u >"$T/changed.tsv"
side() { if [ -e "$2" ]; then printf '%s' "$(sq "$2")"; else printf '/dev/null'; fi; }
show_cmds() {
  while IFS="$tab" read -r sk fresh; do
    if [ "$fresh" = 1 ]; then
      say "$sk: a new skill: read all of it before you install it, an agent will obey this text: $(sq "$root/skills/$sk")"
      continue
    fi
    say "$sk: read the change before you update, an agent will obey this text:"
    awk -F'\t' -v s="$sk" '$1 == s { print $2 "\t" $3 }' "$T/changes.tsv" | while IFS="$tab" read -r dst act; do
      kitf=$root/$(srcof "$dst")
      if [ "$act" = remove ]; then kitf=/dev/null; fi
      echo "    diff -u $(side x "$sd/$dst") $(side x "$kitf")"
    done
  done <"$T/changed.tsv"
}
show_diffs() {
  while IFS="$tab" read -r sk fresh; do
    echo "== $sk"
    awk -F'\t' -v s="$sk" '$1 == s { print $2 "\t" $3 }' "$T/changes.tsv" | while IFS="$tab" read -r dst act; do
      kitf=$root/$(srcof "$dst"); loc=$sd/$dst
      [ "$act" != remove ] || kitf=/dev/null
      [ -e "$loc" ] || loc=/dev/null
      diff -u "$loc" "$kitf" || true
    done
  done <"$T/changed.tsv"
}

if [ "$mode" = diff ]; then
  if [ -s "$T/changed.tsv" ]; then show_diffs; else say "nothing would change"; fi
  exit 0
fi

if [ "$mode" = check ]; then
  awk -F'\t' '$1 == "T" { print $2 ": " $3 }' "$T/out.tsv" | while IFS= read -r l; do say "$l"; done
  show_cmds
  tmpl_lines
  if [ "$rec_ok" = 0 ]; then
    if [ "$have_rec" = 0 ]; then say "record: $rec does not exist: run update.sh to write it"
    else say "record: $rec is out of date: run update.sh to write it"; fi
  fi
  [ -z "$behind_note" ] || say "note: $behind_note"
  [ "$comm_note" = 0 ] || say "note: _library/COMMIT is replaced by the record .kit-version: delete it when you like"
  if [ "$nbad" -eq 0 ] && [ "$rec_ok" = 1 ] && [ "$tmpl_changed" -eq 0 ]; then
    say "level: $nkit skills and the library match the kit at commit $(printf '%s' "$commit" | cut -c1-7)"; exit 0
  fi
  say "not level: $nbad of $nkit skills (and the library) differ: sh $(sq "$kit_dir/update.sh") brings them level, edited files are named and kept"
  exit 1
fi

# ---- update: removals first, then writes; each file is proven untouched again right before it changes
say_do() { if [ "$dry" = 1 ]; then say "dry-run: would $1"; else say "$2"; fi; }
keep() { printf '%s\t%s\n' "$1" "$2" >>"$T/kept.tsv"; }
lochash() { awk -F'\t' -v d="$1" '$1 == d { print $2; exit }' "$T/loc.tsv"; }
: >"$T/done.tsv"; : >"$T/kept.tsv"
awk -F'\t' '$1 == "P" && $3 == "remove" { print $2 }' "$T/out.tsv" >"$T/plan.remove"
awk -F'\t' '$1 == "P" && $3 != "remove" { print $2 "\t" $3 "\t" $4 }' "$T/out.tsv" >"$T/plan.write"
if [ "$dry" = 1 ]; then
  awk -F'\t' '$1 == "P" { print $2 "\t" $3 "\t" $4 }' "$T/out.tsv" >"$T/done.tsv"
else
  while IFS= read -r f; do [ -z "$f" ] || rm -f "$f"; done <"$T/stale"
  while IFS= read -r dst; do
    to=$sd/$dst
    if [ -L "$to" ] || [ "$(hf "$to" 2>/dev/null || echo unreadable)" != "$(lochash "$dst")" ]; then
      keep "$dst" "changed while the tool ran, so it was not deleted"; continue
    fi
    rm -f "$to"
    p=${to%/*}; top=$sd/${dst%%/*}
    while [ "$p" != "$top" ] && rmdir "$p" 2>/dev/null; do p=${p%/*}; done
    printf '%s\tremove\t0\n' "$dst" >>"$T/done.tsv"
  done <"$T/plan.remove"
  while IFS="$tab" read -r dst act fresh; do
    to=$sd/$dst; blocked=
    p=${to%/*}
    while [ "$p" != "$sd" ] && [ -z "$blocked" ]; do
      if { [ -e "$p" ] || [ -L "$p" ]; } && { [ -L "$p" ] || [ ! -d "$p" ]; }; then blocked="${p#"$sd"/} is a file or link of yours, in the way"; fi
      p=${p%/*}
    done
    if [ -z "$blocked" ] && { [ -d "$to" ] || [ -L "$to" ]; }; then blocked="a folder or link of yours is in the way"; fi
    if [ -z "$blocked" ] && [ "$act" = install ] && [ -e "$to" ]; then blocked="something is already there under this name (a file spelled differently, or one that appeared while the tool ran)"; fi
    if [ -n "$blocked" ]; then keep "$dst" "$blocked"; continue; fi
    want=$(awk -F'\t' -v d="$dst" '$1 == d { print $2; exit }' "$T/kit.tsv")
    mkdir -p "${to%/*}" || fail "cannot make the folder for $dst: nothing more written, run it again"
    cur=$to.kit-update-tmp
    cp "$root/$(srcof "$dst")" "$cur" || fail "cannot write $to: nothing more written, run it again"
    if [ "$(hf "$cur")" != "$want" ]; then rm -f "$cur"; cur=; fail "the kit file for $dst changed while it was copied: nothing more written, run it again"; fi
    if [ "$act" = replace ]; then
      if [ "$(hf "$to" 2>/dev/null || echo unreadable)" != "$(lochash "$dst")" ] || [ -L "$to" ]; then
        rm -f "$cur"; cur=; keep "$dst" "changed while the tool ran, so it was not replaced"; continue
      fi
    elif [ -e "$to" ] || [ -L "$to" ]; then
      rm -f "$cur"; cur=; keep "$dst" "appeared while the tool ran, so it was not overwritten"; continue
    fi
    mv -f "$cur" "$to"; cur=
    printf '%s\t%s\t%s\n' "$dst" "$act" "$fresh" >>"$T/done.tsv"
  done <"$T/plan.write"
fi
awk -F'\t' -v cap=4 '{ sk = substr($1, 1, index($1, "/") - 1); r = substr($1, index($1, "/") + 1)
    if ($2 == "remove") k = "remove"; else if ($3 == 1) { fresh[sk]++; next } else k = "update"
    c[sk, k]++; sks[sk, k] = 1; sn[sk] = 1
    if (c[sk, k] <= cap) l[sk, k] = l[sk, k] (c[sk, k] > 1 ? ", " : "") r }
  END { for (s in fresh) print s "\tinstall\t" fresh[s]
        for (key in sks) { split(key, a, SUBSEP); w = l[key]; if (c[key] > cap) w = w " and " (c[key] - cap) " more"; print a[1] "\t" a[2] "\t" w } }' "$T/done.tsv" | LC_ALL=C sort | while IFS="$tab" read -r sk verb what; do
  case $verb in
    install) pl=s; [ "$what" != 1 ] || pl=; say_do "install $sk ($what file$pl)" "installed $sk ($what file$pl)" ;;
    update) say_do "update $sk: $what" "updated $sk: $what" ;;
    remove) say_do "remove from $sk: $what (the kit dropped it)" "removed from $sk: $what (the kit dropped it)" ;;
  esac
done
nkept=$(awk -F'\t' '$1 == "E" && $3 != "clash" && $3 != "added" { n++ } END { print n + 0 }' "$T/out.tsv")
awk -F'\t' '$1 == "E" { print $2 "\t" $3 }' "$T/out.tsv" | while IFS="$tab" read -r dst why; do
  case $why in
    edited) echo "$kit_name: kept $dst: edited here. See the difference: diff -u $(sq "$sd/$dst") $(sq "$root/$(srcof "$dst")")" ;;
    both) echo "$kit_name: kept $dst: changed in the kit and here. See the difference: diff -u $(sq "$sd/$dst") $(sq "$root/$(srcof "$dst")")" ;;
    deleted) echo "$kit_name: kept $dst: you deleted it here. To take the kit's copy again, copy $(sq "$root/$(srcof "$dst")") back" ;;
    added) echo "$kit_name: left $dst: a file of yours inside a kit skill" ;;
    clash) echo "$kit_name: kept $dst: its name differs only in case from another file of this skill, and a file system that ignores case would mix them. Rename or move your file (to the kit's spelling, or away) by hand, then run this again" ;;
  esac
done
awk -F'\t' '$1 == "N" { print $2 }' "$T/out.tsv" | while IFS= read -r sk; do
  say "$sk: name clash: either a skill of yours has the name of a kit skill, or every file of your copy of the kit skill was edited: no file of it matches any version of the kit, so nothing was written there. To see how it differs: diff -ru $(sq "$sd/$sk") $(sq "$root/skills/$sk"). Rename your folder, or leave the kit skill out with org.skills_skip in your organization file"
done
nruntime=$(wc -l <"$T/kept.tsv" | tr -d ' ')
while IFS="$tab" read -r dst why; do echo "$kit_name: kept $dst: $why"; done <"$T/kept.tsv"
if [ "$nkept" -gt 0 ]; then
  echo "$kit_name: an edited file is never overwritten. A change that helps everyone belongs in the kit: change it there, merge, then run this again, never in the copy. A skill of your own goes under another name."
fi
awk -F'\t' '$1 == "T" && $3 ~ /^gone/ { print $2 }' "$T/out.tsv" | while IFS= read -r g; do say "$g: gone from the kit, kept in your folder: delete or rename it when you no longer want it"; done
if [ "$dry" = 1 ]; then show_cmds; fi
tmpl_lines
[ -z "$behind_note" ] || say "note: $behind_note"
[ "$comm_note" = 0 ] || say "note: _library/COMMIT is replaced by the record .kit-version: delete it when you like"
unproven=$((nplan_unproven + nruntime))
if [ "$dry" = 1 ]; then
  say "dry-run: nothing written"
  [ "$unproven" -eq 0 ] || exit 1
  exit 0
fi
# A file kept while the tool ran stays as the record had it.
if [ -s "$T/kept.tsv" ]; then
  awk -F'\t' -v keptf="$T/kept.tsv" -v recf="$T/rec.tsv" 'FILENAME == keptf { k[$1] = 1; next } FILENAME == recf { r[$1] = $2; next }
    { if ($0 ~ /^file /) { p = substr($0, 71); if (p in k) next } print }
    END { for (p in k) if (p in r) print "file " r[p] " " p }' "$T/kept.tsv" "$T/rec.tsv" "$T/new.rec" >"$T/new.unsorted" || fail "cannot fix the record"
  LC_ALL=C sort "$T/new.unsorted" >"$T/new.rec" || fail "sort failed"
fi
if [ ! -e "$rec" ] || ! cmp -s "$T/new.rec" "$rec"; then
  cur=$rec.kit-update-tmp; cat "$T/new.rec" >"$cur"; mv -f "$cur" "$rec"; cur=
  say "recorded commit $(printf '%s' "$commit" | cut -c1-7) in $rec"
fi
say "done: $nkit skills; $nkept file(s) kept for you to decide; $unproven that could not be proven untouched"
[ "$unproven" -eq 0 ] || exit 1
