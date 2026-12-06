#!/bin/sh
# Checks the header of every SKILL.md in the library.
# Read-only: it reads files and prints what it finds. It contacts no network,
# installs nothing and changes nothing.
# A header passes when it is a YAML mapping with exactly two keys, `name` and
# `description`, each on one line; `name` equals the folder; and each value is
# valid YAML. A plain value may not hold ": " or " #" and may not start with a
# YAML indicator character; quote it instead. The check is stricter than YAML
# (one line per key, no nesting), so a header that passes here parses everywhere.
# Usage: sh skills/check-headers.sh [folder ...]   (default: the skills folder)
# Exit status: 0 when every header passes, 1 when one fails, 2 on a usage error.
# Needs: python3.
set -u
here=$(cd "$(dirname "$0")" && pwd)
[ "$#" -gt 0 ] || set -- "$here"
python3 -I - "$@" <<'PY'
import json, os, re, sys

KEY = re.compile(r"^([a-z][a-z0-9-]*): (.*)$")
INDICATORS = set("-?:,[]{}#&*!|>'\"%@`")


def value_error(raw):
    """Return why raw is not a valid one-line YAML scalar, or None."""
    if raw == "":
        return "empty value"
    if raw[0] == '"':
        if len(raw) < 2 or raw[-1] != '"':
            return "double-quoted value is not closed"
        try:
            json.loads(raw)  # a JSON string is a valid YAML double-quoted scalar
        except ValueError:
            return "double-quoted value has a bad escape or an inner quote"
        return None
    if raw[0] == "'":
        if len(raw) < 2 or raw[-1] != "'" or "'" in raw[1:-1].replace("''", ""):
            return "single-quoted value is not closed or has an inner quote"
        return None
    if raw[0] in INDICATORS:
        return "plain value starts with %r; quote it" % raw[0]
    if ": " in raw or raw.endswith(":"):
        return 'plain value holds ": "; quote it'
    if " #" in raw:
        return 'plain value holds " #", which starts a comment; quote it'
    return None


def check(path):
    with open(path, encoding="utf-8") as f:
        lines = f.read().split("\n")
    if lines[0] != "---":
        return ["no header: the first line is not ---"]
    try:
        end = lines.index("---", 1)
    except ValueError:
        return ["the header is not closed with ---"]
    problems, keys = [], {}
    for n, line in enumerate(lines[1:end], start=2):
        m = KEY.match(line)
        if not m:
            problems.append("line %d is not `key: value` on one line" % n)
            continue
        key, raw = m.group(1), m.group(2)
        if key in keys:
            problems.append("line %d repeats the key %s" % (n, key))
        keys[key] = raw
        why = value_error(raw)
        if why:
            problems.append("line %d (%s): %s" % (n, key, why))
    if sorted(keys) != ["description", "name"]:
        problems.append("keys are %s; only name and description are allowed" % ", ".join(keys))
    folder = os.path.basename(os.path.dirname(os.path.abspath(path)))
    if "name" in keys and keys["name"].strip("\"'") != folder:
        problems.append("name %s does not match the folder %s" % (keys["name"], folder))
    return problems


files = []
for root in sys.argv[1:]:
    if not os.path.isdir(root):
        print("check-headers: not a folder: %s" % root, file=sys.stderr)
        sys.exit(2)
    for d, subdirs, names in os.walk(root):
        subdirs.sort()
        files += [os.path.join(d, n) for n in sorted(names) if n == "SKILL.md"]

failing = 0
for path in files:
    problems = check(path)
    if problems:
        failing += 1
        print("FAIL  %s" % path)
        for p in problems:
            print("      %s" % p)
print("headers checked: %d, failing: %d" % (len(files), failing))
sys.exit(1 if failing else 0)
PY
