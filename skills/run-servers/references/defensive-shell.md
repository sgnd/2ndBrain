# Defensive shell scripts

Read this when you write or review a Bash script that will run unattended (cron, timer, CI, a deploy) or with privileges. A script runs the same way every time and nobody is watching; it must fail loudly, clean up after itself, and be hard to point at the wrong target.

Use Bash for scripts that need arrays, `[[ ]]` or traps. For small portable scripts use POSIX `sh` and drop the Bash-only parts. Check scripts with `shellcheck` if it is installed; if it is not, adding it follows the install rule in `SKILL.md`: show the exact command with the pinned version, and run it when the person gave that exact command with a pinned version, or says yes to the one shown, without asking again.

## 1. Checklist for every script

1. `#!/usr/bin/env bash` and `set -Eeuo pipefail`. Know what each flag does (section 2).
2. Quote every expansion: `"$var"`, `"${arr[@]}"`.
3. Required variables fail early: `: "${BACKUP_DIR:?set BACKUP_DIR}"`.
4. Temporary files come from `mktemp`, and a `trap ... EXIT` removes them.
5. A dry run is the default for anything that deletes, moves, restarts or edits; the real action needs `--apply`.
6. Deleting is guarded: the path is checked to be under an expected base, and non-empty (section 5).
7. Writes to important files are atomic: write a temporary file in the same directory, then `mv`.
8. Only one copy runs at a time (`flock`, section 7).
9. Secrets come from a file or the environment of a service, never from arguments, and never appear in logs or `set -x` output.
10. Logging goes to stderr with a UTC timestamp; exit codes mean something (0 ok, non-zero failure).
11. The script is idempotent: a second run changes nothing that is already right.
12. It was tested with a failing command in the middle and with an empty or odd input.

## 2. Strict mode and its limits

```bash
#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'
```

| Flag | Effect | Where it surprises |
|---|---|---|
| `-e` | Exit when a command fails | Not triggered inside `if`, `while`, `&&` and `\|\|` lists, or for commands whose status is tested. A function called in `if f; then` runs with `-e` off. |
| `-u` | Unset variable is an error | Empty arrays with `"${arr[@]}"` fail on Bash 3.2 (macOS system Bash); use `${arr[@]+"${arr[@]}"}` there |
| `-o pipefail` | A pipeline fails if any stage fails | `grep` finding nothing returns 1 and now fails the pipe: use `{ grep ... \|\| true; }` where no match is fine |
| `-E` | ERR trap is inherited by functions | Needed for `trap ... ERR` to fire inside functions |

Known gaps:

- `local x=$(cmd)` hides the exit status of `cmd`. Write `local x; x=$(cmd)`.
- `cmd || true` swallows a failure on purpose: comment why.
- `set -e` is a safety net, not error handling. Check results that matter explicitly.

## 3. Cleanup and traps

```bash
tmp=""
cleanup() {
  if [[ -n "$tmp" && -d "$tmp" ]]; then rm -rf -- "$tmp"; fi
}
trap cleanup EXIT
trap 'echo "error at line $LINENO" >&2' ERR
trap 'exit 130' INT
trap 'exit 143' TERM

tmp=$(mktemp -d)
```

- `EXIT` runs on normal exit and on exit after a signal handled as above, so one cleanup function covers all.
- Set the variable first (`tmp=""`) so the trap never sees an unset variable under `-u`.
- `rm -rf -- "$tmp"` in a cleanup is acceptable because `tmp` came from `mktemp`; the guard `[[ -n ... && -d ... ]]` stays.
- Never build a temp path by hand (`/tmp/myscript.$$`): predictable names are attack material when the script runs as root. Use `mktemp`.

## 4. Arguments, input, output

```bash
usage() { printf 'Usage: %s [--apply] [--dir DIR]\n' "${0##*/}" >&2; exit "${1:-2}"; }

apply=false dir=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --apply) apply=true; shift ;;
    --dir)   [[ $# -ge 2 ]] || usage; dir=$2; shift 2 ;;
    -h|--help) usage 0 ;;
    --) shift; break ;;
    *) printf 'unknown option: %s\n' "$1" >&2; usage ;;
  esac
done
[[ -n "$dir" ]] || usage
```

- Use `printf` for output; `echo` varies with options and escapes.
- Put `--` before positional arguments that may start with `-`: `rm -- "$file"`.
- Read lines with `while IFS= read -r line`. Read file names NUL-delimited: `find ... -print0 | while IFS= read -r -d '' f`.
- Do not parse `ls`. Do not use `eval`. Do not put untrusted text into a command string; pass it as separate arguments (arrays hold arguments).
- Check commands exist: `command -v jq >/dev/null || { echo "jq missing" >&2; exit 1; }` (prefer `command -v` to `which`).
- Logging helper:

```bash
log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" >&2; }
```

## 5. Dry run and safe deletion

```bash
run() {
  if "$apply"; then
    "$@"
  else
    printf '[dry run] %q ' "$@" >&2; printf '\n' >&2
  fi
}
```

Use `run cp ...`, `run mv ...`, `run systemctl restart ...`. The default does nothing but show what would happen.

A delete helper that refuses to act outside an expected base (the base is a path you chose, not user input):

```bash
safe_rm_dir() {
  [[ $# -eq 2 && -n "$1" && -n "$2" ]] || { echo "usage: safe_rm_dir DIR BASE" >&2; return 2; }
  local dir=$1 base=$2 dir_real base_real
  [[ -d "$dir" && ! -L "${dir%/}" ]] || { echo "not a real directory: $dir" >&2; return 1; }
  dir_real=$(CDPATH= cd -P -- "$dir" && pwd -P) || return 1
  base_real=$(CDPATH= cd -P -- "$base" && pwd -P) || return 1
  case "$dir_real/" in
    "$base_real"/?*) ;;                                     # strictly inside the base
    *) echo "refusing: $dir_real is not inside $base_real" >&2; return 1 ;;
  esac
  case "$(pwd -P)/" in
    "$dir_real"/*) echo "refusing: current directory is inside the target" >&2; return 1 ;;
  esac
  run rm -rf -- "$dir_real"
}
```

Other rules for deletion:

- `rm -rf "$VAR/"`: write `"${VAR:?}"` so an empty variable is an error.
- Selection by age (`find -mtime +7 -delete`) is run first as `-print` and counted. See `backups-and-restore.md` for why a retention job must keep a minimum count.
- No glob deletes on user input. No `rm -rf /` guard is a substitute for a base check.

## 6. Atomic writes and idempotence

```bash
target=/path/to/file
tmpfile=$(mktemp "$(dirname -- "$target")/.tmp.XXXXXX") || exit 1
trap 'rm -f -- "$tmpfile"' EXIT
some_command >"$tmpfile"                     # with set -e a failing producer stops here, before the rename
chmod --reference="$target" -- "$tmpfile" 2>/dev/null || true     # GNU; keeps the old mode (mktemp makes 0600)
chown --reference="$target" -- "$tmpfile" 2>/dev/null || true     # GNU; needs root to change the owner
mv -- "$tmpfile" "$target"
```

The producer writes into the temporary file directly, and the rename happens only when it succeeded. Do not feed the file from a pipe (`some_command | cat > tmp && mv`): when the producer fails halfway the `cat` still succeeds, and the half-written output replaces the target (`pipefail` reports the failure only after the `mv` has run). The temporary file is in the target's directory so `mv` is a rename on one filesystem, which is atomic: a reader sees the old file or the new, never half of one. On macOS, copy the mode and owner with `stat` and `chmod`/`chown` instead.

Idempotent actions check state first: `[[ -d "$d" ]] || mkdir -p "$d"`, `grep -qxF "$line" "$file" || printf '%s\n' "$line" >>"$file"`. A script that is safe to run twice is safe to retry after a failure.

## 7. One at a time, and child processes

```bash
exec 9>"/var/lock/myjob.lock"
flock -n 9 || { echo "already running" >&2; exit 0; }
```

`flock` is Linux. On macOS use a `mkdir` lock (atomic) and remove it in the trap.

When the script starts background jobs, record their PIDs and stop only those on exit:

```bash
pids=()
cleanup_children() {
  local pid
  for pid in ${pids[@]+"${pids[@]}"}; do kill -TERM "$pid" 2>/dev/null || true; done
  for pid in ${pids[@]+"${pids[@]}"}; do wait "$pid" 2>/dev/null || true; done
}
trap cleanup_children EXIT
worker_a & pids+=($!)
worker_b & pids+=($!)
status=0
for pid in "${pids[@]}"; do wait "$pid" || status=$?; done
exit "$status"
```

Stop your own PIDs. Do not use `pkill` with a name pattern: it can match processes that belong to someone else.

## 8. Secrets in scripts

- Read from a file with mode 0600: `read -r token <"$TOKEN_FILE"`. Do not `export` it for the whole script if one command needs it: `TOKEN=$token cmd`.
- Never `set -x` around a block that handles a secret. If tracing is needed, turn it off with `set +x` before and on after.
- Passwords on a command line (`-p"$pass"`, `--password=...`) are visible in `ps`. Use the tool's option file, a password file or stdin.
- Do not print a secret in an error message. Print its name.

## 9. Testing a script

- Run `bash -n script.sh` (syntax) and `shellcheck script.sh` if present.
- Run the dry run on the real host or on a copy before the real run.
- Run once with a command that fails halfway (rename a binary, make a directory read-only) to see the cleanup and exit status.
- Run twice to confirm it is idempotent.
- Run with an empty variable, a name with spaces, a name starting with `-`, and an empty directory.

## 10. Common mistakes

| Mistake | Effect | Fix |
|---|---|---|
| Unquoted `$var` | Word splitting, globbing | Quote |
| `cd dir; rm *` | Deletes in the wrong place if `cd` fails | `cd dir \|\| exit 1` or work with absolute paths |
| `for f in $(ls)` | Breaks on spaces and newlines | `for f in ./*` or `find -print0` |
| `[ $x = y ]` | Syntax error when `x` is empty | `[[ "$x" == y ]]` |
| `echo "$text" \| sha256sum` | The added newline changes the hash | `printf %s "$text" \| sha256sum` |
| `cmd \| while read` setting variables | Variables set in a subshell vanish | `while read ...; done < <(cmd)` or `mapfile` |
| `date` in file names without UTC | Collisions at DST change, confusing order | `date -u +%Y%m%dT%H%M%SZ` |
| `sudo` inside scripts | Hidden privilege use, prompts | Run the script with the needed rights, and say so |
| Cron has no PATH or environment | "Works by hand, fails in cron" | Set `PATH` in the script; use absolute paths |
