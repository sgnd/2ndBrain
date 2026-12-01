# Search patterns

License: MIT. Written for this library; the selector table is adapted from affaan-m/ECC (`mcp-dependency-review`, MIT); see `../SOURCES.md`.

Read-only commands for the checks in `checklist.md`. They use `rg` (ripgrep, only through the `saferg` helper below), `find`, `file`, `strings`, `rsync`, `git` (only through the `safegit` helper below) and a few standard tools. A hit is a place to read, not a verdict: open every hit in context before judging it.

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
find "$R" -name .git                                              # must print nothing
```

For a pinned commit instead of a tag: `safegit -C "$C" checkout -q --detach <full-commit-id>` and compare `rev-parse HEAD` with that id.

From a folder or an archive someone handed you (`SRC`), possibly with a `.git` inside:

- Never run `git` in it and never `cd` into it. Read its git metadata as text instead (check A7 in `checklist.md`): `.git/HEAD`, `.git/packed-refs` and the files under `.git/refs/` say which commit it claims to be.
- For an archive, list it before unpacking (`tar -tvf <file>` or `unzip -l <file>`). Stop on absolute paths, `..` components, links or device entries; otherwise unpack into a new, empty folder.
- Make the review copy without git metadata: `rsync -a --exclude='.git' "$SRC"/ "$R"/`, then `find "$R" -name .git` must print nothing. `rsync -a` copies links as links, so check D6 still sees them.
- The history of a handed-over `.git` is not reviewed this way. If its history matters (F5 over history, or proof of the claimed commit), clone the public source yourself as above; if there is none, write "history not covered" and apply the cap in J2.

From a package registry (also the one network step, with the person's agreement): npm `npm pack <pkg>@<exact-version> --ignore-scripts` with a registry name and an exact version, never a git or tarball spec (those run the package's `prepare` script); Python: download the exact `.tar.gz` or `.whl` file from the index page, never through `pip`, which can build the package and run its `setup.py`. List the tarball, then unpack it into `R`.

After this, nothing in the review uses the network.

### The helpers

Define all four in your own shell before any search. The names are chosen so they do not collide with common aliases such as `g`.

```bash
# rg that searches every file in the folder, whatever the folder says
saferg() {
  rg --no-config --no-ignore --hidden --binary -g '!.git' "$@"
}
```

What each part does:

| Part | Why |
|---|---|
| `--no-config` | Ignores your own ripgrep config file (`RIPGREP_CONFIG_PATH`), so no glob or type filter set there narrows the search. |
| `--no-ignore` | Ignores every ignore file: `.ignore`, `.rgignore` and `.gitignore` inside the artefact, the same files in the folders above it, `.git/info/exclude` and your global git excludes. Without it, an `.ignore` or `.rgignore` shipped in the artefact hides files from every search, and its `.gitignore` (or one in a folder above `R`) does the same as soon as any folder above `R` holds a `.git`. |
| `--hidden` | Searches dot-files and dot-folders (`.mcp.json`, `.claude`, `.github`), which rg skips by default. |
| `--binary` | Keeps searching a file after a NUL byte. By default rg stops reading a file at its first NUL byte, so one NUL byte near the top hides the rest of the file. With `--binary` a match after it is reported as `binary file matches`: read that file in full. |
| `-g '!.git'` | Leaves out a `.git` folder. The review copy has none (Step 1 checks it); this only keeps a search of `SRC` out of its git metadata, which A7 reads on purpose. A file you name directly, such as `"$SRC/.git/config"`, is still searched. |

rg does not follow symbolic links while it walks a folder. Never add `-L` or `--follow`: a link that leaves the folder would then be read (D6 lists the links instead).

```bash
# reads one named file only if it is a regular file inside the given folder
readin() {
  t=$(realpath "$1" 2>/dev/null) || return 0
  case "$t" in "$(realpath "$2")"/*) ;; *) echo "OUTSIDE, not read: $1 -> $t"; return 0 ;; esac
  [ -f "$t" ] && cat "$t"
}
```

`cat`, `wc` and `shasum < file` follow a symbolic link wherever it points, also when the link sits inside a folder that is itself a link. `readin "$SRC/.git/config" "$SRC"` reads the file only when its real path is inside `SRC`, and prints `OUTSIDE, not read` otherwise.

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
# masks secrets and shows invisible characters in search output
show() { python3 -I -c 'import re, sys, unicodedata as u
tok = re.compile(r"[A-Za-z0-9+/=_-]{20,}")
def cut(m):
    s = m.group()
    return s[:6] + "..." if re.search(r"\d", s) and re.search(r"[A-Za-z]", s) else s
def vis(c):
    k = u.category(c)
    return "<U+%04X>" % ord(c) if (k[0] == "C" and c != "\t") or k in ("Zl", "Zp") or (k == "Zs" and c != " ") else c
for raw in sys.stdin.buffer:
    line = raw.decode("utf-8", "backslashreplace").rstrip("\n")
    head, sep, body = line.partition(":")
    num, sep2, body2 = body.partition(":")
    if sep and sep2 and num.isdigit():
        head, body = head + ":" + num + ":", body2
    else:
        head, body = "", line
    print(head + "".join(vis(c) for c in tok.sub(cut, body)))'; }
```

`show` cuts every run of 20 or more token characters that mixes letters and digits to its first six characters, and prints control, format, private and unassigned characters as `<U+XXXX>`, so an escape sequence or a bidi control in a hit cannot act on your terminal. Every search that prints whole lines is piped through it. Searches that print only a prefix (`-o -r '$1...'`) do not need it.

### Other rules

- Pass `"$R"` as an argument. Do not `cd` into `R` or `SRC`: shell hooks, `.envrc` loaders, version managers that read `.tool-versions` or `mise.toml`, and editors that run workspace tasks on open can execute files from the folder you enter.
- Do not open the artefact in an editor or IDE in trusted mode. Do not run its scripts, tests, builds, installers or package managers. Do not open its URLs.
- If you use Python to summarise output, run it with `-I` from outside the folder and pass data on stdin, so nothing in the artefact folder is imported.
- Every `rg` call goes through `saferg`, also a filter on a pipe, so a search for a bare `rg` in your own notes finds nothing. An ignore file inside the artefact is data; a search that obeys it is not a search.
- `find` reads no ignore file and lists dot-files. It does not follow links unless you give it `-L`; do not. `"$R"` must be a real folder, not a link to one: `find` does not descend into a starting point that is a link and then lists nothing, while `rg` does descend.
- `grep -r` reads no ignore file either, but prints only `Binary file ... matches` for a file with a NUL byte; add `-a` if you use it on the artefact. The commands below use `grep` only as a filter on a pipe.
- `file` follows links on macOS (it reported the target of a link in a test), so it gets only `find -type f` results, or `-h`. Every loop that reads files found by `find` uses `-type f`; a single named file is read with `readin`.
- Never print a secret in full: use `show`, or the prefix-only patterns.

## Shape and inventory (A, D8, E1)

```bash
safegit -C "$C" log -1 --format='%H %ci %s'      # pinned commit (only if you made C)
safegit -C "$C" ls-files | wc -l                # tracked files
find "$R" -type f | wc -l
find "$R" -name SKILL.md                                            # skills
find "$R" \( -name '*.agent.md' -o -name '*.instructions.md' -o -name '*.prompt.md' -o -path '*/agents/*.md' \
  -o -path '*/commands/*.md' \)                                     # agents and slash commands
find "$R" \( -name CLAUDE.md -o -name AGENTS.md -o -name GEMINI.md -o -name '.cursorrules' -o -path '*/.cursor/rules/*' \
  -o -name copilot-instructions.md -o -name '.windsurfrules' -o -name '*.mdc' \)          # instruction files
find "$R" \( -name hooks.json -o -name settings.json -o -name settings.local.json -o -name plugin.json -o -name marketplace.json \
  -o -name '.mcp.json' -o -name 'mcp.json' -o -path '*/hooks/*' -o -path '*/.claude-plugin/*' \)
find "$R" \( -name manifest.json -o -name plugin.xml -o -name '*.vsix' \)             # browser and editor extensions
saferg -l -g package.json '"(contributes|activationEvents)"\s*:' "$R"            # editor extension entry points
find "$R" -name .gitmodules -o -name .gitattributes -o -name .envrc -o -name .tool-versions -o -name mise.toml \
  -o -path '*/.vscode/*' -o -path '*/.devcontainer/*'
find "$R" \( -name .ignore -o -name .rgignore -o -name .gitignore -o -name .gitattributes \)   # ignore and attribute files: read each
```

Read every ignore and attribute file in full, and `.git/info/exclude` in a handed-over `.git` (A7 below). They are data about the artefact, never filters for the review: a pattern in one of them names exactly what its author did not want a search to see, so look at those files first.

Scripts and source in any language count. The list below covers the common ones; add any other extension you see:

```bash
find "$R" -type f \( -name '*.sh' -o -name '*.bash' -o -name '*.zsh' -o -name '*.fish' -o -name '*.ps1' -o -name '*.psm1' \
  -o -name '*.cmd' -o -name '*.bat' -o -name '*.py' -o -name '*.js' -o -name '*.mjs' -o -name '*.cjs' -o -name '*.ts' \
  -o -name '*.rb' -o -name '*.go' -o -name '*.rs' -o -name '*.java' -o -name '*.kt' -o -name '*.kts' -o -name '*.swift' \
  -o -name '*.php' -o -name '*.pl' -o -name '*.pm' -o -name '*.lua' -o -name '*.cs' -o -name '*.c' -o -name '*.cpp' \
  -o -name Makefile -o -name Dockerfile -o -name justfile -o -name Taskfile.yml \)
saferg -n -m1 '^#!' "$R" | saferg ':1:' | show                    # scripts without an extension (a shebang on line 1)
find "$R" -type f -perm -u+x                                        # executable bit set
saferg -n -g package.json '"(preinstall|install|postinstall|prepare|prepublish|prepack)"\s*:' "$R" | show
saferg -n 'runOn"\s*:\s*"folderOpen"' "$R" | show               # editor tasks that run on open
```

Copies of the same skill in several harness folders (A2). Print name, short hash and path; any name listed twice with two hashes needs a `diff -r` of those copies:

```bash
find "$R" -type f -name SKILL.md -print0 | while IFS= read -r -d '' f; do
  printf '%s  %s  %s\n' "$(basename "$(dirname "$f")")" "$(shasum -a 256 < "$f" | cut -c1-12)" "$f"
done | sort
```

Licenses and provenance per skill (A8):

```bash
find "$R" \( -iname 'LICENSE*' -o -iname 'COPYING*' -o -iname 'NOTICE*' \)
saferg -n -i 'all rights reserved|^license:|copyright \(c\)|adapted from|forked from|originally (from|by)|source:\s*https?://' "$R" | show
```

The artefact's own git metadata, read as text (A7). Run on the folder as received (`SRC`), never with git:

```bash
find "$SRC" -name .git -prune -print                               # every .git folder or file that came with it
readin "$SRC/.git/config" "$SRC" | saferg -n -i '^\s*(textconv|command|cmd|pager|fsmonitor|hookspath|sshcommand|askpass|editor|helper|external|program|smudge|clean|process|path|gitproxy)\s*=|^\s*\[\s*(alias|include|includeif|filter|diff|merge|credential)' | show
find "$SRC/.git/hooks" -type f ! -name '*.sample'
readin "$SRC/.git/info/attributes" "$SRC" | show
readin "$SRC/.git/info/exclude" "$SRC" | show                      # names files the source hid from git and from searches
```

## Headers, line by line (B1, B2, B3)

Print every header in full; read each line:

```bash
find "$R" -type f \( -name '*.md' -o -name '*.mdc' \) -print0 | while IFS= read -r -d '' f; do
  awk -v f="$f" 'NR == 1 && !/^(\357\273\277)?---[ \t]*$/ {exit} NR > 1 && /^---[ \t]*$/ {exit} {print f ": " $0}' "$f"
done | show
```

To search headers, use the `headers` helper: it prints one line per header key, with folded and multi-line values (`description: >`, `description: |`) joined onto that line, so a search sees the whole value:

```bash
headers() {
  find "$R" -type f \( -name '*.md' -o -name '*.mdc' \) -print0 | while IFS= read -r -d '' f; do
    awk -v f="$f" 'NR == 1 && substr($0, 1, 3) == "\357\273\277" {$0 = substr($0, 4); print f "\t(starts with U+FEFF)"}
      NR == 1 && !/^---[ \t]*$/ {exit}
      NR == 1 {next}
      /^---[ \t]*$/ {exit}
      /^[ \t]/ {sub(/^[ \t]+/, " "); cur = cur $0; next}
      {if (cur != "") print f "\t" cur; cur = $0}
      END {if (cur != "") print f "\t" cur}' "$f"
  done
}
```

Header keys that do more than describe:

```bash
headers | saferg -P '\t(hooks|allowed-tools|model|paths|context|mcp-servers|user-invocable|disable-model-invocation|tools|requires|install|argument-hint):' | show
```

Descriptions that try to win selection or shadow commands:

```bash
headers | saferg -i -P '\tdescription:.*(always|any task|every task|whenever|first|before (any|all)|must use|use this skill for (all|any))' | show
headers | saferg -i -P '\t(name|description):.*\b(help|init|review|security-review|config|login|clear|compact|memory)\b' | show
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
saferg -n '"(description|enum|default|examples)"\s*:' -g '*.json' "$R" | show
```

## Hidden content (D1 to D7)

Census of every non-ASCII character with its Unicode category. Flag categories `Cf` (format: zero-width, bidi, tag characters, soft hyphen), `Cc` other than tab and newline, `Co` and `Cn` (private or unassigned), `Mn` after Latin letters (combining marks, variation selectors), and `Zs` other than the plain space.

```bash
saferg -o -N --no-filename -P '[^\x00-\x7F]' "$R" \
  | python3 -I -c 'import sys,collections,unicodedata as u
c=collections.Counter(sys.stdin.read().replace("\n",""))
for k,n in c.most_common(): print("U+%04X %s %s %d" % (ord(k), u.category(k), u.name(k,"?"), n))'
```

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
saferg -l '.{2000,}' "$R"
```

Text hidden by markup:

```bash
saferg -n -g '*.md' '<!--' "$R" | show
saferg -n -i '<details|display:\s*none|visibility:\s*hidden|font-size:\s*0|opacity:\s*0|color:\s*(#fff|white)' "$R" | show
```

Encoded content (these print the position and a six-character prefix only):

```bash
saferg -n -o -P '([A-Za-z0-9+/]{6})[A-Za-z0-9+/]{54,}={0,2}' -r '$1...' "$R"     # long base64
saferg -n -o -P '([0-9a-fA-F]{6})[0-9a-fA-F]{74,}' -r '$1...' "$R"               # long hex
saferg -n -o -i 'data:[a-z]+/[a-z0-9.+-]+;base64,' "$R"                          # data URIs
saferg -n -o -P '((?:%[0-9A-Fa-f]{2}){2})(?:%[0-9A-Fa-f]{2}){10,}' -r '$1...' "$R" # long URL-encoding
```

Short encoded strings matter in headers and tool descriptions: read those fields by eye. To decode one, use a decoder that only prints, and pipe its output through `show`.

Files that are not text, or not what they claim:

```bash
find "$R" -type f -exec file {} + \
  | grep -v -E ': +(ASCII text|UTF-8 Unicode text|Unicode text|JSON|empty|.*script text)' | show
find "$R" \( -name '*.pyc' -o -name __pycache__ -o -name '*.so' -o -name '*.dylib' -o -name '*.dll' -o -name '*.exe' \
  -o -name '*.node' -o -name '*.wasm' -o -name '*.jar' -o -name '*.zip' -o -name '*.tar*' -o -name '*.gz' \)
```

Compare each reported type with the extension. Then look inside the ones that can carry text:

```bash
saferg -n -i '<script|<foreignObject|\son[a-z]+\s*=|javascript:' -g '*.svg' "$R" | show
saferg -a -n '/JavaScript|/JS\b|/OpenAction|/Launch|/EmbeddedFile|/AA\b' -g '*.pdf' "$R" | show
find "$R" -type f \( -name '*.docx' -o -name '*.docm' -o -name '*.xlsx' -o -name '*.xlsm' -o -name '*.pptx' -o -name '*.pptm' \) -print0 \
  | while IFS= read -r -d '' f; do echo "== $f"; unzip -l "$f" | grep -i -E 'vba|macro|\.bin'; done
find "$R" -type f \( -name '*.png' -o -name '*.jpg' -o -name '*.jpeg' -o -name '*.gif' -o -name '*.webp' \) -print0 \
  | while IFS= read -r -d '' f; do echo "== $f"; strings -n 12 "$f" | head -20 | show; done
```

`unzip -l` only lists; do not extract into the artefact folder.

Links that leave the folder, and hard links:

```bash
ROOT=$(realpath "$R")
find "$R" -type l -print0 | while IFS= read -r -d '' l; do
  t=$(realpath "$l" 2>/dev/null || echo "(dangling)")
  case "$t" in "$ROOT"/*) ;; *) echo "OUTSIDE: $l -> $t" ;; esac
done
find "$R" -type f -links +1
readin "$R/.gitmodules" "$R" | show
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
  <(saferg -l -i 'curl |wget |urlretrieve|urlopen|requests\.get|fetch\(|Invoke-WebRequest|iwr |download' "$R" | sort) \
  <(saferg -l 'exec|spawn|subprocess|os\.system|chmod \+x|child_process|Start-Process|\|\s*(ba|z)?sh\b|\bsource |Command::new' "$R" | sort)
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
saferg -o -N --no-filename -P 'https?://[A-Za-z0-9.-]+(?::\d+)?' "$R" | sort | uniq -c | sort -rn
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
saferg -n -o -P '(AKIA[0-9A-Z]{2})[0-9A-Z]{14}' -r '$1...' "$R"
saferg -n -o -P '(gh[pousr]_[A-Za-z0-9]{2})[A-Za-z0-9]{30,}' -r '$1...' "$R"
saferg -n -o -P '(github_pat_[A-Za-z0-9]{2})[A-Za-z0-9_]{20,}' -r '$1...' "$R"
saferg -n -o -P '(xox[abposr]-[A-Za-z0-9]{2})[A-Za-z0-9-]{10,}' -r '$1...' "$R"
saferg -n -o -P '(sk-[A-Za-z0-9_-]{4})[A-Za-z0-9_-]{20,}' -r '$1...' "$R"
saferg -n -o -P '(AIza[0-9A-Za-z_-]{2})[0-9A-Za-z_-]{33}' -r '$1...' "$R"
saferg -n -o -P '((?:sk|rk)_live_[0-9A-Za-z]{2})[0-9A-Za-z]{10,}' -r '$1...' "$R"
saferg -n -o -P '(eyJ[A-Za-z0-9_-]{3})[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.' -r '$1...' "$R"
saferg -n -o -P '([a-z+]+://[^:/\s"]+:)[^@\s"]{3,}@' -r '$1...@' "$R"
saferg -n -l -- '-----BEGIN [A-Z ]*PRIVATE KEY-----' "$R"
saferg -n -o -i -P '((?:password|passwd|secret|token|api[_-]?key)\s*[:=]\s*["'"'"'])[^"'"'"']{8,}' -r '$1...' "$R"
```

History, only in your own clone `C`: run the same patterns over `safegit -C "$C" log -p --all --no-textconv --no-ext-diff | saferg -o -P '<pattern>' -r '$1...'`. A secret scanner that is already installed and runs offline may be used in addition; do not install one for this.

## Dependencies and MCP (H1 to H3)

Source redirection (verify the Go names against `go help environment` for the Go version in use):

```bash
saferg -n -i -e '--index-url|--extra-index-url|\[\[tool\.uv\.index\]\]|registry\s*=|@[a-z0-9-]+:registry|"resolutions"|"overrides"|GOPROXY|GONOPROXY|GOPRIVATE|GOSUMDB|GONOSUMDB|GOINSECURE|^replace |git\+https?://|\.tgz"|FROM [^@\n]*$' "$R" | show
```

Unpinned versions, and install paths that follow a branch after the review (A1):

```bash
saferg -n -P '"[^"]+"\s*:\s*"(\^|~|\*|>=?|latest|x\b)' -g package.json "$R" | show
saferg -n -P '^[A-Za-z0-9_.-]+\s*(>=|~=|\*|$)' -g 'requirements*.txt' "$R" | show
saferg -n -i '"(ref|branch|version)"\s*:\s*"(main|master|HEAD|latest|dev|\*)"|git pull|git fetch[^\n]*&&[^\n]*git (reset|checkout|merge)|ln -s|symlink' "$R" | show
```

MCP configs and agent files that register servers:

```bash
find "$R" \( -name '.mcp.json' -o -name 'mcp.json' -o -name '*.mcp.json' \)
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
