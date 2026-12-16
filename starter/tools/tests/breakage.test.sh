#!/bin/sh
# breakage.test.sh: proves the tests can fail. For each tool it breaks one thing in a private copy of the
# tools folder (a mutation), runs links.test.sh, walk.test.sh and tools.test.sh from the copy, and expects at
# least one of them to fail. A mutation that leaves both green is a survivor: a rule of a tool that no test guards.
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
    elif KIT_FAIL_FAST=1 sh "$d/tests/links.test.sh" >/dev/null 2>&1 && KIT_FAIL_FAST=1 sh "$d/tests/walk.test.sh" >/dev/null 2>&1 \
         && KIT_FAIL_FAST=1 sh "$d/tests/tools.test.sh" >/dev/null 2>&1; then
      echo "SURVIVED: $f: $4" >"$T/res.$n"
    else echo "caught:   $f: $4" >"$T/res.$n"; fi
    rm -rf "$d"
  ) &
}

mutate next-id.sh '*,*) die "this list has several prefixes' '*,*) : "this list has several prefixes' "a list with several prefixes gives an ID with no prefix named"
mutate next-id.sh 'case ",$configured," in *",$prefix,"*) ;;' 'case ",$configured," in *"$prefix"*) ;;' "a prefix that is part of another one passes (P in PQ)"
mutate rows.awk 'iss = gapissue(st)' 'iss = iss' "an issue named in the status cell is not read"
mutate rows.awk '(-[A-Z][A-Z]?[A-Z]?)?[0-9]+$/) next' '[0-9]+$/) next' "an ID with a hyphen is not read as a row"
mutate next-id.sh '[A-Z]|[A-Z][A-Z]|[A-Z][A-Z][A-Z]) ;;' '*) ;;' "a prefix of any characters passes"
mutate add-row.sh '--prefix) prefix=${2:?}; shift 2 ;;' '--prefix) shift 2 ;;' "add-row ignores --prefix"
mutate lib.sh 'list|prefix|columns)' 'list|prefix)' "a sibling repository does not share the columns"
mutate lib.sh '_v=$(org "products.$_s.$1" "")' '_v=$(org "products.$_p.$1" "")' "a sibling repository does not read the shared key"
mutate lib.sh '[ -n "$(org "products.$_s.repo" "")" ] ||' 'true ||' "a shared key that is not a product passes"
mutate lib.sh 'if [ -z "$_v" ]; then' 'if true; then' "a sibling's own value is replaced by the shared one"
mutate rows.awk 'if (iss == "" || iss == "none" || iss == "-") iss = gapissue(gap)' 'iss = gapissue(gap)' "the issue in the gap text replaces a real issue cell"
mutate rows.awk 'return a[4] "/" a[5] "#" a[7]' 'return a[5] "#" a[7]' "the repository is read without its owner"
mutate rows.awk '[A-Za-z0-9_.-]+\/issues\/[0-9]+/' '[A-Za-z0-9_.-]+\/issues\/[0-9]+./' "the full stop after an address is part of the number"
mutate issue-for-row.sh '[ "${cols% *}" != 0 ] || die' ': || die' "an issue is opened for a list that has no issue cell"
mutate rows.awk 'st = trim(f[scol + 1])' 'st = trim(f[n - 1])' "the status cell is the last cell, not the one the setting names"
mutate rows.awk 'iss = (icol > 0) ? trim(f[icol + 1]) : ""' 'iss = trim(f[8])' "the issue cell is always the 7th"
mutate set-cell.awk 'last = scol + 1' 'last = 8' "the status is always written in the 8th cell"
mutate lib.sh 'pkey columns "7,8"' 'pkey columns "0,7"' "the default layout is another one"
mutate add-row.sh 'c[scol] = ENVIRON["KIT_ST"]' 'c[8] = ENVIRON["KIT_ST"]' "a new row always has the status in the 8th cell"
mutate next-id.sh 'columns >/dev/null' ':' "a bad columns value is not refused"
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
mutate land.sh '[ "$lines" -le "$limit" ] ||' 'true ||' "a large change needs no review"
mutate land.sh 'if [ "$counted" = 0 ]' 'if [ "$counted" = 99 ]' "no review is ever needed"
mutate land.sh ':(failure|cancelled|timed_out|startup_failure|action_required)( |$)' ':(nothing)( |$)' "a red main is called green"
mutate land.sh 'mark-row.sh" "$id" "done"' 'mark-row.sh" "$id" "part"' "a landed row is not marked done"
mutate land.sh 'kit_gh issue close' 'kit_gh issue view' "an issue the text closes stays open"
mutate release.sh "grep -qE '^Rollback: *[^ ]' \"\$notes\" ||" 'true ||' "notes without a Rollback line are accepted"
mutate release.sh 'grep -vqE' 'grep -qE' "red CI on main does not stop a tag"
mutate release.sh '[ -n "$runs" ] || die' 'true || die' "no CI run does not stop a tag"
mutate release.sh 'sh "$kit_dir/mark-row.sh" "$id" released "$v."' 'true' "released rows are not marked"
mutate sync-check.sh 'echo "$line: NOT IN SYNC ($total)"; exit 1' 'echo "$line: NOT IN SYNC ($total)"; exit 0' "a mismatch exits 0"
mutate sync-check.sh 'tag-without-release\t%s\tno release entry' 'tag-without-release-x\t%s\tno release entry' "a tag without a release entry is not reported"
mutate sync-check.sh 'cant "cannot read the list"' 'true' "an unreadable list is called in sync"
mutate sync-check.sh 'if ((k in other) || (match(t, /^[^:]+:/) && (substr(t, 1, RLENGTH - 1) in other))) continue' 'if (others != "") continue' "also_lists hides every issue without a row"
mutate sync-check.sh '[ -f "$l" ] || {' 'true || {' "also_lists that names no file passes"
mutate sync-check.sh 'if [ -n "$sincerel" ] && upto "$v" "$sincerel"; then continue; fi' 'if [ -n "$sincerel" ]; then continue; fi' "since_release skips every release, also a newer one"
mutate sync-check.sh "case \$sincerel in ''|v[0-9]*.[0-9]*.[0-9]*) ;;" 'case $sincerel in *) ;;' "a since_release value that is no version passes"
mutate sync-check.sh 'if (needpr == "yes" && st[id] == "done"' 'if (st[id] == "done"' "done_row_needs_pr no is ignored"
mutate sync-check.sh 'case $needpr in yes|no) ;;' 'case $needpr in *) ;;' "a done_row_needs_pr value that is not yes or no passes"
mutate lib.sh 'die "private text in what would be public' 'echo "private text in what would be public' "the privacy gate does not stop a tool"
mutate lib.sh '_r=$(printf' '_x=$(printf' "the product is not found from the origin address"
mutate org.awk 'val[k] = v' 'if (!(k in val)) val[k] = v' "the first row of a key wins, not the last"
mutate rows.awk '"deferred"' '"xdeferred"' "a deferred row reads as open"
mutate set-cell.awk 'old == "" ? "" : " Earlier: " old' '""' "the earlier status is dropped"
mutate check-private.sh 'git ls-files -z -co' 'git ls-files -co' "files with non-ASCII names are skipped"
mutate check-private.sh 'report "private word #$i" "$w" m -i' 'report "private word #$i" "$w" m ""' "a word in other case passes"
mutate check-private.sh 'report "private word #$i" "$w" j -i "(across a line break)" "$T/plain"' ':' "a word split by a line break passes"
mutate check-private.sh 'die "no organization file at' 'echo "no organization file at' "a missing organization file turns the word check off"
mutate check-private.sh 'die "$real has no private.word row' 'echo "$real has no private.word row' "a file with no words turns the word check off"
mutate check-private.sh 'if [ "$_rc" -ge 2 ]' 'if [ "$_rc" -ge 99 ]' "an invalid pattern is dropped"
mutate check-private.sh '[ ! -s "$T/names.txt" ] || mirror "$T/names.txt" "@name"' ':' "file names are not checked"
mutate check-private.sh '[ ! -s "$T/str.txt" ] || mirror "$T/str.txt" "@str"' ':' "titles and branch names are not checked"
mutate check-private.sh 'if [ "$fail_bin" = 1 ]' 'if [ "$fail_bin" = 9 ]' "--fail-on-binary does nothing"
mutate check-private.sh 'for (k = 1; k <= 8; k++) gsub(z[k], "", line)' 'for (k = 1; k <= 0; k++) gsub(z[k], "", line)' "an invisible format character hides a word"
mutate check-private.sh 'for (k = 1; k <= 5; k++) gsub(sp[k], " ", line)' 'for (k = 1; k <= 0; k++) gsub(sp[k], " ", line)' "a non-breaking space hides a word"
mutate check-private.sh 'gsub(/[ \t]+/, " ", line)' 'line = line' "a run of spaces hides a word"
mutate check-private.sh '[ -n "$enc" ] || enc=UTF-16LE' ':' "UTF-16 little endian without a mark is not read"
mutate check-private.sh '[ -n "$enc" ] || enc=UTF-16BE' ':' "UTF-16 big endian without a mark is not read"
mutate check-private.sh '! printf '"'"'%s\n'"'"' "$3" | grep -qE -f "$T/binallow"' 'true' "--allow-binary allows every binary file"
mutate check-private.sh 'fffe|feff)' 'ffff)' "UTF-16 files are not read"
mutate check-private.sh '[A-Za-z0-9._%+-]+@([A-Za-z0-9-]+\.)*example\.(com|org|net)' '[A-Za-z0-9._%+-]+@.*' "any address is allowed before the email rule"
mutate lib.sh 'unknown) return 1 ;;' 'unknown) return 0 ;;' "an unreadable visibility puts row IDs in public names"
mutate lib.sh 'case $_v in public|private|internal)' 'case $_v in public|private|internal|*)' "any answer counts as a visibility"
mutate lib.sh "''|*[!0-9]*) die" "''|*[!0-9]*) :" "a pull request address is accepted"
mutate ship.sh 'kit_gh pr comment' 'true' "the ship record is not posted"
mutate ship.sh '[ "${i%#*}" = "$R" ] || die' 'true || die' "an issue of another repository is accepted"
mutate ship.sh 'private_names "$title" "$cur"' ':' "titles and branch names are not checked at ship"
mutate start-branch.sh 'private_names "$kind/$name"' ':' "a branch name is not checked"
mutate land.sh '$1 == me &&' '1 &&' "a record by another login is trusted"
mutate land.sh 'if [ "${i%#*}" != "$R" ]' 'if [ 0 = 1 ]' "an issue of another repository is closed"
mutate land.sh '[ "$nfiles" -lt 100 ] ||' 'true ||' "100 files or more escape the review gate"
mutate land.sh 'admin|maintain|write) echo' '*) echo' "a review by any login counts"
mutate land.sh 'counted=$other' 'counted=$any' "a review by the author counts when another reviewer is required"
mutate land.sh '[ -n "$rec" ] || no "no ship record' 'true || no "no ship record' "a change with no record and no review lands"
mutate land.sh 'ids=$rec_rows' 'ids=$(printf "%s" "$rec_rows")x' "rows are not taken from the record"
mutate post-review.sh '"$(kit_login)" = "$author"' '"$(kit_login)" = "nobody"' "the author is not told"
mutate merge-when-green.sh 'grep -qxF "SUCCESS $c" ||' 'true ||' "a required check that did not pass is accepted"
mutate merge-when-green.sh 'if (s == c) f = 1' 'if (index(s, c) > 0 || index(c, s) > 0) f = 1' "a part of a required check name counts as the name"
mutate release.sh '[ "${KIT_MAJOR_YES:-}" != "$v" ]' '[ "${KIT_MAJOR_YES:-}" != yes ]' "a standing yes covers any major version"
mutate check-kit.sh 'if [ ! -e "$dir/$path" ]' 'if false' "a link to no file passes"
mutate check-kit.sh 'if [ "$kind" = W ]' 'if [ "$kind" = Z ]' "a wikilink passes"
mutate check-kit.sh 'case $real/ in "$root"/*) ;;' 'case $real/ in *) ;;' "a link that leaves the repository passes"
mutate check-kit.sh 'if [ "$notes_mode" = 0 ]; then' 'if true; then' "notes mode applies the hardcoded rule to a person's notes"
mutate check-kit.sh 'fence = !fence' 'fence = 0' "links in fenced code are checked"
mutate check-kit.sh '|\.[A-Za-z]+\.|=[A-Za-z]+=)' ')' "a character class with dots or equals signs is a wikilink"
mutate check-kit.sh 'gsub(/\[\[(:' 'gsub(/\[\[NOPE(:' "a shell character class is a wikilink"
mutate convert-links.awk 'if (inner ~ /^(:' 'if (0 && inner ~ /^(:' "a character class is turned into a link"
mutate convert-links.awk 'if (fence != "") { if (mark == fence) fence = ""; buf[++nl] = line; continue }' 'if (0) { }' "links in fenced code are converted"
mutate convert-links.awk 'while ((p = index(line, "`")) > 0) {' 'while (0) {' "links in inline code are converted"
mutate convert-links.awk 'gsub(/ /, "%20", link)' 'link = link' "a space in a path is not encoded"
mutate convert-links.awk 'if (r == "" || r == "?" || r ~ /[()#%]/) {' 'if (r == "?" || r ~ /[()#%]/) {' "a link with no note is linked anyway"
mutate convert-links.awk 'return cnt == 1 ? pick : "?"' 'return pick' "an ambiguous name is guessed"
mutate convert-links.awk 'if (kk > best) {' 'if (kk >= best) {' "the farthest of equal notes wins, not the nearest"
mutate convert-links.awk 'if (lcase(c) in low) return low[lcase(c)]' ':' "a name in another case is not found"
mutate convert-links.awk 'i = index(inner, "\\|")' 'i = 0' "an escaped bar in a table cell is not an alias separator"
mutate convert-links.awk 'if (embed && is_image(r))' 'if (0)' "a picture embed loses its mark"
mutate convert-links.awk 'link = link "#" slug(anchor)' 'link = link' "an anchor is dropped"
mutate convert-links.sh 'if [ "$dry" = 1 ]; then echo "dry-run: would change $f"' 'if false; then echo "dry-run: would change $f"' "a dry run writes the files"
mutate convert-links.sh 'cat "$T/unlinked"' ':' "the links with no note are not listed"
mutate convert-links.sh 'die "awk failed; no note was changed"' ':' "a failed awk is ignored"
mutate convert-links.sh "grep -q '^N' \"\$T/out\" || die" 'true || die' "an awk that ends without its total is accepted"
mutate convert-links.sh '[ -n "$(tail -c1 "$f")" ]' 'false' "a file with no line break at its end gains one"
mutate convert-links.awk 'if (m == n) return i + m' 'if (m >= 1) return i + m' "a span closes on a run of another length"
mutate convert-links.awk 'r ~ /[()#%]/' 'r ~ /[()]/' "a name with a percent sign is linked"

# row forms, the date from which a row is required, the squash text
mutate ship.sh '[ -n "$none" ] || die' ':' "'Row: none' without a reason passes"
mutate ship.sh '(part ? "part" : "done")' '"done"' "a part row is recorded as done"
mutate ship.sh '[ -z "$(form "done")$(form part)" ]' ':' "a row and 'none' together pass"
mutate ship.sh '[ -z "$(form bad)" ]' ':' "a Row: line that names nothing passes"
mutate ship.sh 'sort | head -1)" = "$from"' 'sort | head -1)" = "x"' "the date from which a row is required never comes"
mutate ship.sh '[ -n "$named" ] || die "the text names no row' ':' "a text with no row and no issue passes"
mutate ship.sh "tr -d '\\r' <" "cat <" "a text with CRLF line ends is read as bad Row: lines"
mutate ship.sh 'tolower(w[i + 1]) == "part"' 'tolower(s) ~ / part/' "part on a line marks every ID on it as part"
mutate ship.sh 'none=$hasnone' 'none=no' "the record never says none"
mutate ship.sh '*) die "products.$(product).row_required_from is' '*) : "' "a date that is not a date passes"
mutate land.sh 'mark-row.sh" "$id" part' 'mark-row.sh" "$id" done' "a part row is marked done"
mutate land.sh 'grep -vxF "$(printf' 'grep -vxF "x$(printf' "a part row that a closed issue links is marked done"
mutate land.sh 'echo "row none: nothing to mark"' ':' "land does not say that none marks nothing"
mutate merge-when-green.sh '[ "$neutral" = yes ]' '[ "$neutral" = nothing ]' "the squash text is never neutral"
mutate merge-when-green.sh '--subject "$ttl (#$pr)" --body ""' '' "the neutral squash sends no subject and no empty body"
mutate merge-when-green.sh 'case $neutral in yes|no) ;;' 'case $neutral in *) ;;' "a bad neutral_squash value passes"

wait
i=1; while [ "$i" -le "$n" ]; do
  cat "$T/res.$i"
  case $(cat "$T/res.$i") in caught*) caught=$((caught + 1)) ;; *) survived=$((survived + 1)) ;; esac
  i=$((i + 1))
done
echo "breakage: $caught mutations caught, $survived survived"
[ "$survived" = 0 ]
