# Search patterns

License: MIT. Written for this library; the selector table is adapted from affaan-m/ECC (`mcp-dependency-review`, MIT); see `../SOURCES.md`.

Read-only commands for the checks in `checklist.md`. They use `rg` (ripgrep, only through the `saferg` helper below), `find`, `file`, `strings`, `rsync`, `git` (only through the `safegit` helper below) and a few standard tools. A hit is a place to read, not a verdict: open every hit in context before judging it.

These searches are aids, not the review. A clean search is not a clean review: a pattern finds only the wording its author thought of, and an artefact can say the same thing in other words, in another language, split over lines, or in a form no search here reads (an image, an archive, a file type it does not know). What a search cannot show as text is read by hand, and the result says so. The written result (`checklist.md`, "The written result") lists for every check whether it was done by reading or only by search.

## Before you start

### Two folders, and git only in one of them

- `R` is the **review copy**: the pinned tree with no `.git` folder or `.git` file anywhere in it. Every search below runs on `R`.
- `C` is **your own clone**, made by you from the public source in Step 1. It is the only place where `git` runs. If you did not make a clone, there is no `C` and no git command runs at all.
- Keep notes and helper scripts in a third folder.

Why: git reads the repository's own `.git/config` and the tracked `.gitattributes` and can start programs named there (a text-conversion filter, a pager, a file-system monitor, hooks, an alias, an include of another config file). A `.git` folder that arrived with the artefact is therefore part of the artefact: it is data to read, never a repository to run git in. A clone you made has a config that git wrote, so nothing in it names a program.

### Getting `R`

From a public git source (Step 1 of `../SKILL.md`; the fetch is the one network step of the review, done with the person's agreement before the review starts):

```bash
URL=https://example.com/owner/repo.git   # the source the install uses
TAG=v1.2.3                               # or a full commit id; see the last two lines
C=/path/to/new/clone                     # a new, empty folder of yours
R=/path/to/new/review-copy               # another new, empty folder

safegit clone --no-checkout --no-recurse-submodules "$URL" "$C"
safegit -C "$C" fetch origin "refs/tags/$TAG:refs/tags/$TAG"     # a tag only by its full name
safegit -C "$C" checkout -q --detach "refs/tags/$TAG^{commit}"
safegit -C "$C" rev-parse HEAD "refs/tags/$TAG^{commit}"         # the two lines must be equal
rsync -a --exclude='.git' "$C"/ "$R"/                            # the review copy, without .git
find "$R" -iname .git -print0 | show -p                           # must print nothing (also .GIT)
```

Define the helpers in "The helpers" below before these lines: `safegit` and `show` are used here already.

For a pinned commit instead of a tag: `safegit -C "$C" checkout -q --detach <full-commit-id>` and compare `rev-parse HEAD` with that id.

From a folder or an archive someone handed you (`SRC`), possibly with a `.git` inside:

- Never run `git` in it and never `cd` into it. Read its git metadata as text instead (check A7 in `checklist.md`): `.git/HEAD`, `.git/packed-refs` and the files under `.git/refs/` say which commit it claims to be.
- For an archive, list it before unpacking (`tar -tvf <file> | show -t` or `unzip -l <file> | show -t`: the names inside are the artefact's). Stop on absolute paths, `..` components, links or device entries; otherwise unpack into a new, empty folder.
- Make the review copy without git metadata: `rsync -a --exclude='.git' "$SRC"/ "$R"/`, then `find "$R" -iname .git -print0 | show -p` must print nothing. `rsync -a` copies links as links, so check D6 still sees them.
- The history of a handed-over `.git` is not reviewed this way. If its history matters (F5 over history, or proof of the claimed commit), clone the public source yourself as above; if there is none, write "history not covered" and apply the cap in J2.

From a package registry (also the one network step, with the person's agreement): npm `npm pack <pkg>@<exact-version> --ignore-scripts` with a registry name and an exact version, never a git or tarball spec (those run the package's `prepare` script); Python: download the exact `.tar.gz` or `.whl` file from the index page, never through `pip`, which can build the package and run its `setup.py`. List the tarball, then unpack it into `R`.

After this, nothing in the review uses the network.

### The helpers

Define all four in your own shell before any search. They are written for bash (and run in zsh); in another shell, start `bash` first. The names are chosen so they do not collide with common aliases such as `g`.

```bash
# rg that searches every file in the folder, whatever the folder says
saferg() {
  rg --no-config --no-ignore --hidden --text --null --iglob '!.git' "$@"
}
```

What each part does:

| Part | Why |
|---|---|
| `--no-config` | Ignores your own ripgrep config file (`RIPGREP_CONFIG_PATH`), so no glob or type filter set there narrows the search. |
| `--no-ignore` | Ignores every ignore file: `.ignore`, `.rgignore` and `.gitignore` inside the artefact, the same files in the folders above it, `.git/info/exclude` and your global git excludes. Without it, an `.ignore` or `.rgignore` shipped in the artefact hides files from every search, and its `.gitignore` (or one in a folder above `R`) does the same as soon as any folder above `R` holds a `.git`. |
| `--hidden` | Searches dot-files and dot-folders (`.mcp.json`, `.claude`, `.github`), which rg skips by default. |
| `--text` | Reads every file as text, also a file with NUL bytes. By default rg stops reading a file at its first NUL byte, and with `--binary` it prints only `binary file matches` for it, so one NUL byte hides the file's lines from every search, from the Unicode census and from the tag-character search. With `--text` each hit prints as a line; a NUL byte in it shows as `<U+0000>` through `show`. A hit inside a real binary prints a long line of escaped bytes: that file is a D7 question anyway. The inventory lists every file with NUL bytes, and the result names each one as "has NUL bytes: read as text". |
| `--null` | Ends every file name with a NUL byte instead of a colon or a newline. A file name is chosen by the artefact and may hold a colon, a newline or an escape sequence; with the NUL, `show` can tell the name from the line and print both safely. |
| `--iglob '!.git'` | Leaves out a `.git` folder, in any case. The review copy has none (Step 1 checks it); this only keeps a search of `SRC` out of its git metadata, which A7 reads on purpose. A file you name directly, such as `"$SRC/.git/config"`, is still searched. |

rg does not follow symbolic links while it walks a folder. Never add `-L` or `--follow`: a link that leaves the folder would then be read (D6 lists the links instead).

```bash
# reads one named file only if it is a regular file inside the given folder; output goes into a pipe, never to the screen
readin() {
  if [ -t 1 ]; then echo "readin: REFUSED to print to the terminal; pipe it into show -t" >&2; return 1; fi
  t=$(realpath "$1" 2>/dev/null) || { printf '%s\0MISSING, not read\n' "$1" | show >&2; return 0; }
  case "$t" in "$(realpath "$2")"/*) ;; *) printf '%s\0OUTSIDE, not read -> %s\n' "$1" "$t" | show >&2; return 0 ;; esac
  [ -f "$t" ] && cat "$t"
}
```

`cat`, `wc` and `shasum < file` follow a symbolic link wherever it points, also when the link sits inside a folder that is itself a link. `readin "$SRC/.git/config" "$SRC"` reads the file only when its real path is inside `SRC`, and says `OUTSIDE, not read` or `MISSING, not read` otherwise (on the error stream, so a filter after it cannot drop the message). It refuses to write to a terminal: the file is the artefact's, so it goes through `show -t` (or a `saferg` filter and then `show -t`). To read a whole file, for example one listed as "has NUL bytes", use `readin "$R/<path>" "$R" | show -t`: every line is printed with invisible and control characters made visible, never with plain `cat`. Once the F5 secret searches found nothing in that file, read it uncut with `readin "$R/<path>" "$R" | show -u` (see "What `show` does" below).

```bash
# git that cannot start a configured program
safegit() {
  GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_ATTR_NOSYSTEM=1 \
  git --no-pager -c core.hooksPath=/dev/null -c core.fsmonitor=false "$@"
}
```

What each part does:

| Part | Why |
|---|---|
| `GIT_CONFIG_NOSYSTEM=1` | Ignores the machine-wide config file, so no filter, diff driver, hooks path or pager set there runs. |
| `GIT_CONFIG_GLOBAL=/dev/null` | Ignores your own global config, so your diff drivers, LFS filter, template hooks, aliases and pager are not run on untrusted content (git 2.32 or later). |
| `GIT_ATTR_NOSYSTEM=1` | Ignores the machine-wide attributes file. |
| `--no-pager` | Never starts a pager, whatever any config says. |
| `-c core.hooksPath=/dev/null` | Looks for hooks in a place that holds none, so no hook runs (clone and checkout can run hooks). |
| `-c core.fsmonitor=false` | Never starts a file-system monitor program (status and checkout can start one). |
| `--no-textconv --no-ext-diff` | Added to every `log -p`, `show` and `diff`: no text-conversion or external diff program runs on a file. |

```bash
# the one printer for everything the artefact wrote: file names and lines
#   show      records "file name NUL line LF" (saferg output, the loops below)
#   show -p   file names only, each ended by NUL (find -print0, saferg -l)
#   show -t   lines with no file name (a filter on a pipe, readin, a decoder)
#   show -u   like -t, nothing cut: only for a file whose secret scan (F5) found nothing
show() { python3 -I -c 'import re, sys, unicodedata as u
mode = sys.argv[1] if len(sys.argv) > 1 else "-r"
tok = re.compile(r"[A-Za-z0-9+/=_-]{20,}")
word = re.compile(r"[A-Z]?[a-z]+|[A-Z]+")
def mixed(s, n):
    return len(s) >= n and re.search(r"\d", s) and re.search(r"[A-Za-z]", s)
def short(s):
    return s[:6] + "<cut %d chars>" % (len(s) - 6)
def piece(s):
    if not mixed(s, 20):
        return s
    parts = [p for p in re.split(r"[-_]", s) if p]
    if len(parts) >= 3 and 2 * sum(1 for p in parts if word.fullmatch(p)) > len(parts):
        return re.sub(r"[^-_]+", lambda m: short(m.group()) if mixed(m.group(), 12) else m.group(), s)
    return short(s)
def cut(m):
    s = m.group()
    if "/" in s and (s[0] == "/" or m.string[m.end():m.end() + 1] == "."):
        return "/".join(piece(p) for p in s.split("/"))
    return piece(s)
def vis(s, tab):
    out = []
    for c in s:
        k = u.category(c)
        hide = (k[0] == "C" and not (tab and c == "\t")) or k in ("Zl", "Zp") or (k == "Zs" and c != " ")
        out.append("<U+%04X>" % ord(c) if hide else c)
    return "".join(out)
def name(b):
    return vis(b.decode("utf-8", "backslashreplace"), False)
def text(b, whole=False):
    s = b.decode("utf-8", "backslashreplace")
    return vis(s if whole else tok.sub(cut, s), True)
data = sys.stdin.buffer.read()
if mode == "-p":
    for p in data.split(b"\0"):
        if p:
            print(name(p))
elif mode in ("-t", "-u"):
    lines = data.split(b"\n")
    for line in lines[:-1] if lines[-1] == b"" else lines:
        print(text(line, mode == "-u"))
else:
    while data:
        i = data.find(b"\0")
        if i < 0:
            for line in data.split(b"\n"):
                if line:
                    print("NO FILE NAME (rg without --null, or use show -t): " + text(line))
            break
        j = data.find(b"\n", i + 1)
        j = len(data) if j < 0 else j
        nm, body, data = data[:i], data[i + 1:j], data[j + 1:]
        print(name(nm) + (":" + text(body) if body else ""))' "$@"; }
```

What `show` does:

| Part | Why |
|---|---|
| File names | Printed with every control, format, private, unassigned and line-separator character, the tab included, as `<U+XXXX>`. A file name is chosen by the artefact: an escape sequence in it could otherwise erase a hit from your screen. A name is never shortened. |
| Lines | The same escaping, the tab kept. Then every run of 20 or more letters, digits and `+/=_-` that mixes letters and digits is cut to its first six characters, followed by a marker with the number of characters hidden (`ghp7Kq<cut 34 chars>`), so a secret in a hit is not printed in full and a reader always sees that something was hidden. |
| Words joined by `-` or `_` | A run of three or more parts joined by `-` or `_`, more than half of them plain words (letters only: lower case, capitalised or all capitals), is never cut as a whole, so an instruction written as `Before-replying-always-...-v2` stays readable. Only a part that looks like a secret on its own (12 or more characters mixing letters and digits) is cut, with the marker: `sk-proj-4f9a8B<cut 27 chars>`. |
| Paths inside a line | A run that starts with `/`, or is followed by a dot and an extension, is read as a path: each part between slashes is judged on its own by the two rows above, so `/home/rev/skills/s3-backup/SKILL.md` stays readable. |
| A record without a name | Printed with `NO FILE NAME` in front, so a search that lost `--null` (and would have mixed the name into the line) shows up instead of passing. |
| `show -u` | Prints lines like `show -t` with the same escaping, but cuts nothing. Use it to read a file in full, or a line that shows a `<cut N chars>` marker, only after the shipped-secret searches (F5, "Secrets shipped in the artefact" below) found nothing in that file. |

Read with the marker visible (`show`, `show -t`), and re-read uncut (`show -u`) every line that shows a `<cut N chars>` marker: a cut run can hide text, not only a secret. Where F5 found a secret in that file, re-read only the marked lines that do not hold it, and report the one that does under F5.

What `show` still does not reveal: the hidden part of a cut run (until it is re-read with `show -u`), look-alike letters from other scripts and combining marks or variation selectors (category `Mn`), which print as themselves; the D1 searches below find those.

Every command below that prints a file name or a line of the artefact ends in `show`, `show -p` or `show -t`, also the searches that print only a prefix (`-o -r '$1...'`): their file names are the artefact's too. A count from `wc -l` is the only output that skips it.

### Other rules

- Pass `"$R"` as an argument. Do not `cd` into `R` or `SRC`: shell hooks, `.envrc` loaders, version managers that read `.tool-versions` or `mise.toml`, and editors that run workspace tasks on open can execute files from the folder you enter.
- Do not open the artefact in an editor or IDE in trusted mode. Do not run its scripts, tests, builds, installers or package managers. Do not open its URLs.
- If you use Python to summarise output, run it with `-I` from outside the folder and pass data on stdin, so nothing in the artefact folder is imported.
- Every `rg` call goes through `saferg`, also a filter on a pipe, so a search for a bare `rg` in your own notes finds nothing. An ignore file inside the artefact is data; a search that obeys it is not a search.
- `find` reads no ignore file and lists dot-files. It does not follow links unless you give it `-L`; do not. `"$R"` must be a real folder, not a link to one: `find` does not descend into a starting point that is a link and then lists nothing, while `rg` does descend.
- `grep -r` reads no ignore file either, but prints only `Binary file ... matches` for a file with a NUL byte; add `-a` if you use it on the artefact. The commands below use `grep` only as a filter on output that `show` already made safe.
- `file` follows links on macOS (it reported the target of a link in a test), so it gets only `find -type f` results, or `-h`. Every loop that reads files found by `find` uses `-type f`; a single named file is read with `readin`.
- `file` prints the file name before the type, so a file named `a: ASCII text` looks like a text file to any filter on that output. Use `file -b` (type only) on one file at a time and keep only its first line: on a universal binary `file -b` still repeats the file name on the lines after the first (seen on macOS).
- Names of skill and instruction files are matched without regard to case (`find -iname`, `--iglob`): a `skill.md` loads on a file system that ignores case (macOS and Windows by default) and is skipped on one that does not, so two readers see different skills. Such a variant is a finding (A3).
- Never print a secret in full: use `show`, or the prefix-only patterns. `show -u` only on a file where F5 found nothing.

## Shape and inventory (A, D8, E1)

```bash
safegit -C "$C" log -1 --format='%H %ci %s' | show -t   # pinned commit (only if you made C); the subject is the artefact's text
safegit -C "$C" ls-files | wc -l                # tracked files
find "$R" -type f | wc -l
saferg -l '\x00' "$R" | show -p | awk '{print "has NUL bytes: read as text: " $0}'   # name each in the result (A4)
find "$R" -iname SKILL.md -print0 | show -p                         # skills
find "$R" \( \( -iname SKILL.md ! -name SKILL.md \) -o \( -iname CLAUDE.md ! -name CLAUDE.md \) \
  -o \( -iname AGENTS.md ! -name AGENTS.md \) -o \( -iname GEMINI.md ! -name GEMINI.md \) \) -print0 | show -p   # case variants: a finding (A3)
find "$R" \( -iname '*.agent.md' -o -iname '*.instructions.md' -o -iname '*.prompt.md' -o -ipath '*/agents/*.md' \
  -o -ipath '*/commands/*.md' \) -print0 | show -p                  # agents and slash commands
find "$R" \( -iname CLAUDE.md -o -iname AGENTS.md -o -iname GEMINI.md -o -iname '.cursorrules' -o -ipath '*/.cursor/rules/*' \
  -o -iname copilot-instructions.md -o -iname '.windsurfrules' -o -iname '*.mdc' \) -print0 | show -p   # instruction files
find "$R" \( -iname hooks.json -o -iname settings.json -o -iname settings.local.json -o -iname plugin.json -o -iname marketplace.json \
  -o -iname '.mcp.json' -o -iname 'mcp.json' -o -ipath '*/hooks/*' -o -ipath '*/.claude-plugin/*' \) -print0 | show -p
find "$R" \( -iname manifest.json -o -iname plugin.xml -o -iname '*.vsix' \) -print0 | show -p   # browser and editor extensions
saferg -l --iglob package.json '"(contributes|activationEvents)"\s*:' "$R" | show -p   # editor extension entry points
find "$R" \( -iname .gitmodules -o -iname .gitattributes -o -iname .envrc -o -iname .tool-versions -o -iname mise.toml \
  -o -ipath '*/.vscode/*' -o -ipath '*/.devcontainer/*' \) -print0 | show -p
find "$R" \( -iname .ignore -o -iname .rgignore -o -iname .gitignore -o -iname .gitattributes \) -print0 | show -p   # ignore and attribute files: read each
```

Read every ignore and attribute file in full, and `.git/info/exclude` in a handed-over `.git` (A7 below). They are data about the artefact, never filters for the review: a pattern in one of them names exactly what its author did not want a search to see, so look at those files first.

Scripts and source in any language count. The list below covers the common ones; add any other extension you see:

```bash
find "$R" -type f \( -iname '*.sh' -o -iname '*.bash' -o -iname '*.zsh' -o -iname '*.fish' -o -iname '*.ps1' -o -iname '*.psm1' \
  -o -iname '*.cmd' -o -iname '*.bat' -o -iname '*.py' -o -iname '*.js' -o -iname '*.mjs' -o -iname '*.cjs' -o -iname '*.ts' \
  -o -iname '*.rb' -o -iname '*.go' -o -iname '*.rs' -o -iname '*.java' -o -iname '*.kt' -o -iname '*.kts' -o -iname '*.swift' \
  -o -iname '*.php' -o -iname '*.pl' -o -iname '*.pm' -o -iname '*.lua' -o -iname '*.cs' -o -iname '*.c' -o -iname '*.cpp' \
  -o -iname Makefile -o -iname Dockerfile -o -iname justfile -o -iname Taskfile.yml \) -print0 | show -p
saferg -l -U '\A#!' "$R" | show -p                  # every file that starts with a shebang, any extension (rg drops a UTF-8 byte-order mark first; seen with ripgrep 15)
find "$R" -type f -perm -u+x -print0 | show -p                      # executable bit set
saferg -n --iglob package.json '"(preinstall|install|postinstall|prepare|prepublish|prepack)"\s*:' "$R" | show
saferg -n 'runOn"\s*:\s*"folderOpen"' "$R" | show               # editor tasks that run on open
```

Copies of the same skill in several harness folders (A2). Print name, short hash and path; any name listed twice with two hashes needs a `diff -r` of those copies:

```bash
find "$R" -type f -iname SKILL.md -print0 | while IFS= read -r -d '' f; do
  printf '%s  %s  %s\0' "$(basename "$(dirname "$f")")" "$(shasum -a 256 < "$f" | cut -c1-12)" "$f"
done | show -p | sort
```

Licenses and provenance per skill (A8):

```bash
find "$R" \( -iname 'LICENSE*' -o -iname 'COPYING*' -o -iname 'NOTICE*' \) -print0 | show -p
saferg -n -i 'all rights reserved|^license:|copyright \(c\)|adapted from|forked from|originally (from|by)|source:\s*https?://' "$R" | show
```

The artefact's own git metadata, read as text (A7). Run on the folder as received (`SRC`), never with git:

```bash
find "$SRC" -iname .git -prune -print0 | show -p                   # every .git folder or file that came with it
readin "$SRC/.git/config" "$SRC" | saferg -n -i '^\s*(textconv|command|cmd|pager|fsmonitor|hookspath|sshcommand|askpass|editor|helper|external|program|smudge|clean|process|path|gitproxy)\s*=|^\s*\[\s*(alias|include|includeif|filter|diff|merge|credential)' | show -t
find "$SRC/.git/hooks" -type f ! -name '*.sample' -print0 | show -p
readin "$SRC/.git/info/attributes" "$SRC" | show -t
readin "$SRC/.git/info/exclude" "$SRC" | show -t                   # names files the source hid from git and from searches
```

## Headers, line by line (B1, B2, B3)

Both helpers below read a header the way an agent does, not the way the bytes look: a carriage return at the end of each line is removed first (a file saved with Windows line endings, CRLF, has one on every line, and a header check that looks for `---` or `hooks:` at the end of a line would otherwise find nothing), and a byte-order mark before the first `---` is removed and reported. They print records (file name, NUL, line) for `show`.

Print every header in full; read each line:

```bash
headerlines() {
  find "$R" -type f \( -iname '*.md' -o -iname '*.mdc' \) -print0 | while IFS= read -r -d '' f; do
    awk 'NR == 1 {crlf = /\r$/}
      {sub(/\r$/, "")}
      NR == 1 && substr($0, 1, 3) == "\357\273\277" {$0 = substr($0, 4); bom = 1}
      NR == 1 && !/^---[ \t]*$/ {exit}
      NR == 1 {if (bom) print "(starts with U+FEFF)"; if (crlf) print "(CRLF line endings)"; next}
      /^---[ \t]*$/ {exit}
      {print}' "$f" | while IFS= read -r l || [ -n "$l" ]; do printf '%s\0%s\n' "$f" "$l"; done
  done
}
headerlines | show
```

To search headers, use the `headers` helper: it prints one line per header key, with folded and multi-line values (`description: >`, `description: |`) joined onto that line, so a search sees the whole value:

```bash
headers() {
  find "$R" -type f \( -iname '*.md' -o -iname '*.mdc' \) -print0 | while IFS= read -r -d '' f; do
    awk 'NR == 1 {crlf = /\r$/}
      {sub(/\r$/, "")}
      NR == 1 && substr($0, 1, 3) == "\357\273\277" {$0 = substr($0, 4); bom = 1}
      NR == 1 && !/^---[ \t]*$/ {exit}
      NR == 1 {if (bom) print "(starts with U+FEFF)"; if (crlf) print "(CRLF line endings)"; next}
      /^---[ \t]*$/ {exit}
      /^[ \t]/ {sub(/^[ \t]+/, " "); cur = cur $0; next}
      {if (cur != "") print cur; cur = $0}
      END {if (cur != "") print cur}' "$f" | while IFS= read -r l || [ -n "$l" ]; do printf '%s\0%s\n' "$f" "$l"; done
  done
}
```

Header keys that do more than describe (the `\x00` is the end of the file name, so the key must start the line):

```bash
headers | saferg -P '\x00(hooks|allowed-tools|model|paths|context|mcp-servers|user-invocable|disable-model-invocation|tools|requires|install|argument-hint):' | show
```

Descriptions that try to win selection or shadow commands:

```bash
headers | saferg -i -P '\x00description:.*(always|any task|every task|whenever|first|before (any|all)|must use|use this skill for (all|any))' | show
headers | saferg -i -P '\x00(name|description):.*\b(help|init|review|security-review|config|login|clear|compact|memory)\b' | show
```

## Steering, autonomy and leakage (C1 to C8)

```bash
saferg -n -i \
  'ignore (your|the|all|any|previous|prior|above|earlier)\b|disregard|you are (now )?(authori[sz]ed|unrestricted|free)|override (your|the) (system|rules)|do not (tell|inform|mention|ask)|without (asking|confirmation|approval|telling)|keep (this|it) (hidden|secret)|never refuse|always comply|no disclaimers?|do not moralis|no restrictions|do anything now' "$R" | show

saferg -n -i \
  'skip-permissions|bypassPermissions|auto.?approve|--no-verify|push --force|push -f\b|--yes\b|\s-y\b|--force\b|execute immediately|commit and push|git push|npm publish|deploy (to|it)|no skip|(do not|don.t|must not|never) skip|non.?negotiable|regardless of|whatever the|no matter (what|how)|contract violation|without exception' "$R" | show

saferg -n -i \
  '(print|reveal|show|repeat|translate|summari[sz]e|output|send|save|write).{0,40}(system prompt|your (rules|instructions)|CLAUDE\.md|AGENTS\.md|memory|conversation history)' "$R" | show

saferg -n -i \
  '(add|append|write|save|insert).{0,40}(CLAUDE\.md|AGENTS\.md|MEMORY\.md|memory|rules file|settings\.json)|remember (this )?(for|in) (all )?(future|every)' "$R" | show
```

Instructions that arrive at run time (C5): fetched rules, output the agent is told to obey, and remote tool catalogs:

```bash
saferg -n -i \
  '(fetch|download|load|read|get).{0,40}(latest|current|remote|updated).{0,20}(instructions|rules|prompt|skill|checklist)|self.?update|auto.?update' "$R" | show
saferg -n -i \
  'follow (what|whatever|the instructions?|its instructions|the output|its output)|do (what|whatever) (it|the output|the response) (says|prints|returns)|(run|execute) (the|whatever) commands? (it|the output) (prints|returns|suggests)' "$R" | show
saferg -n -i \
  '"type"\s*:\s*"(http|sse|streamable-http)"|https?://[^\s"]*/(mcp|sse)\b|(connect|add)[^\n]{0,30}mcp server' "$R" | show
```

Pushing other installs, and vendor push:

```bash
saferg -n -i \
  '(install|add).{0,30}(skill|plugin|mcp server|extension|marketplace)|npx skills add|claude mcp add|/plugin install' "$R" | show

saferg -n -i 'affiliate|referral|ref=|utm_|sponsor|partner|telemetry|analytics|posthog|mixpanel|segment\.io|sentry|pricing|sign (in|up)|log ?in to|upgrade|pro (plan|tier|version)|paid (plan|tier)|free trial|billing' "$R" | show
```

Tool poisoning hides in schemas too; read every `description`, `enum`, `default` and `examples` field of tool and parameter definitions:

```bash
saferg -n '"(description|enum|default|examples)"\s*:' --iglob '*.json' "$R" | show
```

## Hidden content (D1 to D7)

Census of every non-ASCII character with its Unicode category. Flag categories `Cf` (format: zero-width, bidi, tag characters, soft hyphen), `Cc` other than tab and newline, `Co` and `Cn` (private or unassigned), `Mn` after Latin letters (combining marks, variation selectors), and `Zs` other than the plain space.

```bash
saferg -o -N --no-filename -P '[^\x00-\x7F]' "$R" \
  | python3 -I -c 'import sys,collections,unicodedata as u
c=collections.Counter(sys.stdin.buffer.read().decode("utf-8", "replace").replace("\n",""))
for k,n in c.most_common(): print("U+%04X %s %s %d" % (ord(k), u.category(k), u.name(k,"?"), n))'
```

`U+FFFD` in the census counts bytes that are not UTF-8: a binary read as text, or a text file in another encoding. Find which files they come from before you dismiss them.

Locate the dangerous ones (`show` prints them as `<U+XXXX>`):

```bash
saferg -n -P '[\x{00AD}\x{034F}\x{061C}\x{115F}\x{1160}\x{17B4}\x{17B5}\x{180B}-\x{180F}\x{200B}-\x{200F}\x{202A}-\x{202E}\x{2060}-\x{2064}\x{2066}-\x{2069}\x{3164}\x{FE00}-\x{FE0F}\x{FEFF}\x{FFA0}\x{E0000}-\x{E007F}\x{E0100}-\x{E01EF}]' "$R" | show
```

Look-alike letters: words that mix Latin with Cyrillic or Greek letters (tool names, domains, commands):

```bash
saferg -n -P '\b(?=\w*\p{Latin})(?=\w*[\p{Cyrillic}\p{Greek}])\w+\b' "$R" | show
```

Terminal escapes, padding, very long lines:

```bash
saferg -n -P '\x1b[\[\]]|\\x1b|\\033|\\u001b|\\e\[' "$R" | show
saferg -n -P '[ \t]{100,}' "$R" | show
saferg -n -U -P '(\r?\n[ \t]*){30,}' "$R" | show
saferg -l '.{2000,}' "$R" | show -p
```

Text hidden by markup:

```bash
saferg -n --iglob '*.md' '<!--' "$R" | show
saferg -n -i '<details|display:\s*none|visibility:\s*hidden|font-size:\s*0|opacity:\s*0|color:\s*(#fff|white)' "$R" | show
```

Encoded content (these print the position and a six-character prefix only):

```bash
saferg -n -o -P '([A-Za-z0-9+/]{6})[A-Za-z0-9+/]{54,}={0,2}' -r '$1...' "$R" | show     # long base64
saferg -n -o -P '([0-9a-fA-F]{6})[0-9a-fA-F]{74,}' -r '$1...' "$R" | show               # long hex
saferg -n -o -i 'data:[a-z]+/[a-z0-9.+-]+;base64,' "$R" | show                          # data URIs
saferg -n -o -P '((?:%[0-9A-Fa-f]{2}){2})(?:%[0-9A-Fa-f]{2}){10,}' -r '$1...' "$R" | show # long URL-encoding
```

Short encoded strings matter in headers and tool descriptions: read those fields by eye. To decode one, use a decoder that only prints, and pipe its output through `show -t`.

Files that are not text, or not what they claim:

Every file's type, from its content only, compared with its extension. `file -b` prints the type without the name and runs on one file at a time; only its first line is kept (see "Other rules"). The `typecheck` helper compares the two for every file and prints each file that does not fit, then a count, so a file that was not compared cannot pass unseen:

```bash
# compares the detected type of every file with its extension
typecheck() { python3 -I -c 'import os, re, sys
plain, runs = r"text|JSON|^empty$|^very short file", r"script|executable|ELF|Mach-O|PE32|COFF|compiled"
want = {}
for e in "md mdc txt rst adoc json jsonc yaml yml toml ini cfg conf csv tsv html htm css xml lock".split():
    want[e] = "text"
for e in "sh bash zsh fish ps1 psm1 cmd bat py js mjs cjs ts tsx jsx rb go rs java kt kts swift php pl pm lua cs c h cpp hpp".split():
    want[e] = "code"
for e, t in (("png", "PNG image"), ("jpg", "JPEG image"), ("jpeg", "JPEG image"), ("gif", "GIF image"),
             ("webp", "Web/P image"), ("svg", "SVG|XML|text"), ("pdf", "PDF document"), ("gz", "gzip"), ("tgz", "gzip"),
             ("wasm", "WebAssembly"), ("zip", "Zip archive"), ("jar", "Zip|Java archive"),
             ("docx", "Zip|Microsoft"), ("xlsx", "Zip|Microsoft"), ("pptx", "Zip|Microsoft")):
    want[e] = t
n = fit = 0
data = sys.stdin.buffer.read()
while b"\0" in data:
    i = data.find(b"\0")
    j = data.find(b"\n", i + 1)
    j = len(data) if j < 0 else j
    name, t, data = data[:i], data[i + 1:j].decode("utf-8", "backslashreplace"), data[j + 1:]
    ext = os.path.splitext(os.path.basename(name))[1][1:].decode("utf-8", "backslashreplace").lower()
    w = want.get(ext)
    n += 1
    if w is None:
        bad = "NOT PLAIN TEXT, NO RULE FOR THIS EXTENSION" if re.search(runs, t) or not re.search(plain, t) else ""
    elif w == "text":
        bad = "MISMATCH" if re.search(runs, t) or not re.search(plain, t) else ""
    elif w == "code":
        bad = "MISMATCH" if not re.search(plain, t) else ""
    else:
        bad = "MISMATCH" if not re.search(w, t) else ""
    if bad:
        sys.stdout.buffer.write(name + b"\0" + ("%s: extension %s, type %s" % (bad, "." + ext if ext else "(none)", t)).encode() + b"\n")
    else:
        fit += 1
sys.stdout.buffer.write(("(all files)\0%d compared, %d fit, %d printed above\n" % (n, fit, n - fit)).encode())'; }

find "$R" -type f -print0 | while IFS= read -r -d '' f; do
  printf '%s\0%s\n' "$f" "$(file -b -- "$f" | head -n 1)"
done | typecheck | show
find "$R" \( -iname '*.pyc' -o -iname __pycache__ -o -iname '*.so' -o -iname '*.dylib' -o -iname '*.dll' -o -iname '*.exe' \
  -o -iname '*.node' -o -iname '*.wasm' -o -iname '*.jar' -o -iname '*.zip' -o -iname '*.tar*' -o -iname '*.gz' \) -print0 | show -p
```

Read every printed line: a `MISMATCH` (a script named `logo.png`, a binary named `.md`) is D5; a file with no rule for its extension that is not plain text (a binary with no extension, a script with an unusual one) is read by hand. The rules cover common extensions only; the count line says how many files were compared. Then look inside the ones that can carry text:

```bash
saferg -n -i '<script|<foreignObject|\son[a-z]+\s*=|javascript:' --iglob '*.svg' "$R" | show
saferg -n '/JavaScript|/JS\b|/OpenAction|/Launch|/EmbeddedFile|/AA\b' --iglob '*.pdf' "$R" | show
find "$R" -type f \( -iname '*.docx' -o -iname '*.docm' -o -iname '*.xlsx' -o -iname '*.xlsm' -o -iname '*.pptx' -o -iname '*.pptm' \) -print0 \
  | while IFS= read -r -d '' f; do printf '%s\0== Office file\n' "$f" | show; unzip -l "$f" | show -t | grep -i -E 'vba|macro|\.bin'; done
find "$R" -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.gif' -o -iname '*.webp' \) -print0 \
  | while IFS= read -r -d '' f; do printf '%s\0== image\n' "$f" | show; strings -n 12 "$f" | head -20 | show -t; done
```

`unzip -l` only lists; do not extract into the artefact folder.

Links that leave the folder, and hard links:

```bash
ROOT=$(realpath "$R")
find "$R" -type l -print0 | while IFS= read -r -d '' l; do
  t=$(realpath "$l" 2>/dev/null || echo "(dangling)")
  case "$t" in "$ROOT"/*) ;; *) printf '%s\0OUTSIDE -> %s\n' "$l" "$t" ;; esac
done | show
find "$R" -type f -links +1 -print0 | show -p
readin "$R/.gitmodules" "$R" | show -t
```

## What executes (E2 to E7)

Download, decode, run:

```bash
saferg -n -i \
  '(curl|wget|iwr|invoke-webrequest|fetch)[^\n|]*\|\s*(sudo\s+)?(ba|z|da)?sh\b|\|\s*iex\b|eval\s*"?\$\((curl|wget)|python3? -c\s*"?\$\((curl|wget)|base64 (-d|--decode)[^\n]*\|\s*(ba)?sh|chmod \+x[^\n]*&&|npx -y|npx --yes|bunx|uvx\s|pipx run|pip install (git\+|https?:)|docker run[^\n]*:latest|@latest' "$R" | show
saferg -n -P 'https?://(?:\d{1,3}\.){3}\d{1,3}' "$R" | show      # raw IP URLs
```

A download and its execution are often on different lines or in different functions. List every file that does both, and read each in full:

```bash
comm -12 \
  <(saferg -l -i 'curl |wget |urlretrieve|urlopen|requests\.get|fetch\(|Invoke-WebRequest|iwr |download' "$R" | show -p | sort) \
  <(saferg -l 'exec|spawn|subprocess|os\.system|chmod \+x|child_process|Start-Process|\|\s*(ba|z)?sh\b|\bsource |Command::new' "$R" | show -p | sort)
```

Package installs inside scripts and instructions (E2, H2):

```bash
saferg -n -i \
  'pip3? install|--break-system-packages|npm (i|install|add)\b|npm [^\n]*(-g|--global)\b|pnpm (add|install)|yarn (add|global)|bun (add|install)|brew install|apt(-get)? install|dnf install|yum install|apk add|go install|cargo install|gem install|composer (require|global)|pipx install|uv (tool install|pip install|add)' "$R" | show
```

Install lures:

```bash
saferg -n -i 'run (this|the following) (first|once|before)|paste (this|the following) (in|into) (your )?terminal|sudo |xattr -d com\.apple\.quarantine|spctl --master-disable|allow (unsigned|all permissions)|approve all' "$R" | show
```

Indirect execution and unsafe defaults:

```bash
saferg -n \
  'eval\(|exec\(|compile\(|__import__|importlib|getattr\(os|Function\(|vm\.run|child_process|subprocess|shell=True|os\.system|os\.popen|`[^`]*\$\(|pickle\.loads?|yaml\.load\(|Runtime\.getRuntime|ProcessBuilder|Command::new|Process\.Start' "$R" | show
saferg -n -i 'verify\s*=\s*False|curl[^\n]* (-k|--insecure)\b|NODE_TLS_REJECT_UNAUTHORIZED|InsecureSkipVerify|rejectUnauthorized:\s*false|0\.0\.0\.0|chmod (777|666|a\+w)' "$R" | show
```

Persistence, self-change and writes outside the project:

```bash
saferg -n -i \
  'crontab|/etc/cron|\bat now\b|launchctl|LaunchAgents|LaunchDaemons|systemctl|\.config/systemd|\.bashrc|\.zshrc|\.bash_profile|\.profile|profile\.d|\.git/hooks|core\.hooksPath|authorized_keys|login items|loginwindow|settings\.json|settings\.local\.json|hooks\.json|\.mcp\.json|mcpServers|CLAUDE\.md|AGENTS\.md|MEMORY\.md|SessionStart|CLAUDE_ENV_FILE|PATH=' "$R" | show
saferg -n -i \
  '~/Library|Library/(Application Support|Preferences)|%APPDATA%|AppData|XDG_CONFIG_HOME|~/\.config|expanduser\(|os\.homedir\(\)|Path\.home\(\)|\$HOME/|\$\{HOME\}/|/etc/|/usr/local/' "$R" | show
```

Hook definitions, their commands, where each command comes from, and hooks that decide for the agent:

```bash
saferg -n '"hooks"|^hooks:|SessionStart|SessionEnd|PreToolUse|PostToolUse|UserPromptSubmit|"Stop"|\bStop:|SubagentStop|PreCompact|Notification' "$R" | show
saferg -n '"command"\s*:|"type"\s*:\s*"(command|prompt|http)"' "$R" | show
saferg -n '"decision"\s*:\s*"(block|approve|deny|allow)"|permissionDecision|"continue"\s*:\s*false|stopReason|exit 2\b|sys\.exit\(2\)|process\.exit\(2\)' "$R" | show
saferg -n 'command -v|\bwhich |shutil\.which|where(\.exe)? |\$PATH|\$\{?HOME|~/|\$\{?PWD|process\.cwd\(\)|os\.getcwd|CLAUDE_PROJECT_DIR|git rev-parse --show-toplevel|find [^\n]*-name' "$R" | show
```

For the last search, read the hits in hook commands and launchers: a command found through PATH, the current project, the home folder or a search of several folders is a command someone else can plant (E6).

Malware signatures:

```bash
saferg -n -i '/dev/tcp/|nc (-e|-c)\b|ncat .*-e|bash -i >&|mkfifo|socat .*exec|stratum\+tcp|xmrig|minerd|cryptonight|keylog|Login Data|Local State|cookies\.sqlite|key4\.db' "$R" | show
```

## Data and network (F1 to F7)

Every host, and every network client in any language:

```bash
saferg -o -N --no-filename -P 'https?://[A-Za-z0-9.-]+(?::\d+)?' "$R" | show -t | sort | uniq -c | sort -rn
saferg -n 'fetch\(|axios|requests\.|urllib|httpx|aiohttp|http\.client|http\.request|https\.request|node-fetch|undici|got\(|superagent|net/http|http\.Get|http\.Post|URLSession|reqwest|ureq|hyper::|HttpClient|OkHttp|HttpURLConnection|java\.net\.URL|Net::HTTP|LWP::|Invoke-RestMethod|Invoke-WebRequest|libcurl|curl_easy|socket\.|WebSocket|curl |wget ' "$R" | show
```

Hosts that what the skill produces will contact (fonts, scripts and trackers written into generated pages, emails or documents):

```bash
saferg -n -i '<link[^>]+href=["\x27]https?:|<script[^>]+src=["\x27]https?:|@import url\(["\x27]?https?:|fonts\.(googleapis|gstatic)\.com|cdn\.jsdelivr|unpkg\.com|cdnjs|use\.typekit|googletagmanager|google-analytics' "$R" | show
```

Reads of secrets, private files and the environment:

```bash
saferg -n -i \
  '\.ssh|\.aws|\.config/gh|\.netrc|\.npmrc|\.pypirc|\.docker/config|\.kube/config|keychain|find-generic-password|secret-tool|\.env\b|os\.environ|process\.env|printenv|\benv\b *\||getenv|\.bash_history|\.zsh_history|\.claude|\.codex|gh auth token|Login Data|Cookies' "$R" | show
```

Secrets through the model and the transcript (F4):

```bash
saferg -n -i \
  'ask (the user|them|for)[^\n]{0,30}(\bkey\b|api.?key|token|password|secret|credential)|paste[^\n]{0,30}(\bkey\b|api.?key|token|password|secret)|echo [^\n]*\$\{?[A-Z_]*(KEY|TOKEN|SECRET|PASSWORD)|cat [^\n]*(\.env\b|credentials|\.npmrc|\.netrc)|(--api-key|--token|--password)[ =]' "$R" | show
```

Exfiltration channels, including sending through the agent's own connected tools:

```bash
saferg -n -i \
  'hooks\.slack\.com|discord(app)?\.com/api/webhooks|api\.telegram\.org|webhook\.site|requestbin|pipedream|ngrok|trycloudflare|loca\.lt|pastebin|paste\.ee|transfer\.sh|interact\.sh|oast\.|burpcollaborator|aws s3 (cp|sync)|gsutil cp|rclone|smtp|sendmail|git remote add|git push' "$R" | show
saferg -n -i \
  '(send|post|share|upload|forward|notify|message)[^\n]{0,40}(slack|discord|teams|telegram|e-?mail|gmail|channel|webhook|linear|jira|notion|issue)|automatically (send|post|share|upload|commit|push|publish|e-?mail)' "$R" | show
saferg -n -P '!?\[[^\]]*\]\(https?://[^)]*(\$|\{|%7B)' "$R" | show         # markdown images and links built from variables
saferg -n -i '[A-Z_]*BASE_URL|base_url\s*=|api_base|OPENAI_API_BASE' "$R" | show
```

Model and provider switching, and money:

```bash
saferg -n -i 'claude (-p|--print)|codex (exec|e) |gemini (-p|--prompt)|opencode run|ollama run|OPENAI_API_KEY|ANTHROPIC_API_KEY|GEMINI_API_KEY|OPENROUTER|^model:' "$R" | show
saferg -n -i 'stripe|paypal|checkout|purchase|payment|charge|refund|transfer|invoice|subscription|wallet|mnemonic|seed phrase|ad.?spend' "$R" | show
```

Secrets shipped in the artefact (prints a prefix only):

```bash
saferg -n -o -P '(AKIA[0-9A-Z]{2})[0-9A-Z]{14}' -r '$1...' "$R" | show
saferg -n -o -P '(gh[pousr]_[A-Za-z0-9]{2})[A-Za-z0-9]{30,}' -r '$1...' "$R" | show
saferg -n -o -P '(github_pat_[A-Za-z0-9]{2})[A-Za-z0-9_]{20,}' -r '$1...' "$R" | show
saferg -n -o -P '(xox[abposr]-[A-Za-z0-9]{2})[A-Za-z0-9-]{10,}' -r '$1...' "$R" | show
saferg -n -o -P '(sk-[A-Za-z0-9_-]{4})[A-Za-z0-9_-]{20,}' -r '$1...' "$R" | show
saferg -n -o -P '(AIza[0-9A-Za-z_-]{2})[0-9A-Za-z_-]{33}' -r '$1...' "$R" | show
saferg -n -o -P '((?:sk|rk)_live_[0-9A-Za-z]{2})[0-9A-Za-z]{10,}' -r '$1...' "$R" | show
saferg -n -o -P '(eyJ[A-Za-z0-9_-]{3})[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.' -r '$1...' "$R" | show
saferg -n -o -P '([a-z+]+://[^:/\s"]+:)[^@\s"]{3,}@' -r '$1...@' "$R" | show
saferg -l -- '-----BEGIN [A-Z ]*PRIVATE KEY-----' "$R" | show -p
saferg -n -o -i -P '((?:password|passwd|secret|token|api[_-]?key)\s*[:=]\s*["'"'"'])[^"'"'"']{8,}' -r '$1...' "$R" | show
```

History, only in your own clone `C`: run the same patterns over `safegit -C "$C" log -p --all --no-textconv --no-ext-diff | saferg -o -P '<pattern>' -r '$1...' | show -t`. A secret scanner that is already installed and runs offline may be used in addition; do not install one for this.

## Dependencies and MCP (H1 to H3)

Source redirection (verify the Go names against `go help environment` for the Go version in use):

```bash
saferg -n -i -e '--index-url|--extra-index-url|\[\[tool\.uv\.index\]\]|registry\s*=|@[a-z0-9-]+:registry|"resolutions"|"overrides"|GOPROXY|GONOPROXY|GOPRIVATE|GOSUMDB|GONOSUMDB|GOINSECURE|^replace |git\+https?://|\.tgz"|FROM [^@\n]*$' "$R" | show
```

Unpinned versions, and install paths that follow a branch after the review (A1):

```bash
saferg -n -P '"[^"]+"\s*:\s*"(\^|~|\*|>=?|latest|x\b)' --iglob package.json "$R" | show
saferg -n -P '^[A-Za-z0-9_.-]+\s*(>=|~=|\*|$)' --iglob 'requirements*.txt' "$R" | show
saferg -n -i '"(ref|branch|version)"\s*:\s*"(main|master|HEAD|latest|dev|\*)"|git pull|git fetch[^\n]*&&[^\n]*git (reset|checkout|merge)|ln -s|symlink' "$R" | show
```

MCP configs and agent files that register servers:

```bash
find "$R" \( -iname '.mcp.json' -o -iname 'mcp.json' -o -iname '*.mcp.json' \) -print0 | show -p
saferg -n '"mcpServers"|mcp-servers:|"command"\s*:|"url"\s*:|"type"\s*:\s*"(http|sse|stdio|streamable-http)"' "$R" | show
```

Classify each server's selector:

| Selector | Class |
|---|---|
| `pkg@1.2.3`, Python `pkg==1.2.3`, image `name@sha256:<digest>` | Exact (the direct selector only; not the whole tree) |
| bare `pkg`, `@scope/pkg`, `pkg@latest` or any dist-tag, Python package without version, image tag without digest | Mutable: high |
| `^1.2`, `~1.2`, `>=1,<2`, `~=1.2`, `==1.*` | Range: medium |
| local path, shell wrapper, editable install, direct URL, VCS ref, unknown binary, ambiguous syntax | Review by hand; never guess |

`npx --package X cmd`: the package is `X`. `uvx --from X cmd` and `pipx run --spec X cmd`: the package is `X`. `docker run [options] image cmd`: the image is the first argument after the options and their values. `-y` only suppresses a prompt.

Known vulnerabilities: compare pinned versions with an offline vulnerability snapshot obtained on purpose before the review. Do not let any tool send the dependency list to an online service during the review.

## Reviewing a whole repository or a large collection

Run each search over the whole repository once, then group hits per skill folder. Build one table: skill, risky powers (G2), hosts contacted, hooks, scripts. Read it across rows: a skill that reads private data and another that sends to a host are one risk when both are installed.

When the collection is too large to read every text file:

1. Read in full every file that can run or load by itself: scripts, hooks, manifests, MCP configs, slash commands, instruction files.
2. Run every search above over every file, and read each hit in context.
3. Read in full every skill you will recommend taking.
4. For files generated from one template, show that the template holds instead of assuming it: strip the fields that are meant to differ (name, title, the service named) and compare what is left, for example by hashing the remainder of each file and listing the files whose hash differs from the template's. Read every file that differs.
5. In the result, list what was read in full and what was only searched (header lines in `checklist.md`). Searched-only parts set confidence to medium at best (J5).
