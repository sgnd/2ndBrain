#!/bin/sh
# workflow-guard.test.sh: workflow-guard.sh, the pre-push hook of a private CI repository, against real pushes to a
# bare repository in a temporary folder. No request leaves the machine.
# Usage: sh starter/tools/tests/workflow-guard.test.sh [<tools folder>]
# Needs: git. Ends with "workflow-guard: N cases as expected, M not". Exit 0 when every case went as expected.
set -u
here=$(cd "$(dirname "$0")" && pwd) || exit 1
# shellcheck source=tests/one-run.sh
. "$here/one-run.sh"
tools=$(cd "${1:-$(dirname "$here")}" && pwd) || exit 1
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-workflow-guard-test.XXXXXX") || exit 1; [ -n "$T" ] && [ -d "$T" ] || exit 1; trap 'rm -rf "${T:?}"; one_run_end' EXIT; trap 'exit 130' INT TERM
ok=0; bad=0
# t <name> <want exit> <command ...>
t() {
  name=$1; want=$2; shift 2
  out=$("$@" 2>&1); rc=$?
  if [ "$rc" = "$want" ]; then ok=$((ok + 1)); else bad=$((bad + 1)); echo "FAIL: $name (exit $rc, wanted $want)"; printf '%s\n' "$out" | sed 's/^/    /'; fi
}
# r <name> <command ...>: the push is refused by the hook itself, not by a crash or the remote.
r() {
  name=$1; shift
  out=$("$@" 2>&1); rc=$?
  case $out in *"workflow-guard: refused"*) has=1 ;; *) has=0 ;; esac
  if [ "$rc" = 1 ] && [ "$has" = 1 ]; then ok=$((ok + 1)); else bad=$((bad + 1)); echo "FAIL: $name (exit $rc, refusal text $has)"; printf '%s\n' "$out" | sed 's/^/    /'; fi
}
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com
git init -q --bare "$T/remote.git"
git init -q -b main "$T/c"
cd "$T/c" || exit 1
git remote add origin "$T/remote.git"
cp "$tools/workflow-guard.sh" .git/hooks/pre-push && chmod +x .git/hooks/pre-push
mkdir -p .github/workflows product/.github/workflows
echo a >.github/workflows/fix.yml; echo a >README.md
git add -A && git commit -qm init
# A first push of main, with no origin/main yet, carries the workflows: main is always allowed.
t "main may carry the workflows" 0 git push -q origin main
git switch -qc product/fix/a-handling-1
echo b >product/x.go; git add -A && git commit -qm one
t "a branch that changes only a product file passes" 0 git push -q origin HEAD
echo b >product/.github/workflows/ci.yml; git add -A && git commit -qm two
t "a product's own .github/ is plain files and passes" 0 git push -q origin HEAD
echo b >.github/workflows/probe.yml; git add -A && git commit -qm three
r "a branch that adds a root workflow is refused" git push -q origin HEAD
git rm -q .github/workflows/probe.yml && git commit -qm four
t "a branch whose net change leaves the root .github/ alone passes" 0 git push -q origin HEAD
echo c >.github/workflows/fix.yml; git add -A && git commit -qm five
r "a branch that edits a root workflow is refused" git push -q origin HEAD
git switch -qc product/fix/a-handling-2 main
git rm -q .github/workflows/fix.yml && git commit -qm six
r "a branch that deletes a root workflow is refused" git push -q origin HEAD
t "deleting a remote branch passes" 0 git push -q origin --delete product/fix/a-handling-1
git switch -qc product/fix/a-handling-3 main
mkdir -p product; echo d >product/y.go; echo d >.github-foo; git add -A && git commit -qm seven
t "a .github-foo file at the root passes" 0 git push -q origin HEAD
git mv .github/workflows/fix.yml product/fix.yml && git commit -qm eight
r "a rename out of the root .github/ is refused" git push -q origin HEAD
git reset -q --hard HEAD~1
git tag v-probe product/fix/a-handling-3; git switch -qc product/fix/a-handling-4 main
echo e >.github/workflows/probe.yml; git add -A && git commit -qm nine; git tag v-bad
r "a tag whose root .github/ differs is refused" git push -q origin v-bad
r "several refs, one of them bad, are refused together" git push -q origin product/fix/a-handling-3 product/fix/a-handling-4
t "several good refs pass" 0 git push -q origin product/fix/a-handling-3 v-probe
# A branch cut before the default branch changed a workflow carries the old workflow: refused.
git switch -qc product/fix/a-handling-5 main
mkdir -p product; echo f >product/z.go; git add -A && git commit -qm ten
git switch -q main; echo g >.github/workflows/fix.yml; git add -A && git commit -qm main-change
t "main itself may change its workflows" 0 git push -q origin main
r "a stale branch whose root .github/ is the old one is refused" git push -q origin product/fix/a-handling-5
git switch -q product/fix/a-handling-5; git merge -q --no-edit main
t "after merging the default branch it passes" 0 git push -q origin HEAD
git switch -q --orphan lone; echo o >o.txt; git add o.txt && git commit -qm orphan
r "an orphan branch without the root workflows is refused with the hook's message" git push -q origin HEAD
git switch -qf main
# Without origin/main every root .github/ file counts.
git init -q --bare "$T/empty.git"; git remote add empty "$T/empty.git"
git switch -q main
r "with no remote default branch, a branch holding root .github/ is refused" git push -q empty HEAD:refs/heads/side
r "a branch named main is checked when the default branch is another" env GUARD_DEFAULT_BRANCH=trunk git push -q empty HEAD:main
echo "workflow-guard: $ok cases as expected, $bad not"
[ "$bad" = 0 ]
