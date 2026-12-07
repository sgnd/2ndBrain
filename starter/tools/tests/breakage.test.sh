#!/bin/sh
# breakage.test.sh: proves the tests can fail. For each tool it breaks one thing in a private copy of the
# tools folder (a mutation), runs walk.test.sh and then tools.test.sh from the copy, and expects at least one
# of them to fail. A mutation that leaves both green is a survivor: a rule of a tool that no test guards.
# The real files are never changed. It runs KIT_JOBS (default 3) mutations at a time and still takes several
# minutes, so it is not part of the checks workflow: run it by hand after you change a tool or a test.
# Usage: sh starter/tools/tests/breakage.test.sh [<part of a file name>]   (only the mutations of matching files)
# Needs: git, awk, sed. Ends with "breakage: N mutations caught, M survived". Exit 0 when none survived.
# shellcheck disable=SC2016  # the texts to break are shell code held in single quotes on purpose
set -u
here=$(cd "$(dirname "$0")" && pwd); tools=$(dirname "$here")
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-break.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
only=${1:-}
caught=0; survived=0

# mutate <file> <old text> <new text> <what is broken>: runs in the background, at most KIT_JOBS (default 3) at a
# time; each result goes to a file, and the results are printed in order at the end.
n=0; jobs=${KIT_JOBS:-3}
mutate() {
  f=$1
  case $f in *"$only"*) ;; *) return 0 ;; esac
  n=$((n + 1))
  if [ $((n % jobs)) = 0 ]; then wait; fi
  (
    d="$T/copy.$n"; cp -R "$tools" "$d"
    OLD=$2 NEW=$3 awk 'BEGIN { o = ENVIRON["OLD"]; n = ENVIRON["NEW"] }
      { if (!done && (i = index($0, o)) > 0) { $0 = substr($0, 1, i - 1) n substr($0, i + length(o)); done = 1 }
        print }' "$d/$f" >"$d/$f.new" && mv "$d/$f.new" "$d/$f"
    if cmp -s "$tools/$f" "$d/$f"; then echo "BAD MUTATION: \"$2\" is not in $f" >"$T/res.$n"
    elif KIT_FAIL_FAST=1 sh "$d/tests/walk.test.sh" >/dev/null 2>&1 && KIT_FAIL_FAST=1 sh "$d/tests/tools.test.sh" >/dev/null 2>&1; then
      echo "SURVIVED: $f: $4" >"$T/res.$n"
    else echo "caught:   $f: $4" >"$T/res.$n"; fi
    rm -rf "$d"
  ) &
}

mutate add-row.sh 'Open ($(today))' 'Open' "the status of a new row has no date"
mutate add-row.sh "sed 's/|/\\\\|/g'" "cat" "a pipe in the text is not escaped"
mutate mark-row.sh 'done) label=Done ;;' 'done) label=Finished ;;' "done writes another word"
mutate next-id.sh 'sort -n | tail -1' 'sort -n | head -1' "the next ID follows the lowest number"
mutate next-id.sh 'sort | uniq -d' 'sort | uniq -u' "a duplicate ID is not reported"
mutate issue-for-row.sh 'if ids_public; then title="$id: $gap"; else title=$gap; fi' 'title="$id: $gap"' "private row IDs reach a public issue title"
mutate issue-for-row.sh '[ "$(visibility)" != public ] || private_check "$tmp"' ':' "private text is not checked before an issue opens"
mutate start-branch.sh 'if ids_public; then name="$id-$slug"; else name=$slug; fi' 'name="$id-$slug"' "private row IDs reach a public branch name"
mutate start-branch.sh 'git show-ref -q --verify' 'git show-ref -q --verify refs/none-' "an existing branch is not noticed"
mutate check-commits.sh 'length($4) > 72' 'length($4) > 7200' "a long subject passes"
mutate check-commits.sh 'if ($2 != who)' 'if (0)' "any author passes"
mutate check-commits.sh '[ "$(visibility)" = public ]' '[ "$(visibility)" = nothing ]' "a commit message is not read for private text"
mutate check-private.sh "report token '" "true '" "a token passes"
mutate check-private.sh 'report "home path"' 'true "home path"' "a home path passes"
mutate check-private.sh "report email '" "true '" "an email address passes"
mutate check-private.sh 'report "private word #$i" "$w"' ':' "a private word passes"
mutate check-private.sh 'if [ "$vis" = public ]; then' 'if [ "$vis" = nothing ]; then' "a tracked organization file passes in a public repository"
mutate check-private.sh 's#^([^:]*:[0-9]+):.*#\1#' 's#^([^:]*:[0-9]+):.*#\0#' "the matched text is printed instead of the place"
mutate check-kit.sh 'grep -nF -e "$v"' 'grep -nF -e "NOMATCH-$v"' "a hardcoded organization value passes"
mutate check-kit.sh "ORGANIZATION\\.md\$' || true)" "ORGANIZATION\\.none\$' || true)" "a tracked organization file passes"
mutate check-kit.sh 'git -C "$top" check-ignore -q' 'true' "a missing .gitignore row passes"
mutate fill-template.sh 'die "the template names keys' 'echo "the template names keys' "a key with no value is filled with nothing"
mutate fill-template.sh '[ ! -e "$out" ]' 'true' "an existing file is overwritten"
mutate ship.sh 'git push -q -u origin' 'git push -q -f -u origin' "the push is forced"
mutate ship.sh 'sh "$kit_dir/check-commits.sh" "origin/$b..HEAD" >/dev/null || die' 'true || die' "bad commits are not refused"
mutate ship.sh '[ -n "$named" ] || die' 'true || die' "a text that names no row is accepted"
mutate ship.sh 'git merge-base --is-ancestor "origin/$b" HEAD ||' 'true ||' "a branch behind main is accepted"
mutate post-review.sh '--comment' '--approve' "the review is an approval"
mutate post-review.sh '[ "$got" = "$sha" ] ||' 'true ||' "a review on another head is accepted"
mutate post-review.sh 'head -1 "$f" | grep -qiE' 'head -1 "$f" | grep -qiEv' "any first line is a verdict"
mutate merge-when-green.sh '(SUCCESS|SKIPPED|NEUTRAL) ' '(SUCCESS|SKIPPED|NEUTRAL|FAILURE) ' "a failed check is green"
mutate merge-when-green.sh '[ "$pass" -ge "$min" ] ||' 'true ||' "no passing check is enough"
mutate merge-when-green.sh '[ "$head" = "$sha" ] ||' 'true ||' "a head that moved is merged"
mutate merge-when-green.sh '--match-head-commit "$sha"' '--admin' "the merge skips the checks with --admin"
mutate merge-when-green.sh '[ "$base" = "$b" ] ||' 'true ||' "a base that is not main is merged"
mutate land.sh 'if [ "$lines" -gt "$limit" ]' 'if [ "$lines" -gt 100000 ]' "a large change needs no review"
mutate land.sh 'if [ "$reviewed" = 0 ]' 'if [ "$reviewed" = 99 ]' "no review is ever needed"
mutate land.sh ':(failure|cancelled|timed_out|startup_failure|action_required)( |$)' ':(nothing)( |$)' "a red main is called green"
mutate land.sh 'mark-row.sh" "$id" "done"' 'mark-row.sh" "$id" "part"' "a landed row is not marked done"
mutate land.sh 'kit_gh issue close' 'kit_gh issue view' "an issue the text closes stays open"
mutate release.sh "grep -qE '^Rollback: *[^ ]' \"\$notes\" ||" 'true ||' "notes without a Rollback line are accepted"
mutate release.sh '"${KIT_MAJOR_YES:-}" != yes' '"${KIT_MAJOR_YES:-}" != nothing' "a major release needs no yes"
mutate release.sh 'grep -vqE' 'grep -qE' "red CI on main does not stop a tag"
mutate release.sh '[ -n "$runs" ] || die' 'true || die' "no CI run does not stop a tag"
mutate release.sh 'sh "$kit_dir/mark-row.sh" "$id" released "$v."' 'true' "released rows are not marked"
mutate sync-check.sh 'echo "$line: NOT IN SYNC ($total)"; exit 1' 'echo "$line: NOT IN SYNC ($total)"; exit 0' "a mismatch exits 0"
mutate sync-check.sh 'tag-without-release\t%s\tno release entry' 'tag-without-release-x\t%s\tno release entry' "a tag without a release entry is not reported"
mutate sync-check.sh 'cant "cannot read the list"' 'true' "an unreadable list is called in sync"
mutate lib.sh 'die "private text in what would be public' 'echo "private text in what would be public' "the privacy gate does not stop a tool"
mutate lib.sh '_r=$(printf' '_x=$(printf' "the product is not found from the origin address"
mutate org.awk 'val[k] = v' 'if (!(k in val)) val[k] = v' "the first row of a key wins, not the last"
mutate rows.awk '"deferred"' '"xdeferred"' "a deferred row reads as open"
mutate set-cell.awk 'old == "" ? "" : " Earlier: " old' '""' "the earlier status is dropped"

wait
i=1; while [ "$i" -le "$n" ]; do
  cat "$T/res.$i"
  case $(cat "$T/res.$i") in caught*) caught=$((caught + 1)) ;; *) survived=$((survived + 1)) ;; esac
  i=$((i + 1))
done
echo "breakage: $caught mutations caught, $survived survived"
[ "$survived" = 0 ]
