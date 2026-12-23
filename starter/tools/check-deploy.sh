#!/bin/sh
# check-deploy.sh: the check a deploy workflow runs before it deploys a tag: it refuses a tag whose commit is older than
# the commit live now, so a deploy never goes backwards, unless the run is a rollback started by hand.
# Usage: sh check-deploy.sh <tag> <live commit | none> [--rollback]
#        sh check-deploy.sh <tag> --live-file <file> [--rollback]
#   Run it in a checkout that holds the tag and the history of both commits (GitHub Actions: actions/checkout with
#   fetch-depth: 0). <live commit> is the full sha your last deploy put live, "none" when nothing was deployed yet.
#   --live-file reads it from the first line of a file your deploy writes and serves; a file that is missing or empty is
#   refused, never taken for "none": a read that failed must not open the gate.
#   --rollback: this run puts an older release live on purpose. In GitHub Actions it counts only in a run started by hand
#   (GITHUB_EVENT_NAME workflow_dispatch); a run that a push or a tag started cannot roll back.
# It refuses a tag that names no commit here, a live commit that is not a full 40-character sha or not in the history
# here, and a tag whose commit is an ancestor of the live commit. It passes a newer commit, the commit live already (a
# deploy run again) and a commit on another line of history (with a note), and prints "DEPLOY OK <tag> <commit>: <why>".
# It stands alone (no lib.sh, no organization file), so a product copies it into its own repository: docs/adopt.md,
# "A deploy never goes backwards", shows the steps of a workflow.
# Needs: git. Exit: 0 the deploy may go on, 1 refused, 2 usage error.
set -eu
me=${0##*/}
die() { echo "$me: $*: no deploy" >&2; exit 1; }
usage() { echo "usage: sh check-deploy.sh <tag> <live commit | none> [--rollback], or sh check-deploy.sh <tag> --live-file <file> [--rollback]" >&2; exit 2; }
tag=; live=; file=; rollback=; next=
for a in "$@"; do
  if [ -n "$next" ]; then file=$a; next=; continue; fi
  case $a in --rollback) rollback=1 ;; --live-file) next=1 ;; -*) usage ;;
    *) if [ -z "$tag" ]; then tag=$a; elif [ -z "$live" ]; then live=$a; else usage; fi ;; esac
done
{ [ -z "$next" ] && [ -n "$tag" ]; } || usage
if [ -n "$file" ]; then
  [ -z "$live" ] || usage
  [ -s "$file" ] || die "the live file $file is missing or empty (write \"none\" in it only before the first deploy)"
  live=$(head -n 1 "$file" | tr -d ' \t\r')
fi
[ -n "$live" ] || usage
if [ -n "$rollback" ] && [ "${GITHUB_ACTIONS:-}" = true ] && [ "${GITHUB_EVENT_NAME:-}" != workflow_dispatch ]; then
  die "--rollback in a run started by ${GITHUB_EVENT_NAME:-an unknown event}: a rollback is started by hand (workflow_dispatch)"
fi
tc=$(git rev-parse -q --verify "refs/tags/$tag^{commit}" 2>/dev/null) || tc=
printf '%s' "$tc" | grep -qE '^[0-9a-f]{40}$' || die "the tag $tag names no commit here (fetch the tags and the history: fetch-depth 0)"
if [ "$live" = none ]; then echo "DEPLOY OK $tag $tc: nothing is live yet"; exit 0; fi
printf '%s' "$live" | grep -qE '^[0-9a-f]{40}$' || die "the live commit is not a full 40-character sha: $live"
git cat-file -e "$live^{commit}" 2>/dev/null || die "the live commit $live is not in the history here (fetch the whole history: fetch-depth 0)"
if [ "$tc" = "$live" ]; then echo "DEPLOY OK $tag $tc: the commit live already (a deploy run again)"; exit 0; fi
if git merge-base --is-ancestor "$tc" "$live"; then
  [ -n "$rollback" ] || die "the tag $tag ($tc) is older than the commit live now ($live): a deploy never goes backwards. To roll back, start the workflow by hand with rollback set"
  echo "DEPLOY OK $tag $tc: a rollback from $live"; exit 0
fi
if git merge-base --is-ancestor "$live" "$tc"; then echo "DEPLOY OK $tag $tc: newer than the live commit $live"; exit 0; fi
echo "DEPLOY OK $tag $tc: on another line of history than the live commit $live (neither holds the other)"
