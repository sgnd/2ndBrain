#!/bin/sh
# gh-stub.sh: a small stand-in for gh, used by the kit's tests through KIT_GH. It understands only the calls the
# kit tools make. It keeps its state in files under STUB_DIR and works on the bare repository STUB_BARE as
# GitHub would: a squash merge makes a real commit on main and pushes it.
# Reviews are kept as GitHub answers them: pr/<n>/reviews holds one JSON object per line with the fields id, user.login,
# body, state, submitted_at and commit_id, and `api repos/<owner>/<repo>/pulls/<n>/reviews` runs the tool's own -q filter
# over them with jq, page by page: 30 a page, or per_page (at most 100), and only the first page without --paginate.
# A failed read prints the error as JSON on standard output and "gh: <message>" on standard error, as gh does.
# Test knobs (files in STUB_DIR): visibility (PUBLIC or PRIVATE), visibility-of/<owner>/<repo> (what `repo view <owner>/<repo>
# --json visibility` prints for that repository, in lower-case path; else visibility), trees/<owner>/<repo> (the JSON
# `api repos/<owner>/<repo>/git/trees/<ref>` answers, run through the tool's -q filter; none: HTTP 404), trees-fail/<owner>/<repo>
# (a file: that read exits 1 with HTTP 502; a number in it: only that many reads fail, then it is spent),
# trees-empty/<owner>/<repo> (any file: that read answers HTTP 409, an empty repository), checks/<sha> (lines "SUCCESS test"),
# main-run (the run a merge commit gets, default "CI:completed:success"), review-commit (the commit a posted
# review is recorded on, to test a review that landed on another head), repo-view-fails (any file: `repo view`
# exits 1), squash merges take --subject and --body (an empty body is no second paragraph), perm/<login> (that login's permission on the repository, default read), perm-fails (any file: no permission can be read), reviews-fail (the number of the page of reviews that cannot be read, or offline: no answer at all), checks-then-review (a review that is added right after the first read of the checks), checks-next (what the checks say from the second read on), pr-view-fails/<field> (`pr view --json <field>` exits 1), login (who the stub is logged in as, default maintainer),
# pr/<n>/created (the creation time `pr list --state open` prints, default: when the stub made the pull request),
# pr/<n>/commits (one commit date per line, oldest first: the `api graphql` query `commits(last: 1)` prints the last one,
# `commits(first: 1)` the first), checks-fail (one line per read of the checks, before the real answer: "empty" answers
# nothing and exits 0, any other word fails), checks-exit-8 (any file: a read that shows a running check exits 8), a head
# with no checks file (`pr checks` says "no checks reported on the '<branch>' branch" and exits 1, as gh does),
# reviews-empty (any file: the reviews answer nothing), pr-view-empty/<field> (`pr view --json <field>` answers nothing), pr-view-empty-once/<field> (the next `pr view --json <field>` answers nothing, the reads after it answer), pr-view-fails-once/<field> (the next one exits 1), other/<owner>/<repo>/<n> (the state of an issue of another
# repository, in lower case; no file: `issue view` fails), `--limit` caps the open pull request list as gh does, open-pr-list-fails and
# pr-commits-fail and tags-read-fails (any file: that read exits 1 and prints the file's text, or `gh: HTTP 502` when it is empty; the tags of `api repos/<owner>/<repo>/git/matching-refs/tags/<prefix>` are those of the bare repository), contents/<owner>/<repo>/<path> (the file `api repos/<owner>/<repo>/contents/<path>` returns; a folder answers a JSON array of {name, type} through the tool's -q filter, and -q runs on a file's content too; none: exit 1 with `gh: HTTP 404`), contents-fails (holds one <owner>/<repo>/<path>: its read exits 1 with `gh: HTTP 502`),
# pr-commit-list-fails (any file: `api repos/<owner>/<repo>/pulls/<n>/commits` exits 1; it answers the commit messages of the head against main),
# pr-files-fail (any file: `api repos/<owner>/<repo>/pulls/<n>/files` exits 1; pr-files-fail-once: the next one exits 1, and the file goes), files-page-fails (the number of the page of
# that list that cannot be read), files-no-patch (any file: that list has no
# patch, as GitHub answers for a large diff). That list is the files of the head against main, each with its patch from the
# first @@ line, as GitHub gives it, page by page: 30 a page, or per_page (at most 100), and only the first page without
# --paginate. `api repos/<owner>/<repo>/pulls/<n>` answers changed_files, the count of that list, or the number in the file
# changed-files when there is one, through the tool's -q filter; pr-get-fails (any file) makes it exit 1, pr-get-fails-once the next one only; `pr view --json headRefName` prints the branch; `pr list --state merged --json headRefOid` prints the head of each merged one (merged-heads-fail, any file: it exits 1). rules (the JSON array
# `api repos/<owner>/<repo>/rules/branches/<branch>` answers, one page a line, default `[]`; only the first page
# without --paginate), protection (the JSON of
# `api repos/<owner>/<repo>/branches/<branch>/protection/required_status_checks`; no file: "Branch not protected", HTTP
# 404, as GitHub answers), rules-fails and protection-fails (any file: that read exits 1 and prints the file's text, or
# `gh: HTTP 502` when it is empty). Both run the tool's own -q filter with jq. lag (any file): GitHub is slow to show a
# write; right after a `pr create`, a `pr review` or a `release create` the next read of it answers as before the write
# (`pr list --head` nothing, the reviews without the new one, `release view` exits 1).
# links (lines "<check name><tab><link>": with --json holding link, `pr checks` prints "<state><tab><name><tab><link>" for
# each line of checks/<sha>, the link empty when the file has none for that name), jobs/<id> (the JSON
# `api repos/<owner>/<repo>/actions/jobs/<id>` answers, run through the tool's -q filter with jq; no file: HTTP 404).
# runjobs/<run id> (the JSON `api repos/<owner>/<repo>/actions/runs/<run id>/jobs` answers, {"jobs": [...]}, run through
# the tool's -q filter with jq; no file: HTTP 404). runs/<commit> lines are "<name>:<status>:<conclusion>[:<run id>[:<event>]]",
# printed as they are; when --json holds event, each line ends with its event (default push), the form release.sh asks; when it holds workflowName, they go as JSON
# (workflowName, status, conclusion) through the tool's -q filter.
# Dependabot alerts: `api repos/<owner>/<repo>/dependabot/alerts?state=open...` answers alerts (one page a line, each a
# JSON array of alerts as GitHub gives them: number, state, dependency.package.name, dependency.manifest_path,
# dependency.scope, security_advisory.severity, security_vulnerability.severity, created_at; only the first page without
# --paginate) through the tool's -q filter, page by page as gh runs it, or `[]` without that file, whatever alerts-status says (an empty list is no proof that alerts are on); a call that does not ask for
# state=open fails. alerts-off (any file): HTTP 403 "Dependabot alerts are disabled for this repository.", or the file's
# text as the message when it has one. alerts-fails (any file): exits 1 with `gh: HTTP 502`.
# `api repos/<owner>/<repo>/vulnerability-alerts` answers alerts-status (default 204): 204 exits 0 with no body; another
# number exits 1 with its JSON error and `gh: ... (HTTP <n>)` on standard error; offline answers nothing and exits 1. With
# -i the answer starts with the status line `HTTP/2.0 <n> <text>` and a header, as gh prints it.
# admin (true or false, default false): permissions.admin of `api repos/<owner>/<repo>`.
# check-runs/<sha> (the JSON `api repos/<owner>/<repo>/commits/<sha>/check-runs` answers, {"check_runs": [...]}, run
# through the tool's -q filter with jq; no file: no runs), check-runs-fail (any file: that read exits 1 with HTTP 502).
# Writes: write-fails/<write> (any file: that write fails every time and writes nothing), write-fails-once/<write> (it
# fails once and writes nothing; the file goes) and write-timeout/<write> (any file: that write takes place, then gh
# fails once as on a time-out, with no answer; the file goes), and write-partial/release-create (a create that stores
# the release as a draft with every file but the last, then fails; the file goes), where <write> is
# issue-create, issue-close, pr-create, pr-comment, pr-edit (`pr edit` with --base, --title, --body-file), pr-review, pr-merge, release-create or release-edit.
# Releases: release/<tag>/ holds notes, title (default the tag), draft (default false), prerelease (default false) and
# the asset files; `release view` answers tagName and body as text and every other field through the tool's -q filter
# with jq (name, isDraft, isPrerelease, body, assets by their file names). `release create` takes --prerelease. The file
# latest names the tag GitHub calls Latest: a create without --prerelease writes it, as does a `release edit
# --draft=false` of a release that is no prerelease, as GitHub does; so does a published release that is no prerelease
# and that a workflow (or a test) put in release/, at the next `release list`; with latest-keep (any file) none of them
# does, as for a release made with make_latest false; `release list --json` answers tagName, isDraft,
# isPrerelease and isLatest through the tool's -q filter. `release edit` takes --notes-file, --title and
# --draft=<true|false>. release-pending/<tag>/ is a release a workflow writes: it becomes release/<tag>/ at the read of
# `release view` after release-pending-reads (a number, default 0) reads that find nothing.
# Runs of a tag: `run list --branch <tag>` answers tagruns/<tag> (a JSON array of runs with databaseId, name, status,
# conclusion and url) through the tool's -q filter. After tagruns-reads/<tag> reads (a number, default 0) it answers
# tagruns-next/<tag> instead, when there is one, and release-next/<tag>/ (when there is one) replaces release/<tag>/
# at that read: the release workflow ended, and what it last did to the release shows. Without tagruns/<tag> the
# runs are runs/<commit>.
# `run rerun <run id> --failed`: rerun-fails (any file) makes it exit 1. Else the k-th rerun of that run (counted in
# rerun-count/<run id>) takes what rerun-next/<run id>/<k>/ holds, when there is one: jobs (the new runjobs/<run id>),
# conclusion (the run's new conclusion in every tagruns/<tag>, status completed), release/<tag>/ (a release the
# workflow writes on that rerun), checks/<sha> (the new checks of that head) and job/<id> (the new answer for that
# job, jobs/<id>). Without that folder the run stays as it was.
set -eu
D=${STUB_DIR:?}; G=${STUB_BARE:?}
mkdir -p "$D/pr" "$D/issue" "$D/release" "$D/runs" "$D/checks"
printf '%s\n' "$*" >>"$D/calls"
cmd="$1 $2"; shift 2
ebase=; limit=; R=; q=; text=; json=; title=; subject=; bodyf=; head=; base=main; state=; sha=; commit=; gq=; draft=false; notes=; pos=; pages=first; rdraft=; br=; pre=false; inc=
while [ $# -gt 0 ]; do
  case $1 in
    -R) R=$2; shift 2 ;;
    --json) json=$2; shift 2 ;;
    -q) q=$2; shift 2 ;;
    --limit) limit=$2; shift 2 ;;
    --branch) br=$2; shift 2 ;;
    -f) case $2 in query=*) gq=${2#query=} ;; esac; shift 2 ;;
    -t|--title) title=$2; shift 2 ;;
    -F|--body-file) bodyf=$2; shift 2 ;;
    -b|-c) text=$2; shift 2 ;;
    --subject) subject=$2; shift 2 ;;
    --body) text=$2; shift 2 ;;
    -H|--head) head=$2; shift 2 ;;
    -B) base=$2; shift 2 ;;
    --base) ebase=$2; shift 2 ;;
    --state) state=$2; shift 2 ;;
    --match-head-commit) sha=$2; shift 2 ;;
    --commit) commit=$2; shift 2 ;;
    --notes-file) notes=$2; shift 2 ;;
    --draft=*) rdraft=${1#--draft=}; shift ;;
    --prerelease) pre=true; shift ;;
    -d) draft=true; shift ;;
    --paginate) pages=all; shift ;;
    -i|--include) inc=1; shift ;;
    --comment|--squash|--verify-tag|--failed) shift ;;
    *) pos="$pos $1"; shift ;;
  esac
done
# shellcheck disable=SC2086  # positional words on purpose
set -- $pos
# wfail <write>: the knobs write-fails/<write> and write-fails-once/<write> fail that write before it is made. wtimeout <write>: the knob
# write-timeout/<write> fails it once after it was made, as a time-out does, and goes.
wfail() {
  [ ! -e "$D/write-fails/$1" ] || { echo "gh: HTTP 502" >&2; exit 1; }
  [ ! -e "$D/write-fails-once/$1" ] || { rm "${D:?}/write-fails-once/$1"; echo "gh: HTTP 502" >&2; exit 1; }
}
wtimeout() { [ ! -e "$D/write-timeout/$1" ] || { rm "${D:?}/write-timeout/$1"; echo "gh: Post \"https://api.github.com/graphql\": context deadline exceeded" >&2; exit 1; }; }
# wrote: a write just happened; with the knob lag the next read of it is stale.
wrote() { [ ! -e "$D/lag" ] || : >"$D/lagging"; }
# stale: true once, for the first read after a write under lag.
stale() { [ -e "$D/lagging" ] && rm "${D:?}/lagging"; }
# seen <tag>: the stub has made that release Latest or not; newlatest: a release published since, that is no prerelease,
# becomes Latest (unless latest-keep), as GitHub makes a newly published release Latest.
seen() { mkdir -p "$D/latest-seen"; : >"$D/latest-seen/$1"; }
newlatest() {
  for d in "$D"/release/*; do
    [ -d "$d" ] && [ ! -e "$D/latest-seen/${d##*/}" ] || continue
    [ "$(cat "$d/draft" 2>/dev/null || echo false)" = false ] && [ "$(cat "$d/prerelease" 2>/dev/null || echo false)" != true ] || continue
    seen "${d##*/}"; [ -e "$D/latest-keep" ] || echo "${d##*/}" >"$D/latest"
  done
}
num() { n=$(cat "$D/next" 2>/dev/null || echo 1); echo $((n + 1)) >"$D/next"; echo "$n"; }
login() { cat "$D/login" 2>/dev/null || echo maintainer; }
headsha() { if [ -f "$D/pr/$1/headsha" ]; then cat "$D/pr/$1/headsha"; else git --git-dir="$G" rev-parse "refs/heads/$(cat "$D/pr/$1/head")"; fi; }
# otherrepo: the folder of the repository -R names when it is another one with a folder under repos/; fails with
# "HTTP 404" (return 2) when that folder holds the knob fails. orc: 0 that folder, 1 this repository, 2 fail.
orc() { _rc=0; other=$(otherrepo) || _rc=$?; [ $_rc != 2 ] || exit 1; return $_rc; }
otherrepo() {
  _r=$(printf '%s' "$R" | tr '[:upper:]' '[:lower:]')
  [ -n "$_r" ] && [ "$_r" != "$(printf '%s' "$STUB_REPO" | tr '[:upper:]' '[:lower:]')" ] && [ -d "$D/repos/$_r" ] || return 1
  [ ! -e "$D/repos/$_r/fails" ] || { echo "gh: HTTP 404" >&2; return 2; }
  printf '%s\n' "$D/repos/$_r"
}
case $cmd in
  "repo view")
    [ ! -e "$D/repo-view-fails" ] || { echo "gh: HTTP 401" >&2; exit 1; }
    # visibility-of/<owner>/<repo>: the visibility of that repository, named as the first word (repo_visibility in lib.sh).
    vo=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
    if [ "$json" = visibility ] && [ -n "$vo" ] && [ -f "$D/visibility-of/$vo" ]; then cat "$D/visibility-of/$vo"; exit 0; fi
    case $json in visibility) cat "$D/visibility" 2>/dev/null || echo PUBLIC ;; defaultBranchRef) echo main ;; nameWithOwner) echo "$STUB_REPO" ;; esac ;;
  "issue create")
    wfail issue-create
    n=$(num); mkdir -p "$D/issue/$n"; echo OPEN >"$D/issue/$n/state"; printf '%s\n' "$title" >"$D/issue/$n/title"
    wtimeout issue-create
    echo "https://github.com/$R/issues/$n" ;;
  "issue view")
    r=$(printf '%s' "$R" | tr '[:upper:]' '[:lower:]')
    if [ -z "$r" ] || [ "$r" = "$(printf '%s' "$STUB_REPO" | tr '[:upper:]' '[:lower:]')" ]; then cat "$D/issue/$1/state"
    else cat "$D/other/$r/$1" 2>/dev/null || { echo "gh: Could not resolve to an issue with the number of $1." >&2; exit 1; }; fi ;;
  "issue close") wfail issue-close; echo CLOSED >"$D/issue/$1/state"; wtimeout issue-close ;;
  "issue list")
    # Another repository: repos/<owner>/<repo>/ (lower case) holds its issue/ and pr/ folders, and the knob
    # repos/<owner>/<repo>/fails fails its reads. Without that folder every repository reads this one, as before.
    if orc; then
      for d in "$other"/issue/*; do [ -d "$d" ] || continue; printf '%s\t%s\t%s\n' "${d##*/}" "$(cat "$d/state")" "$(cat "$d/title")"; done; exit 0
    fi
    for d in "$D"/issue/*; do [ -d "$d" ] || continue; printf '%s\t%s\t%s\n' "${d##*/}" "$(cat "$d/state")" "$(cat "$d/title")"; done ;;
  "pr create")
    wfail pr-create
    n=$(num); p="$D/pr/$n"; mkdir -p "$p"
    echo "$head" >"$p/head"; echo "$base" >"$p/base"; printf '%s\n' "$title" >"$p/title"; cp "$bodyf" "${p:?}/body"
    echo "$draft" >"$p/draft"; echo OPEN >"$p/state"; : >"$p/reviews"; login >"$p/author"; date -u +%Y-%m-%dT%H:%M:%SZ >"$p/created"; wrote
    wtimeout pr-create
    echo "https://github.com/$R/pull/$n" ;;
  "pr list")
    if [ "$state" = merged ] && [ "$json" != headRefOid ] && orc; then
      for d in "$other"/pr/*; do [ -d "$d" ] || continue; printf '%s\t%s\n' "${d##*/}" "$(tr -d '\r' <"$d/body" | tr '\t' ' ' | tr '\n' '\037')"; done; exit 0
    fi
    [ "$state $head" != "open " ] || [ ! -e "$D/open-pr-list-fails" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    if [ -n "$head" ] && stale; then exit 0; fi
    # With the field files the answer goes as JSON through the tool's -q filter, each open one with its changed files.
    if [ "$json" = number,title,files ]; then
      for d in "$D"/pr/*; do
        [ -d "$d" ] && [ "$(cat "$d/state")" = OPEN ] || continue
        git --git-dir="$G" diff --name-only "main...$(headsha "${d##*/}")" | jq -R '{path: .}' |
          jq -sc --argjson n "${d##*/}" --arg t "$(cat "$d/title")" '{number: $n, title: $t, files: .}'
      done | jq -s -r "$q"; exit 0
    fi
    # With the fields that tell whose it is, the answer goes through the tool's -q filter; a file cross in the folder
    # of a pull request makes it a fork's.
    if [ "$json" = number,isCrossRepository,author,baseRefName ]; then
      for d in "$D"/pr/*; do
        [ -d "$d" ] && [ "$(cat "$d/state")" = OPEN ] && [ "$(cat "$d/head")" = "$head" ] || continue
        x=false; [ ! -e "$d/cross" ] || x=true
        jq -nc --argjson n "${d##*/}" --argjson x "$x" --arg a "$(cat "$d/author")" --arg b "$(cat "$d/base")" '{number: $n, isCrossRepository: $x, author: {login: $a}, baseRefName: $b}'
      done | jq -s -r "$q"; exit 0
    fi
    shown=0
    for d in "$D"/pr/*; do
      [ -d "$d" ] || continue; n=${d##*/}
      if [ "$state" = open ] && [ -z "$head" ]; then
        [ "$(cat "$d/state")" = OPEN ] || continue
        [ -z "$limit" ] || [ "$shown" -lt "$limit" ] || continue
        shown=$((shown + 1)); printf '%s\t%s\t%s\n' "$n" "$(cat "$d/created" 2>/dev/null)" "$(cat "$d/title")"
        continue
      fi
      if [ "$state" = open ] && [ "$(cat "$d/state")" = OPEN ] && [ "$(cat "$d/head")" = "$head" ]; then echo "$n"; break; fi
      if [ "$state" = merged ] && [ "$(cat "$d/state")" = MERGED ]; then
        [ ! -e "$D/merged-heads-fail" ] || [ "$json" != headRefOid ] || { echo "gh: HTTP 502" >&2; exit 1; }
        if [ "$json" = headRefOid ]; then headsha "$n"; else printf '%s\t%s\n' "$n" "$(tr -d '\r' <"$d/body" | tr '\t' ' ' | tr '\n' '\037')"; fi
      fi
    done ;;
  "pr view")
    [ ! -e "$D/pr-view-fails/$json" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    [ ! -e "$D/pr-view-empty/$json" ] || exit 0
    [ ! -e "$D/pr-view-empty-once/$json" ] || { rm "${D:?}/pr-view-empty-once/$json"; exit 0; }
    [ ! -e "$D/pr-view-fails-once/$json" ] || { rm "${D:?}/pr-view-fails-once/$json"; echo "gh: HTTP 502" >&2; exit 1; }
    p="$D/pr/$1"; h=$(headsha "$1" 2>/dev/null || true)
    case $json in
      headRefOid) echo "$h" ;; baseRefName) cat "$p/base" ;; isDraft) cat "$p/draft" ;; state) cat "$p/state" ;;
      mergeCommit) cat "$p/merge" ;; title) cat "$p/title" ;; body) cat "$p/body" ;; url) echo "https://github.com/$R/pull/$1" ;;
      additions) git --git-dir="$G" diff --numstat "main...$h" | awk '{ s += $1 } END { print s + 0 }' ;;
      deletions) git --git-dir="$G" diff --numstat "main...$h" | awk '{ s += $2 } END { print s + 0 }' ;;
      author) cat "$p/author" ;; comments) cat "$p/comments" 2>/dev/null || true ;;
      headRefName) cat "$p/head" ;;
    esac ;;
  "pr comment") wfail pr-comment
    printf '%s\t%s\n' "$(login)" "$text" >>"$D/pr/$1/comments"; wtimeout pr-comment ;;
  "pr ready") echo false >"$D/pr/$1/draft" ;;
  "pr edit") wfail pr-edit; [ -z "$ebase" ] || echo "$ebase" >"$D/pr/$1/base"
    [ -z "$title" ] || printf '%s\n' "$title" >"$D/pr/$1/title"; [ -z "$bodyf" ] || cp "$bodyf" "${D:?}/pr/$1/body"; wtimeout pr-edit ;;
  "pr checks")
    if [ -s "$D/checks-fail" ]; then
      how=$(head -1 "$D/checks-fail"); tail -n +2 "$D/checks-fail" >"$D/checks-fail.next"; mv "${D:?}/checks-fail.next" "${D:?}/checks-fail"
      case $how in empty) exit 0 ;; *) echo 'Get "https://api.github.com/graphql": EOF' >&2; exit 1 ;; esac
    fi
    c="$D/checks/$(headsha "$1")"; rc=0
    if [ -s "$c" ]; then
      case $json in
        *link*) while IFS= read -r l; do
            printf '%s\t%s\t%s\n' "${l%% *}" "${l#* }" "$(N=${l#* } awk -F'\t' '$1 == ENVIRON["N"] { print $2; exit }' "$D/links" 2>/dev/null || true)"
          done <"$c" ;;
        *) cat "$c" ;;
      esac
      if [ -e "$D/checks-exit-8" ] && grep -qE '^(PENDING|IN_PROGRESS|QUEUED) ' "$c"; then rc=8; fi
    else echo "no checks reported on the '$(cat "$D/pr/$1/head")' branch" >&2; rc=1; fi
    if [ -e "$D/checks-then-review" ]; then cat "$D/checks-then-review" >>"$D/pr/$1/reviews"; rm "${D:?}/checks-then-review"; fi
    if [ -e "$D/checks-next" ]; then mv "${D:?}/checks-next" "${c:?}"; fi
    exit "$rc" ;;
  "pr review") wfail pr-review; if [ -f "$D/review-commit" ]; then c=$(cat "$D/review-commit"); else c=$(headsha "$1"); fi; 
    jq -nc --arg c "$c" --arg l "$(login)" --rawfile b "$bodyf" --arg t "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --argjson i "$(num)" \
      '{id: $i, user: {login: $l}, body: $b, state: "COMMENTED", submitted_at: $t, commit_id: $c}' >>"$D/pr/$1/reviews"; wrote; wtimeout pr-review ;;
  "pr merge")
    wfail pr-merge
    p="$D/pr/$1"; h=$(headsha "$1")
    [ "$sha" = "$h" ] || { echo "head moved" >&2; exit 1; }
    w=$(mktemp -d "${TMPDIR:-/tmp}/stub-merge.XXXXXX") || exit 1; [ -n "$w" ] && [ -d "$w" ] || exit 1
    git clone -q "$G" "$w/c"
    ( cd "$w/c" && git merge -q --squash "origin/$(cat "$p/head")" >/dev/null &&
      GIT_COMMITTER_NAME=GitHub GIT_COMMITTER_EMAIL=noreply@github.com git commit -q -m "${subject:-$(cat "$p/title") (#$1)}" ${text:+-m "$text"} &&
      git push -q origin HEAD:main )
    m=$(git --git-dir="$G" rev-parse refs/heads/main); rm -rf "${w:?}"
    echo "$h" >"$p/headsha"; echo MERGED >"$p/state"; echo "$m" >"$p/merge"
    cat "$D/main-run" 2>/dev/null >"$D/runs/$m" || echo "CI:completed:success" >"$D/runs/$m"
    wtimeout pr-merge ;;
  "api user") login ;;
  "api graphql")
    [ ! -e "$D/pr-commits-fail" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    n=$(printf '%s\n' "$gq" | sed -n 's/.*pullRequest(number: *\([0-9]*\)).*/\1/p'); case $gq in
      *"commits(last: 1)"*) tail -1 "$D/pr/$n/commits" 2>/dev/null || true ;;
      *"commits(first: 1)"*) head -1 "$D/pr/$n/commits" 2>/dev/null || true ;;
      *) echo "gh-stub: no stand-in for this query" >&2; exit 1 ;;
    esac ;;
  "api repos/"*/git/matching-refs/tags/*)
    [ ! -e "$D/tags-read-fails" ] || { cat "$D/tags-read-fails" >&2; [ -s "$D/tags-read-fails" ] || echo "gh: HTTP 502" >&2; exit 1; }
    git --git-dir="$G" for-each-ref --format='%(refname)' refs/tags/ ;;
  "api repos/"*/collaborators/*/permission) [ ! -e "$D/perm-fails" ] || { echo '{"message":"Bad Gateway","status":"502"}'; echo "gh: Bad Gateway (HTTP 502)" >&2; exit 1; }
    l=${cmd#*/collaborators/}; l=${l%/permission}; cat "$D/perm/$l" 2>/dev/null || echo read ;;
  "api repos/"*/commits/*/check-runs*) c=${cmd#*/commits/}; c=${c%%/*}
    [ ! -e "$D/check-runs-fail" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    { cat "$D/check-runs/$c" 2>/dev/null || echo '{"check_runs":[]}'; } | jq -r "$q" ;;
  "api repos/"*/rules/branches/*)
    [ ! -e "$D/rules-fails" ] || { cat "$D/rules-fails" >&2; [ -s "$D/rules-fails" ] || echo "gh: HTTP 502" >&2; exit 1; }
    { cat "$D/rules" 2>/dev/null || echo '[]'; } | { if [ "$pages" = all ]; then cat; else head -1; fi; } |
      while IFS= read -r page; do printf '%s\n' "$page" | jq -r "$q"; done ;;
  "api repos/"*/protection/required_status_checks)
    [ ! -e "$D/protection-fails" ] || { cat "$D/protection-fails" >&2; [ -s "$D/protection-fails" ] || echo "gh: HTTP 502" >&2; exit 1; }
    [ -e "$D/protection" ] || { echo '{"message":"Branch not protected","status":"404"}'; echo "gh: Branch not protected (HTTP 404)" >&2; exit 1; }
    jq -r "$q" "$D/protection" ;;
  "api repos/"*/actions/runs/*/jobs*) j=${cmd#*/actions/runs/}; j=${j%%/*}
    [ -f "$D/runjobs/$j" ] || { echo '{"message":"Not Found","status":"404"}'; echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
    jq -r "$q" "$D/runjobs/$j" ;;
  "api repos/"*/actions/jobs/*) j=${cmd##*/}
    [ -f "$D/jobs/$j" ] || { echo '{"message":"Not Found","status":"404"}'; echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
    jq -r "$q" "$D/jobs/$j" ;;
  "api repos/"*/vulnerability-alerts)
    st=$(cat "$D/alerts-status" 2>/dev/null || echo 204)
    case $st in
      204) [ -z "$inc" ] || printf 'HTTP/2.0 204 No Content\r\nX-Github-Api-Version-Selected: 2022-11-28\r\n\r\n' ;;
      offline) echo "error connecting to api.github.com" >&2; exit 1 ;;
      *) case $st in 404) txt="Not Found" ;; *) txt="Error" ;; esac
        [ -z "$inc" ] || printf 'HTTP/2.0 %s %s\r\nContent-Type: application/json\r\n\r\n' "$st" "$txt"
        jq -nc --arg m "$txt" --arg s "$st" '{message: $m, status: $s}'; echo "gh: $txt (HTTP $st)" >&2; exit 1 ;;
    esac ;;
  "api repos/"*/dependabot/alerts*)
    case $cmd in *[?\&]state=open*) ;; *) echo "gh-stub: the alerts are asked without state=open" >&2; exit 1 ;; esac
    if [ -e "$D/alerts-off" ]; then
      m=$(cat "$D/alerts-off"); m=${m:-Dependabot alerts are disabled for this repository.}
      jq -nc --arg m "$m" '{message: $m, status: "403"}'; echo "gh: $m (HTTP 403)" >&2; exit 1
    fi
    [ ! -e "$D/alerts-fails" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    { cat "$D/alerts" 2>/dev/null || echo '[]'; } | { if [ "$pages" = all ]; then cat; else head -1; fi; } |
      while IFS= read -r page; do printf '%s\n' "$page" | jq -r "$q"; done ;;
  "api repos/"*/git/trees/*) f=${cmd#*repos/}; f=$(printf '%s' "${f%%/git/trees/*}" | tr '[:upper:]' '[:lower:]')
    if [ -e "$D/trees-fail/$f" ]; then
      n=$(cat "$D/trees-fail/$f")
      case $n in '') echo "gh: HTTP 502" >&2; exit 1 ;; 0) ;; *) echo $((n - 1)) >"$D/trees-fail/$f"; echo "gh: unexpected EOF" >&2; exit 1 ;; esac
    fi
    [ ! -e "$D/trees-empty/$f" ] || { echo '{"message":"Git Repository is empty."}'; echo "gh: Git Repository is empty. (HTTP 409)" >&2; exit 1; }
    [ -f "$D/trees/$f" ] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
    jq -r "$q" "$D/trees/$f" ;;
  "api repos/"*/contents/*) f=${cmd#*repos/}; f="${f%%/contents/*}/${f#*/contents/}"
    [ "$(cat "$D/contents-fails" 2>/dev/null)" != "$f" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    if [ -d "$D/contents/$f" ]; then
      for e in "$D/contents/$f"/*; do
        [ -e "$e" ] || continue; ty="file"; [ ! -d "$e" ] || ty="dir"; jq -nc --arg n "${e##*/}" --arg t "$ty" '{name: $n, type: $t}'
      done | jq -sr "${q:-.}"
    elif [ ! -f "$D/contents/$f" ]; then echo "gh: HTTP 404" >&2; exit 1
    elif [ -n "$q" ]; then
      # gh decodes the whole answer as one JSON value before the filter runs.
      case $(jq -s length "$D/contents/$f" 2>/dev/null) in
        0) echo "unexpected end of JSON input" >&2; exit 1 ;;
        1|'') jq -r "$q" "$D/contents/$f" ;;
        *) echo "invalid character after top-level value" >&2; exit 1 ;;
      esac
    else cat "$D/contents/$f"; fi ;;
  "api repos/"*/pulls/*/files*) n=${cmd#*/pulls/}; n=${n%%/*}
    [ ! -e "$D/pr-files-fail" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    [ ! -e "$D/pr-files-fail-once" ] || { rm "${D:?}/pr-files-fail-once"; echo "gh: HTTP 502" >&2; exit 1; }
    h=$(headsha "$n")
    per=$(printf '%s\n' "$cmd" | sed -n 's/.*[?&]per_page=\([0-9]*\).*/\1/p'); per=${per:-30}; [ "$per" -le 100 ] || per=100
    git --git-dir="$G" diff --name-only "main...$h" | while IFS= read -r f; do
      if [ -e "$D/files-no-patch" ]; then jq -nc --arg f "$f" '{filename: $f}'
      else jq -nc --arg f "$f" --arg p "$(git --git-dir="$G" diff "main...$h" -- "$f" | sed -n '/^@@/,$p')" '{filename: $f, patch: $p}'; fi
    done >"$D/files-list"
    total=$(wc -l <"$D/files-list" | tr -d ' '); page=1
    while :; do
      if [ "$(cat "$D/files-page-fails" 2>/dev/null)" = "$page" ]; then echo '{"message":"Bad Gateway","status":"502"}'; echo "gh: Bad Gateway (HTTP 502)" >&2; exit 1; fi
      jq -rs --argjson from "$(((page - 1) * per))" --argjson to "$((page * per))" ".[\$from:\$to] | $q" "$D/files-list"
      [ "$pages" = all ] && [ $((page * per)) -lt "$total" ] || break
      page=$((page + 1))
    done ;;
  "api repos/"*/pulls/*/commits*) n=${cmd#*/pulls/}; n=${n%%/*}
    [ ! -e "$D/pr-commit-list-fails" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    h=$(headsha "$n")
    git --git-dir="$G" rev-list --reverse "main..$h" | while IFS= read -r c; do
      jq -nc --arg m "$(git --git-dir="$G" log -1 --format=%B "$c")" '{commit: {message: $m}}'
    done | jq -rs ". | $q" ;;
  "api repos/"*/pulls/*/reviews*) n=${cmd#*/pulls/}; n=${n%%/*}
    per=$(printf '%s\n' "$cmd" | sed -n 's/.*[?&]per_page=\([0-9]*\).*/\1/p'); per=${per:-30}; [ "$per" -le 100 ] || per=100
    [ "$(cat "$D/reviews-fail" 2>/dev/null)" != offline ] || { echo "error connecting to api.github.com" >&2; exit 1; }
    [ ! -e "$D/reviews-empty" ] || exit 0
    src="$D/pr/$n/reviews"; if stale; then sed '$d' "$src" >"$D/reviews-stale"; src="$D/reviews-stale"; fi
    total=$(wc -l <"$src" | tr -d ' '); page=1
    while :; do
      if [ "$(cat "$D/reviews-fail" 2>/dev/null)" = "$page" ]; then echo '{"message":"Bad Gateway","status":"502"}'; echo "gh: Bad Gateway (HTTP 502)" >&2; exit 1; fi
      jq -rs --argjson from "$(((page - 1) * per))" --argjson to "$((page * per))" ".[\$from:\$to] | $q" "$src"
      [ "$pages" = all ] && [ $((page * per)) -lt "$total" ] || break
      page=$((page + 1))
    done ;;
  "api repos/"*/pulls/[0-9]*)
    n=${cmd#*/pulls/}; case $n in *[!0-9]*) echo "gh-stub: no stand-in for: $cmd" >&2; exit 1 ;; esac
    [ ! -e "$D/pr-get-fails" ] || { echo '{"message":"Bad Gateway","status":"502"}'; echo "gh: Bad Gateway (HTTP 502)" >&2; exit 1; }
    [ ! -e "$D/pr-get-fails-once" ] || { rm "${D:?}/pr-get-fails-once"; echo '{"message":"Bad Gateway","status":"502"}'; echo "gh: Bad Gateway (HTTP 502)" >&2; exit 1; }
    c=$(cat "$D/changed-files" 2>/dev/null || git --git-dir="$G" diff --name-only "main...$(headsha "$n")" | wc -l | tr -d ' ')
    jq -nc --argjson c "$c" '{number: 0, changed_files: $c}' | jq -r "$q" ;;
  "api repos/$STUB_REPO") jq -nc --argjson a "$(cat "$D/admin" 2>/dev/null || echo false)" '{permissions: {admin: $a}}' | jq -r "$q" ;;
  "run list")
    if [ -n "$br" ] && [ -f "$D/tagruns/$br" ]; then
      left=$(cat "$D/tagruns-reads/$br" 2>/dev/null || echo 0)
      if [ "$left" -gt 0 ]; then echo $((left - 1)) >"$D/tagruns-reads/$br"
      elif [ -f "$D/tagruns-next/$br" ]; then
        mv "${D:?}/tagruns-next/$br" "${D:?}/tagruns/$br"
        if [ -d "$D/release-next/$br" ]; then rm -rf "${D:?}/release/$br"; mkdir -p "$D/release"; mv "${D:?}/release-next/$br" "${D:?}/release/$br"; fi
      fi
      jq -r "$q" "$D/tagruns/$br"
    elif [ -f "$D/runs/$commit" ]; then
      case $json in
        *workflowName*) jq -R 'split(":") | {workflowName: .[0], status: .[1], conclusion: (.[2] // "")}' "$D/runs/$commit" | jq -rs "$q" ;;
        *event*) awk -F: -v OFS=: '{ if (NF < 4) $4 = ""; if (NF < 5) $5 = "push"; print }' "$D/runs/$commit" ;;
        *) cat "$D/runs/$commit" ;;
      esac
    fi ;;
  "run rerun")
    [ ! -e "$D/rerun-fails" ] || { echo "gh: HTTP 403" >&2; exit 1; }
    k=$(( $(cat "$D/rerun-count/$1" 2>/dev/null || echo 0) + 1 )); mkdir -p "$D/rerun-count"; echo "$k" >"$D/rerun-count/$1"
    x="$D/rerun-next/$1/$k"
    [ -d "$x" ] || exit 0
    [ ! -f "$x/jobs" ] || cp "${x:?}/jobs" "${D:?}/runjobs/$1"
    if [ -f "$x/conclusion" ]; then
      for f in "$D"/tagruns/*; do [ -f "$f" ] || continue
        jq --argjson i "$1" --arg c "$(cat "$x/conclusion")" 'map(if .databaseId == $i then .status = "completed" | .conclusion = $c else . end)' "$f" >"$f.new" && mv "${f:?}.new" "${f:?}"
      done
    fi
    if [ -d "$x/release" ]; then mkdir -p "$D/release"; cp -R "${x:?}/release/." "${D:?}/release/"; fi
    if [ -d "$x/checks" ]; then cp -R "${x:?}/checks/." "${D:?}/checks/"; fi
    if [ -d "$x/job" ]; then mkdir -p "$D/jobs"; cp -R "${x:?}/job/." "${D:?}/jobs/"; fi ;;
  "release create")
    v=$1; shift
    wfail release-create
    git --git-dir="$G" rev-parse -q --verify "refs/tags/$v" >/dev/null || { echo "tag $v not found" >&2; exit 1; }
    if [ -e "$D/write-partial/release-create" ]; then
      rm "${D:?}/write-partial/release-create"; mkdir -p "$D/release/$v"; cp "$notes" "${D:?}/release/$v/notes"
      printf '%s\n' "$title" >"$D/release/$v/title"; echo true >"$D/release/$v/draft"; k=0
      for f in "$@"; do k=$((k + 1)); [ "$k" -lt $# ] || break; cp "$f" "${D:?}/release/$v/"; done
      echo "gh: upload timed out" >&2; exit 1
    fi
    mkdir -p "$D/release/$v"; cp "$notes" "${D:?}/release/$v/notes"; printf '%s\n' "$title" >"$D/release/$v/title"; echo "$pre" >"$D/release/$v/prerelease"
    seen "$v"; [ "$pre" = true ] || [ -e "$D/latest-keep" ] || echo "$v" >"$D/latest"
    for f in "$@"; do cp "$f" "${D:?}/release/$v/"; done; wrote; wtimeout release-create ;;
  "release view")
    if [ ! -d "$D/release/$1" ] && [ -d "$D/release-pending/$1" ]; then
      left=$(cat "$D/release-pending-reads" 2>/dev/null || echo 0)
      if [ "$left" -le 0 ]; then mv "${D:?}/release-pending/$1" "${D:?}/release/$1"; else echo $((left - 1)) >"$D/release-pending-reads"; fi
    fi
    if [ ! -d "$D/release/$1" ] || stale; then echo "release not found" >&2; exit 1; fi
    r="$D/release/$1"
    case $json in
      tagName) echo "$1" ;;
      body) cat "$r/notes" ;;
      *) a=; for f in "$r"/*; do case ${f##*/} in notes|title|draft|prerelease) ;; *) [ ! -e "$f" ] || a="$a${f##*/}
" ;; esac; done
        jq -n --arg n "$(cat "$r/title" 2>/dev/null || echo "$1")" --argjson d "$(cat "$r/draft" 2>/dev/null || echo false)" \
          --argjson p "$(cat "$r/prerelease" 2>/dev/null || echo false)" --rawfile b "$r/notes" --arg a "$a" \
          '{name: $n, isDraft: $d, isPrerelease: $p, body: $b, assets: ($a | split("\n") | map(select(length > 0) | {name: .}))}' | jq -r "$q" ;;
    esac ;;
  "release edit")
    wfail release-edit
    r="$D/release/$1"; [ -d "$r" ] || { echo "release not found" >&2; exit 1; }
    [ -z "$notes" ] || cp "$notes" "${r:?}/notes"; [ -z "$title" ] || printf '%s\n' "$title" >"$r/title"; [ -z "$rdraft" ] || echo "$rdraft" >"$r/draft"
    if [ "$rdraft" = false ]; then seen "$1"; fi
    if [ "$rdraft" = false ] && [ "$(cat "$r/prerelease" 2>/dev/null || echo false)" != true ] && [ ! -e "$D/latest-keep" ]; then echo "$1" >"$D/latest"; fi
    wtimeout release-edit ;;
  "release list")
    newlatest
    for d in "$D"/release/*; do [ -d "$d" ] || continue
      jq -nc --arg t "${d##*/}" --argjson d "$(cat "$d/draft" 2>/dev/null || echo false)" --argjson p "$(cat "$d/prerelease" 2>/dev/null || echo false)" \
        --arg l "$(cat "$D/latest" 2>/dev/null || true)" '{tagName: $t, isDraft: $d, isPrerelease: $p, isLatest: ($t == $l)}'
    done | jq -rs "$q" ;;
  *) echo "gh-stub: no stand-in for: $cmd" >&2; exit 1 ;;
esac
