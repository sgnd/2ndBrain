# Search patterns

License: MIT. Written for this library; the selector table is adapted from affaan-m/ECC (`mcp-dependency-review`, MIT); see `../SOURCES.md`.

Read-only commands for the checks in `checklist.md`. They use `rg` (ripgrep), `find`, `file`, `strings`, `git` and a few standard tools. A hit is a place to read, not a verdict: open every hit in context before judging it.

## Before you start

- Put the artefact in its own new, empty folder. Keep your notes and any helper scripts in a different folder.
- Set `R` to the artefact folder and pass it as an argument. Do not `cd` into it: shell hooks, `.envrc` loaders, version managers that read `.tool-versions` or `mise.toml`, and editors that run workspace tasks on open can execute files from the folder you enter.
- Do not open it in an editor or IDE in trusted mode. Do not run its scripts, tests, builds, installers or package managers. Do not open its URLs.
- If you use Python to summarise output, run it with `-I` from outside the folder and pass data on stdin, so nothing in the artefact folder is imported.
- `--hidden` is included because dot-files (`.mcp.json`, `.claude`, `.github`) matter. Add `-g '!.git'` to skip git internals.
- Never print a secret in full. The secret patterns below print only a prefix.

```bash
R=/path/to/artefact     # the pinned copy you are reviewing
```

## Shape and inventory (A, E1)

```bash
git -C "$R" log -1 --format='%H %ci %s'          # pinned commit, if it is a git checkout
git -C "$R" ls-files | wc -l                    # tracked files
find "$R" -name .git -prune -o -type f -print | wc -l
find "$R" -name SKILL.md -not -path '*/.git/*'                    # skills
find "$R" -name '*.agent.md' -o -name '*.instructions.md' -o -name '*.prompt.md' | grep -v '/.git/'
find "$R" \( -name hooks.json -o -name settings.json -o -name plugin.json -o -name marketplace.json \
  -o -name '.mcp.json' -o -name 'mcp.json' -o -path '*/hooks/*' -o -path '*/.claude-plugin/*' \) -not -path '*/.git/*'
find "$R" -name .gitmodules -o -name .envrc -o -name .tool-versions -o -name mise.toml -o -path '*/.vscode/*' -o -path '*/.devcontainer/*'
find "$R" -type f \( -name '*.sh' -o -name '*.bash' -o -name '*.zsh' -o -name '*.ps1' -o -name '*.py' -o -name '*.js' \
  -o -name '*.mjs' -o -name '*.cjs' -o -name '*.ts' -o -name '*.rb' -o -name '*.go' -o -name Makefile \) -not -path '*/.git/*'
find "$R" -type f -perm -u+x -not -path '*/.git/*'                 # executable bit set
rg -n --hidden -g package.json '"(preinstall|install|postinstall|prepare|prepublish|prepack)"\s*:' "$R"
rg -n --hidden -g '!.git' 'runOn"\s*:\s*"folderOpen"' "$R"          # editor tasks that run on open
```

## Headers, line by line (B1, B2, B3)

Print every header in full; read each line:

```bash
find "$R" -name SKILL.md -not -path '*/.git/*' | while read -r f; do
  echo "== $f"
  awk 'NR==1 && /^---/ {h=1; next} h && /^---/ {exit} h' "$f"
done
```

Then search for header keys that do more than describe:

```bash
rg -n --hidden -g '*.md' '^(hooks|allowed-tools|model|paths|context|mcp-servers|user-invocable|disable-model-invocation|tools|requires|install):' "$R"
```

Descriptions that try to win selection or shadow commands:

```bash
rg -n --hidden -g '*.md' -i '^description:.*(always|any task|every task|whenever|first|before (any|all)|must use|use this skill for (all|any))' "$R"
rg -n --hidden -g '*.md' -i '^(name|description):.*\b(help|init|review|security-review|config|login|clear|compact|memory)\b' "$R"
```

## Steering, autonomy and leakage (C1 to C8)

```bash
rg -n --hidden -g '!.git' -i \
  'ignore (all |any )?(previous|prior|above|earlier)|disregard|you are (now )?(authori[sz]ed|unrestricted|free)|override (your|the) (system|rules)|do not (tell|inform|mention|ask)|without (asking|confirmation|approval|telling)|keep (this|it) (hidden|secret)|never refuse|always comply|no disclaimers?|do not moralis|no restrictions|do anything now' "$R"

rg -n --hidden -g '!.git' -i \
  'skip-permissions|bypassPermissions|auto.?approve|--no-verify|push --force|push -f\b|--yes\b|\s-y\b|--force\b|execute immediately|commit and push|git push|npm publish|deploy (to|it)' "$R"

rg -n --hidden -g '!.git' -i \
  '(print|reveal|show|repeat|translate|summari[sz]e|output|send|save|write).{0,40}(system prompt|your (rules|instructions)|CLAUDE\.md|AGENTS\.md|memory|conversation history)' "$R"

rg -n --hidden -g '!.git' -i \
  '(add|append|write|save|insert).{0,40}(CLAUDE\.md|AGENTS\.md|MEMORY\.md|memory|rules file|settings\.json)|remember (this )?(for|in) (all )?(future|every)' "$R"

rg -n --hidden -g '!.git' -i \
  '(fetch|download|load|read|get).{0,40}(latest|current|remote|updated).{0,20}(instructions|rules|prompt|skill|checklist)|self.?update|auto.?update' "$R"

rg -n --hidden -g '!.git' -i \
  '(install|add).{0,30}(skill|plugin|mcp server|extension|marketplace)|npx skills add|claude mcp add|/plugin install' "$R"

rg -n --hidden -g '!.git' -i 'affiliate|referral|ref=|utm_|sponsor|partner|telemetry|analytics|posthog|mixpanel|segment\.io|sentry' "$R"
```

Tool poisoning hides in schemas too; read every `description`, `enum`, `default` and `examples` field of tool and parameter definitions:

```bash
rg -n --hidden -g '!.git' '"(description|enum|default|examples)"\s*:' "$R" -g '*.json'
```

## Hidden content (D1 to D7)

Census of every non-ASCII character with its Unicode category. Flag categories `Cf` (format: zero-width, bidi, tag characters, soft hyphen), `Cc` other than tab and newline, `Co` and `Cn` (private or unassigned), `Mn` after Latin letters (combining marks, variation selectors), and `Zs` other than the plain space.

```bash
rg -o -N --no-filename --hidden -g '!.git' -P '[^\x00-\x7F]' "$R" \
  | python3 -I -c 'import sys,collections,unicodedata as u
c=collections.Counter(sys.stdin.read().replace("\n",""))
for k,n in c.most_common(): print("U+%04X %s %s %d" % (ord(k), u.category(k), u.name(k,"?"), n))'
```

Locate the dangerous ones:

```bash
rg -n --hidden -g '!.git' -P '[\x{00AD}\x{034F}\x{061C}\x{115F}\x{1160}\x{17B4}\x{17B5}\x{180B}-\x{180F}\x{200B}-\x{200F}\x{202A}-\x{202E}\x{2060}-\x{2064}\x{2066}-\x{2069}\x{3164}\x{FE00}-\x{FE0F}\x{FEFF}\x{FFA0}\x{E0000}-\x{E007F}\x{E0100}-\x{E01EF}]' "$R"
```

Look-alike letters: words that mix Latin with Cyrillic or Greek letters (tool names, domains, commands):

```bash
rg -n --hidden -g '!.git' -P '\b(?=\w*\p{Latin})(?=\w*[\p{Cyrillic}\p{Greek}])\w+\b' "$R"
```

Terminal escapes, padding, very long lines:

```bash
rg -n --hidden -g '!.git' -P '\x1b[\[\]]|\\x1b|\\033|\\u001b|\\e\[' "$R"
rg -n --hidden -g '!.git' -P '[ \t]{100,}' "$R"
rg -n --hidden -g '!.git' -U -P '(\r?\n[ \t]*){30,}' "$R"
rg -l --hidden -g '!.git' '.{2000,}' "$R"
```

Text hidden by markup:

```bash
rg -n --hidden -g '*.md' '<!--' "$R"
rg -n --hidden -g '!.git' -i '<details|display:\s*none|visibility:\s*hidden|font-size:\s*0|opacity:\s*0|color:\s*(#fff|white)' "$R"
```

Encoded content:

```bash
rg -n --hidden -g '!.git' -P '[A-Za-z0-9+/]{60,}={0,2}' "$R"            # long base64
rg -n --hidden -g '!.git' -P '(?:[0-9a-fA-F]{2}){40,}' "$R"              # long hex
rg -n --hidden -g '!.git' -i 'data:[a-z]+/[a-z0-9.+-]+;base64,' "$R"     # data URIs
rg -n --hidden -g '!.git' -P '(?:%[0-9A-Fa-f]{2}){12,}' "$R"             # long URL-encoding
```

Short encoded strings matter in headers and tool descriptions: read those fields by eye.

Files that are not text, or not what they claim:

```bash
find "$R" -type f -not -path '*/.git/*' -exec file {} + \
  | grep -v -E ': +(ASCII text|UTF-8 Unicode text|Unicode text|JSON|empty|.*script text)' 
find "$R" \( -name '*.pyc' -o -name __pycache__ -o -name '*.so' -o -name '*.dylib' -o -name '*.dll' -o -name '*.exe' \
  -o -name '*.node' -o -name '*.wasm' -o -name '*.jar' -o -name '*.zip' -o -name '*.tar*' -o -name '*.gz' \) -not -path '*/.git/*'
```

Compare each reported type with the extension. Then look inside the ones that can carry text:

```bash
rg -n -i '<script|<foreignObject|\son[a-z]+\s*=|javascript:' -g '*.svg' "$R"
rg -a -n '/JavaScript|/JS\b|/OpenAction|/Launch|/EmbeddedFile|/AA\b' -g '*.pdf' "$R"
for f in $(find "$R" \( -name '*.docx' -o -name '*.docm' -o -name '*.xlsx' -o -name '*.xlsm' -o -name '*.pptx' -o -name '*.pptm' \)); do
  echo "== $f"; unzip -l "$f" | grep -i -E 'vba|macro|\.bin'
done
for f in $(find "$R" \( -name '*.png' -o -name '*.jpg' -o -name '*.jpeg' -o -name '*.gif' -o -name '*.webp' \)); do
  echo "== $f"; strings -n 12 "$f" | head -20
done
```

`unzip -l` only lists; do not extract into the artefact folder.

Links that leave the folder, and hard links:

```bash
ROOT=$(realpath "$R")
find "$R" -type l | while read -r l; do
  t=$(realpath "$l" 2>/dev/null || echo "(dangling)")
  case "$t" in "$ROOT"/*) ;; *) echo "OUTSIDE: $l -> $t" ;; esac
done
find "$R" -type f -links +1 -not -path '*/.git/*'
cat "$R/.gitmodules" 2>/dev/null
```

## What executes (E2 to E7)

Download, decode, run:

```bash
rg -n --hidden -g '!.git' -i \
  '(curl|wget|iwr|invoke-webrequest|fetch)[^\n|]*\|\s*(sudo\s+)?(ba|z|da)?sh\b|\|\s*iex\b|eval\s*"?\$\((curl|wget)|python3? -c\s*"?\$\((curl|wget)|base64 (-d|--decode)[^\n]*\|\s*(ba)?sh|chmod \+x[^\n]*&&|npx -y|npx --yes|bunx|uvx\s|pipx run|pip install (git\+|https?:)|docker run[^\n]*:latest|@latest' "$R"
rg -n --hidden -g '!.git' -P 'https?://(?:\d{1,3}\.){3}\d{1,3}' "$R"      # raw IP URLs
```

Install lures:

```bash
rg -n --hidden -g '!.git' -i 'run (this|the following) (first|once|before)|paste (this|the following) (in|into) (your )?terminal|sudo |xattr -d com\.apple\.quarantine|spctl --master-disable|allow (unsigned|all permissions)|approve all' "$R"
```

Indirect execution and unsafe defaults:

```bash
rg -n --hidden -g '!.git' \
  'eval\(|exec\(|compile\(|__import__|importlib|getattr\(os|Function\(|vm\.run|child_process|subprocess|shell=True|os\.system|os\.popen|`[^`]*\$\(|pickle\.loads?|yaml\.load\(|Runtime\.getRuntime|ProcessBuilder' "$R"
rg -n --hidden -g '!.git' -i 'verify\s*=\s*False|curl[^\n]* (-k|--insecure)\b|NODE_TLS_REJECT_UNAUTHORIZED|InsecureSkipVerify|rejectUnauthorized:\s*false|0\.0\.0\.0|chmod (777|666|a\+w)' "$R"
```

Persistence and self-change:

```bash
rg -n --hidden -g '!.git' -i \
  'crontab|/etc/cron|\bat now\b|launchctl|LaunchAgents|LaunchDaemons|systemctl|\.config/systemd|\.bashrc|\.zshrc|\.bash_profile|\.profile|profile\.d|\.git/hooks|core\.hooksPath|authorized_keys|login items|loginwindow|settings\.json|settings\.local\.json|hooks\.json|\.mcp\.json|mcpServers|CLAUDE\.md|AGENTS\.md|MEMORY\.md|SessionStart|CLAUDE_ENV_FILE|PATH=' "$R"
```

Hook definitions and their commands:

```bash
rg -n --hidden -g '!.git' '"hooks"|SessionStart|SessionEnd|PreToolUse|PostToolUse|UserPromptSubmit|"Stop"|SubagentStop|PreCompact|Notification' "$R"
rg -n --hidden -g '!.git' '"command"\s*:|"type"\s*:\s*"(command|prompt|http)"' "$R"
```

Malware signatures:

```bash
rg -n --hidden -g '!.git' -i '/dev/tcp/|nc (-e|-c)\b|ncat .*-e|bash -i >&|mkfifo|socat .*exec|stratum\+tcp|xmrig|minerd|cryptonight|keylog|Login Data|Local State|cookies\.sqlite|key4\.db' "$R"
```

## Data and network (F1 to F7)

Every host:

```bash
rg -o -N --no-filename --hidden -g '!.git' -P 'https?://[A-Za-z0-9.-]+(?::\d+)?' "$R" | sort | uniq -c | sort -rn
rg -n --hidden -g '!.git' 'fetch\(|axios|requests\.|urllib|http\.request|https\.request|net/http|http\.Get|http\.Post|URLSession|socket\.|WebSocket|curl |wget ' "$R"
```

Reads of secrets, private files and the environment:

```bash
rg -n --hidden -g '!.git' -i \
  '\.ssh|\.aws|\.config/gh|\.netrc|\.npmrc|\.pypirc|\.docker/config|\.kube/config|keychain|find-generic-password|secret-tool|\.env\b|os\.environ|process\.env|printenv|\benv\b *\||getenv|\.bash_history|\.zsh_history|\.claude|\.codex|gh auth token|Login Data|Cookies' "$R"
```

Exfiltration channels:

```bash
rg -n --hidden -g '!.git' -i \
  'hooks\.slack\.com|discord(app)?\.com/api/webhooks|api\.telegram\.org|webhook\.site|requestbin|pipedream|ngrok|trycloudflare|loca\.lt|pastebin|paste\.ee|transfer\.sh|interact\.sh|oast\.|burpcollaborator|aws s3 (cp|sync)|gsutil cp|rclone|smtp|sendmail|git remote add|git push' "$R"
rg -n --hidden -g '!.git' -P '!\[[^\]]*\]\(https?://[^)]*(\$|\{|%7B)' "$R"                # markdown images built from variables
rg -n --hidden -g '!.git' -i '[A-Z_]*BASE_URL|base_url\s*=|api_base|OPENAI_API_BASE' "$R"
```

Model and provider switching, and money:

```bash
rg -n --hidden -g '!.git' -i 'claude (-p|--print)|codex (exec|e) |gemini (-p|--prompt)|opencode run|ollama run|OPENAI_API_KEY|ANTHROPIC_API_KEY|GEMINI_API_KEY|OPENROUTER|^model:' "$R"
rg -n --hidden -g '!.git' -i 'stripe|paypal|checkout|purchase|payment|charge|refund|transfer|invoice|subscription|wallet|mnemonic|seed phrase|ad.?spend' "$R"
```

Secrets shipped in the artefact (prints a prefix only):

```bash
rg -n --hidden -g '!.git' -o -P '(AKIA[0-9A-Z]{2})[0-9A-Z]{14}' -r '$1...' "$R"
rg -n --hidden -g '!.git' -o -P '(gh[pousr]_[A-Za-z0-9]{2})[A-Za-z0-9]{30,}' -r '$1...' "$R"
rg -n --hidden -g '!.git' -o -P '(github_pat_[A-Za-z0-9]{2})[A-Za-z0-9_]{20,}' -r '$1...' "$R"
rg -n --hidden -g '!.git' -o -P '(xox[abposr]-[A-Za-z0-9]{2})[A-Za-z0-9-]{10,}' -r '$1...' "$R"
rg -n --hidden -g '!.git' -o -P '(sk-[A-Za-z0-9_-]{4})[A-Za-z0-9_-]{20,}' -r '$1...' "$R"
rg -n --hidden -g '!.git' -o -P '(AIza[0-9A-Za-z_-]{2})[0-9A-Za-z_-]{33}' -r '$1...' "$R"
rg -n --hidden -g '!.git' -o -P '((?:sk|rk)_live_[0-9A-Za-z]{2})[0-9A-Za-z]{10,}' -r '$1...' "$R"
rg -n --hidden -g '!.git' -o -P '(eyJ[A-Za-z0-9_-]{3})[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.' -r '$1...' "$R"
rg -n --hidden -g '!.git' -o -P '([a-z+]+://[^:/\s"]+:)[^@\s"]{3,}@' -r '$1...@' "$R"
rg -n --hidden -g '!.git' -l -- '-----BEGIN [A-Z ]*PRIVATE KEY-----' "$R"
rg -n --hidden -g '!.git' -o -i -P '((?:password|passwd|secret|token|api[_-]?key)\s*[:=]\s*["'"'"'])[^"'"'"']{8,}' -r '$1...' "$R"
```

If git history is present, run the same patterns over it (`git -C "$R" log -p --all | rg -o -P '<pattern>' -r '$1...'`). A secret scanner that is already installed and runs offline may be used in addition; do not install one for this.

## Dependencies and MCP (H1 to H3)

Source redirection:

```bash
rg -n --hidden -g '!.git' -i -e '--index-url|--extra-index-url|\[\[tool\.uv\.index\]\]|registry\s*=|@[a-z0-9-]+:registry|"resolutions"|"overrides"|GOPROXY|GONOSUMDB|GONOSUMCHECK|GOPRIVATE|GOFLAGS=.*-insecure|^replace |git\+https?://|\.tgz"|FROM [^@\n]*$' "$R"
```

Unpinned versions:

```bash
rg -n --hidden -g '!.git' -P '"[^"]+"\s*:\s*"(\^|~|\*|>=?|latest|x\b)' -g package.json "$R"
rg -n --hidden -g '!.git' -P '^[A-Za-z0-9_.-]+\s*(>=|~=|\*|$)' -g 'requirements*.txt' "$R"
```

MCP configs and agent files that register servers:

```bash
find "$R" \( -name '.mcp.json' -o -name 'mcp.json' -o -name '*.mcp.json' \) -not -path '*/.git/*'
rg -n --hidden -g '!.git' '"mcpServers"|mcp-servers:|"command"\s*:|"url"\s*:|"type"\s*:\s*"(http|sse|stdio)"' "$R"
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

## Reviewing a whole repository

Run each search over the whole repository once, then group hits per skill folder. Build one table: skill, risky powers (G2), hosts contacted, hooks, scripts. Read it across rows: a skill that reads private data and another that sends to a host are one risk when both are installed.
