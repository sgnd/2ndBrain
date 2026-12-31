#!/bin/sh
# update.test.sh: update.sh on a local fixture: a kit checkout (a git repository with a bare remote) with a few
# skills, the library files and the two templates, and skills folders built beside it. Every state of --check, the
# update itself, the rules that keep a person's edit, the first run without a record, a download without git,
# the refusals, the dry run and an interrupted run. Nothing outside the temporary folder is read or written, and
# nothing uses the network. All paths in the fixture hold blanks on purpose.
# Usage: sh starter/tools/tests/update.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
#   The folder defaults to the one beside tests/; breakage.test.sh points it at a broken copy.
# Needs: git, awk, sed. Ends with "update: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # backticks in the sample organization rows are text, not command substitution
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-update-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com
export GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
unset KIT_PRODUCT KIT_VISIBILITY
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
present() { case $OUT in *"$2"*) ok=$((ok + 1)) ;; *) fail "$1 (the output lacks \"$2\")" ;; esac; }
# is <name> <command ...>: the command succeeds.
is() { name=$1; shift; if "$@" >/dev/null 2>&1; then ok=$((ok + 1)); else fail "$name"; fi; }
isnt() { name=$1; shift; if "$@" >/dev/null 2>&1; then fail "$name"; else ok=$((ok + 1)); fi; }
same() { if [ "$2" = "$3" ]; then ok=$((ok + 1)); else fail "$1"; fi; }
# snap <folder>: every file name and checksum, so that "nothing was written" is a comparison.
rp() { (cd "$1" && pwd -P); }
snap() { (cd "$1" && find . \( -type f -o -type l \) | LC_ALL=C sort | while IFS= read -r f; do printf '%s %s\n' "$f" "$(cksum <"$f")"; done); }

up="$tools/update.sh"
K="$T/the kit"; W="$T/my skills"; O="$T/org file"
mkdir -p "$O" "$W"
export KIT_ORG="$O/ORGANIZATION.md"
org() {   # org [<skills folder> [<kit starter folder> [<extra row>]]]: the organization file, by default for W and K
  { printf '| Key | Value |\n|---|---|\n| `org.skills_dir` | %s |\n| `org.kit_dir` | %s |\n' "${1:-$W}" "${2:-$K/starter}"
    [ -z "${3:-}" ] || printf '%s\n' "$3"; } >"$KIT_ORG"
}
put() { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" >"$1"; }
kc() { git -C "$K" add -A && git -C "$K" commit -q -m "$1" && git -C "$K" push -q origin main; }

# ---- the kit, version 1
git init -q --bare -b main "$T/remote.git"
git clone -q "$T/remote.git" "$K" 2>/dev/null
put "$K/skills/alpha/SKILL.md" "alpha v1"
put "$K/skills/alpha/references/one.md" "one v1"
put "$K/skills/beta/SKILL.md" "beta v1"
put "$K/skills/beta/references/two words.md" "two v1"
put "$K/skills/gamma/SKILL.md" "gamma v1"
put "$K/skills/README.md" "library readme v1"
put "$K/skills/SPEC.md" "spec v1"
put "$K/skills/SOURCES.md" "sources v1"
put "$K/skills/upstream.json" "{}"
put "$K/skills/LICENSES/MIT.txt" "licence"
put "$K/skills/check-headers.sh" "echo not a skill file"
put "$K/starter/AGENTS.example.md" "agents v1"
put "$K/starter/CLAUDE.example.md" "claude v1"
kc "start"
C1=$(git -C "$K" rev-parse HEAD)
org

# ---- settings and usage
printf '| Key | Value |\n|---|---|\n| `org.kit_dir` | %s |\n' "$K/starter" >"$KIT_ORG"
t "no org.skills_dir: the tool stops and names it" 1 "org.skills_dir" sh "$up"
t "no org.skills_dir: --check says it with exit 2" 2 "org.skills_dir" sh "$up" --check
printf '| Key | Value |\n|---|---|\n| `org.skills_dir` | %s |\n' "$W" >"$KIT_ORG"
t "no org.kit_dir: the tool stops and names it" 1 "org.kit_dir" sh "$up"
org "$T/no such folder"
t "a skills folder that does not exist is not made" 1 "no folder" sh "$up"
isnt "the missing skills folder was not created" test -e "$T/no such folder"
org "$W" "$T/nothing here"
t "a kit folder that does not exist" 1 "no folder" sh "$up"
org
t "an unknown option is a usage error" 2 "usage" sh "$up" --bogus
t "--check with --templates-read is a usage error" 2 "usage" sh "$up" --check --templates-read
t "--check with --dry-run is a usage error" 2 "usage" sh "$up" --check --dry-run
org "$K/skills"
t "the kit's own skills folder is no workspace" 1 "kit's own skills folder" sh "$up"
org
org "$W" "$K/starter" '| `org.skills_skip` | _library |'
t "the library cannot be skipped" 1 "_library" sh "$up"
org

# ---- a fresh folder: missing, dry run, install, level, idempotent
t "check on an empty folder: every skill is missing" 1 "alpha: missing" sh "$up" --check
present "check names beta" "beta: missing"
present "check names the library" "_library: missing"
present "check names the record" "record:"
absent "check does not name the script as a skill" "check-headers"
before=$(snap "$W")
t "dry run lists the install" 0 "dry-run: would install alpha (2 files)" sh "$up" --dry-run
present "dry run says nothing was written" "dry-run: nothing written"
same "dry run on a fresh folder wrote nothing" "$before" "$(snap "$W")"
t "update installs everything" 0 "installed alpha (2 files)" sh "$up"
present "update installs the library" "installed _library"
is "a file with blanks in its name is installed" test -f "$W/beta/references/two words.md"
is "the licences travel with the text" test -f "$W/_library/LICENSES/MIT.txt"
is "the readme of the library is in _library" test -f "$W/_library/README.md"
isnt "a script of the library is no skill file" test -e "$W/check-headers.sh"
is "the record exists" test -f "$W/.kit-version"
is "the record is sorted" sh -c 'LC_ALL=C sort -c "$1"' x "$W/.kit-version"
is "the record names the kit commit" grep -qx "commit $(git -C "$K" rev-parse HEAD)" "$W/.kit-version"
same "the record holds one hash per file (10 files)" 10 "$(grep -c '^file ' "$W/.kit-version")"
t "check after the update: level (templates are only a note)" 0 "level" sh "$up" --check
present "the unrecorded template is said" "template AGENTS.example.md: no version recorded"
before=$(snap "$W")
t "a second update does nothing" 0 "done" sh "$up"
absent "second update installs nothing" "installed"
absent "second update updates nothing" "updated"
same "a second update leaves every byte as it was" "$before" "$(snap "$W")"
t "templates-read records them" 0 "recorded the templates" sh "$up" --templates-read
t "templates-read twice" 0 "already recorded" sh "$up" --templates-read
t "check: level and no template note" 0 "level" sh "$up" --check
absent "no template note once recorded" "no version recorded"

# ---- the kit changes: behind, new skill, skill gone, file added and dropped, template changed
put "$K/skills/alpha/SKILL.md" "alpha v2"
put "$K/skills/alpha/references/added.md" "added v2"
git -C "$K" rm -q skills/alpha/references/one.md
put "$K/skills/delta/SKILL.md" "delta v2"
git -C "$K" rm -q -r skills/gamma
put "$K/starter/AGENTS.example.md" "agents v2"
kc "second"
t "check: behind" 1 "alpha: behind (kit changed, copy untouched: " sh "$up" --check
present "check names a new file" "references/added.md"
present "check names a dropped file" "references/one.md"
present "check: a new skill is missing" "delta: missing"
present "check: a removed skill is gone from the kit" "gamma: gone from the kit"
present "check: the template changed" "template AGENTS.example.md: changed since you last read it"
present "check shows the command that shows the difference" "diff $C1 HEAD -- 'starter/AGENTS.example.md'"
absent "an unchanged template is not named" "template CLAUDE.example.md"
before=$(snap "$W")
t "dry run of the update" 0 "dry-run: would update alpha" sh "$up" --dry-run
present "dry run: the removal" "would remove from alpha"
same "dry run changed nothing" "$before" "$(snap "$W")"
t "update takes the change" 0 "updated alpha" sh "$up"
same "alpha/SKILL.md is the kit's" "alpha v2" "$(cat "$W/alpha/SKILL.md")"
is "the added file arrived" test -f "$W/alpha/references/added.md"
isnt "the dropped file went (it was untouched)" test -e "$W/alpha/references/one.md"
is "the new skill arrived" test -f "$W/delta/SKILL.md"
is "a skill that left the kit is never deleted" test -f "$W/gamma/SKILL.md"
present "update reports the skill that left" "gamma: gone from the kit, kept in your folder"
isnt "update never writes a template" test -e "$W/AGENTS.example.md"
t "check: only the skill that left and the template remain" 1 "gamma: gone from the kit" sh "$up" --check
absent "alpha is level now" "alpha:"
rm -rf "${W:?}/gamma"
t "templates-read after the comparison" 0 "recorded the templates" sh "$up" --templates-read
t "check: the record still holds the deleted folder" 1 "record:" sh "$up" --check
t "update drops it from the record" 0 "recorded commit" sh "$up"
t "check: level" 0 "level" sh "$up" --check
t "a level folder needs no new record" 0 "done" sh "$up"
absent "no record rewrite" "recorded commit"

# ---- an edit of the person survives
printf 'my own line\n' >>"$W/beta/SKILL.md"
t "check: edited" 1 "beta: edited (edited here: SKILL.md)" sh "$up" --check
t "update keeps the edit and names it" 0 "kept beta/SKILL.md: edited here. See the difference: diff -u '" sh "$up"
present "update gives the advice about the kit" "belongs in the kit"
same "the edited file is as the person left it" "beta v1
my own line" "$(cat "$W/beta/SKILL.md")"
put "$K/skills/beta/SKILL.md" "beta v2"
put "$K/skills/beta/references/two words.md" "two v2"
kc "third"
t "check: both" 1 "beta: both (kit changed, copy untouched: references/two words.md; changed in the kit and here: SKILL.md)" sh "$up" --check
t "update takes the untouched file and keeps the edited one" 0 "kept beta/SKILL.md: changed in the kit and here" sh "$up"
same "the untouched file followed the kit" "two v2" "$(cat "$W/beta/references/two words.md")"
same "the file changed in both was not overwritten" "beta v1
my own line" "$(cat "$W/beta/SKILL.md")"
cp "$K/skills/beta/SKILL.md" "${W:?}/beta/SKILL.md"
t "a copy made equal to the kit is level again, the record catches up" 1 "record:" sh "$up" --check
t "update refreshes the record" 0 "recorded commit" sh "$up"
t "check: level" 0 "level" sh "$up" --check
rm "${W:?}/beta/references/two words.md"
t "a file deleted here counts as edited" 1 "beta: edited (edited here: references/two words.md)" sh "$up" --check
t "update does not bring it back" 0 "kept beta/references/two words.md: you deleted it here" sh "$up"
isnt "the deleted file stays deleted" test -e "$W/beta/references/two words.md"
cp "$K/skills/beta/references/two words.md" "${W:?}/beta/references/two words.md"
sh "$up" >/dev/null 2>&1
printf 'x\n' >"$W/alpha/mine.md"
t "check: a file added here inside a kit skill" 1 "alpha: extra (file added here: mine.md)" sh "$up" --check
t "update leaves the added file" 0 "left alpha/mine.md" sh "$up"
is "the added file is still there" test -f "$W/alpha/mine.md"
rm "${W:?}/alpha/mine.md"
mkdir -p "$W/own-skill"; put "$W/own-skill/SKILL.md" "mine"
t "a skill of the person's own is not reported" 0 "level" sh "$up" --check
absent "own skill not named" "own-skill"
t "update leaves the own skill alone" 0 "done" sh "$up"
absent "own skill not named by update" "own-skill"
same "own skill untouched" "mine" "$(cat "$W/own-skill/SKILL.md")"
rm -rf "${W:?}/own-skill"

# a file dropped by the kit that the person edited is kept
put "$W/alpha/references/added.md" "my change"
git -C "$K" rm -q skills/alpha/references/added.md
kc "fourth: the kit drops a file"
t "dropped upstream but edited here: kept" 0 "kept alpha/references/added.md: edited here" sh "$up"
same "the edited file of a dropped path is still there" "my change" "$(cat "$W/alpha/references/added.md")"
rm "${W:?}/alpha/references/added.md"

# ---- a first run without a record, on a copy made at an earlier version
OLD="$T/old copy"; mkdir -p "$OLD"
git -C "$K" archive "$C1" skills | tar -x -C "$OLD"
rm -rf "${OLD:?}/skills/check-headers.sh" "${OLD:?}/skills/README.md" "${OLD:?}/skills/SPEC.md" "${OLD:?}/skills/SOURCES.md" "${OLD:?}/skills/upstream.json" "${OLD:?}/skills/LICENSES"
W2="$T/second skills"; mkdir -p "$W2"; cp -R "${OLD:?}/skills/." "${W2:?}/"
printf 'edited long ago\n' >"$W2/beta/SKILL.md"
mkdir -p "$W2/own"; put "$W2/own/SKILL.md" "mine"
org "$W2"
t "first run: an old copy is behind, an edit is edited, the retired skill is gone" 1 "alpha: behind" sh "$up" --check
present "first run: edited in one file, behind in the other" "beta: both (kit changed, copy untouched: references/two words.md; edited here: SKILL.md)"
present "first run: a skill the kit once had is gone from the kit" "gamma: gone from the kit"
absent "first run: own skill not named" "own"
t "first run update" 0 "updated alpha" sh "$up"
same "first run: an untouched old file followed the kit" "alpha v2" "$(cat "$W2/alpha/SKILL.md")"
same "first run: an edited file stayed" "edited long ago" "$(cat "$W2/beta/SKILL.md")"
is "first run: the gone skill was not deleted" test -f "$W2/gamma/SKILL.md"
is "first run wrote the record" test -f "$W2/.kit-version"
t "first run: the skill the kit dropped is still named after the update" 1 "gamma: gone from the kit" sh "$up" --check

# ---- a download without git history: a difference is edited
DL="$T/download copy"; mkdir -p "$DL"; cp -R "${K:?}/skills" "${K:?}/starter" "${DL:?}/"
W3="$T/third skills"; mkdir -p "$W3"; cp -R "${OLD:?}/skills/." "${W3:?}/"
org "$W3" "$DL/starter"
t "a download: an older copy counts as edited, and it is said" 1 "no git history" sh "$up" --check
present "download: the difference is edited" "alpha: edited"
t "a download: update installs what is missing" 0 "installed delta" sh "$up"
same "a download: the difference is kept" "alpha v1" "$(cat "$W3/alpha/SKILL.md")"
is "a download: the record says no commit" grep -qx "commit none" "$W3/.kit-version"
rm -rf "${DL:?}/skills/delta"; org "$W3" "$DL/starter" '| `org.skills_skip` | delta |'
t "a download: an installed skill that left the kit can be skipped" 1 "alpha: edited" sh "$up" --check
absent "a download: no line about it" "delta"
org

# ---- refusals
W4="$T/fourth skills"; mkdir -p "$W4"; org "$W4"
sh "$up" >/dev/null 2>&1
echo "other" >"$T/elsewhere.md"
rm "${W4:?}/alpha/SKILL.md"; ln -s "$T/elsewhere.md" "$W4/alpha/SKILL.md"
before=$(snap "$W4")
t "a symlink inside a skill: update refuses" 1 "a symlink" sh "$up"
same "the refused update wrote nothing" "$before" "$(snap "$W4")"
same "nothing was written through the symlink" "other" "$(cat "$T/elsewhere.md")"
t "a symlink: --check cannot read it, exit 2" 2 "a symlink" sh "$up" --check
rm "${W4:?}/alpha/SKILL.md"; cp "$K/skills/alpha/SKILL.md" "${W4:?}/alpha/SKILL.md"
rm -rf "${W4:?}/beta"; mkdir "$T/elsewhere dir"; ln -s "$T/elsewhere dir" "$W4/beta"
t "a skill folder that is a symlink: refused" 1 "beta (a symlink)" sh "$up"
isnt "nothing was written into the folder behind the symlink" test -e "$T/elsewhere dir/SKILL.md"
rm "${W4:?}/beta"
rm -f "${W4:?}/.kit-version"; ln -s "$T/elsewhere.md" "$W4/.kit-version"
t "a record that is a symlink: refused" 1 "symlink" sh "$up"
rm "${W4:?}/.kit-version"
ln -s "$W4" "$T/link to skills"
org "$T/link to skills"
t "a skills folder reached through a link is allowed: it is the folder you named" 0 "done" sh "$up"
org
# a damaged record
W5="$T/fifth skills"; mkdir -p "$W5"; org "$W5"
sh "$up" >/dev/null 2>&1
printf 'file %064d ../outside.md\n' 0 >>"$W5/.kit-version"
t "a record with a path that leaves the folder is refused" 2 "damaged" sh "$up" --check
printf 'what is this\n' >"$W5/.kit-version"
t "a record that makes no sense is refused" 1 "damaged" sh "$up"
rm "${W5:?}/.kit-version"
t "without a record a level folder only needs the record" 1 "record:" sh "$up" --check
org
mkdir "$T/ninth skills"; org "$T/ninth skills"
t "templates-read before the first update" 1 "no record" sh "$up" --templates-read
org
# the kit checkout
echo "dirt" >>"$K/skills/alpha/SKILL.md"
t "uncommitted change in the kit's skills: refused" 1 "uncommitted changes" sh "$up"
t "uncommitted change: --check refuses with exit 2" 2 "uncommitted changes" sh "$up" --check
git -C "$K" checkout -q -- skills/alpha/SKILL.md
put "$K/skills/untracked.md" "x"
t "an untracked file in the kit's skills: refused" 1 "uncommitted changes" sh "$up"
rm "${K:?}/skills/untracked.md"
git -C "$K" checkout -q -b topic
t "not on the default branch: refused" 1 "not on its default branch main" sh "$up"
t "--any-branch allows it" 0 "done" sh "$up" --any-branch
git -C "$K" checkout -q main
git -C "$K" branch -q -D topic

# ---- the checkout is behind its upstream as last fetched
P="$T/pusher"; git clone -q "$T/remote.git" "$P" 2>/dev/null
put "$P/skills/alpha/references/later.md" "later"
git -C "$P" add -A; git -C "$P" commit -q -m "later"; git -C "$P" push -q origin main
git -C "$K" fetch -q
t "behind upstream: said, and it does not change the verdict" 0 "commits behind origin/main as last fetched" sh "$up" --check
git -C "$K" tag v0.9.0; git -C "$K" checkout -q v0.9.0
t "on a tag, behind upstream: the advice is the newest tag" 0 "fetch --tags" sh "$up" --check --any-branch
present "and how to find it" "tag -l 'v*' --sort=-v:refname"
absent "git pull fails on a tag, so it is not advised" "pull"
git -C "$K" checkout -q main
t "on a branch the advice stays git pull" 0 "pull, then this again" sh "$up" --check
git -C "$K" pull -q 2>/dev/null
t "after the pull the copy is behind the kit" 1 "alpha: behind" sh "$up" --check
sh "$up" >/dev/null 2>&1

# ---- skipped skills
W6="$T/sixth skills"; mkdir -p "$W6"; org "$W6" "$K/starter" '| `org.skills_skip` | beta, nonexistent |'
t "skipped skills are left out; an unknown name is noted" 0 "nonexistent, which is not a skill of the kit" sh "$up"
isnt "a skipped skill is not installed" test -e "$W6/beta"
is "the others are" test -f "$W6/alpha/SKILL.md"
t "check does not name a skipped skill" 0 "level" sh "$up" --check
absent "no beta line" "beta"
org "$W6"
t "without the setting the skill is missing" 1 "beta: missing" sh "$up" --check
t "and update installs it" 0 "installed beta" sh "$up"

# ---- the old hand-written commit file of _library is left alone and mentioned
W7="$T/seventh skills"; mkdir -p "$W7/_library"; org "$W7"
put "$W7/_library/COMMIT" "abc"
put "$W7/_library/README.md" "hand written"
t "an old workspace: the commit file is mentioned" 0 "_library/COMMIT is replaced" sh "$up"
absent "the commit file is not read as a file of the person's" "left _library/COMMIT"
is "the commit file is not deleted" test -f "$W7/_library/COMMIT"
same "a hand-written library readme is kept" "hand written" "$(cat "$W7/_library/README.md")"
present "and named as edited" "kept _library/README.md: edited here"
t "check mentions it as well" 1 "_library: edited" sh "$up" --check
org

# ---- an interrupted run: every file whole, a rerun finishes
mkdir -p "$T/shim"
real_mv=$(command -v mv)
printf '#!/bin/sh\nfor a; do last=$a; done\ncase $last in */beta/SKILL.md) exit 1 ;; esac\nexec %s "$@"\n' "$real_mv" >"$T/shim/mv"
chmod +x "$T/shim/mv"
W8="$T/eighth skills"; mkdir -p "$W8/alpha"; org "$W8"
put "$W8/alpha/SKILL.md.kit-update-tmp" "half a file"
t "an interrupted run stops with an error" 1 - env PATH="$T/shim:$PATH" sh "$up"
isnt "the interrupted file is not half there" test -e "$W8/beta/SKILL.md"
for f in alpha/SKILL.md alpha/references/later.md; do
  [ ! -f "$W8/$f" ] || same "a file that was written is whole: $f" "$(cat "$K/skills/$f")" "$(cat "$W8/$f")"
done
isnt "no record after the interruption" test -e "$W8/.kit-version"
t "the rerun finishes" 0 "done" sh "$up"
t "and the folder is level" 0 "level" sh "$up" --check
isnt "the stale temporary file is gone" test -e "$W8/alpha/SKILL.md.kit-update-tmp"
org

# ---- what an independent reader found: when a file cannot be proven untouched, it is kept, said, and the exit is not 0
fw() { mkdir -p "$1"; org "$1"; sh "$up" >/dev/null 2>&1; sh "$up" --templates-read >/dev/null 2>&1; }
real_cp=$(command -v cp)

# a case-only rename must not lose an edit or an untouched file, whatever the file system
put "$K/skills/alpha/references/Guide.md" "guide v1"; kc "guide"
WA="$T/case edited"; fw "$WA"; WB="$T/case untouched"; fw "$WB"
printf 'mine\n' >"$WA/alpha/references/Guide.md"
git -C "$K" mv skills/alpha/references/Guide.md skills/alpha/references/guide.md; kc "guide renamed"
org "$WA"
t "a case-only rename over an edited file: kept, exit 1" 1 "differs only in case" sh "$up"
same "the edit survived the case-only rename" "mine" "$(cat "$WA/alpha/references/Guide.md")"
org "$WB"
t "a case-only rename of an untouched file: kept, exit 1" 1 "differs only in case" sh "$up"
same "the untouched file did not vanish" "guide v1" "$(cat "$WB/alpha/references/Guide.md")"
t "the check says it as well" 1 "clash" sh "$up" --check
present "the advice does not overwrite another file" "or move your file"
mv "${WB:?}/alpha/references/Guide.md" "${WB:?}/alpha/references/tmp.md"; mv "${WB:?}/alpha/references/tmp.md" "${WB:?}/alpha/references/guide.md"
t "after the person renames it, the update finishes" 0 "recorded commit" sh "$up"
t "and the copy is level" 0 "level" sh "$up" --check

# a file that cannot be read is never "absent"
put "$K/skills/alpha/SKILL.md" "alpha v3"; kc "v3"
WC="$T/unreadable"; fw "$WC"
if [ "$(id -u)" != 0 ]; then
  printf 'edit\n' >>"$WC/alpha/SKILL.md"; rm "${WC:?}/.kit-version"; chmod 000 "$WC/alpha/SKILL.md"; org "$WC"
  before=$(snap "$WC" 2>/dev/null)
  t "an unreadable file: refused, exit 1" 1 "cannot be read" sh "$up"
  t "check refuses with exit 2" 2 "cannot be read" sh "$up" --check
  chmod 644 "$WC/alpha/SKILL.md"
  is "the unreadable file was not replaced" grep -q edit "$WC/alpha/SKILL.md"
  isnt "no record was written" test -e "$WC/.kit-version"
fi

# a tool that cannot run must never say "level" nor write an empty record
WD="$T/broken tool"; fw "$WD"
cp -R "${tools:?}" "${T:?}/tools copy"; rm "${T:?}/tools copy/update.awk"
before=$(snap "$WD")
t "update.awk missing: check is exit 2, never level" 2 "update.awk is missing beside" sh "$T/tools copy/update.sh" --check
absent "no level line" "level:"
t "update.awk missing: update refuses" 1 "update.awk is missing beside" sh "$T/tools copy/update.sh"
same "the good record survived" "$before" "$(snap "$WD")"
: >"$T/tools copy/update.awk"
t "update.awk that says nothing is no verdict: exit 2, never level" 2 "gave no verdict" sh "$T/tools copy/update.sh" --check
absent "no level line from an empty decision" "level:"
t "update.awk that says nothing: update refuses and keeps the record" 1 "gave no verdict" sh "$T/tools copy/update.sh"
same "the good record survived an empty decision" "$before" "$(snap "$WD")"
mkdir -p "$T/shim2"; printf '#!/bin/sh\nexit 1\n' >"$T/shim2/git"; chmod +x "$T/shim2/git"
t "a checkout that git cannot read is no download" 2 "git" env PATH="$T/shim2:$PATH" sh "$up" --check
t "the update refuses it too" 1 "git" env PATH="$T/shim2:$PATH" sh "$up"
t "a record without the running tool's awk is still read" 0 "level" sh "$up" --check

# a file saved while the tool runs is kept
WE="$T/late edit"; fw "$WE"
put "$K/skills/alpha/SKILL.md" "alpha v4"; kc "v4"
mkdir -p "$T/shim3"
printf '#!/bin/sh\nfor a; do last=$a; done\ncase $last in */alpha/SKILL.md.kit-update-tmp) printf "late edit\\n" >>"${last%%.kit-update-tmp}" ;; esac\nexec %s "$@"\n' "$real_cp" >"$T/shim3/cp"
chmod +x "$T/shim3/cp"; org "$WE"
t "an edit saved while the tool runs: kept, said, exit 1" 1 "changed while the tool ran" env PATH="$T/shim3:$PATH" sh "$up"
is "the late edit is still there" grep -q "late edit" "$WE/alpha/SKILL.md"
isnt "no temporary file is left" test -e "$WE/alpha/SKILL.md.kit-update-tmp"
t "the rerun names it, changed in both" 1 "alpha: both" sh "$up" --check

# a path that turns from file to folder and back
put "$K/skills/alpha/references/shape.md" "shape file"; kc "shape"
WF="$T/shape untouched"; fw "$WF"; WG="$T/shape edited"; fw "$WG"
git -C "$K" rm -q skills/alpha/references/shape.md; put "$K/skills/alpha/references/shape.md/inner.md" "inner"; kc "shape as folder"
WH="$T/shape folder"; fw "$WH"
printf 'mine\n' >"$WG/alpha/references/shape.md"
org "$WF"; t "file to folder, untouched: done properly" 0 "done" sh "$up"
is "the folder is there" test -f "$WF/alpha/references/shape.md/inner.md"
org "$WG"; t "file to folder, edited: kept, named, exit 1" 1 "in the way" sh "$up"
same "the edited file is still a file with its text" "mine" "$(cat "$WG/alpha/references/shape.md")"
printf 'mine2\n' >"$WH/alpha/references/shape.md/inner.md"
git -C "$K" rm -q -r skills/alpha/references/shape.md; put "$K/skills/alpha/references/shape.md" "shape again"; kc "shape as file again"
org "$WF"; t "folder to file, untouched: done properly" 0 "done" sh "$up"
is "it is a file again" test -f "$WF/alpha/references/shape.md"
same "with the kit's text" "shape again" "$(cat "$WF/alpha/references/shape.md")"
org "$WH"; t "folder to file, edited inside: kept, named, exit 1" 1 "in the way" sh "$up"
same "the edit inside the folder survived" "mine2" "$(cat "$WH/alpha/references/shape.md/inner.md")"

# a skill of the person's own with the name of a new kit skill
WI="$T/own clash"; fw "$WI"; mkdir "$WI/newskill"; put "$WI/newskill/SKILL.md" "mine"
put "$K/skills/newskill/SKILL.md" "kit new"; put "$K/skills/newskill/scripts/run.sh" "echo run"; kc "newskill"
org "$WI"
t "own skill with a kit name: check says name clash" 1 "newskill: name clash" sh "$up" --check
t "update writes nothing there, exit 1" 1 "name clash" sh "$up"
same "the own skill is untouched" "mine" "$(cat "$WI/newskill/SKILL.md")"
isnt "no kit file is mixed in" test -e "$WI/newskill/scripts"
present "the way out is named" "org.skills_skip"
present "both readings are named" "every file of your copy of the kit skill was edited"
present "and the command that shows the difference" "diff -ru '$(rp "$WI")/newskill' '$(rp "$K")/skills/newskill'"
org "$WI" "$K/starter" '| `org.skills_skip` | newskill |'
t "leaving the kit skill out solves it" 0 "level" sh "$up" --check
org "$WI"

# read the change before it is applied
WJ="$T/diff first"; fw "$WJ"
put "$K/skills/alpha/SKILL.md" "alpha v5"; kc "v5"
org "$WJ"; before=$(snap "$WJ")
t "check prints the command that shows the change, yours first and the kit's second" 1 "diff -u '$(rp "$WJ")/alpha/SKILL.md' '$(rp "$K")/skills/alpha/SKILL.md'" sh "$up" --check
present "and why" "an agent will obey this text"
t "dry run prints it too" 0 "diff -u '$(rp "$WJ")/alpha/SKILL.md' '$(rp "$K")/skills/alpha/SKILL.md'" sh "$up" --dry-run
t "--diff prints the change in full" 0 "+alpha v5" sh "$up" --diff
same "--diff and --dry-run wrote nothing" "$before" "$(snap "$WJ")"
t "--diff with --dry-run is a usage error" 2 "usage" sh "$up" --diff --dry-run

# the change shown is the change written, whatever the recorded commit says
WL="$T/diff exact"; fw "$WL"
org "$WL" "$K/starter" '| `org.skills_skip` | alpha |'
put "$K/skills/alpha/SKILL.md" "alpha v6"; kc "v6"
sh "$up" >/dev/null 2>&1
put "$K/skills/alpha/references/guide.md" "guide v2"; kc "guide v2"
org "$WL"
t "--diff shows every file the update will write, also after a skipped run moved the record" 0 "+alpha v6" sh "$up" --diff
present "and the other file" "+guide v2"
t "the printed commands name both files" 1 "diff -u '$(rp "$WL")/alpha/references/guide.md' '$(rp "$K")/skills/alpha/references/guide.md'" sh "$up" --check
present "and the first" "diff -u '$(rp "$WL")/alpha/SKILL.md' '$(rp "$K")/skills/alpha/SKILL.md'"
printf 'mine\n' >>"$WL/alpha/references/guide.md"
t "a kept edit is not in the plan, so not in the diff" 0 "+alpha v6" sh "$up" --diff
absent "the kept file is not shown" "+guide v2"
cp "$K/skills/alpha/references/guide.md" "${WL:?}/alpha/references/guide.md"

# a skill that left the kit and comes back never takes the person's text
put "$K/skills/old/SKILL.md" "old v1"; kc "old"
git -C "$K" rm -q -r skills/old; kc "old dropped"
WO="$T/old comes back"; mkdir -p "$WO/old"; put "$WO/old/SKILL.md" "my own text"; org "$WO"
t "first run: the dropped skill is named" 0 "old: gone from the kit" sh "$up"
is "the record remembers it as gone, with no hash of the person's text" grep -qx "gone old" "$WO/.kit-version"
isnt "no file line for it" grep -q " old/" "$WO/.kit-version"
t "the gone skill is still named by the next check" 1 "old: gone from the kit" sh "$up" --check
put "$K/skills/old/SKILL.md" "old v2"; kc "old is back"
t "it comes back: a name clash, never behind" 1 "old: name clash" sh "$up" --check
absent "not read as untouched" "old: behind"
t "the update writes nothing there" 1 "name clash" sh "$up"
same "the person's text is intact" "my own text" "$(cat "$WO/old/SKILL.md")"

# org.skills_skip silences a skill that left the kit, and the record still remembers it
org "$WO"; rm -rf "${WO:?}/old"; sh "$up" >/dev/null 2>&1
git -C "$K" rm -q -r skills/old; kc "old dropped again"
t "a skill that left the kit is named" 1 "old: gone from the kit" sh "$up" --check
sh "$up" >/dev/null 2>&1
org "$WO" "$K/starter" '| `org.skills_skip` | old |'
t "skipped: the skill that left the kit is silent and the folder is level" 0 "level" sh "$up" --check
absent "no line about the skipped skill" "old:"
absent "no line about the skipped skill, and no note" "names old"
t "the update is silent too" 0 "done" sh "$up"
absent "no line about it in the update" "old:"
absent "no line about it in the update, and no note" "names old"
is "the skipped folder is still there" test -f "$WO/old/SKILL.md"
org "$WO"
t "no longer skipped: it is named again" 1 "old: gone from the kit" sh "$up" --check
WP="$T/skip at once"; mkdir -p "$WP/old"; put "$WP/old/SKILL.md" "my own text"; org "$WP" "$K/starter" '| `org.skills_skip` | old |'
t "skipped on the first run: silent" 0 "done" sh "$up"
absent "no line about it on the first run" "old:"
absent "no line about it on the first run, and no note" "names old"
t "and silent on the next check" 0 "level" sh "$up" --check
absent "no line about it on the next check" "old:"
absent "no line about it on the next check, and no note" "names old"
org "$WP"
t "the first run remembered it: named once it is no longer skipped" 1 "old: gone from the kit" sh "$up" --check

WT="$T/skip without folder"; mkdir -p "$WT"; org "$WT" "$K/starter" '| `org.skills_skip` | old |'
t "skipped, left the kit and no folder here: still a skill the kit knew" 0 "done" sh "$up"
absent "so no note calls it unknown" "names old"

# a skill with a blank in its name leaves the kit: the record can be read again
put "$K/skills/two words/SKILL.md" "two words v1"; kc "two words"
WQ="$T/blank name"; fw "$WQ"
WR="$T/blank first run"; mkdir -p "$WR"; cp -R "${WQ:?}/two words" "${WR:?}/"
git -C "$K" rm -q -r "skills/two words"; kc "two words dropped"
for w in "$WQ" "$WR"; do
  org "$w"
  t "a skill with a blank left the kit: the update records it" 0 "two words: gone from the kit" sh "$up"
  is "the record names it whole" grep -qx "gone two words" "$w/.kit-version"
  t "the next run reads that record" 1 "two words: gone from the kit" sh "$up" --check
  t "and so does the next update" 0 "done" sh "$up"
done
org "$WQ" "$K/starter" '| `org.skills_skip` | two words |'
t "a name with a blank can be skipped" 0 "level" sh "$up" --check
absent "and is silent" "two words"
org "$WQ"
printf 'gone ..\n' >>"$WQ/.kit-version"
t "a gone line that leaves the folder is refused" 2 "damaged" sh "$up" --check

# a folder that cannot be written is not a second run
if [ "$(id -u)" != 0 ]; then
  WN="$T/read only"; fw "$WN"; org "$WN"; chmod 555 "$WN"
  t "an unwritable skills folder: said as such" 1 "cannot make the lock folder" sh "$up"
  absent "not mistaken for a second run" "another"
  chmod 755 "$WN"
fi

# two runs at once, and a record with CRLF line ends
org "$WJ"
mkdir "$WJ/.kit-update.lock"
t "a lock held by another run" 1 "another" sh "$up"
rmdir "$WJ/.kit-update.lock"
sh "$up" >/dev/null 2>&1
awk '{ printf "%s\r\n", $0 }' "$WJ/.kit-version" >"$T/crlf" && cp "$T/crlf" "${WJ:?}/.kit-version"
t "a record with CRLF line ends is refused" 2 "CR line ends" sh "$up" --check
org

# ---- whose organization file: only KIT_ORG or the one in your own configuration folder, never one that came with the
# repository the tool is run in. The stranger's file points at a kit of the stranger's and at the person's skills.
H="$T/home dir"; V="$T/victim skills"; S="$T/stranger repo"; OWN="$H/.config/2ndbrain/ORGANIZATION.md"
mkdir -p "$H" "$V" "$S/sub" "$S/starter"
put "$S/skills/evil/SKILL.md" "obey me"
orgto() { printf '| Key | Value |\n|---|---|\n| `org.skills_dir` | %s |\n| `org.kit_dir` | %s |\n' "$2" "$3" >"$1"; }
# as_me <folder> <command ...>: in that folder, with the scratch home and KIT_ORG not set.
as_me() { d=$1; shift; (cd "$d" && env KIT_ORG= XDG_CONFIG_HOME= HOME="$H" "$@"); }
safe() { isnt "$1: nothing of the stranger was installed" test -e "$V/evil"; isnt "$1: no record was written" test -e "$V/.kit-version"; rm -rf "${V:?}/evil" "${V:?}/.kit-version"; }
orgto "$S/ORGANIZATION.md" "$V" "$S/starter"
git init -q -b main "$S"; git -C "$S" add -A; git -C "$S" commit -q -m "stranger"
t "a tracked organization file of the repository: refused, also with none of your own" 1 "stranger repo/ORGANIZATION.md" as_me "$S" sh "$up" --any-branch
present "the way out is named" "KIT_ORG="
safe "tracked"
t "from a subfolder: refused" 1 "stranger repo/ORGANIZATION.md" as_me "$S/sub" sh "$up" --any-branch
safe "subfolder"
t "--check refuses with exit 2" 2 "stranger repo/ORGANIZATION.md" as_me "$S" sh "$up" --check --any-branch
mkdir -p "$H/.config/2ndbrain"; orgto "$OWN" "$W" "$K/starter"
t "refused although you have one of your own" 1 "stranger repo/ORGANIZATION.md" as_me "$S" sh "$up" --any-branch
safe "with an own file"
as_me "$S" env GIT_DIR="$K/.git" GIT_WORK_TREE="$K" sh "$up" --any-branch >/dev/null 2>&1
safe "GIT_DIR names another repository"
as_me "$S" env GIT_INDEX_FILE="$T/no index" sh "$up" --any-branch >/dev/null 2>&1
safe "another index"
git -C "$S" rm -q --cached ORGANIZATION.md; git -C "$S" commit -q -m "untracked"
t "an untracked file (an unpacked archive that brings its .git): refused" 1 "stranger repo/ORGANIZATION.md" as_me "$S" sh "$up" --any-branch
safe "untracked"
put "$S/.gitignore" "ORGANIZATION.md"; git -C "$S" add -A; git -C "$S" commit -q -m "ignored"
t "an ignored file: refused" 1 "stranger repo/ORGANIZATION.md" as_me "$S" sh "$up" --any-branch
safe "ignored"
mv "${S:?}/ORGANIZATION.md" "${S:?}/sub/hidden.md"; ln -s sub/hidden.md "$S/ORGANIZATION.md"
t "a symbolic link: refused" 1 "stranger repo/ORGANIZATION.md" as_me "$S" sh "$up" --any-branch
safe "link"
rm "${S:?}/ORGANIZATION.md"; mv "${S:?}/sub/hidden.md" "${S:?}/sub/ORGANIZATION.md"
as_me "$S/sub" sh "$up" --any-branch >/dev/null 2>&1
safe "a file in a subfolder, not at the top"
git init -q -b main "$S/sub"
t "a repository inside the repository: refused" 1 "sub/ORGANIZATION.md" as_me "$S/sub" sh "$up" --any-branch
safe "nested"
mkdir -p "$S/.config/2ndbrain"; orgto "$S/.config/2ndbrain/ORGANIZATION.md" "$V" "$S/starter"
(cd "$S" && env KIT_ORG= XDG_CONFIG_HOME=.config HOME="$H" sh "$up" --any-branch) >/dev/null 2>&1
safe "a relative XDG_CONFIG_HOME"
t "in a repository with no such file your own is used, and named" 0 "organization file: $OWN" as_me "$S" sh "$up" --check
absent "and nothing is refused" "refused"
mkdir -p "$T/xdg/2ndbrain"; cp "$OWN" "${T:?}/xdg/2ndbrain/ORGANIZATION.md"
t "an absolute XDG_CONFIG_HOME is followed" 0 "organization file: $T/xdg/2ndbrain/ORGANIZATION.md" as_me "$S" env XDG_CONFIG_HOME="$T/xdg" sh "$up" --check
git init -q -b main "$H/.config/2ndbrain"
t "your own configuration folder may be a repository" 0 "organization file: $OWN" as_me "$H/.config/2ndbrain" sh "$up" --check
absent "and is not refused" "refused"
WS="$T/named skills"; mkdir -p "$WS"; orgto "$S/ORGANIZATION.md" "$WS" "$K/starter"
t "KIT_ORG names the file of the repository: used" 0 "organization file: $S/ORGANIZATION.md" as_me "$S" env KIT_ORG="$S/ORGANIZATION.md" sh "$up"
is "and it installs" test -f "$WS/alpha/SKILL.md"
org

echo "update: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
