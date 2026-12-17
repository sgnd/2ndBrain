#!/bin/sh
# now-page.sh: builds work/now.md, the front door of every new session, from the "## Now" section of each project's
# front page (index.md in its notes folder). The sections are the source: nobody edits work/now.md by hand.
# Usage: sh now-page.sh [<workspace folder>]            write work/now.md (default folder: the current one)
#        sh now-page.sh --check [<workspace folder>]    write nothing; say what is wrong
#        sh now-page.sh --recent [<workspace folder>]   print the five projects whose notes changed last, newest
#                                                       first, with how long ago: what a bare "go on" means
# A project is a folder of notes/personal/ or notes/business/<owner>/ that holds a planned-work/ folder, and every
# folder of notes/clients/. The section has these lines, in this order: Updated (YYYY-MM-DD), State, Next,
# Waits for the owner, Not on main, Where, Know first. The page shows the Next line (cut at a word, a link without its
# target, a pipe as a slash) and the day, and lists what waits for the owner unless it is only "Nothing" (a full stop,
# a bracket or the end of the line after it; "Nothing until Friday" is a wait).
# --check exits 1 when a project has no section, two sections, a field twice, merge conflict markers in the section, no
# State, Next or "Waits for the owner" line, no valid date, a date more than a day ahead of today (KIT_DATE sets today
# for a test), notes that changed on a later day than the section says (the newest commit of the project's folder, its
# front page not counted), no committed file in the folder (ignored, never committed, only staged, or a repository of
# its own), or only the front page committed while other notes are not,
# a folder that is a symbolic link (reported, never followed), a name with a tab or a line break (reported, skipped),
# no project at all, or a work/now.md that is not what would be written. Exit 2: wrong usage, no notes/ or work/ folder,
# not a git repository, a folder or file that cannot be read, or git failing. A write also exits 1 when it finds a
# problem, after it wrote the page; with no project at all it writes nothing, and it exits 2 rather than replace a
# work/now.md that has no "Built by" line (move it away first); --check only says such a page is behind.
# Staleness is read from commits: a change not committed yet is not seen. Days are the days of each commit's own time
# zone, so a commit just after midnight east of UTC counts as the next day. A shallow clone lacks the history: old
# projects look stale and --recent means little. Hidden folders are not read. A repository without a commit has no
# history to compare, and nothing is called stale.
# Run it from the top of the workspace or give the folder. Needs: git, awk, sed. Reads the front pages in notes/ and
# the log of git; changes only work/now.md, written beside it and then renamed.
set -eu
. "$(dirname "$0")/lib.sh"
LC_ALL=C; export LC_ALL
tab=$(printf '\t'); nl='
'
usage() { echo "usage: sh now-page.sh [--check | --recent] [<workspace folder>]" >&2; exit 2; }
mode='write'; ws=
for a in "$@"; do
  case $a in
    --check) [ "$mode" = write ] || usage; mode=check ;;
    --recent) [ "$mode" = write ] || usage; mode=recent ;;
    -*) usage ;;
    *) [ -z "$ws" ] || usage; ws=$a ;;
  esac
done
[ -n "$ws" ] || ws=.
[ -d "$ws" ] || { echo "$kit_name: no such folder: $ws" >&2; exit 2; }
ws=$(cd "$ws" && pwd -P)
[ -d "$ws/notes" ] && [ ! -L "$ws/notes" ] || { echo "$kit_name: $ws has no notes/ folder (a link does not count)" >&2; exit 2; }
[ -d "$ws/work" ] && [ ! -L "$ws/work" ] || { echo "$kit_name: $ws has no work/ folder (a link does not count)" >&2; exit 2; }
git -C "$ws" rev-parse --git-dir >/dev/null 2>&1 || { echo "$kit_name: $ws is not in a git repository: the check reads the history" >&2; exit 2; }
out="$ws/work/now.md"
[ ! -L "$out" ] || { echo "$kit_name: work/now.md is a symbolic link: not followed" >&2; exit 2; }
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-now.XXXXXX") || exit 2; [ -n "$T" ] && [ -d "$T" ] || exit 2; tmp=
trap 'rm -rf "${T:?}"; [ -z "$tmp" ] || rm -f "$tmp"' EXIT; trap 'exit 130' INT TERM
day_now=$(today); case $day_now in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) echo "$kit_name: KIT_DATE is not YYYY-MM-DD" >&2; exit 2 ;; esac
: >"$T/projects"; : >"$T/problems"
has_history=0
git -C "$ws" rev-parse --verify -q HEAD >/dev/null 2>&1 && has_history=1

# The projects, in the order of the page: personal, business (by owner), clients; by name inside each.
# Each line of $T/projects: <name> TAB <folder relative to the workspace>.
add_project() { printf '%s\t%s\n' "$1" "$2" >>"$T/projects"; }
# oddname <parent> <name>: a tab or a line break in a name would break the lines of the tool: report it and skip it.
oddname() {
  case $2 in
    *"$tab"*|*"$nl"*) printf 'NAME with a tab or a line break, skipped: %s/%s\n' "$1" "$(printf '%s' "$2" | tr '\t\n' '??')" >>"$T/problems"; return 0 ;;
  esac
  return 1
}
scan() { # <parent folder relative to ws> <needs planned-work: 1 or 0>
  for d in "$ws/$1"/*; do
    [ -e "$d" ] || [ -L "$d" ] || continue
    n=${d##*/}
    if oddname "$1" "$n"; then continue; fi
    if [ -L "$d" ]; then printf 'SYMLINK, not followed: %s/%s\n' "$1" "$n" >>"$T/problems"; continue; fi
    [ -d "$d" ] || continue
    { [ -r "$d" ] && [ -x "$d" ]; } || { echo "$kit_name: cannot read $1/$n" >&2; exit 2; }
    if [ "$2" = 1 ] && [ ! -d "$d/planned-work" ]; then continue; fi
    add_project "$n" "$1/$n"
  done
}
for g in personal business clients; do
  [ -e "$ws/notes/$g" ] || [ -L "$ws/notes/$g" ] || continue
  if [ -L "$ws/notes/$g" ]; then printf 'SYMLINK, not followed: notes/%s\n' "$g" >>"$T/problems"; continue; fi
  [ -d "$ws/notes/$g" ] || continue
  { [ -r "$ws/notes/$g" ] && [ -x "$ws/notes/$g" ]; } || { echo "$kit_name: cannot read notes/$g" >&2; exit 2; }
  case $g in
    personal) scan notes/personal 1 ;;
    clients) scan notes/clients 0 ;;
    business)
      for o in "$ws/notes/business"/*; do
        [ -e "$o" ] || [ -L "$o" ] || continue
        if oddname notes/business "${o##*/}"; then continue; fi
        if [ -L "$o" ]; then printf 'SYMLINK, not followed: notes/business/%s\n' "${o##*/}" >>"$T/problems"; continue; fi
        [ -d "$o" ] || continue
        { [ -r "$o" ] && [ -x "$o" ]; } || { echo "$kit_name: cannot read notes/business/${o##*/}" >&2; exit 2; }
        scan "notes/business/${o##*/}" 1
      done ;;
  esac
done

# lastlog <folder> <format>: the newest commit that touched the folder, its front page not counted. Empty when none.
lastlog() {
  [ "$has_history" = 1 ] || return 0
  git -C "$ws" log -1 --format="$2" -- ":(literal)$1" ":(exclude,literal)$1/index.md" || exit 2
}

if [ "$mode" = recent ]; then
  : >"$T/recent"
  while IFS="	" read -r name folder; do
    l=$(lastlog "$folder" '%ct|%cr|%s') || exit 2
    [ -n "$l" ] || continue
    stamp=${l%%|*}; rest=${l#*|}; ago=${rest%%|*}; subject=${rest#*|}
    printf '%010d\t%s, %s: %s (%s/index.md)\n' "$stamp" "$name" "$ago" "$subject" "$folder" >>"$T/recent"
  done <"$T/projects"
  sort -r "$T/recent" | head -5 | cut -f2-
  exit 0
fi

# The page.
: >"$T/rows"; : >"$T/waits"
while IFS="	" read -r name folder; do
  if [ -L "$ws/$folder/index.md" ]; then
    printf 'SYMLINK, not followed: %s/index.md\n' "$folder" >>"$T/problems"
    src=/dev/null
  elif [ -f "$ws/$folder/index.md" ]; then
    [ -r "$ws/$folder/index.md" ] || { echo "$kit_name: cannot read $folder/index.md" >&2; exit 2; }
    src="$ws/$folder/index.md"
  else src=/dev/null; fi
  changed=$(lastlog "$folder" %cs) || exit 2
  case $changed in ''|[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;; *) echo "$kit_name: git gave no date for $folder" >&2; exit 2 ;; esac
  if [ "$has_history" = 1 ]; then
    git -C "$ws" ls-tree -r --name-only HEAD -- "$folder/" >"$T/tracked" || exit 2
    if [ ! -s "$T/tracked" ]; then
      printf 'NOT IN GIT: %s has no committed file (ignored, never committed, only staged, or a repository of its own)\n' "$folder" >>"$T/problems"
    elif [ "$(grep -cvx "$folder/index.md" "$T/tracked" || true)" = 0 ]; then
      other=$(find "$ws/$folder" -type f ! -name '.*' ! -path "$ws/$folder/index.md" -print 2>/dev/null | head -n 1)
      [ -z "$other" ] || printf 'NOT IN GIT: %s: only its front page is committed, the other notes are not\n' "$folder" >>"$T/problems"
    fi
  fi
  link="../$(printf '%s' "$folder" | sed 's/%/%25/g; s/ /%20/g; s/(/%28/g; s/)/%29/g; s/|/%7C/g; s/#/%23/g; s/?/%3F/g')/index.md"
  awk -f "$kit_dir/now.awk" -v "name=$name" -v "folder=$folder" -v "link=$link" -v "changed=$changed" -v "today=$day_now" "$src" >"$T/one" \
    || { echo "$kit_name: awk failed on $folder/index.md" >&2; exit 2; }
  while IFS="	" read -r kind text; do
    case $kind in R) printf '%s\n' "$text" >>"$T/rows" ;; W) printf '%s\n' "$text" >>"$T/waits" ;; X) printf '%s\n' "$text" >>"$T/problems" ;; esac
  done <"$T/one"
done <"$T/projects"
[ -s "$T/rows" ] || printf 'NO PROJECTS: no folder of notes/ is a project (a planned-work/ folder makes one)\n' >>"$T/problems"
# shellcheck disable=SC2016  # the backticks are Markdown code spans, written as they are
{
  echo "# Now"; echo
  echo 'The next step of every project. Built by `now-page.sh` of the kit from the "Now" section of each project'"'"'s front page: change that section, not this file.'; echo
  echo 'Asked to go on with a project: open its front page, read "Now" (state, next step, work that is not on main), start. Which one was worked on last: `now-page.sh --recent`.'; echo
  echo "## Projects"; echo; echo "| Project | Next | Updated |"; echo "|---|---|---|"
  cat "$T/rows"
  echo; echo "## Waits for the owner"; echo
  if [ -s "$T/waits" ]; then echo "| Project | What |"; echo "|---|---|"; cat "$T/waits"; else echo "Nothing."; fi
} >"$T/page"

if [ "$mode" = check ]; then
  if [ ! -e "$out" ]; then echo "work/now.md is missing: run now-page.sh" >>"$T/problems"
  else
    [ -f "$out" ] && [ -r "$out" ] || { echo "$kit_name: cannot read work/now.md" >&2; exit 2; }
    cmp -s "$T/page" "$out" || echo "work/now.md is behind the front pages: run now-page.sh" >>"$T/problems"
  fi
else
  [ ! -e "$out" ] || [ -f "$out" ] || { echo "$kit_name: work/now.md is not a file" >&2; exit 2; }
  if grep -q '^NO PROJECTS' "$T/problems"; then cat "$T/problems"; echo "$kit_name: nothing written" >&2; exit 1; fi
  if [ -e "$out" ] && ! grep -q "Built by \`[^\`]*now-page" "$out"; then
    echo "$kit_name: work/now.md was not made by now-page (it has no line \"Built by ... now-page\"): move it away or delete it, then run now-page.sh again" >&2
    exit 2
  fi
  tmp=$(mktemp "$ws/work/.now.md.XXXXXX") || { echo "$kit_name: cannot write in work/" >&2; exit 2; }
  if cat "$T/page" >"$tmp" && chmod 644 "$tmp" && mv "$tmp" "$out"; then :; else echo "$kit_name: cannot write work/now.md" >&2; exit 2; fi
  tmp=
fi
if [ -s "$T/problems" ]; then cat "$T/problems"; exit 1; fi
echo "now-page: every project has a current Now section"
