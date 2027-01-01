#!/bin/sh
# release.sh: tags the default branch and has its release entry written, then marks the released rows.
# Usage: sh release.sh <version> <notes file> [<asset file> ...] [--dry-run] [--without-check "<name>=<reason>"]...
#          [--without-alerts "<reason>"] [--without-gate "<reason>"] [--known-alert "<number>=<row>"]...
#        sh release.sh <version> [<notes file>] --finish   (the tag is on origin: reads its release back and marks the rows;
#        with release_entry workflow and a notes file it also publishes a draft the workflow left, as the first run does)
#   The version is vX.Y.Z for a release, or vX.Y.Z-rc.N or vX.Y.Z-beta.N for a prerelease (see "Prereleases" below).
#   Run it in a checkout of the repository; it refuses when origin is another GitHub repository than the product's.
# It refuses:
#   - a version that is not vX.Y.Z (or a prerelease, below), that exists already, or that is not above the newest vX.Y.Z
#     tag;
#     a major version (v1.0.0 and up, or a new major) unless KIT_MAJOR_YES names that version
#     (KIT_MAJOR_YES=v2.0.0), the person's yes for this version only;
#   - notes that are empty or have no line starting "Rollback:" (how to undo this release). Notes that are a
#     CHANGELOG.md (in any letter case) are the part of this version: from its heading ("## v1.2.0", "## [1.2.0] - <date>",
#     "### 1.2.0") to the next heading of that level or a higher one; that part needs the line, and it is what is written;
#   - in a public repository, notes that fail the checks of public text (public_text_check in lib.sh: private text, and
#     with products.<name>.public_ids = no a row ID; not the neutral words, since notes say a security fix shipped);
#   - a commit to tag that is not the right one. It is the head of origin/<default branch> after a fetch, and it must be
#     a full 40-character sha, be the head of <default branch> on origin right now (git ls-remote: a fetch that did not
#     update origin/<default branch> leaves an older one), and no vX.Y.Z tag on origin may hold it already, whatever its
#     version (no tag goes backwards);
#   - a tag of that name in this checkout that origin does not have (a tag made by hand): look at it and delete it first;
#   - a head of origin/<default branch> whose CI runs are not all finished and green (a green pull request run
#     is not enough). A scheduled run and one started by hand (workflow_dispatch) on that commit are said with their
#     event and left out, so they neither hold nor pass the tag; a run of every other event (push, workflow_run, ...)
#     counts.
#     --without-check "<name>=<reason>" (more than once allowed) passes a job of a finished run that is
#     not required and never got a runner, with the rules of land.sh (without_job in lib.sh): no runner, no step, and
#     queued, cancelled or failed with no runner and no step. Refused: a required check; a name that is no job of CI on
#     the head (a typo; the refusal lists the jobs); a job that passed there; a job that got a runner or ran a step (also
#     one cancelled after that); every other job that is not green; a run that is not green with no job of it named (a
#     run that failed at start-up lists no job); in a public repository, a reason that holds private text. With
#     release_entry workflow a name that is no job on the head, or a job that passed there, is said and kept for the
#     runs of the tag (below), which exist only after the push; the tool says then that a job the release job needs
#     must not be named (it would leave no draft), as it cannot know which jobs those are before the push. Each check
#     passed without is said, the RELEASED line names it, and the notes written get a line 'Not run: "<name>"
#     (<reason>)' right before their Rollback line (notes_not_run; the notes file you gave is not changed).
#   - with products.<name>.require_walk yes (the default), a head of origin/<default branch> that is no squash merge of
#     a pull request, that holds other changes than the head of that pull request (its tree differs: main moved before
#     the merge), or whose pull request has no ready review with a line "Walk: <...> on <its head sha>" (the walk of
#     every real user flow and the edge-case list), by you or a login with write access. The refusal says why a ready
#     review's walk does not count (walk_reason in lib.sh), and each of these refusals the way out: a release is one
#     pull request, so the last of several is rebased onto the others and walked again on its new head.
#   - with products.<name>.soak_days, soak_kinds and soak_evidence set, a soak evidence log (a Markdown table: date,
#     kind, commit, run, verdict) that does not hold, for every kind, rows with verdict pass on the commit to tag on
#     soak_days distinct dates of the window that ends today; the refusal names each kind that is short, with its count
#     and dates (soak_gate; docs/adopt.md, "A soak before a tag"). One or two of the keys alone stop the tool.
#   - with products.<name>.kind_evidence set, an evidence file (a Markdown table: kind, commit, evidence, exception)
#     that does not name each test kind 1 to 8, and 9 with products.<name>.kind9 yes, on the full commit to tag with an
#     http(s) address, run id of digits or file that exists, or an allowed exception (products.<name>.part narrows
#     "not needed for this part"); the refusal names each kind that failed and why
#     (kind_gate; docs/adopt.md, "Test kinds before a tag"). Not set: one line says the kind gate is off.
#   - an open Dependabot alert of the repository (alerts_read in lib.sh: first gh api repos/<repo>/vulnerability-alerts,
#     204 on and 404 off, as an empty list is no proof they are on; then repos/<repo>/dependabot/alerts?state=open, every
#     page) of severity critical or high in a package that ships (every dependency scope but development: runtime, none,
#     an empty or a new one), or of a severity other than low, medium, high and critical. The refusal lists each with its package, severity, manifest and age in days. Such an alert in a development
#     package (scope development) is said. Every other open alert, whatever its severity and scope, stops the tag unless it
#     is named with the row that holds it: --known-alert "<number>=<row>", once for each (known_alerts); the report then
#     has a line with the numbers, and the rows only for a private repository. --finish takes the names for that line. Alerts that GitHub
#     says are switched off (HTTP 403, "Dependabot alerts are disabled for this repository") hold nothing: the notes and
#     the RELEASED line say '"Dependabot alerts" (switched off for this repository)'. After any other answer (a 404,
#     which a login without the right to read them gets too, or a failed read) the alerts are unknown, never none, and stop the tag, unless
#     --without-alerts "<reason>" is given: then the notes written get the reason in their Not run line, as
#     '"Dependabot alerts" (<reason>)', and the RELEASED line names it. --without-alerts when the alerts could be read is
#     refused (the check ran: leave it out). With release_entry workflow --finish takes it too, for the Not run line of a
#     draft it publishes; it reads no alerts. In a public repository a reason that holds private text is refused.
#   - a commit whose own pre-tag check fails: scripts/pre-tag-check.sh, when the commit has it, runs as
#     "sh scripts/pre-tag-check.sh <version>" in a checkout of that commit, also with --dry-run, and its output is said.
#     No such file: one line says so, and the tool goes on.
#   - with products.<name>.release_steps, notes that lack a line "<step>: <result>" for a step done by hand (steps_gate).
#   - with products.<name>.release_workflows, a workflow of that list with no completed, successful run on the commit to
#     tag (workflows_gate); the refusal names it. --without-gate (below) passes it too.
#   - with products.<name>.release_gate, a repository whose own gate command exits other than 0 (own_gate; it runs in the
#     top folder of this checkout, which must be at the commit to tag, also with --dry-run). --without-gate "<reason>"
#     tags all the same: the notes written get '"release gate" (<reason>)' in their Not run line and the RELEASED line
#     names it; when nothing failed it is said and left out. The --finish commands the tool prints carry it.
# It warns, and goes on, when an install script names the new version already (pin_warn).
# Right before the push the new tag is read back: when it does not name that commit it is deleted and nothing is pushed.
# Who writes the release entry: products.<name>.release_entry, tool (the default) or workflow.
#   tool: release.sh writes it, titled with the tag alone. With assets, it writes checksums.txt (SHA-256) and attaches it
#     with them. Then it reads it back published (no draft), titled with the tag, with every named file and checksums.txt:
#     a create that stopped half way (a draft, a missing file) is not made again; the tool stops with the commands that
#     finish it. The assets are the files you name, from your disk: nothing ties them to the tagged commit, so build
#     them from that commit first.
#   workflow: the repository's own release workflow writes it when the tag arrives (it signs, attests and attaches the
#     assets), so release.sh names no asset files and never creates a release. After the push it first waits until every
#     workflow run of the tag (gh run list --branch <tag>: every workflow the tag started, not only the release workflow)
#     has completed, and only then looks at the release: a workflow may upload a draft, check it against its build and
#     publish it itself, and a draft is not touched while that runs. The runs are read again right before a draft is
#     published, so a run GitHub lists late is waited for too. A run that did not end green (success, skipped or
#     neutral) stops the tool with its link while the release is a draft or not there; that release is left as it is.
#     A job of such a run that never got a runner passes when named with --without-check "<job>=<reason>", with the
#     rules of land.sh (without_job in lib.sh); --finish takes it too, reads CI on the tagged commit for it the way the
#     first run reads the head, and a draft published with your notes gets its 'Not run:' line, for a check of the head
#     and of a run of the tag alike. A name that is no job of a run of the tag, nor of CI on the head, is a typo or a job
#     that never came: the RELEASED line names it ('named, never seen: "<name>"'). A run that passes only so, while
#     jobs of it were skipped, and no release while every run of the tag has ended: a named job may be one the release
#     needs, so no draft comes. The runs are read again on each read of the release (a run or a draft GitHub lists
#     late may still come); when that holds on 10 reads in a row, or still at the end of the wait, the tool stops
#     (exit 1) with the run, its skipped jobs and the commands to run it again and to finish.
#     Runs again: a run whose jobs that are not green were all cancelled on the tagged commit with no runner and no step,
#     whatever the run's own conclusion (GitHub can end such a run failure; no_runner_run reads the jobs only)
#     (without_job; a hosted runner that is scarce never came, so the jobs that need it were skipped and no draft was
#     made) is run again while the release is a draft or not there: gh run rerun <run> -R <repo> --failed, said with its
#     count, at most --reruns <n> times in all (default 6; 0: never), the runs read again --rerun-wait <seconds> later
#     (default 600; that wait is no read of KIT_TRIES). Both numbers are said when the wait starts. A job that failed, or
#     that got a runner or ran a step before it was cancelled, is not run again: the tool stops as below. Such a run
#     stops it too once the reruns are used up, and the stop says how many there were; so does a rerun GitHub refuses.
#     A run cancelled while its jobs waited for a runner for another reason looks the same in GitHub's job data, and is
#     run again too: one you cancel yourself, or one a concurrency group cancelled when a newer run joined it (a group
#     shared across refs). Stop release.sh first, or give --reruns 0. A run that passes with --without-check is not run
#     again. When the release is published already, a run that did not end green does not stop the tool and is not run
#     again: it is said, the release is read back, and the RELEASED line names the run. Then the release is read: one
#     the workflow published is read back. A draft the workflow left with the assets, when a notes file was given:
#     release.sh reads the asset list (and names a checksum file when there is one), writes the notes and the title (the
#     tag) into the draft and publishes it; without notes it waits for someone to publish it. Then it checks that the
#     release is published, that its title is the tag, that it has assets and that its notes hold a line "Rollback:".
#     A release the workflow published with notes that lack that line gets the notes file put on (gh release edit
#     --notes-file), read back, and one line says so; without a notes file the stop names the --finish command that
#     does. The notes file is the one source of the notes: a workflow should leave a draft and write no notes itself.
#     The waits for the run and the release share one limit: KIT_TRIES reads, KIT_WAIT seconds apart (default 120 and
#     30). A run still going, no run, or no release in time: it says "tag pushed, release not published yet" with the
#     command to finish later (--finish), and exits 3. --finish waits for the run the same way. Every --finish command
#     the tool prints after the push carries each --without-check given (and --reruns and --rerun-wait when given),
#     quoted for the shell. Once the tag is pushed, every stop ends with what origin shows of the tag.
# Prereleases: vX.Y.Z-rc.N and vX.Y.Z-beta.N (N with no leading zero) go through every check of a release (CI on the
# head, the walk, the commit checks, the privacy gate on the notes, KIT_MAJOR_YES for a new major). The version must be above every tag of the same
# X.Y.Z (rc.2 after rc.1, beta before rc) and below vX.Y.Z itself: vX.Y.Z must not be tagged yet, nor a vX.Y.Z tag above
# it. A prerelease may not tag a commit that any tag holds already; a release may tag the commit of its prereleases.
# With tool the release is created as a prerelease; with workflow a draft is published only when the workflow marked it
# prerelease. Either way it is read back marked prerelease and not Latest, and a release is read back not marked
# prerelease; when no published release (no prerelease) is above it, it is Latest, and when one is, it is not: install
# scripts download the Latest release. A higher tag whose release is not out yet does not count. Either fault stops the tool with the command that marks the right release Latest. A
# prerelease marks no row: the rows wait for the release.
# --finish reads back a release written later (by the workflow, or by hand after a failed write): published, titled with
# the tag, a line "Rollback:" in its notes, and with workflow its assets; then it marks the rows.
# After the push, and as the last line of every run that pushed or finished, the tool says what origin shows, read back:
# "tag <v> exists on origin at <commit>" or "tag <v> was NOT created on origin". What the push itself prints ("remote:
# ..." lines of a ruleset) is not what decides.
# Writes (the tag push, the release entry) that fail are read back first: one that took place after all is not made
# again; otherwise it is made again, three times in all (write_sure in lib.sh), and then the tool says how to finish by
# hand (a tag without an entry is also what sync-check.sh reports as tag-without-release).
# Then each done row that is not marked released yet and names pull requests of this repository (the address is compared
# with its owner and repository, in any letter case: a shared list holds rows of other repositories) is marked "Released"
# with the first vX.Y.Z tag that holds the squash merges of all of them: this tag, or an earlier one for work that shipped
# before and was never marked. A row whose pull request is not in the tagged commit stays as it is. Each row is marked
# once, and a second run changes nothing.
# With products.<name>.site set, the line before RELEASED reminds of the site, which has to offer the new version; not for
# a prerelease.
# The release entry is read back up to three times, KIT_READ_WAIT seconds apart (read_again in lib.sh).
# Needs: git, gh, sha256sum or shasum. Exit: 0 released, 1 refused or failed, 2 usage error, 3 tag pushed, the release
# not published yet.
set -eu
. "$(dirname "$0")/lib.sh"
usage='usage: sh release.sh <vX.Y.Z[-rc.N|-beta.N]> <notes file> [<asset> ...] [--dry-run] [--without-check "<name>=<reason>"]... [--without-alerts "<reason>"] [--without-gate "<reason>"] [--known-alert "<number>=<row>"]... [--reruns <n>] [--rerun-wait <seconds>], or sh release.sh <vX.Y.Z[-rc.N|-beta.N]> [<notes file>] --finish [--without-check "<name>=<reason>"]... [--without-alerts "<reason>"] [--without-gate "<reason>"] [--known-alert "<number>=<row>"]... [--reruns <n>] [--rerun-wait <seconds>] (--reruns, --rerun-wait, and --without-check and --without-alerts with --finish: release_entry workflow)'
v=; notes=; assets=; finish=; next=; kit_stop="No tag"; wol=; twol=; rnote=; unseen=; reruns=6; rerun_wait=600; rset=; _rr=0; walerts=; wgate=; wgused=; known=; kreport=
# nott, nottl: how a stop of head_ci ends; wsk: the runs of the tag that passed only with --without-check while jobs of
# them were skipped (run_passes).
nott="No tag"; nottl="no tag"; wsk=
for a in "$@"; do
  case $next in
    without) next=; without_add "$a" || { echo "$usage" >&2; exit 2; }; continue ;;
    walerts|wgate)
      # One reason, said once, on one line: it goes into the notes.
      case $a in ''|*"$tab"*|*"
"*) echo "$usage" >&2; exit 2 ;; esac
      if [ "$next" = wgate ]; then [ -z "$wgate" ] || { echo "$usage" >&2; exit 2; }; wgate=$a; next=; continue; fi
      [ -z "$walerts" ] || { echo "$usage" >&2; exit 2; }
      walerts=$a; next=; continue ;;
    known) next=
      printf '%s' "$a" | grep -qxE '[1-9][0-9]*=[A-Za-z][A-Za-z0-9-]*' || { echo "$usage" >&2; exit 2; }
      known="$known$a
"; continue ;;
    reruns) next=; reruns=$a; continue ;;
    rwait) next=; rerun_wait=$a; continue ;;
  esac
  case $a in --dry-run) dry=1 ;; --finish) finish=1 ;; --without-check) next=without ;; --without-alerts) next=walerts ;; --without-gate) next=wgate ;;
    --known-alert) next=known ;;
    --reruns) next=reruns; rset=1 ;; --rerun-wait) next=rwait; rset=1 ;; -*) echo "$usage" >&2; exit 2 ;;
    *) if [ -z "$v" ]; then v=$a; elif [ -z "$notes" ]; then notes=$a; else assets="$assets $a"; fi ;; esac
done
[ -z "$next" ] || { echo "$usage" >&2; exit 2; }
whole "--reruns is a whole number from 0 to 99" "$reruns" '^(0|[1-9][0-9]?)$'
whole "--rerun-wait is a whole number of seconds from 0 to 99999" "$rerun_wait" '^(0|[1-9][0-9]{0,4})$'
if [ -n "$finish" ]; then { [ -n "$v" ] && [ -z "$assets" ] && [ "$dry" = 0 ]; } || { echo "$usage" >&2; exit 2; }
else [ -n "$notes" ] || { echo "$usage" >&2; exit 2; }; fi
printf '%s' "$v" | grep -qE '^v[0-9]+\.[0-9]+\.[0-9]+(-(rc|beta)\.(0|[1-9][0-9]*))?$' || die "the version is vX.Y.Z, or vX.Y.Z-rc.N or vX.Y.Z-beta.N for a prerelease, not $v"
# pre: set for a prerelease; vbase: the release it leads to (vX.Y.Z).
vbase=${v%%-*}; pre=; [ "$vbase" = "$v" ] || pre=1
mode=$(pkey release_entry tool)
case $mode in tool|workflow) ;; *) die "products.$(product).release_entry is tool or workflow, not $mode" ;; esac
# --finish publishes nothing of its own with release_entry tool, so a --without-check, --without-alerts or --without-gate
# there would do nothing.
[ -z "$finish" ] || [ -z "$wo$walerts$wgate" ] || [ "$mode" = workflow ] || { echo "$usage" >&2; exit 2; }
# Only a workflow has runs of the tag to run again.
[ -z "$rset" ] || [ "$mode" = workflow ] || { echo "$usage" >&2; exit 2; }
T=$(mktemp -d "${TMPDIR:-/tmp}/kit-release.XXXXXX"); trap 'rm -rf "$T"' EXIT; trap 'exit 130' INT TERM
nf=$T/notes; shown=$notes
if [ -n "$notes" ]; then
  [ -s "$notes" ] || die "the notes file $notes is empty"
  case $(basename "$notes" | tr '[:upper:]' '[:lower:]') in
    changelog.md)
      awk -v ver="${v#v}" 'function level(s) { match(s, /^#+/); return RLENGTH }
        on && /^#+[ \t]/ && level($0) <= l { exit }
        on { print; next }
        /^#+[ \t]/ { h = tolower($0); sub(/^#+[ \t]+/, "", h); sub(/^\[/, "", h); sub(/^version[ \t]+/, "", h); sub(/^v/, "", h)
          c = substr(h, length(ver) + 1, 1); if (index(h, ver) == 1 && (c == "" || c == "]" || c == " " || c == "\t")) { on = 1; l = level($0) } }
        END { exit !on }' "$notes" >"$nf" || die "$notes has no heading for $v: the notes of a changelog are the part of that version"
      [ -n "$(tr -d ' \t\n' <"$nf")" ] || die "the part of $v in $notes is empty"
      shown="<the part of $v in $notes>" ;;
    *) cp "$notes" "$nf" ;;
  esac
  grep -qE '^Rollback: *[^ ]' "$nf" || die "the notes have no line 'Rollback: <how to undo this release>'"
fi
R=$(repo); b=$(branch)
need_origin
vis=$(visibility)
[ -z "$notes" ] || public_text_check "" "" "$nf" "the notes" --no-neutral
# The reasons of --without-check, --without-alerts and --without-gate go into the notes (notes_not_run): the same gate.
if [ -n "$wo$walerts$wgate" ] && [ "$vis" = public ]; then printf '%s%s\n%s\n' "$wo" "$walerts" "$wgate" >"$T/without"; private_check "$T/without"; fi
git fetch -q --tags origin
# alltags: the release and prerelease tags on origin; tags: the release tags (vX.Y.Z), oldest version first.
origin_tags() { git ls-remote --tags origin | sed -nE 's#.*refs/tags/(v[0-9]+\.[0-9]+\.[0-9]+(-(rc|beta)\.[0-9]+)?)$#\1#p'; }
alltags=$(origin_tags)
tags=$(printf '%s\n' "$alltags" | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -t. -k1.2,1n -k2,2n -k3,3n || true)

# vsort: the versions on standard input (vX.Y.Z, vX.Y.Z-beta.N, vX.Y.Z-rc.N), oldest first: beta before rc, rc before
# the release.
vsort() {
  awk '{ s = $0; sub(/^v/, "", s); split(s, a, /[.-]/); st = 3; k = 0; if (a[4] != "") { st = (a[4] == "beta" ? 1 : 2); k = a[5] }
    printf "%012d %012d %012d %d %012d %s\n", a[1], a[2], a[3], st, k, $0 }' | sort | cut -d' ' -f6
}

# joined <checks>: the checks passed without, one '"<name>" (<reason>)' a line (wol, twol), each once, separated by ", ".
# A job that never got a runner on the head and on the tag is one check.
joined() { printf '%s\n' "$1" | awk 'NF && !s[$0]++ { printf "%s%s", (n++ ? ", " : ""), $0 }'; }

# notes_not_run <checks>: the checks passed without and their reasons ('"<name>" (<reason>)', separated by ", ") go into
# the notes ($nf) as a line "Not run: <checks>", a paragraph of its own right before the first "Rollback:" line, which
# stays the last line. The notes file you gave is not changed. Nothing passed without: the notes stay as they are.
notes_not_run() {
  [ -n "$1" ] || return 0
  KIT_LINE="Not run: $1" awk '!d && /^Rollback: *[^ ]/ { if (p ~ /[^ \t]/) print ""; print ENVIRON["KIT_LINE"]; print ""; d = 1 }
    { print; p = $0 }' "$nf" >"$T/notes.new"
  mv "$T/notes.new" "$nf"
}

# tag_said: what origin says of the tag $v, read back now: "tag <v> exists on origin at <commit>" or "tag <v> was NOT
# created on origin". A push prints what the remote says ("remote: ..."), which can sound like a refusal when it is not
# (a ruleset whose bypass lets the push through still prints the rule it bypassed); this line is the answer.
tag_said() {
  _tc=$(git ls-remote origin "refs/tags/$v" "refs/tags/$v^{}" 2>/dev/null |
    awk -v t="refs/tags/$v" '$2 == t "^{}" { p = $1 } $2 == t { o = $1 } END { print (p != "" ? p : o) }') || _tc=
  if [ -n "$_tc" ]; then echo "tag $v exists on origin at $_tc"; else echo "tag $v was NOT created on origin"; fi
}

# said_stops: from here on (the tag is pushed, or --finish reads a tag on origin) every stop ends with tag_said, so the
# last line of the run is what origin shows of the tag.
said_stops() { die() { echo "$kit_name: $*" >&2; tag_said; exit 1; }; }

# shw <word>: the word as a shell reads it back: as it is, or in single quotes when it holds any other character.
shw() {
  case $1 in
    ''|*[!A-Za-z0-9_./=:,@+-]*) printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")" ;;
    *) printf '%s' "$1" ;;
  esac
}

# finish_cmd [<notes>]: the command that finishes this release later: release.sh --finish with <notes> (a placeholder
# such as "<notes file>", or nothing), every --without-check given, --without-alerts and --without-gate when given, and --reruns and
# --rerun-wait when given. Without the pairs --finish would publish the notes without their Not run line.
finish_cmd() {
  printf 'sh %s/release.sh %s%s --finish' "$kit_dir" "$v" "${1:+ $1}"
  printf '%s' "$wo" | while IFS=$tab read -r _fn _fr; do
    printf ' --without-check %s' "$(shw "$_fn=$_fr")"
  done
  [ -z "$walerts" ] || printf ' --without-alerts %s' "$(shw "$walerts")"
  [ -z "$wgate" ] || printf ' --without-gate %s' "$(shw "$wgate")"
  printf '%s\n' "$known" | while IFS= read -r _fk; do [ -z "$_fk" ] || printf ' --known-alert %s' "$_fk"; done
  [ -z "$rset" ] || printf ' --reruns %s --rerun-wait %s' "$reruns" "$rerun_wait"
}

# not_yet <what>: the stop of a wait that ran out of reads (wait_run, check_release): the tag is pushed, the release is
# not out yet, and the command that finishes it later.
not_yet() {
  _how="When it is published, finish with: $(finish_cmd)"
  [ "$mode" != workflow ] || _how="$_how. A draft the workflow left is published with your notes by: $(finish_cmd '<notes file>')"
  echo "$kit_name: tag pushed, release not published yet: $1 after $_n reads. $_how" >&2
  tag_said
  exit 3
}

# runs_now: one read of the workflow runs of the tag $v. Sets _runs (a line per run: id, status, conclusion, link and
# name, tab separated), _open (the first run not completed), _red (the first run that completed and is not green and
# does not pass: run_passes), _twol (the jobs passed without, a line each), and _wsk (run_passes). Returns 0
# when runs are listed, all completed and none red; else 1.
runs_now() {
  _runs=$(kit_gh run list -R "$R" --branch "$v" --json databaseId,name,status,conclusion,url \
    -q '.[] | "\(.databaseId)\t\(.status)\t\(.conclusion)\t\(.url)\t\(.name)"' 2>/dev/null) || _runs=
  _open=; _red=; _twol=; _rwhy=; _wsk=
  [ -n "$_runs" ] || return 1
  _open=$(printf '%s\n' "$_runs" | awk -F'\t' '$2 != "completed"' | head -1)
  [ -z "$_open" ] || return 1
  printf '%s\n' "$_runs" | awk -F'\t' '$3 != "success" && $3 != "skipped" && $3 != "neutral"' >"$T/redruns"
  while IFS= read -r _rl; do
    run_passes "$_rl" || { _red=$_rl; return 1; }
  done <"$T/redruns"
  return 0
}

# run_passes <run line>: a run of the tag that is not green passes only when every job of it that is not green was named
# with --without-check and never got a runner (without_job in lib.sh, the rules of land.sh), and it has such a job.
# Adds those jobs to _twol; on a refusal _rwhy says why. When jobs of a run that passes were skipped (the jobs that need
# a job that never got a runner, such as the one that makes the draft, or jobs skipped by their own if:), the run
# goes into _wsk, said by check_release when no release comes.
run_passes() {
  [ -n "$wo" ] || return 1
  _rid=$(printf '%s' "$1" | cut -f1)
  case $_rid in ''|*[!0-9]*) _rwhy="cannot read the id of the run"; return 1 ;; esac
  gh_read -e api "repos/$R/actions/runs/$_rid/jobs?per_page=100" --paginate -q ".jobs[] | (.id | tostring) + \"\t\" + ($job_fields)" >"$T/tagjobs" ||
    { _rwhy="could not read its jobs"; return 1; }
  _rnp=0; _rnn=
  while IFS= read -r _jl; do
    _jid=${_jl%%"$tab"*}; _j=${_jl#*"$tab"}; _jn=${_j%%"$tab"*}; _jc=$(printf '%s\n' "$_j" | cut -f4)
    case $_jc in success|skipped|neutral) continue ;; esac
    _why=$(printf '%s' "$wo" | N=$_jn awk -F'\t' '$1 == ENVIRON["N"] { print $2; exit }')
    [ -n "$_why" ] || { _rwhy="its job \"$_jn\" is $_jc"; return 1; }
    _st=$(printf '%s' "$_jc" | tr '[:lower:]' '[:upper:]')
    _rwhy=$(without_job "$_jn" "$_st" "$_j" "$target" "$_jid") || return 1
    _twol="$_twol\"$_jn\" ($_why)
"; _rnp=$((_rnp + 1)); _rnn="${_rnn:+$_rnn, }\"$_jn\""
  done <"$T/tagjobs"
  [ "$_rnp" -gt 0 ] || { _rwhy="no job of it is named"; return 1; }
  _sk=$(awk -F'\t' '$5 == "skipped" { printf "%s\"%s\"", (n++ ? ", " : ""), $2 }' "$T/tagjobs")
  [ -n "$_sk" ] || return 0
  _wsk="${_wsk:+$_wsk; }the run \"$(printf '%s' "$1" | cut -f5)\" ($(printf '%s' "$1" | cut -f4)) passed only with --without-check $_rnn, and its jobs $_sk were skipped (gh run rerun $_rid -R $R --failed runs it again)"
}

# red_run: a run of the tag completed and is not green ($_red). While the release is a draft or not there, a run whose
# jobs never got a runner is run again (rerun_run) and red_run returns 1: the caller reads the runs again. Any other run
# stops the tool and leaves the release as it is. A release that is published already is read back by check_release,
# and the run is said and named in the RELEASED line (rnote), so a failed or cancelled run that is not the release does
# not hold it for good; such a run is not run again.
red_run() {
  _rn=$(printf '%s' "$_red" | cut -f5); _rcn=$(printf '%s' "$_red" | cut -f3); _ru=$(printf '%s' "$_red" | cut -f4)
  _rd=$(kit_gh release view "$v" -R "$R" --json isDraft -q .isDraft 2>/dev/null) || _rd=
  if [ "$_rd" = false ]; then
    say "the workflow run \"$_rn\" of $v ended $_rcn ($_ru)${_rwhy:+: $_rwhy}, but the release is published: it is read back, and the RELEASED line names the run"
    rnote="run of the tag not green: \"$_rn\" $_rcn ($_ru)"
    return 0
  fi
  _what="not there"; [ "$_rd" != true ] || _what="a draft"
  if no_runner_run; then
    [ "$_rr" -lt "$reruns" ] || die "the workflow run \"$_rn\" of $v ended $_rcn: $_ru. Its jobs $_rjn never got a runner, and it was run again $_rr times, the limit (--reruns $reruns). The release is $_what and was not touched. Run it again later (gh run rerun $(printf '%s' "$_red" | cut -f1) -R $R --failed), or name such a job with --without-check \"<job>=<reason>\" (the rules of land.sh); then finish with: $(finish_cmd '[<notes file>]')"
    rerun_run; return 1
  fi
  die "the workflow run \"$_rn\" of $v ended $_rcn: $_ru${_rwhy:+ ($_rwhy)}. The release is $_what and was not touched. Look at the run and run it again (gh run rerun $(printf '%s' "$_red" | cut -f1) -R $R), or name a job of it that never got a runner with --without-check \"<job>=<reason>\" (the rules of land.sh); then finish with: $(finish_cmd '[<notes file>]')"
}

# no_runner_run: the run $_red ended not green only because jobs never got a runner (unacquired_run in lib.sh, on the
# tagged commit $target, so only runs of the tag's own head are run again). Sets _rjn (those jobs).
no_runner_run() {
  _rid=$(printf '%s' "$_red" | cut -f1)
  _rjn=$(unacquired_run "$_rid" "$target")
}

# rerun_run: runs the jobs of the run $_red that did not pass again (gh run rerun <run> --failed), says so with the
# count, and waits --rerun-wait seconds before the runs are read again. A rerun GitHub refuses stops the tool.
rerun_run() {
  _rr=$((_rr + 1))
  say "the workflow run \"$_rn\" of $v ended $_rcn ($_ru): its jobs $_rjn never got a runner. Run again, $_rr of $reruns: gh run rerun $_rid -R $R --failed; the runs are read again in $rerun_wait seconds"
  kit_gh run rerun "$_rid" -R "$R" --failed >/dev/null ||
    die "the run $_rid of $v could not be run again. The release is $_what and was not touched. Run it again by hand (gh run rerun $_rid -R $R --failed), then finish with: $(finish_cmd '[<notes file>]')"
  sleep "$rerun_wait"
}

# wait_run: with release_entry workflow, waits until every workflow run of the tag $v has completed, before the release
# is looked at: a workflow may upload a draft, check it and publish it itself, and its draft is not touched while it
# runs. A run that did not end green: red_run, which may run it again. No run, or a run still going, at the limit:
# not_yet. The reads count in _n, which check_release goes on with: one limit for both waits.
wait_run() {
  say "a run of the tag $v whose jobs never got a runner is run again up to $reruns times, $rerun_wait seconds apart (--reruns, --rerun-wait)"
  while :; do
    if runs_now; then
      twol=$_twol; wsk=$_wsk
      say "the workflow runs of $v ended green: $(printf '%s\n' "$_runs" | awk -F'\t' '{ g = ($3 == "success" || $3 == "skipped" || $3 == "neutral")
        printf "%s%s %s (%s%s)", (NR > 1 ? ", " : ""), $1, $5, $3, (g ? "" : ", passed with --without-check") }')${twol:+; passed without: $(joined "$twol")}"
      return 0
    fi
    if [ -n "$_red" ]; then red_run || continue; return 0; fi
    _n=$((_n + 1))
    if [ "$_n" -ge "${KIT_TRIES:-120}" ]; then
      if [ -z "$_runs" ]; then not_yet "no workflow run of the tag $v"
      else not_yet "the workflow run $(printf '%s' "$_open" | cut -f1) of $v is $(printf '%s' "$_open" | cut -f2) ($(printf '%s' "$_open" | cut -f4))"; fi
    fi
    sleep "${KIT_WAIT:-30}"
  done
}

# no_draft: the stop of check_release when no release came while every run of the tag had ended and one passed only
# with --without-check while jobs of it were skipped ($_wsk), on $_held reads in a row.
no_draft() {
  die "no release of $v came on $_held reads in a row, ${KIT_WAIT:-30} seconds apart, while every workflow run of the tag had ended: $_wsk. A job named with --without-check may be one the release needs before it makes the draft: name only a job the release does not need. Run it again once a runner can come, then finish with: $(finish_cmd '[<notes file>]')"
}

# check_release <need assets> [publish]: the release of $v is published, titled with the tag, has a line "Rollback:" in
# its notes, and, when asked, assets. It waits for the release: KIT_TRIES reads in all, with those of wait_run, KIT_WAIT
# seconds apart. With "publish" (a run with notes) a draft the workflow left is finished here: its assets are read back
# (it must have some), then the notes ($nf) and the title (the tag) are written into it and it is published (write_sure
# in lib.sh). Without it (--finish without notes) a draft is waited for until someone publishes it.
check_release() {
  _held=0
  while :; do
    _d=$(kit_gh release view "$v" -R "$R" --json isDraft -q .isDraft 2>/dev/null) || _d=
    if [ "$_d" = false ]; then break; fi
    # No release, every run of the tag ended, and a run passed only with --without-check while jobs of it were skipped:
    # a named job may be one the release needs, so no draft comes. A run or a draft GitHub lists late may still come,
    # so the runs are read again on each read of the release, and the tool stops (no_draft) only when that has held on
    # 10 reads in a row, KIT_WAIT seconds apart, or still holds at the end of the wait. Which jobs the release needs
    # cannot be known before the push: the runs of the tag exist only after it.
    _hold=
    if [ -z "$_d" ] && [ -n "$wsk" ]; then
      if runs_now && [ -n "$_wsk" ]; then _held=$((_held + 1)); _hold=1; else _held=0; fi
      [ "$_held" -lt 10 ] || no_draft
    fi
    _late=; _open=
    # The runs of the tag are read again right before a draft is touched: a run GitHub lists late (a release workflow
    # started after the checks of another one) is waited for too, and one that did not end green stops the tool.
    if [ "$_d" = true ] && [ "${2:-}" = publish ] && ! runs_now; then
      if [ -n "$_red" ]; then red_run || :; fi
      _late=1
    fi
    if [ "$_d" = true ] && [ "${2:-}" = publish ] && [ -z "$_late" ]; then
      twol=$_twol
      # A draft is published only when it is marked as its tag says: a prerelease that is not marked would become Latest.
      _dp=$(gh_read release view "$v" -R "$R" --json isPrerelease -q .isPrerelease) || die "cannot read whether the draft release of $v is a prerelease"
      if [ -n "$pre" ] && [ "$_dp" != true ]; then
        die "the draft release of $v is not marked prerelease: published, it would be the Latest release. The workflow marks a tag vX.Y.Z-rc.N or vX.Y.Z-beta.N as a prerelease. No release was published"
      fi
      if [ -z "$pre" ] && [ "$_dp" = true ]; then
        die "the draft release of $v is marked prerelease, but $v is a release: the workflow marks only a tag vX.Y.Z-rc.N or vX.Y.Z-beta.N so. No release was published"
      fi
      _as=$(gh_read -e release view "$v" -R "$R" --json assets -q '.assets[].name') || die "cannot read the assets of the draft release of $v"
      [ -n "$_as" ] || die "the draft release of $v has no assets: the workflow attaches them. No release was published"
      _cs=$(printf '%s\n' "$_as" | grep -iE 'checksum|sha256' | head -1 || true)
      say "draft release of $v by the workflow, with $(printf '%s\n' "$_as" | grep -c .) assets: $(printf '%s\n' "$_as" | paste -sd, - | sed 's/,/, /g')${_cs:+ (checksums: $_cs)}"
      published() { [ "$(kit_gh release view "$v" -R "$R" --json isDraft -q .isDraft 2>/dev/null)" = false ]; }
      _nr=$(joined "$wol$twol"); notes_not_run "$_nr"
      write_sure published kit_gh release edit "$v" -R "$R" --title "$v" --notes-file "$nf" --draft=false >/dev/null ||
        die "the draft release of $v could not be published (three tries, each read back). Publish it with your notes: $(finish_cmd "$(shw "$notes")"), or by hand: gh release edit $v -R $R --title $v --notes-file $shown --draft=false${_nr:+ (add the line \"Not run: $_nr\" before its Rollback line first)}, then sh $kit_dir/release.sh $v --finish"
      say "notes written into the draft release of $v, and published"
      break
    fi
    _n=$((_n + 1))
    if [ "$_n" -ge "${KIT_TRIES:-120}" ]; then
      [ -z "$_hold" ] || no_draft
      if [ -n "$_open" ]; then not_yet "the workflow run $(printf '%s' "$_open" | cut -f1) of $v is $(printf '%s' "$_open" | cut -f2) ($(printf '%s' "$_open" | cut -f4))"
      elif [ -n "$_late" ]; then not_yet "no workflow run of the tag $v"
      elif [ "$_d" = true ]; then not_yet "the release of $v is still a draft"; else not_yet "no release of $v"; fi
    fi
    sleep "${KIT_WAIT:-30}"
  done
  _t=$(gh_read release view "$v" -R "$R" --json name -q .name) || die "cannot read the title of the release of $v"
  [ "$_t" = "$v" ] || die "the release of $v is titled \"$_t\", not the tag alone"
  gh_read -e release view "$v" -R "$R" --json body -q .body >"$T/body" || die "cannot read the notes of the release of $v"
  # A release the workflow published with notes of its own that lack the Rollback line: with a notes file (checked
  # for the line already) the reviewed notes are put on it, read back; without one the stop names the command.
  if ! grep -qE '^Rollback: *[^ ]' "$T/body"; then
    [ "${2:-}" = publish ] || die "the notes of the release of $v have no line 'Rollback: <how to undo this release>'. Put the reviewed notes on it with: $(finish_cmd '<notes file>')"
    has_rollback() { kit_gh release view "$v" -R "$R" --json body -q .body 2>/dev/null | grep -qE '^Rollback: *[^ ]'; }
    _nrp=$(joined "$wol$_twol"); notes_not_run "$_nrp"
    write_sure has_rollback kit_gh release edit "$v" -R "$R" --notes-file "$nf" >/dev/null ||
      die "the notes of the release of $v could not be replaced (three tries, each read back). By hand: gh release edit $v -R $R --notes-file $shown${_nrp:+ (add the line \"Not run: $_nrp\" before its Rollback line first)}, then sh $kit_dir/release.sh $v --finish"
    gh_read -e release view "$v" -R "$R" --json body -q .body >"$T/body" || die "cannot read the notes of the release of $v"
    grep -qE '^Rollback: *[^ ]' "$T/body" || die "the notes of the release of $v still have no line 'Rollback:' after they were replaced"
    say "the release of $v was published with notes that have no line 'Rollback:': the reviewed notes ($shown) were put on it and read back"
  fi
  if [ "$1" = yes ]; then
    _a=$(gh_read release view "$v" -R "$R" --json assets -q '.assets | length') || die "cannot read the assets of the release of $v"
    [ "$_a" -gt 0 ] 2>/dev/null || die "the release of $v has no assets: the workflow attaches them"
  fi
  check_kind
}

# check_kind: the release of $v is marked as its tag says. A prerelease is marked prerelease and is not Latest; a
# release is not marked prerelease, is Latest when no published release that is no prerelease is above it, and is not
# Latest when one is: install scripts download the Latest release (releases/latest/download). A higher tag whose release
# is not out yet (a draft, or none) does not count.
check_kind() {
  _p=$(gh_read release view "$v" -R "$R" --json isPrerelease -q .isPrerelease) || die "cannot read whether the release of $v is a prerelease"
  if [ -n "$pre" ]; then
    [ "$_p" = true ] || die "the release of $v is not marked prerelease: mark it (gh release edit $v -R $R --prerelease), then sh $kit_dir/release.sh $v --finish"
    _l=$(gh_read release list -R "$R" --limit 100 --json tagName,isLatest -q ".[] | select(.tagName == \"$v\") | .isLatest") ||
      die "cannot read whether the release of $v is the Latest release"
    [ "$_l" = false ] || die "the release of $v is marked Latest: a prerelease is never Latest. Mark the release before it Latest (gh release edit <its tag> -R $R --latest), then sh $kit_dir/release.sh $v --finish"
  else
    [ "$_p" = false ] || die "the release of $v is marked prerelease, but $v is a release: gh release edit $v -R $R --prerelease=false, then sh $kit_dir/release.sh $v --finish"
    # _hi: the highest of $v and the published releases that are no prerelease. A higher tag whose release is not out
    # yet (a draft, or none) does not count: GitHub makes the newest published release Latest.
    _rl=$(gh_read release list -R "$R" --limit 100 --json tagName,isLatest,isDraft,isPrerelease \
      -q '.[] | "\(.tagName)\t\(.isLatest)\t\(.isDraft)\t\(.isPrerelease)"') ||
      die "cannot read whether the release of $v is the Latest release"
    _l=$(printf '%s\n' "$_rl" | awk -F'\t' -v t="$v" '$1 == t { print $2; exit }')
    _hi=$({ printf '%s\n' "$v"; printf '%s\n' "$_rl" | awk -F'\t' '$3 == "false" && $4 == "false" { print $1 }' |
      grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' || true; } | sort -t. -k1.2,1n -k2,2n -k3,3n | tail -1)
    if [ "$_hi" != "$v" ]; then
      [ "$_l" != true ] || die "the release of $v is the Latest release, though the release $_hi is above it: install scripts would download the older one. Mark $_hi Latest (gh release edit $_hi -R $R --latest), then sh $kit_dir/release.sh $v --finish"
      say "the release of $v is not the Latest release, as the release $_hi is above it"; return 0
    fi
    [ "$_l" = true ] || die "the release of $v is not the Latest release, though no published release is above it: install scripts download the Latest release. Mark it (gh release edit $v -R $R --latest), then sh $kit_dir/release.sh $v --finish"
  fi
}

# first_tag <file of tags>: the first of these tags by history: one whose commit no other one's commit comes before
# (the lowest version only between such tags). Versions need not follow the history.
first_tag() {
  while IFS= read -r _t; do
    _tc=$(git rev-parse "$_t^{commit}" </dev/null); _min=1
    while IFS= read -r _u; do
      [ "$_u" != "$_t" ] || continue
      _uc=$(git rev-parse "$_u^{commit}" </dev/null)
      if [ "$_uc" != "$_tc" ] && git merge-base --is-ancestor "$_uc" "$_tc" </dev/null; then _min=0; break; fi
    done <"$1"
    [ "$_min" = 0 ] || printf '%s\n' "$_t"
  done <"$1" | sort -t. -k1.2,1n -k2,2n -k3,3n | head -1
}

# never_seen: with release_entry workflow, the names of --without-check that are no job of CI on the head (head_ci, also
# with --finish) and no job of any run of the tag either (_runs, the last read), as
# '"<name>"' separated by ", ", in nseen, for the RELEASED line: a typo is shown, never passed over in silence. A run
# whose jobs cannot be read leaves its names in the list.
never_seen() {
  nseen=
  [ "$mode" = workflow ] || return 0
  [ -n "$unseen" ] || return 0
  : >"$T/tagnames"
  printf '%s\n' "$_runs" | cut -f1 | while IFS= read -r _sid; do
    case $_sid in ''|*[!0-9]*) continue ;; esac
    gh_read -e api "repos/$R/actions/runs/$_sid/jobs?per_page=100" --paginate -q '.jobs[].name' </dev/null >>"$T/tagnames" || :
  done
  nseen=$(printf '%s\n' "$unseen" | awk 'FILENAME == ARGV[1] { s[$0] = 1; next } NF && !($0 in s) && !d[$0]++ { printf "%s\"%s\"", (n++ ? ", " : ""), $0 }' "$T/tagnames" -)
  [ -z "$nseen" ] || say "named with --without-check, but no job of a run of the tag $v or of CI on $b: $nseen"
}

# mark_rows: each done row that is not marked released yet and names pull requests of this repository is marked with the
# first vX.Y.Z tag by history (first_tag) that holds the squash merge ("(#n)" at the end of its subject) of every one of
# them: this tag for work it brings, an earlier tag for work that shipped before and was never marked. A row with a pull request that is not
# merged into the tagged commit is left as it is. Each row is marked once, and a row marked released is not marked again,
# so a second run changes nothing.
mark_rows() {
  wol=$(joined "$wol$twol"); never_seen
  [ -z "$kreport" ] || echo "$kreport"
  if [ -n "$pre" ]; then echo "RELEASED $v, a prerelease: no row is marked${wol:+; without: $wol}${nseen:+; named, never seen: $nseen}${rnote:+; $rnote}"; tag_said; return 0; fi
  git log --format='%H %s' "$target" >"$T/log"
  rows | awk -F'\t' -v R="$R" 'BEGIN { r = tolower(R); gsub(/[.]/, "[.]", r) }
    $2 == "done" && tolower($4) !~ /^[*_ ]*released/ { s = tolower($4); out = ""
      while (match(s, "github[.]com/" r "/pull/[0-9]+")) { u = substr(s, RSTART, RLENGTH); sub(/.*\//, "", u); out = out " " u; s = substr(s, RSTART + RLENGTH) }
      if (out != "") print $1 out }' >"$T/done"
  while read -r id nums; do
    # $T/cands: the tags that hold every pull request of the row so far.
    k=0
    for n in $nums; do
      c=$(awk -v n="$n" 'index($0, "(#" n ")") && substr($0, length($0) - length(n) - 2) == "(#" n ")" { print $1; exit }' "$T/log")
      if [ -z "$c" ]; then : >"$T/cands"; break; fi
      git tag -l --contains "$c" </dev/null | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort >"$T/these" || true
      if [ "$k" = 0 ]; then cp "$T/these" "$T/cands"; else comm -12 "$T/cands" "$T/these" >"$T/both"; mv "$T/both" "$T/cands"; fi
      k=1
    done
    [ -s "$T/cands" ] || continue
    tag=$(first_tag "$T/cands")
    sh "$kit_dir/mark-row.sh" "$id" released "$tag." </dev/null >/dev/null && echo "row $id: released in $tag"
  done <"$T/done"
  _site=$(pkey site "")
  [ -z "$_site" ] || echo "next, the site: $_site has to offer $v (its home and download page): update it and deploy it"
  echo "RELEASED $v${wol:+; without: $wol}${nseen:+; named, never seen: $nseen}${rnote:+; $rnote}"
  tag_said
}

# alerts_without: the check of the Dependabot alerts is passed without, for the reason of --without-alerts: it goes
# into wol, so the notes written get it in their Not run line and the RELEASED line names it.
alerts_without() {
  wol="$wol\"Dependabot alerts\" ($walerts)
"
}

# gate_line: the notes written get '"release gate" (<reason>)' in their Not run line, and the RELEASED line names it.
gate_line() {
  wol="$wol\"release gate\" ($wgate)
"
}

# gate_stops <what>: a step of the product's own gate (release_gate, release_workflows) did not pass. It stops the tag,
# unless --without-gate gave a reason, which is then said and goes into the notes (gate_line).
gate_stops() {
  [ -n "$wgate" ] || die "$1. To tag without it, give the reason, which goes into the notes: --without-gate \"<reason>\". No tag"
  say "$1. Tags without it: $wgate"
  [ -n "$wgused" ] || gate_line
  wgused=1
}

# steps_gate: with products.<name>.release_steps (names separated by commas), the notes hold a line "<name>: <result>"
# for each step done by hand: letter case, a list mark, a check box and emphasis do not matter, and the result holds at
# least one letter or digit.
steps_gate() {
  _sg=$(pkey release_steps ""); [ -n "$_sg" ] || return 0
  _sm=$(KIT_STEPS=$_sg awk '
    function plain(s) { gsub(/[*_`]/, "", s); gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return tolower(s) }
    { l = $0; sub(/^[ \t]*[-*+][ \t]+/, "", l); sub(/^\[[ xX]\][ \t]*/, "", l); line[NR] = plain(l) }
    END { n = split(ENVIRON["KIT_STEPS"], s, ",")
      for (i = 1; i <= n; i++) { w = plain(s[i]); if (w == "") continue; f = 0
        for (j = 1; j <= NR; j++) if (index(line[j], w ":") == 1 && substr(line[j], length(w) + 2) ~ /[a-z0-9]/) f = 1
        if (!f) { sub(/^ +/, "", s[i]); sub(/ +$/, "", s[i]); printf "%s\"%s\"", (c++ ? ", " : ""), s[i] } } }' "$nf")
  [ -z "$_sm" ] || die "the notes $shown have no result for the release steps $_sm (products.$(product).release_steps): do each step and write a line \"<step>: <result>\" for it; a step you leave out gets its reason as the result (\"<step>: not run, <reason>\"). No tag"
  say "release steps: each has a result in the notes ($_sg)"
}

# by_hand <workflow>: the workflow of that name in the commit to tag has the trigger workflow_dispatch.
by_hand() {
  git grep -lE '^(on:|[[:space:]]*-)?[[:space:]]*([[].*)?workflow_dispatch' "$target" -- .github/workflows 2>/dev/null | while IFS= read -r _bf; do
    git show "$_bf" | sed -n "s/^name:[[:space:]]*//p" | sed "1!d; s/[[:space:]]*\$//; s/^[\"']//; s/[\"']\$//"
  done | grep -qxF -- "$1"
}

# workflows_gate: each workflow of products.<name>.release_workflows (names as GitHub shows them, separated by commas)
# has a completed, successful run on $b at $target, whatever started it. head_ci sees only the runs that are there, so a
# workflow that never ran is found here, by its name.
workflows_gate() {
  _wg=$(pkey release_workflows ""); [ -n "$_wg" ] || return 0
  gh_read -e run list -R "$R" --branch "$b" --commit "$target" --limit 100 --json workflowName,status,conclusion \
    -q '.[] | [.workflowName, .status, .conclusion] | @tsv' >"$T/wfruns" || die "cannot read the workflow runs on $b at $target: try again. No tag"
  KIT_WF=$_wg awk -F'\t' '
    { if ($2 == "completed" && $3 == "success") ok[$1] = 1; else if (!($1 in other)) other[$1] = ($2 == "completed" ? $3 : $2) }
    END { n = split(ENVIRON["KIT_WF"], w, ",")
      for (i = 1; i <= n; i++) { sub(/^ +/, "", w[i]); sub(/ +$/, "", w[i]); if (w[i] == "" || w[i] in ok) continue
        print w[i] "\t" (w[i] in other ? other[w[i]] : "no run") } }' "$T/wfruns" >"$T/wfmiss"
  _wm=$(awk -F'\t' '{ h = ($2 == "no run" && $1 ~ /[.]ya?ml$/) ? "; a file name: write the name GitHub shows" : ""
    printf "%s\"%s\" (%s%s)", (n++ ? ", " : ""), $1, $2, h }' "$T/wfmiss")
  # How to get a run: only a workflow with workflow_dispatch in the commit can be started by hand.
  _wh=$(cut -f1 "$T/wfmiss" | while IFS= read -r _wn; do
    ! by_hand "$_wn" || printf '%sgh workflow run %s -R %s --ref %s' "; start it: " "$(shw "$_wn")" "$R" "$b"
  done)
  if [ -z "$_wm" ]; then say "release workflows: each ran green on $target ($_wg)"
  else gate_stops "no completed, successful run on $b at $target of the workflow $_wm (products.$(product).release_workflows)$_wh"; fi
}

# own_gate: with products.<name>.release_gate, the repository's own gate runs in the top folder of this checkout before
# the tag, also with --dry-run: the command of the organization file, with vX.Y.Z in it replaced by the version. Its
# output is shown, and an exit other than 0 stops the tag (gate_stops). It reads the files here, so they must be those
# of the commit to tag. A part of a pipe that fails counts where sh has pipefail. After it the tags and the head of $b on
# origin are read once more.
own_gate() {
  _og=$(pkey release_gate ""); [ -n "$_og" ] || return 0
  _oc=$(printf '%s\n' "$_og" | sed "s/vX\.Y\.Z/$v/g"); _ot=$(git rev-parse --show-toplevel)
  if [ "$(git rev-parse HEAD)" != "$target" ] || [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    die "the release gate reads the files of $_ot, and they are not those of $target (another commit, or changes not committed): check out that commit there, then run again. No tag"
  fi
  say "release gate, in $_ot: $_oc"
  _or=0; (cd "$_ot" && sh -c "if (set -o pipefail) 2>/dev/null; then set -o pipefail; fi
$_oc" </dev/null) || _or=$?
  if [ "$_or" = 0 ]; then say "the release gate passed for $v"; else gate_stops "the release gate failed (exit $_or): $_oc"; fi
  # The gate may have run for long: a tag or a commit that reached origin meanwhile is not passed over.
  [ "$(origin_tags)" = "$alltags" ] || die "the tags on origin changed while the release gate ran: run again. No tag"
  _on=$(git ls-remote origin "refs/heads/$b" | cut -f1) || _on=
  [ "$_on" = "$target" ] || die "$b on origin is ${_on:-not readable} now, not $target: it moved while the release gate ran. Run again. No tag"
}

# pin_warn: a warning, never a stop, for each install script (install, install.sh, install-*.sh, *.ps1, in any folder)
# in which a line added since the newest release names this version: until the release is out, a default install asks
# for a version that is not there.
pin_warn() {
  _pb=${prev:-$(git hash-object -t tree /dev/null)}
  git diff --no-ext-diff --no-color --unified=0 --src-prefix=a/ --dst-prefix=b/ "$_pb" "$target" -- \
    ':(glob)**/install' ':(glob)**/install*.sh' ':(glob)**/install*.ps1' >"$T/pins" 2>/dev/null || return 0
  KIT_V=${v#v} awk 'BEGIN { p = ENVIRON["KIT_V"]; gsub(/[.]/, "[.]", p); p = "(^|[^0-9.])" p "([^0-9]|$)" }
    /^\+\+\+ b\// { f = substr($0, 7); next }
    /^\+/ { l = substr($0, 2); if (l !~ /^[ \t]*#/ && l ~ p && !s[f]++) print f }' "$T/pins" | while IFS= read -r _pf; do
    echo "$kit_name: warning: $_pf names $v already: until the release is out, a default install asks for a version that is not there. Move the pin in a pull request after the release is read back" >&2
  done
}

# alert_list <stop|dev>: alerts read by alerts_gate, one "  - <package>: <severity>, <manifest>, open <days> days" a
# line, critical (and a severity the kit does not know) first, then the oldest. stop: the alerts that stop the tag, those
# of severity critical or high in a package that ships (every scope but development, an empty or a new one too) and
# those of a severity other than low, medium, high and critical, in any scope. dev: critical or high in a development
# package.
alert_list() {
  awk -F'\t' -v w="$1" '{ known = ($1 == "low" || $1 == "medium" || $1 == "high" || $1 == "critical"); big = ($1 == "critical" || $1 == "high")
    if (w == "stop" ? (!known || (big && $2 != "development")) : (big && $2 == "development"))
      printf "%d\t%s\t  - %s: %s, %s, open %s days\n", ($1 == "high" ? 1 : 0), ($3 == "unknown" ? -1 : $3), $4, $1, $5, $3 }' "$T/alerts" |
    sort -t "$tab" -k1,1n -k2,2nr | cut -f3
}

# known_alerts: every open alert is named with the row that holds it (--known-alert "<number>=<row>"), or the tag stops
# with a list. A row that is not in the list of planned work, or is done, dropped or folded, is refused; a number that is not open is said. kreport is
# the line of the release report: the numbers, and with a repository known to be private the rows too.
known_alerts() {
  rows >"$T/rows" || exit 1
  printf '%s' "$known" >"$T/known"
  _kr=$(awk -F'\t' 'FILENAME == ARGV[1] { r[$1] = $2; next }
    { split($0, k, "="); s = r[k[2]]; if (s != "open" && s != "deferred") { print k[2] " is " (s == "" ? "not in the list of planned work" : s " in the list of planned work"); exit } }' "$T/rows" "$T/known")
  [ -z "$_kr" ] || die "--known-alert: the row $_kr: name an open row that holds the alert. No tag"
  _kn=$(awk -F'\t' 'FILENAME == ARGV[1] { o[$6] = 1; next } { split($0, k, "="); if (!(k[1] in o)) printf "%s%s", (n++ ? ", " : ""), k[1] }' "$T/alerts" "$T/known")
  [ -z "$_kn" ] || say "--known-alert: no open alert has the number $_kn, so that name is left out"
  _ku=$(awk -F'\t' 'FILENAME == ARGV[1] { split($0, k, "="); f[k[1]] = 1; next } !($6 in f) { printf "  - alert %s: %s, %s, %s\n", $6, $4, $1, $5 }' "$T/known" "$T/alerts")
  [ -z "$_ku" ] || die "open Dependabot alerts of $R that nobody decided on:
$_ku
Fix each or dismiss it in GitHub with its reason, or name the row that holds it: --known-alert \"<number>=<row>\", once for each. No tag"
  # Only the names of open alerts go into the report and into the --finish commands.
  known=$(awk -F'\t' 'FILENAME == ARGV[1] { o[$6] = 1; next } { split($0, k, "="); if (k[1] in o) print }' "$T/alerts" "$T/known")
  known_line
  [ -z "$kreport" ] || [ "$dry" != 1 ] || echo "dry-run: the report gets the line: $kreport"
}
# known_line: kreport, the line of the release report, from the names in $known.
known_line() {
  kreport=$(printf '%s\n' "$known" | awk -F= -v vis="$vis" 'NF == 2 && !s[$1]++ { printf "%s%s", (n++ ? ", " : ""), $1 (vis == "private" ? " (" $2 ")" : "") }')
  [ -z "$kreport" ] || kreport="known Dependabot alerts: $kreport"
}

# alerts_disabled: GitHub itself says that the alerts of $R are switched off: HTTP 403 with this one sentence, from the
# list of alerts. A 404 does not say so: a login without the right to read them gets it too.
alerts_disabled() {
  _ad=$(kit_gh api "repos/$R/dependabot/alerts?state=open&per_page=1" 2>&1 >/dev/null </dev/null) || :
  printf '%s\n' "$_ad" | grep -qE '^gh: Dependabot alerts are disabled for this repository[.]? [(]HTTP 403[)]'
}

# alerts_gate: the open Dependabot alerts of $R (alerts_read in lib.sh). A critical or high one in a package that ships
# (every scope but development), and one of a severity the kit does not know, stop the tag with a list, also when it is named; one in a development package is said, and
# every open one needs its row (known_alerts). Alerts that GitHub says
# are switched off (alerts_disabled) are passed as with --without-alerts "switched off for this repository". Other alerts
# that are unknown stop the tag unless --without-alerts gave a reason (alerts_without); a reason given while they could be read
# is refused.
alerts_gate() {
  if ! alerts_read "$T/alerts"; then
    # Only an answer that may mean "off" is asked about once more: a read that failed is not.
    case $walerts:$alerts_why in
      ":alerts are off"*)
        if alerts_disabled; then
          walerts="switched off for this repository"; alerts_why="GitHub says that they are disabled for this repository"
        fi ;;
    esac
    [ -n "$walerts" ] || die "the Dependabot alerts of $R are unknown ($alerts_why), and unknown is not none. Turn them on for the repository, or run with a gh login that has admin access to it (without it GitHub answers 404 as for alerts that are off); only when they cannot be on, tag without them: --without-alerts \"<reason>\". No tag"
    say "tags without the Dependabot alerts of $R, which are unknown ($alerts_why): $walerts"
    alerts_without; return 0
  fi
  [ -z "$walerts" ] || die "--without-alerts: the Dependabot alerts of $R could be read, so the check ran: leave it out. No tag"
  _dev=$(alert_list dev); _stop=$(alert_list stop)
  [ -z "$_dev" ] || say "open Dependabot alerts of $R of severity critical or high in development packages, which do not ship, so they do not stop the tag:
$_dev"
  [ -z "$_stop" ] || die "open Dependabot alerts of $R stop the tag: critical or high in a package that ships (every scope but development), or a severity other than low, medium, high and critical:
$_stop
Patch them and release a head with the fix, or dismiss an alert in GitHub with its reason when it does not apply. No tag"
  known_alerts
  say "Dependabot alerts of $R: $(alerts_count "$T/alerts"), none critical or high in a package that ships"
}

# head_ci: CI on $b at $target (the head before the tag; with --finish the tagged commit) is all finished and green.
# A scheduled run and one started by hand (workflow_dispatch) on that commit are said and left out, so they neither hold
# nor pass the tag; a run of every other event (push, workflow_run, ...) counts. --without-check "<name>=<reason>": a run
# that is finished and not green only for jobs named so, each of which never got a runner (without_job in lib.sh, the
# rules merge-when-green.sh and land.sh apply), does not stop it. A required check, a name that is no job of CI on the
# head (a typo), a job that passed there, a job that ran a step, and any other job that is not green are refused. The
# jobs of every run on the head are read, so a name is checked on a green head too. Sets runs, wol (the checks passed
# without) and unseen (the names kept for the runs of the tag). A stop ends with $nott.
head_ci() {
  _all=$(kit_gh run list -R "$R" --branch "$b" --commit "$target" --json name,status,conclusion,databaseId,event \
    -q '.[] | "\(.name | gsub("[ :]"; "-")):\(.status):\(.conclusion):\(.databaseId):\(.event)"') ||
    die "cannot read the CI runs on $b at $target: try again. $nott"
  runs=$(printf '%s\n' "$_all" | awk -F: 'NF && $NF != "schedule" && $NF != "workflow_dispatch" { sub(/:[^:]*$/, ""); print }' | tr '\n' ' ')
  _left=$(printf '%s\n' "$_all" | awk -F: 'NF && ($NF == "schedule" || $NF == "workflow_dispatch") { printf "%s%s (%s, %s, run %s)", (n++ ? ", " : ""), $1, $NF, ($2 == "completed" ? $3 : $2), $4 }')
  [ -z "$_left" ] || say "left out of CI on $b at $target, as a schedule or a person started them: $_left"
  [ -n "$runs" ] || die "no CI run on $b at $target but scheduled runs and runs started by hand: $nottl"
  bad=$(printf '%s\n' "$runs" | tr ' ' '\n' | sed '/^$/d' | grep -vE ':completed:(success|skipped|neutral)(:[0-9]*)?$' || true)
  if [ -n "$wo" ]; then
    required_checks "$b" 0 tag
    r=$(without_required)
    [ -z "$r" ] || die "\"$r\" is a required check: --without-check passes only a check that is not required. $nott"
    : >"$T/alljobs"; : >"$T/seen"
    for line in $runs; do
      id=${line##*:}
      case $id in ''|*[!0-9]*) die "cannot read the id of the run $line: $nottl" ;; esac
      gh_read -e api "repos/$R/actions/runs/$id/jobs?per_page=100" --paginate -q ".jobs[] | (.id | tostring) + \"\t\" + ($job_fields)" >"$T/jobs.$id" ||
        die "could not read the jobs of the run $id: try again. $nott"
      cut -f2,5 "$T/jobs.$id" >>"$T/alljobs"
    done
    # $T/named: the names that must prove themselves on the head. With release_entry workflow a name may be a job of a
    # run of the tag, which exists only after the push (run_passes checks it there): such a name is said and kept.
    : >"$T/named"
    while IFS= read -r n; do
      if ! N=$n awk -F'\t' '$1 == ENVIRON["N"] { f = 1 } END { exit !f }' "$T/alljobs"; then
        _w="\"$n\" is no job of CI on $b at $target (jobs: $(cut -f1 "$T/alljobs" | awk '!s[$0]++' | paste -sd, - | sed 's/,/, /g'))"
        [ "$mode" = workflow ] || die "$_w: check the name. $nott"
        say "$_w: it is kept for the runs of the tag $v. Name no job the release job needs: no draft would come, and the tool stops once the runs of the tag end with none"; unseen="$unseen$n
"; continue
      fi
      c=$(N=$n awk -F'\t' '$1 != ENVIRON["N"] { next } $2 != "success" && $2 != "skipped" && $2 != "neutral" { r = 1 } { c = $2 } END { if (!r) print c }' "$T/alljobs")
      if [ -n "$c" ]; then
        [ "$mode" = workflow ] || die "\"$n\" passed on $b at $target ($c): --without-check names only a check that did not run. Leave it out. $nott"
        say "\"$n\" passed on $b at $target ($c): it is kept for the runs of the tag $v"; continue
      fi
      printf '%s\n' "$n" >>"$T/named"
    done <<EOF
$(printf '%s' "$wo" | cut -f1)
EOF
  fi
  if [ -n "$bad" ]; then
    [ -n "$wo" ] || die "CI on $b at $target is not all finished and green: $runs"
    for line in $bad; do
      case $line in *:completed:*) ;; *) die "CI on $b at $target is not all finished: $runs" ;; esac
      id=${line##*:}
      np=0
      while IFS= read -r line2; do
        jid=${line2%%"$tab"*}; j=${line2#*"$tab"}; jn=${j%%"$tab"*}
        jc=$(printf '%s\n' "$j" | cut -f4)
        case $jc in success|skipped|neutral) continue ;; esac
        why=$(printf '%s' "$wo" | N=$jn awk -F'\t' '$1 == ENVIRON["N"] { print $2; exit }')
        [ -n "$why" ] || die "CI on $b at $target is not green: the job \"$jn\" of the run $id is $jc. $nott"
        st=$(printf '%s' "$jc" | tr '[:lower:]' '[:upper:]')
        whynot=$(without_job "$jn" "$st" "$j" "$target" "$jid") || die "$whynot. $nott"
        printf '%s\n' "$jn" >>"$T/seen"
        say "passes without the check \"$jn\", which never got a runner: $why"
        wol="$wol\"$jn\" ($why)
"; np=$((np + 1))
      done <"$T/jobs.$id"
      # A run that is not green passes only for a job of it that was named and proved: one with no such job (a run that
      # failed at start-up lists no job) is red.
      [ "$np" -gt 0 ] || die "the run $id (${line%%:*}) is $(printf '%s' "$line" | cut -d: -f3) and no job of it is named: $nottl"
    done
  fi
  # A named job that is not green only in runs that ended green (a job allowed to fail) holds no tag: it is left out, so
  # the notes never say a check did not run when it did. It holds on a green head too.
  if [ -n "$wo" ]; then
    absent=$(grep -vxF -f "$T/seen" "$T/named" | head -1 || true)
    [ -z "$absent" ] || die "\"$absent\" is not green only in a run on $b at $target that ended green, so it holds no tag: leave it out. $nott"
  fi
}

if [ -n "$finish" ]; then
  # The tag is on origin already: its commit and the tag before it decide the rows.
  printf '%s\n' "$alltags" | grep -qx "$v" || die "the tag $v is not on origin: release it first (sh release.sh $v <notes file>)"
  target=$(git rev-parse -q --verify "refs/tags/$v^{commit}" 2>/dev/null) || target=
  printf '%s' "$target" | grep -qE '^[0-9a-f]{40}$' || die "cannot read the commit of the tag $v"
  said_stops
  # --without-check: CI on the tagged commit is read as before the tag (head_ci), so a check passed without there gets
  # its Not run line in a draft this run publishes, and the RELEASED line names it.
  nott="Nothing was published"; nottl="nothing was published"
  [ -z "$wo" ] || head_ci
  # No alerts are read once the tag is out: the reason of --without-alerts goes into a draft published here.
  [ -z "$walerts" ] || alerts_without
  [ -z "$wgate" ] || gate_line
  known_line
  need=no; [ "$mode" != workflow ] || need=yes
  pub=; [ "$mode" != workflow ] || [ -z "$notes" ] || pub=publish
  _n=0; [ "$mode" != workflow ] || wait_run
  check_release "$need" $pub
  echo "tag $v at $target, release entry read back"
  mark_rows; exit 0
fi
printf '%s\n' "$alltags" | grep -qx "$v" && die "the tag $v exists already"
prev=$(printf '%s\n' "$tags" | sed '/^$/d' | tail -1)
if [ -n "$pre" ]; then
  # A prerelease: above every release tag and every prerelease tag of the same X.Y.Z, so below vX.Y.Z itself.
  if printf '%s\n' "$alltags" | grep -qx "$vbase"; then die "$v is a prerelease of $vbase, which is released already: no prerelease after its release"; fi
  newest=$({ printf '%s\n' "$tags"; printf '%s\n' "$alltags" | awk -v p="$vbase-" 'index($0, p) == 1'; } | sed '/^$/d' | vsort | tail -1)
  if [ -n "$newest" ]; then
    top=$(printf '%s\n%s\n' "$newest" "$v" | vsort | tail -1)
    [ "$top" = "$v" ] || die "$v is not above the newest tag $newest"
  fi
elif [ -n "$prev" ]; then
  top=$(printf '%s\n%s\n' "$prev" "$v" | sort -t. -k1.2,1n -k2,2n -k3,3n | tail -1)
  [ "$top" = "$v" ] && [ "$v" != "$prev" ] || die "$v is not above the newest tag $prev"
fi
major=${v#v}; major=${major%%.*}; pmajor=${prev#v}; pmajor=${pmajor%%.*}
if [ "$major" -ge 1 ] && [ "$major" != "${pmajor:-0}" ] && [ "${KIT_MAJOR_YES:-}" != "$v" ]; then
  die "$v is a major release: it needs the person's yes for this version (KIT_MAJOR_YES=$v for this one run)"
fi
# The commit to tag: a full sha, the head of the default branch on origin now, newer than the newest tag.
target=$(git rev-parse -q --verify "refs/remotes/origin/$b^{commit}" 2>/dev/null) || target=
printf '%s' "$target" | grep -qE '^[0-9a-f]{40}$' || die "cannot read the commit of origin/$b as a full 40-character sha (got: ${target:-nothing}): no tag"
live=$(git ls-remote origin "refs/heads/$b" | awk -v r="refs/heads/$b" '$2 == r { print $1 }') || live=
[ "$target" = "$live" ] || die "origin/$b here is $target, but $b on origin is ${live:-not readable}: the fetch did not bring the newest $b (see git config remote.origin.fetch), or $b moved meanwhile. Fetch it, then run again. No tag"
# No tag goes backwards: no vX.Y.Z tag on origin may hold the commit already (be it, or come after it in history),
# whatever its version says. For a prerelease no prerelease tag may hold it either; a release may tag the commit of its
# prerelease (an rc that is released as it is).
if [ -n "$pre" ]; then printf '%s\n' "$alltags"; else printf '%s\n' "$tags"; fi | sed '/^$/d' >"$T/tags"
held=$(git tag -l --contains "$target" | grep -xF -f "$T/tags" | sort -t. -k1.2,1n -k2,2n -k3,3n | head -1 || true)
[ -z "$held" ] || die "$target is the commit of $held or an older one: no tag goes backwards. No tag"
if git rev-parse -q --verify "refs/tags/$v" >/dev/null; then
  die "a tag $v is in this checkout, but not on origin (made by hand?): look at it (git show $v), delete it (git tag -d $v), then run again"
fi
# The soak: with products.<name>.soak_days, soak_kinds and soak_evidence set, the evidence log must hold, for every
# kind, passed runs on that many distinct dates of the window that ends today, each on the commit to tag (soak_gate).
soak_gate() {
  sd=$(pkey soak_days ""); sk=$(pkey soak_kinds ""); se=$(pkey soak_evidence "")
  [ -n "$sd$sk$se" ] || return 0
  for k in soak_days soak_kinds soak_evidence; do
    [ -n "$(pkey "$k" "")" ] || die "products.$(product).$k is missing: a soak needs soak_days, soak_kinds and soak_evidence. No tag"
  done
  printf '%s' "$sd" | grep -qE '^[1-9][0-9]{0,2}$' || die "products.$(product).soak_days is a whole number of days from 1 to 999, not $sd. No tag"
  sf=$(notes_path "$se")
  [ -f "$sf" ] || die "no soak evidence log at $sf (products.$(product).soak_evidence): no tag"
  # One line per kind: "<kind> <distinct dates> <the dates, comma separated>"; the last line: "window <first> <today>".
  sr=$(awk -F'|' -v want="$sk" -v days="$sd" -v now="$(today)" -v target="$target" '
    function jdn(d,  y, m, a) { y = substr(d, 1, 4) + 0; m = substr(d, 6, 2) + 0; a = int((14 - m) / 12); y = y + 4800 - a; m = m + 12 * a - 3
      return substr(d, 9, 2) + int((153 * m + 2) / 5) + 365 * y + int(y / 4) - int(y / 100) + int(y / 400) - 32045 }
    function ymd(j,  a, b, c, d, e, m) { a = j + 32044; b = int((4 * a + 3) / 146097); c = a - int(146097 * b / 4); d = int((4 * c + 3) / 1461)
      e = c - int(1461 * d / 4); m = int((5 * e + 2) / 153)
      return sprintf("%04d-%02d-%02d", 100 * b + d - 4800 + int(m / 10), m + 3 - 12 * int(m / 10), e - int((153 * m + 2) / 5) + 1) }
    function trim(s) { gsub(/^[ \t`]+|[ \t`]+$/, "", s); return s }
    BEGIN { last = jdn(now); first = last - days + 1; nk = split(tolower(want), kinds, /[ ,]+/) }
    /^[ \t]*\|/ {
      d = trim($2); k = tolower(trim($3)); c = tolower(trim($4)); vd = tolower(trim($6))
      if (d !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ || vd != "pass") next
      if (c !~ /^[0-9a-f]+$/ || length(c) < 7 || index(target, c) != 1) next
      j = jdn(d); if (j < first || j > last || ymd(j) != d) next
      if (!seen[k, d]++) { n[k]++; dates[k] = dates[k] (dates[k] == "" ? "" : ",") d }
    }
    END { for (i = 1; i <= nk; i++) if (kinds[i] != "") print kinds[i], n[kinds[i]] + 0, (dates[kinds[i]] == "" ? "-" : dates[kinds[i]])
      print "window", ymd(first), now }' "$sf") || die "cannot read the soak evidence log $sf: no tag"
  win=$(printf '%s\n' "$sr" | awk '$1 == "window" { print $2 " to " $3 }')
  short=$(printf '%s\n' "$sr" | awk -v days="$sd" '$1 != "window" && $2 < days { printf "%s%s: %d of %d days%s", (n++ ? "; " : ""), $1, $2, days, ($3 == "-" ? "" : " (" $3 ")") }')
  [ -z "$short" ] || die "soak: too few passed runs on $target in $sf from $win: $short. A run counts once per date, only on its own date, only with verdict pass. No tag"
  say "soak: $sd days of $sk passed on $target ($win)"
}
soak_gate
# The kinds: with products.<name>.kind_evidence set, the evidence file must name each test kind 1 to 8 (and 9 with
# products.<name>.kind9 yes) on the commit to tag, with its evidence or an allowed exception (kind_gate).
kind_gate() {
  ke=$(pkey kind_evidence ""); k9=$(pkey kind9 no); kp=$(pkey part "")
  case $k9 in yes|no) ;; *) die "products.$(product).kind9 is yes or no, not $k9. No tag" ;; esac
  # The kinds each part leaves out (tests.md, "Which kinds a product part needs"); without part, kinds 5, 6 and 8 (kind 7 only with part library).
  case $kp in
    "") skip="5 6 8" ;; cli|cloud) skip="6" ;; web) skip="" ;; app) skip="8" ;; library) skip="5 7 9" ;;
    *) die "products.$(product).part is cli, cloud, web, app or library, not $kp. No tag" ;;
  esac
  [ -n "$ke" ] || { say "kinds: the kind gate is off (products.$(product).kind_evidence is not set)"; return 0; }
  # shellcheck disable=SC2088  # "~/" is matched as text on purpose
  case $ke in /*|"~/"*|..|../*|*/../*|*/..) die "products.$(product).kind_evidence is a path inside the repository or the notes, with no /, ~/ or .. in front or inside, not $ke. No tag" ;; esac
  top=$(git rev-parse --show-toplevel 2>/dev/null) || top=$PWD
  nd=$(notes_path .); nd=${nd%/.}
  kf=$top/$ke; [ -f "$kf" ] || kf=$nd/$ke
  [ -f "$kf" ] || die "no kind evidence file at $top/$ke or $nd/$ke (products.$(product).kind_evidence): no tag"
  last=8; [ "$k9" = no ] || last=9
  # The evidence cells that name a regular file (sh [ -f ], so a directory is no evidence), one per line, for awk.
  : >"$T/kind-files"
  awk -F"|" '/^[ \t]*\|/ { e = $4; gsub(/^[ \t`]+|[ \t`]+$/, "", e); if (e != "" && e !~ /^[\/~]/ && e !~ /[ \t]/) print e }' "$kf" | sort -u | while IFS= read -r e; do
    if [ -f "$top/$e" ] || [ -f "$nd/$e" ]; then printf '%s\n' "$e"; fi
  done >"$T/kind-files"
  # One line per kind that fails: "kind <n>: <why>".
  kr=$(awk -F'|' -v target="$target" -v last="$last" -v skip=" $skip " -v ff="$T/kind-files" '
    function trim(s) { gsub(/^[ \t`]+|[ \t`]+$/, "", s); return s }
    BEGIN { while ((getline l < ff) > 0) files[l] = 1; close(ff) }
    function isfile(p) { return p in files }
    function evidence(e) { return e ~ /^https?:\/\/[^ \t]+$/ || e ~ /^[0-9]+$/ || (e !~ /^[\/~]/ && e != "" && e !~ /[ \t]/ && isfile(e)) }
    # check <k> <evidence> <exception>: "" when the row covers the kind, else why not.
    function check(k, ev, ex) {
      if (ex == "not needed for this part") return index(skip, " " k " ") ? "" : "exception \"" ex "\" is not allowed for kind " k
      if (ex == "security release: mutation after") {
        if (k != 7) return "exception \"" ex "\" is not allowed for kind " k
        return evidence(ev) ? "" : "exception \"" ex "\" still needs evidence of the mutation run before the tag" }
      if (ex != "") return "exception \"" ex "\" is not allowed for kind " k
      if (ev == "") return "no evidence"
      return evidence(ev) ? "" : "evidence \"" ev "\" is no http(s) address, run id of digits or file that exists"
    }
    !/^[ \t]*\|/ { intable = 0; next }
    { h = tolower(trim($2)) "," tolower(trim($3)) "," tolower(trim($4)) "," tolower(trim($5)) }
    !intable { if (h == "kind,commit,evidence,exception" && NF == 6) intable = 1; next }
    {
      k = tolower(trim($2)); sub(/^kind[ \t]+/, "", k)
      if (k !~ /^[1-9]$/) next
      k += 0; c = tolower(trim($3))
      if (c != target) { if (!(k in why)) why[k] = "commit " (c == "" ? "empty" : c) " is not " target; next }
      r = check(k, trim($4), tolower(trim($5)))
      if (r == "") good[k]++; else { badr[k]++; why[k] = r }
    }
    END { for (i = 1; i <= last; i++) {
      if (good[i] && badr[i]) print "kind " i ": two rows on " target " disagree (" why[i] ")"
      else if (!good[i]) print "kind " i ": " (i in why ? why[i] : "no row") } }' "$kf") || die "cannot read the kind evidence file $kf: no tag"
  [ -z "$kr" ] || die "kinds: $kf does not cover $target: $(printf '%s\n' "$kr" | awk '{ printf "%s%s", (n++ ? "; " : ""), $0 }'). Each kind needs a row on the full commit with an http(s) address, a run id or a file that exists, or an allowed exception (\"not needed for this part\" for a kind the part leaves out, or for kind 7 \"security release: mutation after\" with evidence). No tag"
  say "kinds: 1 to $last covered on $target in $kf"
}
kind_gate
pin_warn
steps_gate
head_ci
workflows_gate
alerts_gate
[ "$mode" = tool ] || [ -z "$assets" ] || die "products.$(product).release_entry is workflow: the workflow attaches the assets, so name no asset files"
for f in $assets; do [ -f "$f" ] || die "no asset $f"; done
# The walk: with products.<name>.require_walk yes (the default) the tagged commit is the squash merge of a pull request
# ("(#n)" at the end of its subject, the merge commit GitHub names for it) whose head has a review that starts with
# "Verdict: ready" and records the walk on that head ("Walk: <the flows walked and the edge cases> on <head sha>"), by
# you or by a login with write access.
rw=$(pkey require_walk yes)
case $rw in yes|no) ;; *) die "products.$(product).require_walk is yes or no, not $rw" ;; esac
if [ "$rw" = yes ]; then
  # The way out of a refusal below, when no one pull request's walk covers what ships (docs/adopt.md).
  wout="a release is one pull request; if it was split over several, rebase the last pull request onto the others, walk it again on its new head, and post the review with that Walk line"
  wn=$(git log -1 --format=%s "$target" | sed -n 's/.*(#\([0-9][0-9]*\))$/\1/p')
  [ -n "$wn" ] || die "the head of $b ($target) is no squash merge of a pull request (no \"(#n)\" at the end of its subject), so no recorded walk can be read. $wout, then release the head land.sh merged; or set products.$(product).require_walk to no"
  wm=$(kit_gh pr view "$wn" -R "$R" --json mergeCommit -q .mergeCommit.oid) || wm=
  [ "$wm" = "$target" ] || die "pull request #$wn is not merged as $target (GitHub says: ${wm:-nothing}): no recorded walk can be read. $wout"
  wh=$(kit_gh pr view "$wn" -R "$R" --json headRefOid -q .headRefOid) || wh=
  printf '%s' "$wh" | grep -qE '^[0-9a-f]{40}([0-9a-f]{24})?$' || die "cannot read the head of pull request #$wn: no recorded walk can be read"
  # The walk covers the tagged code only when the merge holds the head and nothing else: the same tree.
  git cat-file -e "$wh^{commit}" 2>/dev/null || git fetch -q origin "$wh" 2>/dev/null ||
    die "cannot fetch the head $wh of pull request #$wn: no recorded walk can be read"
  [ "$(git rev-parse "$target^{tree}")" = "$(git rev-parse "$wh^{tree}")" ] ||
    die "the tagged commit $target holds changes the walked head $wh did not have (main moved before pull request #$wn merged). $wout"
  # One line per ready review on the head: its login and why its walk counts or not (walk_code_jq in lib.sh).
  # shellcheck disable=SC2016  # a jq filter, not a shell text
  wl=$(kit_gh api "repos/$R/pulls/$wn/reviews?per_page=100" --paginate -q '.[] | select(.commit_id == "'"$wh"'")
    | select((.body // "") | gsub("\r"; "") | (split("\n") | map(select(test("[^ ]"))) | .[0] // "" | test("^verdict: *ready$"; "i")))
    | "\(.user.login) \('"$(walk_code_jq "$wh")"')"') || die "cannot read the reviews of pull request #$wn"
  me=$(kit_login); ok=; why=
  while read -r l code; do
    [ -n "$l" ] || continue
    if [ "$l" != "$me" ]; then
      case $(kit_gh api "repos/$R/collaborators/$l/permission" -q .permission 2>/dev/null </dev/null) in admin|maintain|write) ;; *) continue ;; esac
    fi
    if [ "$code" = walk ]; then ok=1; break; fi
    [ -n "$why" ] || why=" (the ready review of $l: $(walk_reason "$code" "$wh"))"
  done <<EOF
$wl
EOF
  [ -n "$ok" ] || die "no ready review of pull request #$wn records the walk on its head $wh$why: post one with a line \"Walk: <the flows walked and the edge cases> on $wh\" (post-review.sh), or set products.$(product).require_walk to no. $wout"
fi
# The pre-tag check of the repository: scripts/pre-tag-check.sh in the commit to tag, run as
# "sh scripts/pre-tag-check.sh <version>" in a checkout of that commit (a detached worktree, removed after). It holds
# what only the repository knows, such as a version file that must name the new version: a tag that its own release
# workflow refuses later cannot be taken back (a module proxy keeps it). A check that fails stops the tag, with its
# output; a repository without one is said in one line.
pc=scripts/pre-tag-check.sh
if git cat-file -e "$target:$pc" 2>/dev/null; then
  git worktree add -q --detach "$T/pretag" "$target" 2>/dev/null || die "cannot check out $target to run $pc: no tag"
  pcr=0; pco=$(cd "$T/pretag" && sh "$pc" "$v" 2>&1) || pcr=$?
  git worktree remove --force "$T/pretag" 2>/dev/null || true
  [ "$pcr" = 0 ] || die "the pre-tag check $pc refused $v at $target (exit $pcr):
$pco
Fix it on $b first. No tag"
  say "the pre-tag check $pc passed for $v"
else
  say "no pre-tag check ($pc) in $target: none run"
fi
own_gate
# A reason nobody needed goes into no notes and no --finish command.
if [ -n "$wgate" ] && [ -z "$wgused" ]; then say "--without-gate was not needed: nothing of the release gate failed"; wgate=; fi
if [ "$dry" = 1 ]; then
  [ -z "$wol" ] || echo "dry-run: the notes written get the line: Not run: $(joined "$wol")"
  if [ "$mode" = workflow ]; then echo "dry-run: would tag $v at $target and wait for the release entry the workflow writes"
  else echo "dry-run: would tag $v at $target and write its release entry${pre:+, a prerelease,} with${assets:- no} assets"; fi
  exit 0
fi

# keep_checksums: a recovery text names checksums.txt, and $T goes with this run: a copy that stays, in $sums.
sums=
keep_checksums() {
  [ -s "$T/checksums.txt" ] || return 0
  _kd=$(mktemp -d "${TMPDIR:-/tmp}/kit-release-sums.XXXXXX") && cp "$T/checksums.txt" "$_kd/checksums.txt" && sums=$_kd/checksums.txt
}

files=
if [ -n "$assets" ]; then
  for f in $assets; do
    if command -v sha256sum >/dev/null 2>&1; then s=$(sha256sum "$f" | cut -d' ' -f1); else s=$(shasum -a 256 "$f" | cut -d' ' -f1); fi
    printf '%s  %s\n' "$s" "$(basename "$f")" >>"$T/checksums.txt"
  done
  files="$assets $T/checksums.txt"
fi
# The tag names the commit read above, or it goes before anything is pushed.
git tag -a "$v" -m "$v" "$target"
got=$(git rev-parse -q --verify "refs/tags/$v^{commit}" 2>/dev/null) || got=
if [ "$got" != "$target" ]; then
  git tag -d "$v" >/dev/null 2>&1 || true
  die "the new tag $v names ${got:-nothing}, not $target: it is deleted again and nothing was pushed"
fi
tagobj=$(git rev-parse "refs/tags/$v")
pushed() { [ "$(git ls-remote origin "refs/tags/$v" | awk -v r="refs/tags/$v" '$2 == r { print $1 }')" = "$tagobj" ]; }
# What the push prints is not read: the tag on origin, read back, decides and is said (tag_said).
# push_marked (lib.sh) names this one tag for the pre-push hook of install-hooks.sh.
said_stops
write_sure pushed push_marked "$tagobj" "refs/tags/$v" -q origin "refs/tags/$v" ||
  die "the tag $v could not be pushed (three tries, each read back). Delete it here (git tag -d $v) and run release.sh again"
tag_said
if [ "$mode" = workflow ]; then
  _n=0; wait_run
  check_release yes publish
  echo "tag $v at $target, release entry of the workflow read back"
else
  entry() { kit_gh release view "$v" -R "$R" --json tagName -q .tagName 2>/dev/null | grep -qx "$v"; }
  wol=$(joined "$wol"); notes_not_run "$wol"
  # shellcheck disable=SC2086  # the asset list is words on purpose
  write_sure entry kit_gh release create "$v" -R "$R" --title "$v" --notes-file "$nf" --verify-tag ${pre:+--prerelease} $files >/dev/null ||
    { keep_checksums; die "the release entry failed (three tries, each read back). Write the entry by hand${wol:+ (add the line \"Not run: $wol\" before the Rollback line of the notes first)}: gh release create $v -R $R --title $v --notes-file $shown --verify-tag${pre:+ --prerelease}$assets${sums:+ $sums}, then sh $kit_dir/release.sh $v --finish to mark the rows. Or, with the person's yes, take the tag back: git push origin :refs/tags/$v and git tag -d $v"; }
  read_again entry || die "the release entry of $v cannot be read back"
  # The entry may exist and still be half written (a create that stopped during the uploads leaves a draft): it is read
  # back published, titled with the tag, with every named file and checksums.txt. One that is not is not made again.
  isd=$(gh_read release view "$v" -R "$R" --json isDraft -q .isDraft) || isd=
  ttl=$(gh_read release view "$v" -R "$R" --json name -q .name) || ttl=
  gh_read -e release view "$v" -R "$R" --json assets -q '.assets[].name' >"$T/have" || : >"$T/have"
  missing=
  for f in $assets; do grep -qxF "$(basename "$f")" "$T/have" || missing="$missing $f"; done
  [ -z "$assets" ] || grep -qxF checksums.txt "$T/have" || missing="$missing checksums.txt"
  if [ "$isd" != false ] || [ "$ttl" != "$v" ] || [ -n "$missing" ]; then
    keep_checksums
    # The files to upload: the checksum file at the place it was kept (it is the last one missing).
    up=$missing; case $up in *" checksums.txt") up="${up% checksums.txt} ${sums:-checksums.txt}" ;; esac
    die "the release entry of $v is not complete (draft: ${isd:-not readable}, title: ${ttl:-not readable}, missing:${missing:- nothing}): it is not written again. Finish it by hand:${missing:+ gh release upload $v -R $R$up --clobber;} gh release edit $v -R $R --title $v --draft=false; then sh $kit_dir/release.sh $v --finish"
  fi
  check_kind
  echo "tag $v at $target, release entry written$( [ -z "$assets" ] || echo ", with checksums.txt")"
fi
mark_rows
