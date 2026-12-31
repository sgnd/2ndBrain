#!/bin/sh
# ship.sh: pushes the current branch and opens its pull request. It does not merge: land.sh does.
# Usage: sh ship.sh "<title>" <text file> [--base <branch>] [--draft] [--dry-run]
#   Run it inside the branch's worktree. --base opens the pull request on a lower branch of a stack instead of the
#   default branch: the branch must hold origin/<that branch>, and the commit checks read from it. land-stack.sh lands
#   such a stack, lowest first.
# It refuses:
#   - an origin that is another GitHub repository than the product's;
#   - uncommitted changes, the default branch itself, a branch that does not hold origin/<default branch>;
#   - a commit that fails check-commits.sh (author, subject pattern, private text in a public repository);
#   - a title that does not match products.<name>.subject_pattern, else org.subject_pattern, and is no release
#     subject ("Release v1.2.0");
#   - a text that names no row and no issue. A row is named on a line "Row: AB12" (finishes the row), "Row: AB12 part"
#     (part of the row; the row stays open), "Part-of: AB12" (the same, and the row's issues stay open too, so a text
#     that closes an issue of that row is refused: it says "Refs #<n>"; where row IDs stay out of public text,
#     "Part-of: #<n>" names the row by its issue <n>, and closing that issue is refused) or "Row: none, <reason>" (the work has no
#     row); a row must be in the list.
#     With products.<name>.public_ids = no in a public repository (or when its visibility cannot be read), a "Row:" line
#     that holds a row ID is refused, so the ID reaches neither the text nor the ship record: write
#     "Row: none, the public issue names the work" and "Closes #<n>". land.sh marks the rows that link that issue.
#     In such a repository a row ID of any product of the organization file anywhere in the title, the branch name, the text or a
#     commit message of the branch is refused too, and the refusal names the line, not the ID (id_lines in lib.sh says what counts as an ID);
#     Optional: products.<name>.row_required_from = YYYY-MM-DD refuses from that day any text without a "Row:" line,
#     an issue alone does not do (before the day: a warning). Not set: a row or an issue is enough;
#   - a text that closes an issue of another repository;
#   - a text with "Part of #<n>" for an issue that a closing word also closes, in the text, the title or a commit
#     message of the branch. "Part of #<n>" names the issue as "Refs" does, and needs no row: the issue stays open, and
#     land.sh marks a row that links it "Part done", never done;
#   - with products.<name>.require_skills_line = yes, a text without a line "Skills read: <names>" (the check of
#     land.sh, skills_check in lib.sh), so a pull request that land.sh would hold is not opened;
#   - in a public repository, a text, a title or a branch name that holds private text (the privacy gate);
#   - in a public repository, a branch named archive/... (archive-push.sh is the way for such work), and what
#     check-public-push.sh refuses in what the branch adds: a path of your workspace, a row ID, private text, a
#     file of a private repository;
#   - in a public repository, a word that describes a fault in the title, the text, the branch name or a commit
#     message of the branch (check-neutral.sh holds the words): GitHub keeps every old title in the public timeline,
#     so the detail goes in the private issue. A false positive passes with KIT_NEUTRAL_OK=<reason>, printed.
# Run it again on a branch whose pull request is open (after a commit pushed for a review fix): it checks the new head,
# pushes, opens no second pull request (the open one is the one of this repository opened by your login), sets the title and text of that pull request to the ones given when they differ
# (gh pr edit), and posts a record for the new head, which land.sh needs. When it refuses that
# head, docs/adopt.md, "When ship.sh refuses a new head", says the way past, with the commands.
# When another login has an open pull request of this branch on the same base, GitHub opens no second one: it says which
# one, and stops.
# Its push goes through push_marked (lib.sh), which names this one head and branch for the pre-push hook of
# install-hooks.sh; the ship
# record below is how a pushed branch is later known as the kit's (privacy-sweep.sh --unshipped reads it).
# After the push it posts one comment on the pull request, as the logged-in user: the ship record
# "kit-ship: head=<sha> body=<hash of the text> rows=<IDs> part=<IDs> none=<yes|no> partissues=<owner/repo#n,...> issues=<owner/repo#n ...>". land.sh trusts the rows and
# issues of that record, not the text of the pull request, which anyone who can edit it may change later.
# The push, the new pull request, the update of an open one and the ship record are writes: one that fails or times out is read back first (the
# branch on origin, the pull request of the branch, your comments with that record) and made again only when it did not
# take place, three times in all (write_sure in lib.sh); then the tool says how to finish by hand.
# The new pull request is read back up to three times, KIT_READ_WAIT seconds apart (read_again in lib.sh): GitHub may
# not list it at once. It never force pushes. Needs: git, gh. Exit: 0 pushed and opened, 1 refused or failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
title=; body=; draft=; base=; next=
usage='usage: sh ship.sh "<title>" <text file> [--base <branch>] [--draft] [--dry-run]'
for a in "$@"; do
  [ "$next" != base ] || { base=$a; next=; continue; }
  case $a in
    --base) next=base ;;
    --draft) draft=-d ;;
    --dry-run) dry=1 ;;
    -*) echo "$usage" >&2; exit 2 ;;
    *) if [ -z "$title" ]; then title=$a; else body=$a; fi ;;
  esac
done
{ [ -n "$body" ] && [ -z "$next" ]; } || { echo "$usage" >&2; exit 2; }
[ -s "$body" ] || die "the text file $body is empty"
R=$(repo); b=$(branch)
need_origin
[ -z "$(git status --porcelain)" ] || die "uncommitted changes: commit or move them first"
cur=$(git rev-parse --abbrev-ref HEAD)
[ "$cur" != "$b" ] && [ "$cur" != HEAD ] || die "on $cur: work on a branch (start-branch.sh)"
# tb: the branch the pull request goes into, the default branch or the lower branch of a stack (--base).
tb=${base:-$b}
[ "$tb" != "$cur" ] || die "--base $tb is the branch itself"
git fetch -q origin
git rev-parse -q --verify "origin/$tb^{commit}" >/dev/null || die "no branch $tb on origin: ship the lower branch of the stack first"
git merge-base --is-ancestor "origin/$tb" HEAD || die "$cur does not hold origin/$tb: merge it in first"
sh "$kit_dir/check-commits.sh" "origin/$tb..HEAD" >/dev/null || die "a commit fails the checks above"
pattern=$(pkey subject_pattern "")
[ -n "$pattern" ] || pattern=$(org org.subject_pattern '^[a-z][a-z0-9/-]*([(][a-z0-9._/-]+[)])?: [^ ]')
# The subject of a release passes beside any pattern (check-commits.sh has the same exception).
printf '%s\n' "$title" | grep -qE -e "$pattern" -e '^Release v[0-9]+[.][0-9]+[.][0-9]+(-[0-9A-Za-z.-]+)?( [(]#[0-9]+[)])?$' || die "the title does not match $pattern: $title"
known=$(rows | cut -f1)
# row_forms <file>: one line per fact of the "Row:" and "Part-of:" lines, tab separated: "done <ID>", "part <ID>" (the
# ID is followed by "part"), "partof <ID>" (on a Part-of: line; form part lists these too), "none <reason>"
# ("Row: none, <reason>"), "partissue <n>" ("Part-of: #<n>", the form where row IDs stay out of public text) or "bad <text>" (a line that names nothing; "Part-of: none" names nothing).
row_forms() {
  tr -d '\r' <"$1" | grep -iE '^(Row|Part-of):' | awk '{
    l = $0; po = (tolower(l) ~ /^part-of:/); sub(/^[^:]*: */, "", l); k = 0
    if (!po && tolower(l) ~ /^none([,;. ]|$)/) { r = l; sub(/^[Nn][Oo][Nn][Ee][,;. ]*/, "", r); print "none\t" r; next }
    s = l; gsub(/[,;. ]+/, " ", s); n = split(s, w, " ")
    if (po) for (i = 1; i <= n; i++) if (w[i] ~ /^#[0-9]+$/) { print "partissue\t" substr(w[i], 2); k++ }
    for (i = 1; i <= n; i++) if (w[i] ~ /^[A-Z][A-Z]?[A-Z]?(-[A-Z][A-Z]?[A-Z]?)?[0-9]+[a-z]?$/) { part = (tolower(w[i + 1]) == "part"); print (po ? "partof" : part ? "part" : "done") "\t" w[i]; k++ }
    if (!k) print "bad\t" $0 }' || true
}
forms=$(row_forms "$body")
form() { printf '%s\n' "$forms" | awk -F'\t' -v k="$1" '$1 == k || (k == "part" && $1 == "partof") { print $2 }'; }
[ -z "$(form bad)" ] || die "the Row: or Part-of: line names no row ID (and a Row: line not 'none'): $(form bad | head -1)"
none=$(form none | head -1); hasnone=no
if printf '%s\n' "$forms" | grep -q '^none'; then
  hasnone=yes
  [ -n "$none" ] || die "'Row: none' needs a reason: write 'Row: none, <reason>'"
  [ -z "$(form "done")$(form part)$(form partissue)" ] || die "the text names a row and 'none': pick one"
fi
# Row IDs that stay private: no ID in the title, anywhere in the text or in a commit message of the branch (id_lines in lib.sh), also not on a Row: line
# or in the reason after "none". An ID on a Row: line that id_lines does not know is not in the list, refused below.
rowhint="'Row: <ID>'"
if ! ids_public; then
  rowhint="'Row: none, the public issue names the work'"
  why="row IDs stay out of public text here (products.$(product).public_ids is no, or the visibility cannot be read): write $rowhint and 'Closes #<n>', and name the work in words"
  hit=$(id_lines "$body") || exit 1
  [ -z "$hit" ] || die "the text holds a row ID (line $hit), and $why"
  for c in $(git rev-list "origin/$tb..HEAD"); do
    hit=$(git log -1 --format=%B "$c" | id_lines) || exit 1
    [ -z "$hit" ] || die "the message of commit $(git rev-parse --short "$c") holds a row ID (line $hit): row IDs stay out of public text here, so reword it"
  done
fi
named=
both=$(printf '%s\n%s\n' "$(form "done" | sort -u)" "$(form part | sort -u)" | sed '/^$/d' | sort | uniq -d | head -1)
[ -z "$both" ] || die "the text names row $both as done and as part: pick one"
for id in $(form "done") $(form part); do
  printf '%s\n' "$known" | grep -qx "$id" || die "the text names row $id, which is not in $(list_file)"
done
for id in $(form "done"); do named="$named row $id"; done
for id in $(form part); do named="$named row $id (part)"; done
[ "$hasnone" = no ] || named="$named no row ($none)"
issues=
partof=$(body_issues "$body" "$R" part | sort -u)
for i in $(body_issues "$body" "$R"); do
  if printf '%s\n' "$partof" | grep -qxF -e "$i"; then named="$named issue $i (part)"; else named="$named issue $i"; fi
done
both=$({ printf '%s\n' "$title"; git log --format=%B "origin/$tb..HEAD"; } | part_and_closed "$body" "$R")
[ -z "$both" ] || die "the text says 'Part of' for issue $both and a closing word closes it (in the text, the title or a commit message): pick one, so the merge does what the text says"
for i in $(body_issues "$body" "$R" closing); do
  [ "$(printf '%s' "${i%#*}" | tr '[:upper:]' '[:lower:]')" = "$(printf '%s' "$R" | tr '[:upper:]' '[:lower:]')" ] || die "the text closes an issue of another repository ($i): the kit closes only issues of $R"
  issues="$issues $i"
done
# A row on a Part-of: line stays open, and so do its issues: closing one of them says the opposite.
for id in $(form partof); do
  links=$(rows | awk -F'\t' -v id="$id" '$1 == id { print tolower($7); exit }')
  for i in $issues; do
    case " $links " in *" $(printf '%s' "$i" | tr '[:upper:]' '[:lower:]') "*)
      die "the text ships part of row $id and closes its issue $i: write 'Refs #${i#*#}', so the issue stays open with the row" ;;
    esac
  done
done
# "Part-of: #<n>": the rows that link issue <n> of this repository are part rows; the issue stays open with them.
partissues=
for n in $(form partissue); do
  i="$R#$n"; li=$(printf '%s' "$i" | tr '[:upper:]' '[:lower:]')
  rows | awk -F'\t' -v i="$li" '{ c = split(tolower($7), l, " "); for (k = 1; k <= c; k++) if (l[k] == i) f = 1 } END { exit !f }' ||
    die "the text ships part of issue #$n, which no row of $(list_file) links"
  for c in $issues; do
    [ "$(printf '%s' "$c" | tr '[:upper:]' '[:lower:]')" != "$li" ] ||
      die "the text ships part of issue #$n and closes it: write 'Refs #$n', so the issue stays open with its row"
  done
  for id in $(rows | awk -F'\t' -v i="$li" '{ c = split(tolower($7), l, " "); for (k = 1; k <= c; k++) if (l[k] == i) print $1 }'); do
    links=$(rows | awk -F'\t' -v id="$id" '$1 == id { print tolower($7); exit }')
    for c in $issues; do
      case " $links " in *" $(printf '%s' "$c" | tr '[:upper:]' '[:lower:]') "*)
        die "the text ships part of the row of issue #$n and closes its issue $c: write 'Refs #${c#*#}', so the issue stays open with the row" ;;
      esac
    done
  done
  named="$named issue $i (part)"; partissues="$partissues${partissues:+,}$i"
done
# "Part of #<n>": recorded with them, so land.sh marks a row that links the issue as part. No row needs to link it.
for i in $partof; do
  case ",$partissues," in *",$i,"*) ;; *) partissues="$partissues${partissues:+,}$i" ;; esac
done
rowlist=$(form "done" | sort -u | tr '\n' ',' | sed 's/,$//')
partlist=$(form part | sort -u | tr '\n' ',' | sed 's/,$//')
# products.<name>.row_required_from (YYYY-MM-DD): from that day a text without a Row: line is refused, before it
# only warned about. Not set: a text must name a row or an issue.
from=$(pkey row_required_from "")
case $from in
  ''|[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
  *) die "products.$(product).row_required_from is \"$from\": write a date as YYYY-MM-DD" ;;
esac
if [ -n "$from" ] && ! grep -qiE '^(Row|Part-of):' "$body"; then
  if [ "$(printf '%s\n%s\n' "$from" "$(today)" | sort | head -1)" = "$from" ]; then
    die "the text has no 'Row: <ID>' line, required since $from (write 'Row: none, <reason>' for work without a row): no push"
  fi
  say "the text has no 'Row: <ID>' line: land will not mark a row (required from $from)" >&2
fi
[ -n "$named" ] || die "the text names no row and no issue: add a line $rowhint, 'Closes #<n>' or, to leave the issue open, 'Part of #<n>'"
# The rule land.sh holds the text to, so a pull request that cannot land is not opened.
why=$(skills_check "$body") || die "$why"
# The checks of public text on the title, the branch name and the text (public_text_check in lib.sh), then the words of
# the commit messages.
vis=$(visibility)
public_text_check "$title" "$cur" "$body"
if [ "$vis" = public ]; then
  case $cur in archive/*) die "$cur is an archive name, and $R is public: archive work goes to the private archive repository (sh $kit_dir/archive-push.sh)" ;; esac
  sh "$kit_dir/check-neutral.sh" --commits "origin/$tb..HEAD" >&2 ||
    die "a word that describes a fault would be public: see the lines above"
  sh "$kit_dir/check-public-push.sh" "origin/$tb..HEAD" --branch "$cur" || exit 1
fi
sha=$(git rev-parse HEAD)
if [ "$dry" = 1 ]; then echo "dry-run: would push $cur ($sha) and open a pull request on $tb in $R for:$named"; exit 0; fi
# Each write that fails is read back first and made again only when it did not take place (write_sure in lib.sh).
on_origin() { [ "$(git ls-remote origin "refs/heads/$cur" | awk -v r="refs/heads/$cur" '$2 == r { print $1 }')" = "$sha" ]; }
write_sure on_origin push_marked "$sha" "refs/heads/$cur" -q -u origin "$cur" ||
  die "could not push $cur (three tries, each read back): push it by hand (git push -u origin $cur), then run ship.sh again"
# own_pr: the open pull request of this branch that is ours: --head also lists a fork's branch of the same name, so
# only one that is not cross-repository and was opened by the login in use counts.
me=$(kit_login) && [ -n "$me" ] || die "pushed $cur, but could not read your GitHub login: run ship.sh again"
own_pr() {
  kit_gh pr list -R "$R" --head "$cur" --state open --json number,isCrossRepository,author,baseRefName \
    -q 'map(select((.isCrossRepository | not) and .author.login == "'"$me"'")) | .[0].number // empty'
}
# other_pr: "#<n> of <login>", the open pull request of this branch and base that another login opened.
other_pr() {
  kit_gh pr list -R "$R" --head "$cur" --state open --json number,isCrossRepository,author,baseRefName \
    -q 'map(select((.isCrossRepository | not) and .author.login != "'"$me"'" and .baseRefName == "'"$tb"'")) | .[0] // empty | "#\(.number) of \(.author.login)"'
}
new_pr() { pr=$(own_pr) || pr=; [ -n "$pr" ]; }
pr=$(own_pr) ||
  die "pushed $cur, but could not list its open pull request: run ship.sh again"
# pr_same: the live title and text of pull request $pr are the ones given.
pr_same() {
  _t=$(kit_gh pr view "$pr" -R "$R" --json title -q .title) || return 1
  _b=$(kit_gh pr view "$pr" -R "$R" --json body -q .body) || return 1
  [ "$_t" = "$title" ] && [ "$(printf '%s' "$_b" | tr -d '\r')" = "$(printf '%s' "$(cat "$body")" | tr -d '\r')" ]
}
if [ -z "$pr" ]; then
  other=$(other_pr) || die "pushed $cur, but could not list its open pull requests: run ship.sh again"
  [ -z "$other" ] || die "pushed $cur, but pull request $other is open for it on $tb, and GitHub opens no second one for the same branch and base: rename your branch (git branch -m <new name>) and run ship.sh again, or run it again after that one is closed"
  # shellcheck disable=SC2086  # $draft is empty or one flag
  write_sure new_pr kit_gh pr create -R "$R" -H "$cur" -B "$tb" -t "$title" -F "$body" $draft >/dev/null ||
    die "could not open the pull request for $cur (three tries, each read back): open it by hand (gh pr create -R $R -H $cur -B $tb -t \"$title\" -F $body), then run ship.sh again for the ship record"
  read_again new_pr || die "opened a pull request for $cur, but GitHub does not list it: check it on GitHub, then run ship.sh again for the ship record"
else
  say "pull request #$pr is open already: a new ship record for $sha, and its title and text are the ones given"
  pr_same || write_sure pr_same kit_gh pr edit "$pr" -R "$R" -t "$title" -F "$body" >/dev/null ||
    die "pushed $cur, but the title and text of pull request #$pr could not be updated (three tries, each read back): update them by hand (gh pr edit $pr -R $R -t \"$title\" -F $body), then run ship.sh again for the ship record"
fi
record="kit-ship: head=$sha body=$(printf '%s' "$(cat "$body")" | sha256) rows=$rowlist part=$partlist none=$hasnone partissues=$partissues issues=${issues# }"
comment_sure "$pr" "$record" >/dev/null ||
  die "pull request #$pr is open, but its ship record could not be posted (three tries, each read back): run ship.sh again on $cur"
echo "SHIPPED $R#$pr at $sha for:$named"
