#!/bin/sh
# now-page.test.sh: now-page.sh, the tool that builds work/now.md from the "Now" section of each project's front
# page. Each case builds a small workspace in a temporary git repository (commit days are set by hand), breaks one
# thing and compares the exit code and the output. The last cases check the shipped skeleton and the speed on a
# workspace with thousands of notes.
# Usage: sh starter/tools/tests/now-page.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
# Needs: git, awk, sed. Ends with "now-page: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2015  # in "A && ok=... || fail", the count of ok cannot fail, so fail runs only when A did
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
skel=$(cd "$tools/../workspace" 2>/dev/null && pwd) || skel=   # empty in the copy that breakage.test.sh makes: no skeleton
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-now-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 TZ=UTC
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
export GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
ok=0; bad=0; OUT=; RC=0
fail() { bad=$((bad + 1)); echo "FAIL: $1"; [ -z "${KIT_FAIL_FAST:-}" ] || exit 1; }
# t <name> <want exit> <want text or -> <command ...>: the output is kept in $OUT.
t() {
  name=$1; want=$2; text=$3; shift 3
  OUT=$("$@" 2>&1); RC=$?
  has=0; case $OUT in *"$text"*) has=1 ;; esac
  if [ "$RC" = "$want" ] && { [ "$text" = - ] || [ "$has" = 1 ]; }; then ok=$((ok + 1))
  else fail "$name (exit $RC, wanted $want, text \"$text\")"; printf '%s\n' "$OUT" | sed 's/^/    /'; fi
}
absent() { case $OUT in *"$2"*) fail "$1 (the output holds \"$2\")" ;; *) ok=$((ok + 1)) ;; esac; }
# same <name> <file> <file>: two files are equal.
same() { if cmp -s "$2" "$3"; then ok=$((ok + 1)); else fail "$1"; diff "$2" "$3" | sed 's/^/    /'; fi; }
np="$tools/now-page.sh"; W=$T/ws
now() { sh "$np" "$@"; }
# page: the text of work/now.md.
page() { cat "$W/work/now.md"; }

# block <day>: a complete "Now" section.
block() {
  cat <<EOF
## Now

- Updated: $1
- State: s
- Next: do the thing
- Waits for the owner: Nothing.
- Not on main: none
- Where: here
- Know first: none
EOF
}
# front <path> <day>: a front page with a complete section and a heading after it.
front() { mkdir -p "$(dirname "$1")"; { printf '# Title\n\nintro\n\n'; block "$2"; printf '\n## About\n\n- Next: this line is not in the section\n'; } >"$1"; }
# commit <day> <message>: commits everything at noon of that day.
commit() {
  git -C "$W" add -A
  GIT_AUTHOR_DATE="$1T12:00:00+0000" GIT_COMMITTER_DATE="$1T12:00:00+0000" git -C "$W" commit -q --allow-empty -m "$2"
}
# fresh: a workspace of three projects (one personal, one of a business, one client), all current on 2026-03-10.
fresh() {
  rm -rf "${W:?}"; mkdir -p "$W/work"; git init -q "$W"
  front "$W/notes/personal/alpha/index.md" 2026-03-10; mkdir -p "$W/notes/personal/alpha/planned-work"
  front "$W/notes/business/acme/beta/index.md" 2026-03-10; mkdir -p "$W/notes/business/acme/beta/planned-work"
  front "$W/notes/clients/gamma/index.md" 2026-03-10
  mkdir -p "$W/notes/personal/handover"; echo "# Handover" >"$W/notes/personal/handover/index.md"
  commit 2026-03-10 "start"
}
rewrite() { now "$W" >/dev/null 2>&1; }
# swap <file> <old line> <new line>: replaces one whole line of a file.
swap() { awk -v o="$2" -v n="$3" '$0 == o { print n; next } { print }' "$1" >"$1.new" && mv "${1:?}.new" "${1:?}"; }

# --- usage and refusals
t "usage: an unknown option" 2 "usage:" now --nope "$T"
t "usage: two folders" 2 "usage:" now "$T" "$T"
t "usage: --check with --recent" 2 "usage:" now --check --recent "$T"
t "usage: a folder that does not exist" 2 "no such folder" now "$T/none"
mkdir -p "$T/bare/notes" "$T/bare/work"
t "a folder that is no git repository is unreadable" 2 "not in a git repository" now --check "$T/bare"
mkdir -p "$T/nonotes"
t "a folder without notes/ is refused" 2 "no notes/ folder" now --check "$T/nonotes"
fresh; rm -rf "${W:?}/work"
t "a workspace without work/ is refused" 2 "no work/ folder" now "$W"

# --- the page
fresh
t "write: a clean workspace" 0 "every project has a current Now section" now "$W"
exp=$T/expected
cat >"$exp" <<'EOF'
# Now

The next step of every project. Built by `now-page.sh` of the kit from the "Now" section of each project's front page: change that section, not this file.

Asked to go on with a project: open its front page, read "Now" (state, next step, work that is not on main), start. Which one was worked on last: `now-page.sh --recent`.

## Projects

| Project | Next | Updated |
|---|---|---|
| [alpha](../notes/personal/alpha/index.md) | do the thing | 2026-03-10 |
| [beta](../notes/business/acme/beta/index.md) | do the thing | 2026-03-10 |
| [gamma](../notes/clients/gamma/index.md) | do the thing | 2026-03-10 |

## Waits for the owner

Nothing.
EOF
same "write: the page is exactly what the rules say (order: personal, business by owner, clients; a folder with no planned-work is no project)" "$W/work/now.md" "$exp"
t "check: a clean workspace" 0 "every project has a current Now section" now --check "$W"
before=$(cat "$W/work/now.md")
now "$W" >/dev/null 2>&1; [ "$before" = "$(cat "$W/work/now.md")" ] && ok=$((ok + 1)) || fail "write twice gives the same page"
left=0; for f in "$W"/work/.now.md.*; do [ -e "$f" ] && left=1; done
[ $left = 0 ] && ok=$((ok + 1)) || fail "write leaves no temporary file beside the page"
t "write: runs from inside the workspace with no argument" 0 "current Now section" sh -c "cd '$W' && sh '$np'"
t "check: the folder defaults to the current one" 0 "current Now section" sh -c "cd '$W/notes' && cd .. && sh '$np' --check"
t "check: from a subfolder it is no workspace" 2 "no notes/ folder" sh -c "cd '$W/notes/personal' && sh '$np' --check"

# --- a section that is missing or incomplete
fresh
mkdir -p "$W/notes/personal/delta/planned-work"; printf '# Delta\n\nno section here\n' >"$W/notes/personal/delta/index.md"; commit 2026-03-10 "delta"
t "check: a project with no section" 1 "NO NOW SECTION: notes/personal/delta/index.md" now "$W"
t "write: the row says it is not written yet" 0 "not written yet" sh -c "cat '$W/work/now.md'"
fresh; mkdir -p "$W/notes/personal/delta/planned-work"; commit 2026-03-10 "folder without front page"
t "check: a project with no front page at all" 1 "NO NOW SECTION: notes/personal/delta/index.md" now --check "$W"
fresh; printf '# T\n\n## Nowhere\n\n- Updated: 2026-03-10\n- State: s\n- Next: n\n- Waits for the owner: Nothing.\n' >"$W/notes/personal/alpha/index.md"; commit 2026-03-10 x
t "check: a heading that only starts with Now is no section" 1 "NO NOW SECTION: notes/personal/alpha/index.md" now --check "$W"
fresh; swap "$W/notes/personal/alpha/index.md" "- Next: do the thing" "- Next:"; commit 2026-03-10 x
t "check: an empty Next line" 1 "NO 'Next' in the Now section: notes/personal/alpha/index.md" now --check "$W"
fresh; swap "$W/notes/personal/alpha/index.md" "- State: s" ""; commit 2026-03-10 x
t "check: a missing State line" 1 "NO 'State' in the Now section" now --check "$W"
fresh; swap "$W/notes/personal/alpha/index.md" "- Waits for the owner: Nothing." "- Waits for me: Nothing."; commit 2026-03-10 x
t "check: a missing Waits for the owner line" 1 "NO 'Waits for the owner' in the Now section" now --check "$W"
fresh; swap "$W/notes/personal/alpha/index.md" "- Updated: 2026-03-10" ""; commit 2026-03-10 x
t "check: no date" 1 "NO DATE in the Now section: notes/personal/alpha/index.md" now --check "$W"
for badday in 2026-03-00 2026-00-10 2026-13-01 2026-02-30 2026-3-10 yesterday 2026-03-10x 2025-02-29; do
  fresh; swap "$W/notes/personal/alpha/index.md" "- Updated: 2026-03-10" "- Updated: $badday"; commit 2026-03-10 x
  t "check: the date $badday is invalid" 1 "NO DATE in the Now section" now --check "$W"
done
fresh; swap "$W/notes/personal/alpha/index.md" "- Updated: 2026-03-10" "- Updated: 2024-02-29"; commit 2026-03-10 x
t "check: a real leap day is a valid date" 0 "current Now section" now "$W"

# --- staleness
fresh; mkdir -p "$W/notes/personal/alpha/plans"; echo "# plan" >"$W/notes/personal/alpha/plans/2026-03-11-a.md"; commit 2026-03-11 "a plan on a later day"
t "check: notes changed on a later day than the section says" 1 "STALE: notes/personal/alpha/index.md says 2026-03-10, its notes changed on 2026-03-11" now --check "$W"
t "write: the stale project is still on the page" 1 "STALE" now "$W"
fresh; echo "# plan" >"$W/notes/personal/alpha/plans.md"; commit 2026-03-10 "same day"
t "check: a change on the same day is not stale" 0 "current Now section" now "$W"
fresh; echo "# note" >"$W/notes/personal/alpha/note.md"; commit 2026-03-09 "earlier day"
t "check: a change on an earlier day is not stale" 0 "current Now section" now "$W"
fresh; echo "more" >>"$W/notes/personal/alpha/index.md"; commit 2026-03-12 "front page only"
t "check: a change of the front page alone is not stale" 0 "current Now section" now "$W"
fresh; echo "# note" >"$W/notes/personal/alpha/note.md"; commit 2026-03-11 "later day, another project"
t "check: another project's change counts for that project only" 1 "alpha" now --check "$W"; absent "check: beta is not named" "beta/index.md"
fresh; mkdir -p "$W/notes/personal/alpha/deep/er"; echo "x" >"$W/notes/personal/alpha/deep/er/n.md"; commit 2026-03-11 "deep note"
t "check: a note deep in the folder counts" 1 "STALE: notes/personal/alpha/index.md" now --check "$W"
t "check: it reads the history, not the clock" 1 "its notes changed on 2026-03-11" env KIT_DATE=2026-03-10 sh "$np" --check "$W"

# --- the page behind
fresh; rewrite; echo "edited by hand" >>"$W/work/now.md"
t "check: a page edited by hand is behind" 1 "work/now.md is behind the front pages" now --check "$W"
rm "${W:?}/work/now.md"
t "check: a missing page is reported" 1 "work/now.md is missing" now --check "$W"
fresh; rewrite; swap "$W/notes/personal/alpha/index.md" "- Next: do the thing" "- Next: another thing"; commit 2026-03-10 x
t "check: a section rewritten after the page was built" 1 "behind the front pages" now --check "$W"
t "check: writes nothing" 1 "behind" now --check "$W"
grep -q "do the thing" "$W/work/now.md" && ok=$((ok + 1)) || fail "check leaves the old page as it was"
t "write: rebuilds it" 0 "current Now section" now "$W"
grep -q "another thing" "$W/work/now.md" && ok=$((ok + 1)) || fail "write put the new Next line on the page"
fresh; ln -s /nonexistent-target "$W/work/now.md"
t "a page that is a symbolic link is refused (check)" 2 "symbolic link" now --check "$W"
t "a page that is a symbolic link is refused (write)" 2 "symbolic link" now "$W"
fresh; mkdir "$W/work/now.md"
t "a page that is a folder is refused" 2 "not a file" now "$W"
fresh; chmod 555 "$W/work"
if [ "$(id -u)" != 0 ]; then t "an unwritable work/ is refused, nothing is left" 2 "cannot write" now "$W"; fi
chmod 755 "$W/work"

# --- what is in a cell
fresh; { printf '# T\n\n## Now\n\n- Updated: 2026-03-10\n- State: s\n'
  printf '%s\n' '- Next: see [the plan](plans/2026-03-10-x.md) and [a|b](../c.md), then a|b|c'
  printf '%s\n' '- Waits for the owner: Pick [the word](x.md) | or not'
  printf '\n## About\n'; } >"$W/notes/personal/alpha/index.md"; commit 2026-03-10 x
t "a link and pipes in a field" 0 "current Now section" now "$W"
grep -F '| [alpha](../notes/personal/alpha/index.md) | see the plan and a/b, then a/b/c | 2026-03-10 |' "$W/work/now.md" >/dev/null && ok=$((ok + 1)) || { fail "links lose their target and pipes become slashes"; page | sed 's/^/    /'; }
grep -F '| [alpha](../notes/personal/alpha/index.md) | Pick the word / or not |' "$W/work/now.md" >/dev/null && ok=$((ok + 1)) || fail "the waits row is whole"
fresh; swap "$W/notes/personal/alpha/index.md" "- Updated: 2026-03-10" "- Updated: 2026-03-10, see [the note](../handover/x.md)"; commit 2026-03-10 x
rewrite
grep -F '| [alpha](../notes/personal/alpha/index.md) | do the thing | 2026-03-10, see the note |' "$W/work/now.md" >/dev/null && ok=$((ok + 1)) || { fail "a link after the date loses its target"; page | sed 's/^/    /'; }
page | awk -F'|' '/^\| \[/ { if (NF != 5 && NF != 4) bad = 1 } END { exit bad }' && ok=$((ok + 1)) || fail "every row has its own cells"
fresh; { printf '# T\n\n## Now\n\n- Updated: 2026-03-10\n- State: s\n- Next: first line\n  wrapped line\n- second continuation\n\n  after a blank\n- Waits for the owner: nothing\n'
  printf '\n## About\n'; } >"$W/notes/personal/alpha/index.md"; commit 2026-03-10 x
now "$W" >/dev/null 2>&1
grep -F '| first line wrapped line second continuation after a blank |' "$W/work/now.md" >/dev/null && ok=$((ok + 1)) || { fail "a wrapped field is joined"; page | sed 's/^/    /'; }
grep -c 'alpha' "$W/work/now.md" | grep -q '^1$' && ok=$((ok + 1)) || fail "a bare nothing is not a wait"
fresh; long=$(awk 'BEGIN { for (i = 1; i <= 60; i++) printf "word%d ", i }')
swap "$W/notes/personal/alpha/index.md" "- Next: do the thing" "- Next: $long"; commit 2026-03-10 x; now "$W" >/dev/null 2>&1
grep -E '\| word1 word2 .* word[0-9]+ \.\.\. \| 2026-03-10 \|' "$W/work/now.md" >/dev/null && ok=$((ok + 1)) || { fail "a long Next line is cut at a word"; page | sed 's/^/    /'; }
cell=$(grep '^| \[alpha\]' "$W/work/now.md" | awk -F' [|] ' '{ print $2 }'); [ ${#cell} -le 224 ] && ok=$((ok + 1)) || fail "the cut cell is short (${#cell})"
fresh; swap "$W/notes/personal/alpha/index.md" "- Next: do the thing" "- Next: $(awk 'BEGIN { for (i = 1; i <= 40; i++) printf "x%d ", i }')\`one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty\` end"
commit 2026-03-10 x; now "$W" >/dev/null 2>&1
bt=$(grep '^| \[alpha\]' "$W/work/now.md" | awk -F'`' '{ print NF - 1 }'); [ $((bt % 2)) = 0 ] && ok=$((ok + 1)) || fail "a cut inside a code span closes the span"
fresh; swap "$W/notes/personal/alpha/index.md" "- Next: do the thing" "- Next: déjà vu à la façon, très long: $(awk 'BEGIN { for (i = 1; i <= 50; i++) printf "été%d ", i }')"
commit 2026-03-10 x; now "$W" >/dev/null 2>&1
grep -q '\.\.\. |' "$W/work/now.md" && ! LC_ALL=C grep -aq '[^ -~]\.\.\.' "$W/work/now.md" && ok=$((ok + 1)) || fail "a cut keeps a letter with accents whole"
fresh; swap "$W/notes/personal/alpha/index.md" "- Next: do the thing" "- Next: $(awk 'BEGIN { for (i = 1; i <= 100; i++) printf "\303\251\303\251 " }')"
commit 2026-03-10 x; now "$W" >/dev/null 2>&1
nw=$(grep '^| \[alpha\]' "$W/work/now.md" | awk '{ n = 0; for (i = 1; i <= NF; i++) if ($i == "\303\251\303\251") n++; print n }'); [ "$nw" = 73 ] && ok=$((ok + 1)) || fail "a cell is cut at 220 letters, not 220 bytes (kept $nw words, wanted 73)"
fresh; swap "$W/notes/personal/alpha/index.md" "- Waits for the owner: Nothing." "- Waits for the owner: nothing"
commit 2026-03-10 x; now "$W" >/dev/null 2>&1
page | awk '/^Nothing\.$/ { f = 1 } END { exit !f }' && ok=$((ok + 1)) || fail "a lower case nothing is no wait"
fresh; swap "$W/notes/personal/alpha/index.md" "- Waits for the owner: Nothing." "- Waits for the owner: AB01 and a decision"
commit 2026-03-10 x; now "$W" >/dev/null 2>&1
page | grep -F '| [alpha](../notes/personal/alpha/index.md) | AB01 and a decision |' >/dev/null && ok=$((ok + 1)) || fail "a wait is listed"
fresh; sed 's/$/\r/' "$W/notes/personal/alpha/index.md" >"$W/x" && mv "${W:?}/x" "${W:?}/notes/personal/alpha/index.md"; commit 2026-03-10 x
t "a front page with CRLF line ends" 0 "current Now section" now "$W"

# --- names and links
fresh; mkdir -p "$W/notes/personal/my product/planned-work"; front "$W/notes/personal/my product/index.md" 2026-03-10; commit 2026-03-10 "blank in a name"
t "a project folder with a blank in its name" 0 "current Now section" now "$W"
grep -F '[my product](../notes/personal/my%20product/index.md)' "$W/work/now.md" >/dev/null && ok=$((ok + 1)) || { fail "the link encodes the blank"; page | sed 's/^/    /'; }
fresh; mkdir -p "$W/notes/personal/we|ird (x)/planned-work"; front "$W/notes/personal/we|ird (x)/index.md" 2026-03-10; commit 2026-03-10 "odd name"
t "a name with a pipe and brackets" 0 "current Now section" now "$W"
page | awk -F'|' '/^\| \[/ { if (NF != 5) bad = 1 } END { exit bad }' && ok=$((ok + 1)) || { fail "the odd name keeps the table whole"; page | sed 's/^/    /'; }
fresh; mkdir -p "$W/notes/personal/.hidden/planned-work"; front "$W/notes/personal/.hidden/index.md" 2026-03-10; commit 2026-03-10 hidden
t "a hidden folder is not a project" 0 "current Now section" now "$W"; page | grep -q hidden && fail "hidden is on the page" || ok=$((ok + 1))
fresh; rm -rf "${W:?}/notes/personal/alpha" "${W:?}/notes/business" "${W:?}/notes/clients"; commit 2026-03-10 "none"
t "no project at all is a problem, not a pass" 1 "NO PROJECTS" now --check "$W"

# --- symbolic links are reported, never followed
fresh; mkdir -p "$T/outside/planned-work"; front "$T/outside/index.md" 2026-03-10; swap "$T/outside/index.md" "- Next: do the thing" "- Next: LEAKED"
ln -s "$T/outside" "$W/notes/personal/linked"; commit 2026-03-10 "a link"
t "a project folder that is a symbolic link" 1 "SYMLINK, not followed: notes/personal/linked" now "$W"
page | grep -q LEAKED && fail "the link was followed" || ok=$((ok + 1))
fresh; mkdir -p "$W/notes/clients/delta"; ln -s "$T/outside/index.md" "$W/notes/clients/delta/index.md"; commit 2026-03-10 "a linked front page"
t "a front page that is a symbolic link" 1 "SYMLINK, not followed: notes/clients/delta/index.md" now "$W"
page | grep -q LEAKED && fail "the front page link was followed" || ok=$((ok + 1))
fresh; ln -s "$T/outside" "$W/notes/business/linked-owner"; commit 2026-03-10 "a linked owner"
t "a business owner folder that is a symbolic link" 1 "SYMLINK, not followed: notes/business/linked-owner" now --check "$W"
fresh; rm -rf "${W:?}/notes/clients"; ln -s "$T/outside" "$W/notes/clients"; commit 2026-03-10 "a linked group"
t "a group folder that is a symbolic link" 1 "SYMLINK, not followed: notes/clients" now --check "$W"
fresh; chmod 000 "$W/notes/personal/alpha/index.md"
if [ "$(id -u)" != 0 ]; then t "an unreadable front page is unreadable, not a pass" 2 "cannot read notes/personal/alpha/index.md" now --check "$W"; fi
chmod 644 "$W/notes/personal/alpha/index.md"

# --- the findings of the independent read
# Nothing is a wait unless it is only "Nothing", with a full stop or a bracket after it.
for w in "Nothing until Friday, then sign the contract" "Nothing at all." "Nothingness"; do
  fresh; swap "$W/notes/personal/alpha/index.md" "- Waits for the owner: Nothing." "- Waits for the owner: $w"; commit 2026-03-10 x; now "$W" >/dev/null 2>&1
  page | grep -F "| $w |" >/dev/null && ok=$((ok + 1)) || fail "the wait \"$w\" is listed"
done
fresh; swap "$W/notes/personal/alpha/index.md" "- Waits for the owner: Nothing." "- Waits for the owner: Nothing (the plan waits)"; commit 2026-03-10 x; now "$W" >/dev/null 2>&1
page | grep -q 'plan waits' && fail "Nothing and a bracket is no wait" || ok=$((ok + 1))
# A project that git does not know.
fresh; mkdir -p "$W/notes/personal/delta/planned-work"; front "$W/notes/personal/delta/index.md" 2026-03-10
t "check: a project folder that was never committed" 1 "NOT IN GIT: notes/personal/delta" now --check "$W"
fresh; mkdir -p "$W/notes/personal/delta/planned-work"; front "$W/notes/personal/delta/index.md" 2026-03-10; echo "/notes/personal/delta/" >"$W/.gitignore"; commit 2026-03-10 "ignored"
t "check: a project folder that git ignores" 1 "NOT IN GIT: notes/personal/delta" now --check "$W"
fresh; mkdir -p "$W/notes/personal/delta/planned-work"; front "$W/notes/personal/delta/index.md" 2026-03-10; git -C "$W/notes/personal/delta" init -q
t "check: a project folder that is a repository of its own" 1 "NOT IN GIT: notes/personal/delta" now --check "$W"
# Two sections with no heading between them.
fresh; { printf '# T\n\n'; block 2026-03-10; printf '\n'; block 2026-03-10; } >"$W/notes/personal/alpha/index.md"; commit 2026-03-10 x
t "check: two Now sections, the second right after the first" 1 "TWO NOW SECTIONS: notes/personal/alpha/index.md" now --check "$W"
# A staged project, a project whose only committed file is its front page.
fresh; mkdir -p "$W/notes/personal/delta/planned-work"; front "$W/notes/personal/delta/index.md" 2026-03-10; git -C "$W" add -A
t "check: a project that is staged but not committed" 1 "NOT IN GIT: notes/personal/delta" now --check "$W"
fresh; echo "# note" >"$W/notes/personal/alpha/later.md"
t "check: notes of a project that are not committed (only the front page is)" 1 "NOT IN GIT: notes/personal/alpha: only its front page is committed" now --check "$W"
# A day in the future.
fresh; swap "$W/notes/personal/alpha/index.md" "- Updated: 2026-03-10" "- Updated: 2036-03-10"; commit 2026-03-10 x
t "check: a day in the future" 1 "FUTURE DAY: notes/personal/alpha/index.md says 2036-03-10" now --check "$W"
env KIT_DATE=2036-03-09 sh "$np" "$W" >/dev/null 2>&1
t "check: tomorrow is allowed (time zones)" 0 "current Now section" env KIT_DATE=2036-03-09 sh "$np" --check "$W"
t "check: the day after tomorrow is not" 1 "FUTURE DAY" env KIT_DATE=2036-03-08 sh "$np" --check "$W"
fresh; swap "$W/notes/personal/alpha/index.md" "- Updated: 2026-03-10" "- Updated: 2026-04-01"; commit 2026-03-10 x
env KIT_DATE=2026-03-31 sh "$np" "$W" >/dev/null 2>&1
t "check: tomorrow across a month end" 0 "current Now section" env KIT_DATE=2026-03-31 sh "$np" --check "$W"
# Two sections, two fields, conflict markers.
fresh; { printf '# T\n\n'; block 2026-03-10; printf '\n## About\n\ntext\n\n'; block 2026-03-10; } >"$W/notes/personal/alpha/index.md"; commit 2026-03-10 x
t "check: two Now sections" 1 "TWO NOW SECTIONS: notes/personal/alpha/index.md" now --check "$W"
fresh; swap "$W/notes/personal/alpha/index.md" "- Next: do the thing" '- Next: do the thing\n- Next: and another'; commit 2026-03-10 x
t "check: a field twice" 1 "FIELD TWICE: notes/personal/alpha/index.md: Next" now --check "$W"
fresh; swap "$W/notes/personal/alpha/index.md" "- Next: do the thing" '<<<<<<< HEAD\n- Next: mine\n=======\n- Next: theirs\n>>>>>>> branch'; commit 2026-03-10 x
t "check: merge conflict markers in the section" 1 "CONFLICT MARKERS in the Now section: notes/personal/alpha/index.md" now --check "$W"
# The page: no project writes nothing, and a page the tool did not make is never replaced.
fresh; rewrite; cp "$W/work/now.md" "${T:?}/good.md"; rm -rf "${W:?}/notes/personal/alpha" "${W:?}/notes/business" "${W:?}/notes/clients"; commit 2026-03-10 "none"
t "write: no project writes nothing" 1 "NO PROJECTS" now "$W"
same "write: the good page is still there when no project is found" "$W/work/now.md" "$T/good.md"
fresh; printf '# My own page\n\nwritten by hand\n' >"$W/work/now.md"; cp "$W/work/now.md" "${T:?}/hand.md"
t "write: a page the tool did not make is refused" 2 "not made by now-page" now "$W"
same "write: the hand-written page is untouched" "$W/work/now.md" "$T/hand.md"
t "write: the refusal says how to go on" 2 "move it away" now "$W"
fresh; rewrite; sed "s/\`now-page.sh\` of the kit/\`work\/tools\/now-page\`/" "$W/work/now.md" >"$T/old.md"; cp "$T/old.md" "${W:?}/work/now.md"
t "write: a page of an earlier tool of the same name is replaced" 0 "current Now section" now "$W"
# --recent when git fails, a folder that cannot be opened, odd names.
mkdir -p "$T/fakebin"; printf '#!/bin/sh\ncase "$*" in *" log "*) exit 128 ;; esac\nexec %s "$@"\n' "$(command -v git)" >"$T/fakebin/git"; chmod 755 "$T/fakebin/git"
fresh; commit 2026-03-11 "another"
t "recent: a failing git log is exit 2, not an empty answer" 2 - env PATH="$T/fakebin:$PATH" sh "$np" --recent "$W"
t "check: a failing git log is exit 2" 2 - env PATH="$T/fakebin:$PATH" sh "$np" --check "$W"
printf '#!/bin/sh\ncase "$*" in *" ls-tree "*) exit 128 ;; esac\nexec %s "$@"\n' "$(command -v git)" >"$T/fakebin/git"
fresh
t "check: a failing git ls-tree is exit 2, not a project git does not know" 2 - env PATH="$T/fakebin:$PATH" sh "$np" --check "$W"
fresh; rewrite; cp "$W/work/now.md" "${T:?}/keep.md"; chmod 000 "$W/notes/personal"
if [ "$(id -u)" != 0 ]; then
  t "a group folder that cannot be opened is unreadable (write)" 2 "cannot read notes/personal" now "$W"
  same "a group folder that cannot be opened leaves the good page alone" "$W/work/now.md" "$T/keep.md"
  t "a group folder that cannot be opened is unreadable (check)" 2 "cannot read notes/personal" now --check "$W"
fi
chmod 755 "$W/notes/personal"
fresh; chmod 000 "$W/notes/personal/alpha"
if [ "$(id -u)" != 0 ]; then t "a project folder that cannot be opened is unreadable, not a pass" 2 "cannot read notes/personal/alpha" now --check "$W"; fi
chmod 755 "$W/notes/personal/alpha"
fresh; mkdir -p "$W/notes/personal/we#ird/planned-work"; front "$W/notes/personal/we#ird/index.md" 2026-03-10; commit 2026-03-10 hash; now "$W" >/dev/null 2>&1
grep -F '(../notes/personal/we%23ird/index.md)' "$W/work/now.md" >/dev/null && ok=$((ok + 1)) || fail "a hash in a folder name is encoded in the link"
fresh; mkdir -p "$W/notes/personal/tab	name/planned-work"
t "check: a folder name with a tab is reported, not a crash" 1 "NAME with a tab or a line break" now --check "$W"
fresh; mkdir -p "$W/notes/personal/line
break/planned-work"
t "check: a folder name with a line break is reported, not a crash" 1 "NAME with a tab or a line break" now --check "$W"

# --- no history
rm -rf "${W:?}"; mkdir -p "$W/work"; git init -q "$W"; front "$W/notes/personal/alpha/index.md" 2026-03-10; mkdir "$W/notes/personal/alpha/planned-work"
t "a repository with no commit yet: nothing to compare" 0 "current Now section" now "$W"
t "a repository with no commit yet: --recent has nothing" 0 - now --recent "$W"
[ -z "$OUT" ] && ok=$((ok + 1)) || fail "--recent prints nothing without history"

# --- --recent
fresh
echo a >"$W/notes/personal/alpha/a.md"; commit 2026-03-12 "alpha: the third change"
echo b >"$W/notes/business/acme/beta/b.md"; commit 2026-03-13 "beta: a subject | with a pipe"
echo c >"$W/notes/clients/gamma/c.md"; commit 2026-03-11 "gamma: the first change"
echo d >>"$W/notes/clients/gamma/index.md"; commit 2026-03-15 "front page only"
t "recent: three projects, newest first" 0 "beta, " now --recent "$W"
n=$(printf '%s\n' "$OUT" | wc -l | tr -d ' '); [ "$n" = 3 ] && ok=$((ok + 1)) || fail "recent: 3 lines, got $n"
printf '%s\n' "$OUT" | sed -n 1p | grep -q '^beta, .* ago: beta: a subject | with a pipe (notes/business/acme/beta/index.md)$' && ok=$((ok + 1)) || { fail "recent: the first line is beta, with the whole subject"; printf '%s\n' "$OUT" | sed 's/^/    /'; }
printf '%s\n' "$OUT" | sed -n 2p | grep -q '^alpha, ' && ok=$((ok + 1)) || fail "recent: the second is alpha"
printf '%s\n' "$OUT" | sed -n 3p | grep -q '^gamma, .*first change' && ok=$((ok + 1)) || fail "recent: the third is gamma, its front page commit not counted"
b=$(cat "$W/work/now.md" 2>/dev/null; ls -A "$W/work")
now --recent "$W" >/dev/null 2>&1; [ "$b" = "$(cat "$W/work/now.md" 2>/dev/null; ls -A "$W/work")" ] && ok=$((ok + 1)) || fail "recent writes nothing"
fresh; i=1; while [ $i -le 7 ]; do mkdir -p "$W/notes/personal/p$i/planned-work"; front "$W/notes/personal/p$i/index.md" 2026-03-10; echo x >"$W/notes/personal/p$i/n.md"; commit 2026-03-1$i "p$i"; i=$((i + 1)); done
now --recent "$W" >/dev/null; OUT=$(now --recent "$W"); n=$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')
[ "$n" = 5 ] && ok=$((ok + 1)) || fail "recent: at most five lines, got $n"
printf '%s\n' "$OUT" | sed -n 1p | grep -q '^p7, ' && ok=$((ok + 1)) || fail "recent: p7 first"

# --- the shipped skeleton, and the speed
if [ -n "$skel" ]; then
rm -rf "${W:?}"; mkdir -p "$W"; cp -R "${skel:?}/." "${W:?}"; git init -q "$W"; commit 2026-01-15 "the skeleton"
t "the shipped skeleton: --check is clean (the page in work/now.md is what the tool writes)" 0 "current Now section" now --check "$W"
cp "$W/work/now.md" "${T:?}/shipped.md"; rm "${W:?}/work/now.md"; now "$W" >/dev/null 2>&1
same "the shipped work/now.md equals a fresh write" "$T/shipped.md" "$W/work/now.md"
sh "$tools/check-kit.sh" --layout "$W" >"$T/layout.out" 2>&1; grep -q "now.md" "$T/layout.out" && fail "the layout check has no word on work/now.md" || ok=$((ok + 1))
fi
rm -rf "${W:?}"; mkdir -p "$W/work"; git init -q "$W"; p=1
while [ $p -le 3 ]; do
  d="$W/notes/personal/big$p"; mkdir -p "$d/planned-work" "$d/minutes"; front "$d/index.md" 2026-03-10
  i=1; while [ $i -le 1000 ]; do echo "note $i" >"$d/minutes/2026-03-10-n$i.md"; i=$((i + 1)); done
  p=$((p + 1))
done
commit 2026-03-10 "three thousand notes"
s0=$(date +%s); now "$W" >/dev/null 2>&1; rc=$?; now --check "$W" >/dev/null 2>&1; now --recent "$W" >/dev/null 2>&1; s1=$(date +%s)
[ $rc = 0 ] && [ $((s1 - s0)) -le 10 ] && ok=$((ok + 1)) || fail "write, check and recent on 3000 notes take $((s1 - s0)) seconds, exit $rc (limit 10)"

echo "now-page: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
