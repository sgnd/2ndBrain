#!/bin/sh
# push-guard.test.sh: pre-push.sh, install-hooks.sh, check-public-push.sh and archive-push.sh against local bare
# repositories and gh-stub.sh. The bare repositories sit in a folder named github.com, so an address there reads as a
# GitHub one (owner/name) while every push stays on this disk. Nothing is published, and the real gh is never called.
# Usage: sh starter/tools/tests/push-guard.test.sh [<tools folder>]   (KIT_FAIL_FAST=1 stops at the first unexpected case)
# Needs: git, awk, sed, jq. Ends with "push-guard: N cases as expected, M not". Exit 0 when every case went as expected.
# shellcheck disable=SC2016  # the sh -c scripts read their own arguments
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-push-guard.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME="Jane Example" GIT_AUTHOR_EMAIL=jane@example.com GIT_COMMITTER_NAME="Jane Example" GIT_COMMITTER_EMAIL=jane@example.com
unset PRIVATE_WORDS_TEXT KIT_VISIBILITY KIT_PUSH KIT_FOREIGN_OK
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
# same <name> <got> <want>
same() { if [ "$2" = "$3" ]; then ok=$((ok + 1)); else fail "$1 (got \"$2\", wanted \"$3\")"; fi; }

F=$T/f; H=$F/github.com/demo; S=$F/stub; mkdir -p "$H" "$S/trees/demo" "$S/visibility-of/demo" "$F/notes/personal/alpha/planned-work" || exit 1
export KIT_ORG="$F/ORGANIZATION.md" KIT_PRODUCT=app KIT_GH="$here/gh-stub.sh" STUB_DIR="$S" STUB_REPO=demo/app STUB_BARE="$H/app.git" KIT_READ_WAIT=0 KIT_DATE=2026-12-07
cat >"$KIT_ORG" <<EOF
| Key | Value |
|---|---|
| \`org.author\` | Jane Example <jane@example.com> |
| \`org.notes_dir\` | $F/notes |
| \`products.app.repo\` | demo/app |
| \`products.app.list\` | personal/alpha/planned-work/index.md |
| \`products.app.prefix\` | XY |
| \`products.app.public_ids\` | no |
| \`products.tok.prefix\` | DBA, EB |
| \`private.word.1\` | Fabrikam |
| \`private.allow_path.1\` | \`demo/app:docs/compare.*.md \\bfabrikam\\b\` |
| \`private.repo.1\` | demo/secret |
| \`archive.repo\` | demo/archive |
EOF
printf '| ID | Status |\n|---|---|\n| XY1 | open |\n' >"$F/notes/personal/alpha/planned-work/index.md"
echo PUBLIC >"$S/visibility-of/demo/app"; echo PRIVATE >"$S/visibility-of/demo/archive"; echo PRIVATE >"$S/visibility-of/demo/secret"
for r in app archive secret; do git init -q --bare "$H/$r.git" || exit 1; done
git --git-dir="$H/app.git" symbolic-ref HEAD refs/heads/main
W=$F/w; git init -q -b main "$W" || exit 1; cd "$W" || exit 1
git remote add origin "$H/app.git"
echo one >a.txt; git add a.txt; git commit -qm "docs: first"; git push -q origin main
main=$(git rev-parse HEAD)
P="$tools/pre-push.sh"
zero=0000000000000000000000000000000000000000

# mark <sha> <remote ref> ...: a marker file as push_marked (lib.sh) writes it, naming these refs; M is its path.
M=$F/marker
mark() { : >"$M"; while [ $# -gt 1 ]; do printf '%s %s\n' "$1" "$2" >>"$M"; shift 2; done; }
# hook <want exit> <want text> <name> <address> <ref line ...>: runs pre-push.sh as Git does, one line a ref.
hook() { hw=$1; ht=$2; hn=$3; ha=$4; shift 4; printf '%s\n' "$@" >"$F/lines"; t "hook: $hn" "$hw" "$ht" sh -c 'sh "$1" origin "$2" <"$3"' _ "$P" "$ha" "$F/lines"; }

# ---- pre-push.sh: what Git hands the hook, one line a ref.
mark "$main" refs/heads/archive/x
hook 1 "archive-push.sh" "an archive branch on a public remote is refused, also when the marker names it" "$H/app.git" "refs/heads/archive/x $main refs/heads/archive/x $zero"
case $OUT in *"demo/archive under refs/archive/<owner>-<repo>/<branch>"*) ok=$((ok + 1)) ;; *) fail "hook: the refusal names the archive repository and the ref form" ;; esac
export KIT_PUSH="$M"
hook 1 "archive name" "a ref under refs/archive/ on a public remote is refused" "$H/app.git" "HEAD $main refs/archive/2026-12-07/x $zero"
unset KIT_PUSH
hook 1 "not named by a kit tool" "a push without the marker is refused on a public remote" "$H/app.git" "refs/heads/feat/x $main refs/heads/feat/x $zero"
export KIT_PUSH=1
hook 1 "not named by a kit tool" "an exported KIT_PUSH=1 is no marker" "$H/app.git" "refs/heads/feat/x $main refs/heads/feat/x $zero"
mark "$main" refs/heads/feat/x; export KIT_PUSH="$M"
hook 0 - "the ref the marker names passes" "$H/app.git" "refs/heads/feat/x $main refs/heads/feat/x $zero"
hook 1 "refs/tags/v9 was not named" "an extra ref beside the named one is refused (followTags, refspecs, mirror)" "$H/app.git" \
  "refs/heads/feat/x $main refs/heads/feat/x $zero" "refs/tags/v9 $main refs/tags/v9 $zero"
hook 1 "not named by a kit tool" "the named ref with another commit is refused" "$H/app.git" "refs/heads/feat/x 1234567890123456789012345678901234567890 refs/heads/feat/x $zero"
unset KIT_PUSH
hook 0 - "a deletion passes without the marker" "$H/app.git" "(delete) $zero refs/heads/archive/x $main"
hook 0 - "a private remote needs no marker" "$H/secret.git" "refs/heads/archive/x $main refs/heads/archive/x $zero"
: >"$S/repo-view-fails"
hook 1 "not named by a kit tool" "a visibility GitHub does not answer counts as public" "$H/secret.git" "refs/heads/feat/x $main refs/heads/feat/x $zero"
rm "${S:?}/repo-view-fails"
# SSH host aliases: KIT_SSH stands in for ssh -G.
printf '#!/bin/sh\ncase $2 in gh-work) echo "hostname github.com" ;; lab) echo "hostname code.example.org" ;; *) echo "hostname $2" ;; esac\n' >"$F/ssh"; chmod +x "$F/ssh"
export KIT_SSH="$F/ssh"
hook 1 "not named by a kit tool" "an SSH alias that resolves to github.com is checked" "git@gh-work:demo/app.git" "refs/heads/feat/x $main refs/heads/feat/x $zero"
hook 1 "archive name" "an archive name on an SSH alias of github.com is refused" "git@gh-work:demo/app.git" "refs/heads/archive/x $main refs/heads/archive/x $zero"
hook 1 "cannot tell where" "an alias that resolves to no known host counts as public" "git@gh-nowhere:demo/x.git" "refs/heads/feat/x $main refs/heads/feat/x $zero"
hook 0 - "an alias of a known host that is not GitHub is not checked" "git@lab:team/x.git" "refs/heads/feat/x $main refs/heads/feat/x $zero"
hook 0 - "an https address of another host is not checked" "https://code.example.org/team/x.git" "refs/heads/feat/x $main refs/heads/feat/x $zero"
unset KIT_SSH

# ---- install-hooks.sh: keeps an earlier hook, and a real git push goes through the installed one.
printf '#!/bin/sh\necho earlier hook ran >&2\n[ ! -e "%s/earlier-says-no" ]\n' "$F" >.git/hooks/pre-push; chmod +x .git/hooks/pre-push
t "install: installs in a public checkout and keeps the earlier hook" 0 "kept the earlier pre-push hook" sh "$tools/install-hooks.sh"
same "install: the earlier hook is kept as pre-push.kit-chained" "$(grep -c 'earlier hook ran' .git/hooks/pre-push.kit-chained)" 1
t "install: run again, it rewrites its own hook and keeps the chained one" 0 "installed the pre-push hook" sh "$tools/install-hooks.sh"
git checkout -q -b feat/x; echo two >b.txt; git add b.txt; git commit -qm "docs: second"; fx=$(git rev-parse HEAD)
t "install: a plain git push is refused by the installed hook" 1 "not named by a kit tool" git push -q origin feat/x
t "install: an exported KIT_PUSH=1 and a plain push is refused" 1 "not named by a kit tool" env KIT_PUSH=1 git push -q origin feat/x
mark "$fx" refs/heads/feat/x
t "install: a marked push runs the earlier hook too" 0 "earlier hook ran" env KIT_PUSH="$M" git push -q origin feat/x
: >"$F/earlier-says-no"; mark "$fx" refs/heads/feat/y
t "install: the earlier hook's refusal is a refusal" 1 "refused by the earlier pre-push hook" env KIT_PUSH="$M" git push -q origin HEAD:refs/heads/feat/y
rm "${F:?}/earlier-says-no"; mark "$fx" refs/heads/archive/feat-x
t "install: an archive branch is refused by the installed hook, also when marked" 1 "archive name" env KIT_PUSH="$M" git push -q origin feat/x:refs/heads/archive/feat-x
same "install: nothing named archive reached the public remote" "$(git --git-dir="$H/app.git" for-each-ref --format='%(refname)' refs/heads/archive refs/archive | wc -l | tr -d ' ')" 0
git checkout -q main
P2=$F/p; git clone -q "$H/secret.git" "$P2" 2>/dev/null
t "install: a private checkout gets no hook" 0 "no hook needed" sh -c 'cd "$1" && sh "$2/install-hooks.sh"' _ "$P2" "$tools"
if [ -e "$P2/.git/hooks/pre-push" ]; then fail "install: no hook file in a private checkout"; else ok=$((ok + 1)); fi
P3=$F/p3; git clone -q "$H/secret.git" "$P3" 2>/dev/null; git -C "$P3" remote add mirror "$H/app.git"
t "install: a private origin with a public second remote gets the hook" 0 "the remote mirror is public" sh -c 'cd "$1" && sh "$2/install-hooks.sh"' _ "$P3" "$tools"

# ---- check-public-push.sh: the commits of a branch, against the organization file and the private trees.
commit() { git checkout -q -B "$1" main; shift; while [ $# -gt 1 ]; do mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" >"$1"; git add "$1"; shift 2; done; git commit -qm "${1:-docs: add}"; }
C="$tools/check-public-push.sh"
echo '{"truncated": false, "tree": [{"path": "src/inner.go", "type": "blob", "sha": "1111111111111111111111111111111111111111"}, {"path": "lib/kept.txt", "type": "blob", "sha": "'"$(printf 'private body\n' | git hash-object --stdin)"'"}, {"path": "README.md", "type": "blob", "sha": "2222222222222222222222222222222222222222"}, {"path": "AGENTS.md", "type": "blob", "sha": "3333333333333333333333333333333333333333"}, {"path": "CLAUDE.md", "type": "blob", "sha": "'"$(printf 'private agent text\n' | git hash-object --stdin)"'"}]}' >"$S/trees/demo/secret"
commit t/clean docs/guide.md "plain words; the folder raw-archive/ stays ignored" README.md "readme" "docs: add a guide"
t "content: clean commits pass, the bare raw-archive/ folder name included" 0 - sh "$C" main..HEAD
commit t/path src/inner.go "package inner" "docs: add inner"
t "content: a file found by path in a private repository is refused" 1 "a file of that path is in the private repository demo/secret" sh "$C" main..HEAD
t "content: KIT_FOREIGN_OK passes a path match and says so" 0 "KIT_FOREIGN_OK=only the name" env KIT_FOREIGN_OK="only the name" sh "$C" main..HEAD
commit t/hash copy/y.txt "private body" "docs: add a copy"
t "content: a file found by content in a private repository is refused" 1 "its content is a file of the private repository demo/secret" sh "$C" main..HEAD
t "content: KIT_FOREIGN_OK does not pass a content match" 1 "its content is a file" env KIT_FOREIGN_OK="looks alike" sh "$C" main..HEAD
commit t/brain docs/where.md "kept in notes/personal/alpha/2026-12-01-plan.md" "docs: say where"
t "content: a workspace path in an added line is refused" 1 "workspace path in an added line of docs/where.md" sh "$C" main..HEAD
commit t/raw "raw-archive"/log.txt "x" "docs: add a log"
t "content: a raw-archive path is refused" 1 "workspace path in the file path raw-archive" sh "$C" main..HEAD
commit t/id docs/b.md "plain" "docs: tidy XY1 words"
t "content: a row ID in a commit message is refused" 1 "row ID in a commit message" sh "$C" main..HEAD
commit t/idline docs/c.md "see XY1 for more" "docs: add c"
t "content: a row ID in an added line is refused" 1 "in an added line of docs/c.md" sh "$C" main..HEAD
commit t/word docs/d.md "made for Fabrikam" "docs: add d"
t "content: a private word in a changed file is refused" 1 "private text" sh "$C" main..HEAD
commit t/allow docs/compare.xy.md "how we differ from Fabrikam" "docs: add a comparison"
t "allow_path: an allowed name added in its allowed file passes" 0 - sh "$C" main..HEAD
commit t/allowother docs/other.md "how we differ from Fabrikam" "docs: add a page"
t "allow_path: the same name added in another file is refused" 1 "docs/other.md:1: private word private.word.1" sh "$C" main..HEAD
commit t/allowmsg docs/compare.xy.md "how we differ" "docs: compare with Fabrikam"
t "allow_path: the same name in a commit message is refused" 1 "private word private.word.1" sh "$C" main..HEAD
case $OUT in *docs/compare*) fail "allow_path: the hit is in the commit message, not the allowed file" ;; *) ok=$((ok + 1)) ;; esac
# Only what the branch adds counts: lines already on the base, and a merge of the base, add nothing.
git checkout -q -B b/base main; mkdir -p docs; printf 'made for Fabrikam\nsee XY1\nplain\n' >docs/old.md; git add docs/old.md; git commit -qm "docs: old"
git checkout -q -B t/touch b/base; printf 'made for Fabrikam\nsee XY1\nplain words\n' >docs/old.md; git commit -qam "docs: touch old"
t "scope: a line already on the base in a touched file is not a finding" 0 - sh "$C" b/base..HEAD
git checkout -q -B b/base2 b/base; printf 'Fabrikam and XY1 on the base\n' >docs/later.md; git add docs/later.md; git commit -qm "docs: later"
git checkout -q -B t/merge b/base; echo fine >e.txt; git add e.txt; git commit -qm "docs: add e"; git merge -q --no-edit b/base2
echo "a clean line" >>docs/later.md; git commit -qam "docs: extend later"
# pub <commit>: origin/main, the default branch the check reads its line base from, stands at that commit.
pub() { git update-ref refs/remotes/origin/main "$1"; }
pub b/base2
t "scope: a merge of the default branch into the branch adds no finding, also in a file it brought" 0 - sh "$C" b/base2..HEAD
pub "$main"
t "scope: a merge of another branch than the default one is read as new" 1 "in an added line of docs/later.md" sh "$C" b/base2..HEAD
git checkout -q -B t/new t/touch; printf 'made for Fabrikam\nsee XY1\nplain words\nnow for Fabrikam too\n' >docs/old.md; git commit -qam "docs: more"
t "scope: a new line with a private word is refused" 1 "private text" sh "$C" b/base..HEAD
git checkout -q -B t/newid t/touch; printf 'made for Fabrikam\nsee XY1\nplain words\nand XY1 here\n' >docs/old.md; git commit -qam "docs: more"
t "scope: a new line with a row ID is refused" 1 "in an added line of docs/old.md" sh "$C" b/base..HEAD
# Vendored third-party files are left out of the row-ID scan only.
commit t/vend site/vendor/x.min.js "var a=XY1;" "docs: add vendored code"
t "vendor: a row-ID-like token in a vendored file passes" 0 - sh "$C" main..HEAD
commit t/vattr lib/up.js "var a=XY1;" .gitattributes "lib/up.js linguist-vendored" "docs: add marked code"
t "vendor: a vendored mark the branch adds for its own file does not skip the row-ID scan" 1 "in an added line of lib/up.js" sh "$C" main..HEAD
git checkout -q -B b/attr main; echo "lib/up.js linguist-vendored" >.gitattributes; git add .gitattributes; git commit -qm "docs: attributes"
git checkout -q -B t/vattr2 b/attr; mkdir -p lib; echo "var a=XY1;" >lib/up.js; git add lib/up.js; git commit -qm "docs: add marked code"
pub b/attr
t "vendor: a file the base's .gitattributes marks linguist-vendored passes the row-ID scan" 0 - sh "$C" b/attr..HEAD
pub "$main"
# Every commit is read: a private word that a later commit takes back is still published with the first one.
git checkout -q -B t/undo main; echo "made for Fabrikam" >u.md; git add u.md; git commit -qm "docs: add u"
echo "plain" >u.md; git commit -qam "docs: tidy u"
t "commits: a private word a later commit removes is refused" 1 "private text" sh "$C" main..HEAD
# File names git would quote.
commit t/cafe "café.md" "made for Fabrikam" "docs: add a page"
t "names: a private word in café.md is refused" 1 "private text" sh "$C" main..HEAD
commit t/space "a b's.md" "made for Fabrikam" "docs: add a page"
t "names: a private word in a file whose name holds a space and a quote is refused" 1 "private text" sh "$C" main..HEAD
git checkout -q -B t/magic main; printf 'made for Fabrikam\n' >":(exclude)*"; GIT_LITERAL_PATHSPECS=1 git add ":(exclude)*"; git commit -qm "docs: add a page"
t "names: a file named like a pathspec magic is still checked" 1 "private text" sh "$C" main..HEAD
# A known binary format whose header looks like UTF-16 (an icon starts 00 00 01 00) is binary, not unreadable text.
git checkout -q -B t/ico main; printf '\000\000\001\000\001\000\000\330\101\000' >favicon.ico; git add favicon.ico; git commit -qm "docs: add an icon"
t "binary: an icon whose header looks like UTF-16 passes" 0 - sh "$C" main..HEAD
# The length an AVIF picture starts with looks like UTF-16 too; the two bytes after "avif" are half a character there.
git checkout -q -B t/avif main; printf '\000\000\000\034ftypavif\330\000\000\101' >pic.avif; git add pic.avif; git commit -qm "docs: add a picture"
t "binary: an AVIF picture whose header looks like UTF-16 passes" 0 - sh "$C" main..HEAD
git checkout -q -B t/u16 main; printf 'm\000a\000d\000e\000 \000f\000o\000r\000 \000F\000a\000b\000r\000i\000k\000a\000m\000' >note.txt; git add note.txt; git commit -qm "docs: add a note"
t "binary: a UTF-16 text file is still read and a private word in it refused" 1 "private" sh "$C" main..HEAD
commit t/dq 'say"x.md' "plain" "docs: add a page"
t "names: a name git still quotes is refused" 1 "prints in quotes" sh "$C" main..HEAD
# A -diff attribute hides nothing.
commit t/nodiff .gitattributes "h.txt -diff" h.txt "made for Fabrikam" "docs: add h"
t "binary: a text file marked -diff that holds a private word is refused" 1 "private text" sh "$C" main..HEAD
commit t/vsrc src/x.js "var a=XY1;" "docs: add code"
t "vendor: the same token in a file that is not vendored is refused" 1 "in an added line of src/x.js" sh "$C" main..HEAD
commit t/vword site/vendor/x.min.js "var a='Fabrikam';" "docs: add vendored code"
t "vendor: a private word in a vendored file is still refused" 1 "private text" sh "$C" main..HEAD
git checkout -q t/clean
mkdir -p "$S/trees-empty/demo"; : >"$S/trees-empty/demo/secret"
t "content: an empty private repository (HTTP 409) is an empty tree and passes" 0 - sh "$C" main..HEAD
rm "${S:?}/trees-empty/demo/secret"
mkdir -p "$S/trees-fail/demo"; echo 2 >"$S/trees-fail/demo/secret"
t "content: a read that fails twice, then answers, passes" 0 - sh "$C" main..HEAD
git checkout -q t/clean
mkdir -p "$S/trees-fail/demo"; : >"$S/trees-fail/demo/secret"
t "content: a private tree that cannot be read refuses (fails closed)" 1 "fails closed" sh "$C" main..HEAD
rm "${S:?}/trees-fail/demo/secret"
echo '{"truncated": true, "tree": []}' >"$S/trees/demo/secret.cut"; cp "$S/trees/demo/secret" "${S:?}/trees/demo/secret.full"; cp "$S/trees/demo/secret.cut" "${S:?}/trees/demo/secret"
t "content: a private tree GitHub cuts short refuses" 1 "cut the file list" sh "$C" main..HEAD
cp "$S/trees/demo/secret.full" "${S:?}/trees/demo/secret"
git checkout -q main

# SVG path data looks like a row ID (a command letter and digits): .svg files and d="..." values are left out of the row-ID scan only.
commit t/svg site/icon.svg '<path d="m 0 0 XY12 5 6 7"/>' "docs: add an icon"
t "svg: path data in an .svg file passes the row-ID scan" 0 - sh "$C" main..HEAD
commit t/svghtml site/page.html '<p>x</p><svg><path class="i" d="M0 0 XY12 5 6 7"/></svg>' "docs: add a page"
t "svg: inlined path data in a d attribute passes the row-ID scan" 0 - sh "$C" main..HEAD
commit t/svgprose docs/p.md "row XY12 is open" "docs: add a page"
t "svg: the same token in prose is refused" 1 "in an added line of docs/p.md" sh "$C" main..HEAD
commit t/svgword site/w.svg '<!-- made for Fabrikam -->' "docs: add an icon"
t "svg: a private word in an .svg file is still refused" 1 "private text" sh "$C" main..HEAD
# A path match counts only for a path the public repository does not have yet; a content match always counts.
git checkout -q -B b/inner main; mkdir -p src lib; echo "package inner" >src/inner.go; echo "public body" >lib/kept.txt; git add src lib; git commit -qm "docs: base files"
pub b/inner
git checkout -q -B t/onbase b/inner; echo "package inner // two" >src/inner.go; git commit -qam "docs: change inner"
t "foreign: a path match on a file already on the base passes" 0 - sh "$C" b/inner..HEAD
git checkout -q -B t/oncontent b/inner; echo "private body" >lib/kept.txt; git commit -qam "docs: change kept"
t "foreign: a content match is refused, also when the path is on the base" 1 "its content is a file of the private repository demo/secret" sh "$C" b/inner..HEAD
pub "$main"
git checkout -q t/path
t "foreign: a new file whose path is in a private repository is still refused" 1 "a file of that path is in the private repository demo/secret" sh "$C" main..HEAD
# Commits on the remote copy of the branch (--branch) are public already and are not read again.
commit t/pushed docs/pw.md "made for Fabrikam" "docs: add pw"
git update-ref refs/remotes/origin/t/pushed HEAD
echo "clean" >docs/clean.md; git add docs/clean.md; git commit -qm "docs: add clean"
t "pushed: a commit already on the remote branch is not read again" 0 - sh "$C" main..HEAD --branch t/pushed
t "pushed: a first push (no remote branch) reads every commit" 1 "private text" sh "$C" main..HEAD --branch t/none
echo "now for Fabrikam" >docs/x.md; git add docs/x.md; git commit -qm "docs: add x"; git rm -q docs/x.md; git commit -qm "docs: drop x"
t "pushed: an unpushed word a later unpushed commit removes is still refused" 1 "private text" sh "$C" main..HEAD --branch t/pushed
t "pushed: --branch needs a name" 2 usage sh "$C" main..HEAD --branch
# The line base is the default branch, never the left side of the range.
commit t/pm docs/pm.md "plain" "docs: add pm"
git update-ref refs/remotes/origin/t/pm HEAD
git checkout -q -B b/main2 main; mkdir -p docs; echo "see XY7" >docs/news.md; git add docs/news.md; git commit -qm "docs: news XY7"
pub b/main2
git checkout -q t/pm; git merge -q --no-edit b/main2
t "base: main merged into a pushed branch adds nothing, read from origin/<branch>" 0 - sh "$C" origin/t/pm..HEAD --branch t/pm
echo "and XY8" >>docs/pm.md; git commit -qam "docs: extend pm"
t "base: a new unpushed commit with a row ID is still refused" 1 "in an added line of docs/pm.md" sh "$C" origin/t/pm..HEAD --branch t/pm
pub "$main"

# Hex colours are never row IDs, also where a prefix is made of hex letters.
commit t/hex site/tokens.css ':root { --a: #DBA582; --b: #EB6834; --c: #dba582; --d: #eb12; --e: #ABC; }' "docs: add tokens"
t "hex: colours in upper and lower case pass the row-ID scan" 0 - sh "$C" main..HEAD
# A short form with the form of a row ID of any product, this one or another, is refused.
commit t/hexother site/tokens.css ':root { --d: #EB12; }' "docs: add tokens"
t "hex: a short form with another product's prefix is refused" 1 "in an added line of site/tokens.css" sh "$C" main..HEAD
commit t/hexown site/own.json '{ "a": "#DBA582", "b": "#XY12" }' "docs: add tokens"
t "hex: a short form with this product's prefix is refused" 1 "in an added line of site/own.json" sh "$C" main..HEAD
commit t/hexjo site/other.json '{ "a": "#DBA582", "b": "#EB12" }' "docs: add tokens"
t "hex: in a .json token file another product's ID after # is refused" 1 "in an added line of site/other.json" sh "$C" main..HEAD
# CSS row properties and hashed class names are not row IDs.
commit t/cssrow site/grid.css '.a { grid-row: 1; row-gap: 2px; } .xy_f8dd5650 { } .flex-row { } foo-XY12 foo_XY12' "docs: add grid"
t "row: grid-row, row-gap and identifiers pass the row-ID scan" 0 - sh "$C" main..HEAD
commit t/hexid docs/h.md "see DBA582 and EB6834" "docs: add h"
t "hex: the same tokens without # are refused" 1 "in an added line of docs/h.md" sh "$C" main..HEAD
commit t/hexlong docs/h2.md "see #EB6834a" "docs: add h2"
t "hex: a token of other length after # is still read" 1 "in an added line of docs/h2.md" sh "$C" main..HEAD
# The default branch is what origin says, not the local origin/HEAD.
commit t/dev docs/dev.md "see XY1" "docs: add dev"
git update-ref refs/remotes/origin/dev HEAD; git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/dev
t "default: an origin/HEAD that points to another branch is not taken as the default branch" 1 "in an added line of docs/dev.md" sh "$C" main..HEAD
git symbolic-ref --delete refs/remotes/origin/HEAD; git update-ref -d refs/remotes/origin/dev
# d="..." is blanked in markup files only; an .svg file is scanned outside its path data.
commit t/dmd docs/d.md 'an attribute d="m 0 XY12" in prose' "docs: add d"
t "markup: a d attribute in a file that is not markup is scanned" 1 "in an added line of docs/d.md" sh "$C" main..HEAD
commit t/svgid site/note.svg "$(printf '<path d="m 0 0 XY12 5"/>\n<!-- see XY12 -->')" "docs: add an icon"
t "markup: a row ID outside the path data of an .svg file is refused" 1 "in an added line of site/note.svg" sh "$C" main..HEAD
commit t/dopen site/open.svg "$(printf '<path d="m 0 0 5\n<!-- see XY12 -->')" "docs: add an icon"
t "markup: an unclosed d value is blanked to the end of its line only" 1 "in an added line of site/open.svg" sh "$C" main..HEAD
commit t/dother site/data.xml '<item d="XY12"/>' "docs: add data"
t "markup: a d attribute of an element that is not a path is scanned" 1 "in an added line of site/data.xml" sh "$C" main..HEAD
# KIT_ID_OK="<token>:<reason>" leaves a listed token out of the added lines for one run, printed; others still count.
commit t/idok site/art.json '{"d":"0 0 L-XY12 5 XY12"}' "docs: add art"
t "id ok: without the override the token is refused" 1 "in an added line of site/art.json" sh "$C" main..HEAD
t "id ok: a listed token passes and is printed with its reason" 0 "KIT_ID_OK reason: path-data" env KIT_ID_OK=XY12:path-data sh "$C" main..HEAD
t "id ok: a token with no reason stops the gate" 1 "has no reason" env KIT_ID_OK=XY12 sh "$C" main..HEAD
commit t/idok2 site/art2.json '{"d":"XY12 XY13"}' "docs: add art"
t "id ok: a token not listed is still refused" 1 "in an added line of site/art2.json" env KIT_ID_OK=XY12:path-data sh "$C" main..HEAD
commit t/idok3 site/art3.json '{"d":"XY123"}' "docs: add art"
t "id ok: a listed token inside a longer token is not dropped" 1 "in an added line of site/art3.json" env KIT_ID_OK=XY12:path-data sh "$C" main..HEAD
t "id ok: a pair with an empty reason stops the gate" 1 "has no reason" env KIT_ID_OK=XY12: sh "$C" main..HEAD
t "id ok: a glob in the list is not expanded" 1 "is not <token>:<reason>" sh -c 'cd "$1" && : >XY99:x && env KIT_ID_OK="XY9?:x" sh "$2" main..HEAD; r=$?; rm -f XY99:x; exit $r' _ "$W" "$C"
# A hit names the token, the file, the short commit hash and the line number, and says once that every pushed commit counts.
commit t/where site/where.json "$(printf '{\n  "a": 1,\n  "b": "see XY12"\n}')" "docs: add where"
t "where: a hit names the token, the commit and the line" 1 "row ID XY12 in an added line of site/where.json (commit $(git rev-parse --short=7 HEAD), line 3)" sh "$C" main..HEAD
t "where: the refusal says every pushed commit is public" 1 "every pushed commit is public: a token a later commit removes still counts; fold unpushed commits into one" sh "$C" main..HEAD
commit t/where3 docs/where3.md "see XY12, XY13 and XY14" "docs: add where3"
t "where: every token of a flagged line is printed, on one line" 1 "row IDs XY12 XY13 XY14 in an added line of docs/where3.md (commit $(git rev-parse --short=7 HEAD), line 1)" sh "$C" main..HEAD
# Path data in a string literal of a code or data file, and paper sizes, are no row IDs. Prefixes M, L, A, B and C
# come from a copy of the organization file. The path data is built from $m so this file holds no such token itself.
m=M
sed 's/| `products.tok.prefix` | DBA, EB |/| `products.tok.prefix` | DBA, EB, M, L, A, B, C |/' "$KIT_ORG" >"$F/org-paths.md"
commit t/pathjson site/icon.json '{"d":"'"$m"'17.74 14.4L-114 5Z","html":"<path d=\"'"$m"'19 6L45 2\"/>"}' "docs: add icon data"
t "path: path data in JSON strings, escaped markup included, passes" 0 - env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
commit t/pathts site/icon.ts "export const a = '${m}19 6L45 2'; export const b = \"m1 2l3 4z\";" "docs: add icon code"
t "path: path data in a .ts string passes" 0 - env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
commit t/pathpy site/icon.py "A = '${m}19 6L45 2'" "docs: add icon code"
t "path: path data in a .py string passes" 0 - env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
commit t/patharts site/art.svg '<animate attributeName="d" values="'"$m"'19 6L45 2;'"$m"'20 7L44 3"/>' site/art.css ".a { offset-path: path('${m}19 6L45 2'); }" site/art.jsx "const p = \`${m}19 6L45 2\`;" "docs: add art"
t "path: path data outside a d attribute of generated art passes in .svg, .css and .jsx" 0 - env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
commit t/patharts2 site/art2.svg '<text data-a="'"$m"'19 see XY12">x</text>' "docs: add art"
t "path: another string of an .svg file is scanned whole" 1 "XY12 in an added line of site/art2.svg" env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
commit t/pathword site/icon2.json '{"d":"'"$m"'19 6 see XY12"}' "docs: add icon data"
t "path: a string with any other word is scanned whole" 1 "row IDs ${m}19 XY12 in an added line of site/icon2.json" env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
# A row ID whose prefix is made of path command letters (a test prefix SA) keeps its string in the scan.
sed 's/| `products.tok.prefix` | DBA, EB, M, L, A, B, C |/| `products.tok.prefix` | DBA, EB, M, L, A, B, C, SA |/' "$F/org-paths.md" >"$F/org-sa.md"
commit t/pathsa site/sa.json '{"a":"'"$m"'ac SA12"}' "docs: add sa data"
t "path: a command-letter prefix ID alone in a path-like string is refused" 1 "SA12 in an added line of site/sa.json" env KIT_ORG="$F/org-sa.md" sh "$C" main..HEAD
commit t/pathsa2 site/sa2.ts "export const d = '${m} 0 0 L SA12 5';" "docs: add sa code"
t "path: a command-letter prefix ID mixed with path data is refused" 1 "SA12 in an added line of site/sa2.ts" env KIT_ORG="$F/org-sa.md" sh "$C" main..HEAD
commit t/pathsa3 site/sa3.json '{"d":"'"$m"'19 6L45 2"}' "docs: add sa path"
t "path: plain path data still passes with a command-letter prefix configured" 0 - env KIT_ORG="$F/org-sa.md" sh "$C" main..HEAD
commit t/pathmd docs/icon.md "draw '${m}19 6L45 2' here" "docs: add icon note"
t "path: path data in a text file is scanned" 1 "in an added line of docs/icon.md" env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
commit t/paper docs/paper.md "print on A4, A10, B5 or C6 paper" "docs: add paper"
t "paper: paper sizes are no row IDs" 0 - env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
cp "${F:?}/notes/personal/alpha/planned-work/index.md" "${F:?}/list.bak"; printf '| A4 | paper | x | x | x | x | none | open |\n' >>"$F/notes/personal/alpha/planned-work/index.md"
t "paper: a paper size the list holds is a row ID" 1 "row ID A4 in an added line of docs/paper.md" env KIT_ORG="$F/org-paths.md" sh "$C" main..HEAD
cp "${F:?}/list.bak" "${F:?}/notes/personal/alpha/planned-work/index.md"
commit t/hexjson site/tokens.json '{ "accent": "#DBA582", "edge": "#EB6834" }' "docs: add tokens"
t "hex: a colour in a .json token file passes" 0 - sh "$C" main..HEAD
commit t/hexmsg docs/hm.md "plain" "docs: fix #EB12"
t "hex: a hex-only prefix ID after # in a commit message is refused" 1 "row ID in a commit message" sh "$C" main..HEAD
commit t/hexmd docs/hx.md "see #EB12" "docs: add hx"
t "hex: a hex-only prefix ID after # in a text file is refused" 1 "in an added line of docs/hx.md" sh "$C" main..HEAD
# Commit messages are saved by their full hash.
commit t/msgword docs/m.md "plain" "docs: for Fabrikam"
t "messages: a hit in a commit message names the full hash" 1 "commit-$(git rev-parse HEAD)" sh "$C" main..HEAD
# Agent and policy files are compared by content only.
commit t/agents AGENTS.md "how agents work here" "docs: add agent notes"
t "foreign: an AGENTS.md whose path a private repository has passes" 0 - sh "$C" main..HEAD
commit t/claude CLAUDE.md "private agent text" "docs: add agent notes"
t "foreign: a CLAUDE.md whose content is a private file is refused" 1 "its content is a file of the private repository demo/secret" sh "$C" main..HEAD
git checkout -q main
t "header: says what only the private-text check catches" 0 "caught only by the private-text check" grep -A 1 "already has is" "$C"

commit t/count docs/count.md "plain" "docs: add count"
t "content: it says how many commit messages it checked" 0 "1 commit messages checked" sh "$C" main..HEAD
commit t/idname docs/XY7.md "plain" "docs: add a page"
t "content: a row ID in the name of a new file is refused" 1 "row ID XY7 in the name of the new file docs/XY7.md" sh "$C" main..HEAD
# KIT_ID_OK: a token at the start of a line is dropped, also by an awk that reads substr(s, 0, 1) as the first letter.
commit t/idstart docs/start.md "XY12 opens the line" "docs: add start"
t "id ok: a listed token at the start of a line passes" 0 - env KIT_ID_OK=XY12:path-data sh "$C" main..HEAD
t "id ok: a reason of two words says that a reason is one word" 1 "a reason is one word" env KIT_ID_OK="XY12:old art" sh "$C" main..HEAD
# ids.word.<n>: words of the organization that are no row ID, everywhere or in one repository.
words() { cp "$KIT_ORG" "${F:?}/org-words"; printf '| `ids.word.1` | %s |\n' "$1" >>"$F/org-words"; }
commit t/vendorword docs/vendor.md "the VPN of XY5 here" "docs: add vendor"
t "ids.word: without a row the word is read as a row ID" 1 "row ID XY5" sh "$C" main..HEAD
words XY5; t "ids.word: a row for every repository passes the word" 0 - env KIT_ORG="$F/org-words" sh "$C" main..HEAD
words 'XY5 Demo/App'; t "ids.word: a row for this repository passes the word" 0 - env KIT_ORG="$F/org-words" sh "$C" main..HEAD
words 'XY5 demo/other'; t "ids.word: a row for another repository does not" 1 "row ID XY5" env KIT_ORG="$F/org-words" sh "$C" main..HEAD
words 'XY5 demo'; t "ids.word: a row in another form stops the check" 1 "ids.word.1 is not" env KIT_ORG="$F/org-words" sh "$C" main..HEAD
commit t/listword docs/list.md "see XY1" "docs: add list"
# A list in the full form, so that its ID is read (rows.awk).
printf '| ID | Gap | Priority | Size | Owner | Depends on | Issue | Status |\n|---|---|---|---|---|---|---|---|\n| XY1 | a gap | P1 | S | none | none | none | Open |\n| A-MV1 | a gap | P1 | S | none | none | none | Open |\n' >"$F/notes/personal/alpha/planned-work/full.md"
words XY1; sed 's#planned-work/index.md#planned-work/full.md#' "$F/org-words" >"$F/org-full"
t "ids.word: a word the list holds as an ID still counts" 1 "row ID XY1" env KIT_ORG="$F/org-full" sh "$C" main..HEAD

# The "sk-" token shape needs a boundary in front. The made-up token is built here, so this file holds none.
s=sk; made="$s-abcdefghijklmnopqrstuvwx"
printf 'see docs/page.md#a%s-for-a-code-from-the-sign-in-page\n' "$s" >"$F/anchor"
t "token: an anchor that holds the letters inside a word passes" 0 - sh "$tools/check-private.sh" --no-files --file "$F/anchor"
for before in '' 'key ' 'key "' "key '" 'key=' 'key:' 'a\n' 'a\t' 'key%3D' 'a\u0022' 'key\x3d' '-' '  -' '> -' '-"'; do
  printf '%s%s\n' "$before" "$made" >"$F/token"
  t "token: refused after \"$before\"" 1 "token:1: token" sh "$tools/check-private.sh" --no-files --file "$F/token"
done
commit t/partword docs/part.md "see A-MV1" "docs: add part"
words MV1; sed 's#planned-work/index.md#planned-work/full.md#' "$F/org-words" >"$F/org-full"
t "ids.word: a word that is a part of a listed ID does not hide it" 1 "row ID A-MV1" env KIT_ORG="$F/org-full" sh "$C" main..HEAD
words A; t "ids.word: a word that is no row ID in form stops the check" 1 "ids.word.1 is not" env KIT_ORG="$F/org-words" sh "$C" main..HEAD

# ---- ship.sh runs the content check before its push.
git checkout -q t/hash
printf 'docs: add a copy\n\nRow: none, a test of the guard\n' >"$F/text"
t "ship: a foreign file stops ship.sh before its push" 1 "its content is a file of the private repository" sh "$tools/ship.sh" "docs: add a copy" "$F/text" --dry-run
printf 'docs: add a copy\n\nFixes #EB12 colours.\nRow: none, a test of the guard\n' >"$F/text2"
git checkout -q t/clean
t "ship: a hex-only prefix ID after # in the PR text is refused" 1 "row ID" sh "$tools/ship.sh" "docs: add a copy" "$F/text2" --dry-run
git checkout -q -B archive/old main; echo z >z.txt; git add z.txt; git commit -qm "docs: old work"
t "ship: an archive branch is refused in a public repository" 1 "archive name" sh "$tools/ship.sh" "docs: old work" "$F/text" --dry-run
git checkout -q main

# ---- archive-push.sh.
A="$tools/archive-push.sh"
git checkout -q -B feat/rest main; echo w >w.txt; git add w.txt; git commit -qm "docs: work in progress"; wip=$(git rev-parse HEAD)
t "archive: a dry run of a public checkout names the archive ref" 0 "$wip:refs/archive/demo-app/feat/rest to demo/archive (private)" sh "$A" --dry-run
t "archive: a public checkout pushes to the private archive repository" 0 "archived feat/rest" sh "$A"
same "archive: the ref is refs/archive/<owner>-<repo>/<branch> in the archive repository" "$(git --git-dir="$H/archive.git" rev-parse -q --verify refs/archive/demo-app/feat/rest)" "$wip"
same "archive: the archive repository has no branch" "$(git --git-dir="$H/archive.git" for-each-ref --format=x refs/heads | wc -l | tr -d ' ')" 0
same "archive: the public repository got nothing" "$(git --git-dir="$H/app.git" for-each-ref --format='%(refname)' refs/archive 'refs/heads/feat/rest' | wc -l | tr -d ' ')" 0
echo PUBLIC >"$S/visibility-of/demo/archive"
t "archive: a public archive repository is refused" 1 "is public, not private: nothing pushed" sh "$A" feat/x
rm "${S:?}/visibility-of/demo/archive"; : >"$S/repo-view-fails"
t "archive: an archive repository whose visibility cannot be read is refused" 1 "not private: nothing pushed" sh "$A" feat/x
rm "${S:?}/repo-view-fails"; echo PRIVATE >"$S/visibility-of/demo/archive"
git -C "$P2" checkout -q -b feat/p 2>/dev/null; echo p >"$P2/p.txt"; git -C "$P2" add p.txt; git -C "$P2" commit -qm "docs: private work"
t "archive: a private checkout pushes to its own refs/archive/<date>/<branch>" 0 "refs/archive/2026-12-07/feat/p in demo/secret (private)" sh -c 'cd "$1" && sh "$2"' _ "$P2" "$A"
same "archive: the dated ref holds the branch head" "$(git --git-dir="$H/secret.git" rev-parse -q --verify refs/archive/2026-12-07/feat/p)" "$(git -C "$P2" rev-parse HEAD)"
# The read-back: a push the remote did not keep is said loudly.
GS=$F/gitbin; mkdir -p "$GS"; printf '#!/bin/sh\nexec sh "%s/git-stub.sh" "$@"\n' "$here" >"$GS/git"; chmod 755 "$GS/git"
: >"$S/git-ls-remote-empty"
t "archive: a ref that does not read back as the pushed commit fails loudly" 1 "PUSH NOT CONFIRMED" env PATH="$GS:$PATH" GIT_REAL="$(command -v git)" sh "$A" feat/x
rm "${S:?}/git-ls-remote-empty"
t "archive: a name that is no branch is refused" 1 "no local branch" sh "$A" nothing-here
t "archive: two branches is a usage error" 2 usage sh "$A" a b

echo "push-guard: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
