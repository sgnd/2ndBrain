#!/bin/sh
# layout.test.sh: check-kit.sh --layout, the check that a workspace has the shape of starter/workspace. Each case
# copies the shipped skeleton into a temporary folder, breaks one thing and compares the exit code and the hit.
# The first cases check the shipped skeleton itself: it must give 0 hits.
# Usage: sh starter/tools/tests/layout.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; the skeleton is the folder workspace/ beside it.
# Needs: awk, find, sed. Ends with "layout: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
skel=$(cd "$tools/../workspace" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-layout-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
ok=0; bad=0; OUT=
fail() { bad=$((bad + 1)); echo "FAIL: $1"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; }
# t <name> <want exit> <want text or -> <command ...>
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); rc=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$rc" = "$want" ] && { [ "$text" = - ] || [ "$has" = 1 ]; }; then ok=$((ok + 1))
  else fail "$name (exit $rc, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi
}
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }
ck="$tools/check-kit.sh"; W=$T/ws; O=notes/business/example-company; P=notes/personal/example-product; K=work/personal/example-product
# fresh: a new copy of the skeleton in $W.
# The skeleton has no AGENTS.md (fill-template.sh makes it), so a plain one stands in.
fresh() { rm -rf "${W:?}"; mkdir -p "$W"; cp -R "${skel:?}/." "${W:?}"; printf '# AGENTS\n' >"$W/AGENTS.md"; }
# layout: runs the check on $W.
layout() { sh "$ck" --layout "$W"; }

t "layout: a folder is required" 2 "usage:" sh "$ck" --layout
t "layout: a missing folder is a hit" 1 "no such folder" sh "$ck" --layout "$T/none"
t "layout: the shipped skeleton lacks only the AGENTS.md that fill-template.sh makes" 1 "AGENTS.md: required file missing" sh "$ck" --layout "$skel"
t "layout: and nothing else is missing" 1 "exempt: 1 hits" sh "$ck" --layout "$skel"
fresh; rm "${W:?}/AGENTS.md"
KIT_ORG="$tools/../ORGANIZATION.example.md" sh "$tools/fill-template.sh" "$tools/../AGENTS.example.md" "$W/AGENTS.md" >/dev/null 2>&1
t "layout: the skeleton with the filled template has 0 hits" 0 "0 hits" layout

fresh
t "layout: a copy of the skeleton has 0 hits" 0 "0 hits" layout

# The check must not fail open.
fresh; mkdir "$W/extras"; cp -R "${tools:?}" "${T:?}/tools2"; rm "${T:?}/tools2/layout.awk"
t "layout: without layout.awk the check fails" 1 "layout.awk" sh "$T/tools2/check-kit.sh" --layout "$W"
absent "layout: and does not say 0 hits" "0 hits"

# Required files and folders.
for p in AGENTS.md README.md notes/index.md notes/trash/index.md work/machine/global-rules.md work/machine/memory/MEMORY.md; do
  fresh; rm "${W:?}/$p"
  t "layout: missing file $p" 1 "$p: required file missing" layout
done
for p in notes/minutes notes/inbox notes/ideas notes/trash work/inbox work/tools work/machine/rules work/machine/memory work/machine/skills; do
  fresh; rm -r "${W:?}/$p"
  t "layout: missing folder $p" 1 "$p: required folder missing" layout
done

# index.md.
fresh; rm "${W:?}/$P/index.md"
t "layout: a product without index.md" 1 "$P: no index.md in this folder" layout
fresh; mkdir -p "$W/$P/plans"; printf '# a plan\n' >"$W/$P/plans/2026-01-15-a-plan.md"
t "layout: a folder that holds notes needs index.md" 1 "$P/plans: no index.md in this folder" layout
printf '# Plans\n' >"$W/$P/plans/index.md"
t "layout: with its index.md the folder passes" 0 "0 hits" layout
fresh; mkdir -p "$W/$P/research/2026-01-15-deep/data"; printf '# x\n' >"$W/$P/research/2026-01-15-deep/data/a.md"
printf '# Research\n' >"$W/$P/research/index.md"; printf '# Deep\n' >"$W/$P/research/2026-01-15-deep/index.md"
t "layout: a deep folder with notes needs index.md too" 1 "$P/research/2026-01-15-deep/data: no index.md" layout
fresh; mkdir -p "$W/$O/handover"; printf '# Handovers\n' >"$W/$O/handover/index.md"
for k in operations research audits; do mkdir -p "$W/$O/$k"; printf '# %s\n' "$k" >"$W/$O/$k/index.md"; done
t "layout: the folders an owner shares pass" 0 "0 hits" layout

# Kinds inside a product, loose files.
fresh; mkdir -p "$W/$P/stuff"
t "layout: an unknown kind in a product" 1 "$P/stuff: unknown kind in a product" layout
fresh; for k in planned-work plans research pre-mortem archive; do mkdir -p "$W/$P/$k"; done
t "layout: the five kinds pass" 0 "0 hits" layout
fresh; printf '# todo\n' >"$W/$P/todo.md"
t "layout: a loose file in a product" 1 "$P/todo.md: only index.md may sit here" layout
fresh; printf '# todo\n' >"$W/$O/todo.md"
t "layout: a loose file in an owner folder" 1 "$O/todo.md: only index.md may sit here" layout

# A product under an owner of a group that has owners; kinds sit one level deeper than in personal.
fresh; mkdir -p "$W/$O/example-product/stuff"; printf '# Product\n' >"$W/$O/example-product/index.md"
t "layout: an unknown kind in a product of an owner" 1 "$O/example-product/stuff: unknown kind" layout
fresh; mkdir -p "$W/$O/example-product/plans"; printf '# Product\n' >"$W/$O/example-product/index.md"
t "layout: a product of an owner with a kind passes" 0 "0 hits" layout
fresh; mkdir -p "$W/$P/plans/2026-01-15-bundle/Some Dir"; printf '# Plans\n' >"$W/$P/plans/index.md"
printf '# Plan\n' >"$W/$P/plans/2026-01-15-bundle/index.md"; printf '# x\n' >"$W/$P/plans/2026-01-15-bundle/Some Dir/index.md"
printf 'x\n' >"$W/$P/plans/2026-01-15-bundle/Run_It.sh"; printf 'x\n' >"$W/$P/plans/Other_Script.py"
t "layout: what is inside a note's own folder, and a file that is no note, keep their names" 0 "0 hits" layout
fresh; mkdir -p "$W/$P/plans/Bad Bundle"; printf '# Plans\n' >"$W/$P/plans/index.md"; printf '# x\n' >"$W/$P/plans/Bad Bundle/index.md"
t "layout: the folder of a note is named like a note" 1 "$P/plans/Bad Bundle: name must be lower case" layout

# Unknown folders.
fresh; mkdir "$W/extras"
t "layout: an unknown top-level folder" 1 "extras: unknown top-level folder" layout
fresh; mkdir "$W/notes/misc"
t "layout: an unknown folder in notes" 1 "notes/misc: unknown folder here" layout
fresh; mkdir "$W/work/misc"
t "layout: an unknown folder in work" 1 "work/misc: unknown folder here" layout
fresh; mkdir "$W/work/machine/extra"
t "layout: an unknown folder in work/machine" 1 "work/machine/extra: unknown folder here" layout
fresh; mkdir "$W/raw-archive"; mkdir "$W/.obsidian" "$W/.claude"; printf 'x\n' >"$W/.obsidian/Bad Name.json"
t "layout: raw-archive and hidden folders are no hit" 0 "0 hits" layout

# The workspace's own extra folders, with the reason.
fresh; mkdir "$W/extras" "$W/notes/misc"
printf '%s\n' '# folders this workspace adds to the template' 'extras: raw exports, kept outside the notes' 'notes/misc: the old notes, until they are sorted' >"$W/.layout-extra"
t "layout: folders named in .layout-extra are no hit" 0 "0 hits" layout
printf '%s\n' 'extras' >"$W/.layout-extra"
t "layout: an extra folder without a reason is a hit" 1 ".layout-extra:1: no reason" layout
printf '%s\n' 'extras:' >"$W/.layout-extra"
t "layout: an empty reason is a hit" 1 ".layout-extra:1: no reason" layout

# .layout-extra cannot hide the trees, and it says how much it hides.
for x in notes work . ../x notes/nothing-here; do
  fresh; mkdir "$W/extras"; printf '%s\n' "$x: a reason" >"$W/.layout-extra"
  t "layout: .layout-extra may not name $x" 1 ".layout-extra:1:" layout
done
fresh; mkdir "$W/extras"; printf '%s\n' 'extras: a reason' >"$W/.layout-extra"
t "layout: the summary counts the exemptions" 0 "1 exempt" layout
fresh; mkdir "$W/notes/export" "$W/texts"; printf '%s\n' 'notes/export: a reason' 'texts: a reason' >"$W/.layout-extra"
t "layout: a folder that starts or ends with t can be listed" 0 "0 hits" layout
fresh; mkdir "$W/extras"; printf 'extras:\r\n' >"$W/.layout-extra"
t "layout: a line with Windows line ends and no reason is a hit" 1 ".layout-extra:1: no reason" layout

# Symbolic links are never followed, and never 0 hits.
fresh; mv "${W:?}/notes" "${W:?}/notes-real"; ln -s notes-real "$W/notes"
t "layout: a link in place of notes is a hit" 1 "notes: a symbolic link is not checked" layout
fresh; rm "${W:?}/$P/index.md"; ln -s ../index.md "$W/$P/index.md"
t "layout: a link inside notes is a hit" 1 "$P/index.md: a symbolic link is not checked" layout

# Names.
fresh; printf '# x\n' >"$W/notes/inbox/My Note.md"
t "layout: a name with a blank" 1 "notes/inbox/My Note.md: name must be lower case" layout
absent "layout: a hit is printed as a path and a rule only" "# x"
fresh; printf '# x\n' >"$W/notes/inbox/Note.md"
t "layout: a name with a capital" 1 "notes/inbox/Note.md: name must be lower case" layout
fresh; printf '# x\n' >"$W/notes/inbox/my_note.md"
t "layout: a name with an underscore" 1 "notes/inbox/my_note.md: name must be lower case" layout
fresh; mkdir "$W/notes/inbox/Old Folder"
t "layout: a folder name with a blank" 1 "notes/inbox/Old Folder: name must be lower case" layout
fresh; mkdir "$W/work/personal/Example Owner"
t "layout: an owner name with a blank in work" 1 "work/personal/Example Owner: name must be lower case" layout
fresh; printf '# x\n' >"$W/work/machine/memory/Some Lesson.md"
t "layout: a lesson name with a blank" 1 "work/machine/memory/Some Lesson.md: name must be lower case" layout
fresh; printf '# x\n' >"$W/notes/inbox/2026-01-15-a-note.md"
printf '# x\n' >"$W/work/machine/rules/token-use.md"
t "layout: dated and hyphenated names pass" 0 "0 hits" layout

fresh; mkdir -p "$W/$O/handover"; printf '# H\n' >"$W/$O/handover/index.md"; printf '# x\n' >"$W/$O/handover/Bad Handover.md"
t "layout: a note in a shared owner folder is name-checked" 1 "$O/handover/Bad Handover.md: name must be" layout
fresh; mkdir -p "$W/$O/handover/2026-01-15-bundle"; printf '# H\n' >"$W/$O/handover/index.md"; printf '# x\n' >"$W/$O/handover/2026-01-15-bundle/Inside Name.md"
printf '# B\n' >"$W/$O/handover/2026-01-15-bundle/index.md"
t "layout: inside the folder of a shared note names are free" 0 "0 hits" layout
fresh; printf '# x\n' >"$W/work/machine/rules/Bad Rule.md"
t "layout: a rule file name is checked" 1 "work/machine/rules/Bad Rule.md: name must be" layout

# What is never walked: checkouts, the trash, hidden folders.
fresh; mkdir -p "$W/$K/example-repo/Big Tree/node_modules/Some Pkg"
printf 'x\n' >"$W/$K/example-repo/Big Tree/Some File.md"
t "layout: a checkout under a product is not walked" 0 "0 hits" layout
fresh; mkdir -p "$W/work/clients/example-client/Example App/Deep Tree"
t "layout: a client checkout at product level is not entered" 1 "work/clients/example-client/Example App: name must be lower case" layout
absent "layout: and nothing inside it is named" "Deep Tree"
fresh; printf '# old\n' >"$W/notes/trash/Old Note.md"; mkdir "$W/notes/trash/Old Folder"
t "layout: the trash is not checked" 0 "0 hits" layout
fresh; printf '# x\n' >"$W/work/machine/skills/Some Skill.md"; mkdir -p "$W/work/inbox/Any Thing"
t "layout: skills and the work inbox are not name-checked" 0 "0 hits" layout

# Speed: a large notes tree is read in seconds.
fresh; i=0; mkdir -p "$W/$P/research"; printf '# Research\n' >"$W/$P/research/index.md"
while [ $i -lt 3000 ]; do printf '# n\n' >"$W/$P/research/2026-01-15-note-$i.md"; i=$((i + 1)); done
s=$(date +%s); t "layout: 3000 notes pass" 0 "0 hits" layout; e=$(date +%s)
if [ $((e - s)) -le 10 ]; then ok=$((ok + 1)); else fail "layout: 3000 notes took $((e - s)) seconds"; fi

fresh; mkdir "$W/extras"; printf '%s\n' './extras: a reason' >"$W/.layout-extra"
t "layout: ./folder in .layout-extra works" 0 "0 hits" layout

# Every note path the templates name is a path the layout accepts, for an owner and for personal.
# shellcheck disable=SC2016  # the backticks are text in the templates
grep -ho '`<group>/[^`]*`' "$tools/../AGENTS.example.md" "$tools/../CLAUDE.example.md" | tr -d '`' | sort -u >"$T/paths"
if [ "$(wc -l <"$T/paths" | tr -d ' ')" -ge 3 ]; then ok=$((ok + 1)); else fail "layout: the templates name fewer than 3 note paths"; fi
while IFS= read -r np; do
  for v in business personal; do
    fresh
    if [ $v = personal ]; then q=$(printf '%s' "$np" | sed 's#<group>/<owner>/#personal/#'); else q=$(printf '%s' "$np" | sed 's#<group>#business#; s#<owner>#example-company#'); fi
    q=$(printf '%s' "$q" | sed 's#<product>#example-product#; s#YYYY-MM-DD#2026-01-15#; s#<name>#x#g')
    mkdir -p "$W/notes/$(dirname "$q")"; printf '# n\n' >"$W/notes/$q"
    d=$(dirname "$q")
    while [ "$d" != . ]; do [ -f "$W/notes/$d/index.md" ] || printf '# i\n' >"$W/notes/$d/index.md"; d=$(dirname "$d"); done
    t "layout: the template path $np is accepted ($v)" 0 "0 hits" layout
  done
done <"$T/paths"

# The templates and the check agree on where handovers go: the owner's folder, not the notes folder.
for f in AGENTS.example.md CLAUDE.example.md; do
  if grep -q '<group>/<owner>/handover/' "$tools/../$f"; then ok=$((ok + 1)); else fail "layout: $f does not say where a handover goes in a workspace"; fi
done

# One source: the list of the skeleton starts with the table header of the notes skeleton.
h=$(grep -m1 '^| ID ' "$tools/../notes/planned-work/index.md")
case $(cat "$skel/$P/planned-work/index.md") in *"$h"*) ok=$((ok + 1)) ;; *) fail "layout: the list of the skeleton has another table header than starter/notes" ;; esac

echo "layout: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
