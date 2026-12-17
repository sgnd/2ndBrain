#!/bin/sh
# gh-stub.sh: a small stand-in for gh, used by the kit's tests through KIT_GH. It understands only the calls the
# kit tools make. It keeps its state in files under STUB_DIR and works on the bare repository STUB_BARE as
# GitHub would: a squash merge makes a real commit on main and pushes it.
# Test knobs (files in STUB_DIR): visibility (PUBLIC or PRIVATE), checks/<sha> (lines "SUCCESS test"),
# main-run (the run a merge commit gets, default "CI:completed:success"), review-commit (the commit a posted
# review is recorded on, to test a review that landed on another head), repo-view-fails (any file: `repo view`
# exits 1), squash merges take --subject and --body (an empty body is no second paragraph), perm/<login> (that login's permission on the repository, default read), login (who the stub is logged in as, default maintainer), release-create-fails (any file),
# pr/<n>/created (the creation time `pr list --state open` prints, default: when the stub made the pull request),
# pr/<n>/commits (one commit date per line, oldest first: the `api graphql` query `commits(last: 1)` prints the last one,
# `commits(first: 1)` the first), `--limit` caps the open pull request list as gh does, open-pr-list-fails and
# pr-commits-fail and tags-read-fails (any file: that read exits 1 and prints the file's text, or `gh: HTTP 502` when it is empty; the tags of `api repos/<owner>/<repo>/git/matching-refs/tags/<prefix>` are those of the bare repository), contents/<owner>/<repo>/<path> (the file `api repos/<owner>/<repo>/contents/<path>` returns, none: exit 1).
set -eu
D=${STUB_DIR:?}; G=${STUB_BARE:?}
mkdir -p "$D/pr" "$D/issue" "$D/release" "$D/runs" "$D/checks"
printf '%s\n' "$*" >>"$D/calls"
cmd="$1 $2"; shift 2
limit=; R=; q=; text=; json=; title=; subject=; bodyf=; head=; base=main; state=; sha=; commit=; gq=; draft=false; notes=; pos=
while [ $# -gt 0 ]; do
  case $1 in
    -R) R=$2; shift 2 ;;
    --json) json=$2; shift 2 ;;
    -q) q=$2; shift 2 ;;
    --limit) limit=$2; shift 2 ;;
    --branch) shift 2 ;;
    -f) case $2 in query=*) gq=${2#query=} ;; esac; shift 2 ;;
    -t|--title) title=$2; shift 2 ;;
    -F|--body-file) bodyf=$2; shift 2 ;;
    -b|-c) text=$2; shift 2 ;;
    --subject) subject=$2; shift 2 ;;
    --body) text=$2; shift 2 ;;
    -H|--head) head=$2; shift 2 ;;
    -B) base=$2; shift 2 ;;
    --state) state=$2; shift 2 ;;
    --match-head-commit) sha=$2; shift 2 ;;
    --commit) commit=$2; shift 2 ;;
    --notes-file) notes=$2; shift 2 ;;
    -d) draft=true; shift ;;
    --comment|--squash|--verify-tag) shift ;;
    *) pos="$pos $1"; shift ;;
  esac
done
# shellcheck disable=SC2086  # positional words on purpose
set -- $pos
num() { n=$(cat "$D/next" 2>/dev/null || echo 1); echo $((n + 1)) >"$D/next"; echo "$n"; }
login() { cat "$D/login" 2>/dev/null || echo maintainer; }
headsha() { if [ -f "$D/pr/$1/headsha" ]; then cat "$D/pr/$1/headsha"; else git --git-dir="$G" rev-parse "refs/heads/$(cat "$D/pr/$1/head")"; fi; }
case $cmd in
  "repo view")
    [ ! -e "$D/repo-view-fails" ] || { echo "gh: HTTP 401" >&2; exit 1; }
    case $json in visibility) cat "$D/visibility" 2>/dev/null || echo PUBLIC ;; defaultBranchRef) echo main ;; nameWithOwner) echo "$STUB_REPO" ;; esac ;;
  "issue create")
    n=$(num); mkdir -p "$D/issue/$n"; echo OPEN >"$D/issue/$n/state"; printf '%s\n' "$title" >"$D/issue/$n/title"
    echo "https://github.com/$R/issues/$n" ;;
  "issue view") cat "$D/issue/$1/state" ;;
  "issue close") echo CLOSED >"$D/issue/$1/state" ;;
  "issue list")
    for d in "$D"/issue/*; do [ -d "$d" ] || continue; printf '%s\t%s\t%s\n' "${d##*/}" "$(cat "$d/state")" "$(cat "$d/title")"; done ;;
  "pr create")
    n=$(num); p="$D/pr/$n"; mkdir -p "$p"
    echo "$head" >"$p/head"; echo "$base" >"$p/base"; printf '%s\n' "$title" >"$p/title"; cp "$bodyf" "${p:?}/body"
    echo "$draft" >"$p/draft"; echo OPEN >"$p/state"; : >"$p/reviews"; login >"$p/author"; date -u +%Y-%m-%dT%H:%M:%SZ >"$p/created"
    echo "https://github.com/$R/pull/$n" ;;
  "pr list")
    [ "$state $head" != "open " ] || [ ! -e "$D/open-pr-list-fails" ] || { echo "gh: HTTP 502" >&2; exit 1; }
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
      if [ "$state" = merged ] && [ "$(cat "$d/state")" = MERGED ]; then printf '%s\t%s\n' "$n" "$(tr -d '\r' <"$d/body" | tr '\t' ' ' | tr '\n' '\037')"; fi
    done ;;
  "pr view")
    p="$D/pr/$1"; h=$(headsha "$1" 2>/dev/null || true)
    case $json in
      headRefOid) echo "$h" ;; baseRefName) cat "$p/base" ;; isDraft) cat "$p/draft" ;; state) cat "$p/state" ;;
      mergeCommit) cat "$p/merge" ;; title) cat "$p/title" ;; body) cat "$p/body" ;; url) echo "https://github.com/$R/pull/$1" ;;
      additions) git --git-dir="$G" diff --numstat "main...$h" | awk '{ s += $1 } END { print s + 0 }' ;;
      deletions) git --git-dir="$G" diff --numstat "main...$h" | awk '{ s += $2 } END { print s + 0 }' ;;
      author) cat "$p/author" ;; comments) cat "$p/comments" 2>/dev/null || true ;;
      files) git --git-dir="$G" diff --name-only "main...$h" ;;
    esac ;;
  "pr comment") printf '%s\t%s\n' "$(login)" "$text" >>"$D/pr/$1/comments" ;;
  "pr ready") echo false >"$D/pr/$1/draft" ;;
  "pr checks") cat "$D/checks/$(headsha "$1")" 2>/dev/null || true ;;
  "pr review") if [ -f "$D/review-commit" ]; then c=$(cat "$D/review-commit"); else c=$(headsha "$1"); fi; printf '%s %s\n' "$c" "$(login)" >>"$D/pr/$1/reviews" ;;
  "pr merge")
    p="$D/pr/$1"; h=$(headsha "$1")
    [ "$sha" = "$h" ] || { echo "head moved" >&2; exit 1; }
    w=$(mktemp -d "${TMPDIR:-/tmp}/stub-merge.XXXXXX") || exit 1; [ -n "$w" ] && [ -d "$w" ] || exit 1
    git clone -q "$G" "$w/c"
    ( cd "$w/c" && git merge -q --squash "origin/$(cat "$p/head")" >/dev/null &&
      GIT_COMMITTER_NAME=GitHub GIT_COMMITTER_EMAIL=noreply@github.com git commit -q -m "${subject:-$(cat "$p/title") (#$1)}" ${text:+-m "$text"} &&
      git push -q origin HEAD:main )
    m=$(git --git-dir="$G" rev-parse refs/heads/main); rm -rf "${w:?}"
    echo "$h" >"$p/headsha"; echo MERGED >"$p/state"; echo "$m" >"$p/merge"
    cat "$D/main-run" 2>/dev/null >"$D/runs/$m" || echo "CI:completed:success" >"$D/runs/$m" ;;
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
  "api repos/"*/collaborators/*/permission) l=${cmd#*/collaborators/}; l=${l%/permission}; cat "$D/perm/$l" 2>/dev/null || echo read ;;
  "api repos/"*/contents/*) f=${cmd#*repos/}; cat "$D/contents/${f%%/contents/*}/${f#*/contents/}" 2>/dev/null || { echo "gh: HTTP 404" >&2; exit 1; } ;;
  "api repos/"*) n=$(printf '%s\n' "$cmd" | sed -n 's#.*/pulls/\([0-9]*\)/reviews#\1#p')
    case $q in *user.login*) cat "$D/pr/$n/reviews" ;; *) awk '{ print $1 }' "$D/pr/$n/reviews" ;; esac ;;
  "run list") cat "$D/runs/$commit" 2>/dev/null || true ;;
  "release create")
    v=$1; shift
    [ ! -e "$D/release-create-fails" ] || { echo "gh: HTTP 502" >&2; exit 1; }
    git --git-dir="$G" rev-parse -q --verify "refs/tags/$v" >/dev/null || { echo "tag $v not found" >&2; exit 1; }
    mkdir -p "$D/release/$v"; cp "$notes" "${D:?}/release/$v/notes"
    for f in "$@"; do cp "$f" "${D:?}/release/$v/"; done ;;
  "release view")
    [ -d "$D/release/$1" ] || exit 1
    case $json in tagName) echo "$1" ;; body) cat "$D/release/$1/notes" ;; esac ;;
  "release list") for d in "$D"/release/*; do [ -d "$d" ] && echo "${d##*/}"; done; true ;;
  *) echo "gh-stub: no stand-in for: $cmd" >&2; exit 1 ;;
esac
