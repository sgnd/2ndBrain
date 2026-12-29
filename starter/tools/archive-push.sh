#!/bin/sh
# archive-push.sh: keeps work that is not ready, or may not be public yet, on GitHub without putting it on a public
# repository. It never pushes a branch: only a ref under refs/archive/, and only to a private repository.
# Usage: sh archive-push.sh [<branch>] [--dry-run]   (run it inside the checkout; no branch: the current one)
# Where it goes, by the visibility of origin (repo_visibility in lib.sh: GitHub says, the organization file can only
# make it stricter, an unreadable one counts as public):
#   - origin public: to the repository archive.repo of the organization file, as refs/archive/<owner>-<repo>/<branch>.
#     archive.repo must be private, as GitHub says it; anything else (public, internal, unreadable) is refused.
#   - origin private or internal: to origin itself, as refs/archive/<date>/<branch> (KIT_DATE or today).
# The address of archive.repo is origin's address with the owner/name swapped, so it goes over the same transport.
# The refspec is built here, "<sha>:<ref>", from the commit of the branch, and is never typed by hand. After the
# push it reads the ref back (git ls-remote) and fails loudly when it does not hold that commit. It never force
# pushes: a ref that holds another line of work is refused by GitHub, and the tool says so.
# Exit: 0 pushed and read back, 1 refused or failed, 2 usage error.
set -eu
. "$(dirname "$0")/lib.sh"
usage='usage: sh archive-push.sh [<branch>] [--dry-run]'
b=
for a in "$@"; do
  case $a in --dry-run) dry=1 ;; -*) echo "$usage" >&2; exit 2 ;; *) [ -z "$b" ] || { echo "$usage" >&2; exit 2; }; b=$a ;; esac
done
git_here rev-parse --show-toplevel >/dev/null 2>&1 || die "not inside a git checkout"
if [ -z "$b" ]; then
  b=$(git rev-parse --abbrev-ref HEAD)
  [ "$b" != HEAD ] || die "no branch is checked out: name the branch"
fi
git check-ref-format --branch "$b" >/dev/null 2>&1 || die "not a branch name: $b"
sha=$(git rev-parse -q --verify "refs/heads/${b}^{commit}") || die "no local branch $b"
o=$(git remote get-url origin 2>/dev/null) || die "no origin remote here"
w=$(remote_where "$o")
case $w in github\ *) R=${w#github } ;; *) die "origin is no GitHub repository that can be resolved ($w): archive-push.sh works only with GitHub" ;; esac
vis=$(repo_visibility "$R")
case $vis in
  private|internal)
    dest=$o; ref="refs/archive/$(today)/${b}"; where="$R (private)" ;;
  *)
    A=$(org archive.repo)
    printf '%s\n' "$A" | grep -qxE '[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+' || die "archive.repo is \"$A\": write owner/name"
    av=$(repo_visibility "$A")
    [ "$av" = private ] || die "the archive repository $A is $av, not private: nothing pushed"
    dest=$(printf '%s\n' "$o" | sed -E "s#\\.git\$##; s#(github\\.com[:/]).*#\\1${A}.git#")
    ref="refs/archive/${R%%/*}-${R#*/}/${b}"; where="$A (private), for $R (public)" ;;
esac
case $ref in refs/archive/*) ;; *) die "the target $ref is not under refs/archive/: nothing pushed" ;; esac
spec="${sha}:${ref}"
if [ "$dry" = 1 ]; then echo "dry-run: would push $spec to $where"; exit 0; fi
push_marked "$sha" "$ref" -q "$dest" "$spec" || die "the push of $b to $ref in $where failed: see the lines above (a ref that holds other work is never forced)"
got=$(git ls-remote "$dest" "$ref" | awk -v r="$ref" '$2 == r { print $1 }') || got=
[ "$got" = "$sha" ] || die "PUSH NOT CONFIRMED: $ref in $where holds \"${got:-nothing}\", not $sha. The work is not archived: check the remote and push again"
say "archived $b ($sha) as $ref in $where"
