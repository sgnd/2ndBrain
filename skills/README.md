# Skill library

This is a set of agent skills for the whole life of a product in a small team: from the first idea and the design, through code, tests, review and security, to servers, releases, docs and growth. A skill is plain text. An AI agent reads it before it does a kind of work, so that the work follows the same method each time.

Most of what is here was learned from skills other people published. We say where each part came from, at which commit, under which license, and what we changed. The library watches 65 sources. We install nobody's plugin, hook or script. Each skill is a folder of text files you can read in a few minutes.

## Safety rules

Every skill follows these rules (full list in `SPEC.md`, section 1).

1. Text only: `SKILL.md` and reference `.md` files. No hook, no script that runs by itself, no plugin or server config, no binary.
2. The header of `SKILL.md` holds `name` and `description` only. Nothing is fetched from a URL at run time.
3. A request that names a tool or module is the yes to adding it. The agent shows the exact command with the pinned version and what changes in the project files. If the person gave that exact command with a pinned version, or says yes to the one shown, the agent runs it and does not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes. A skill never tells the agent to add a server on its own.
4. A skill never tells the agent to commit, merge, push, publish, deploy, pay, delete or send on its own. An explicit request for one of these is the yes for exactly that action: the agent checks, says in one line what it will do, does it and reports. It asks only when the action is wider than the request or cannot be undone and was not named, and it never does an unasked one. Removing what the agent's own change replaces (a copy, a fallback, an alias, its tests, a replaced decision record) is part of that change, not a separate deletion: version control keeps it and the change description names it. A replaced note or document outside version control moves to a trash folder and is linked, never deleted for good without the person's word. A skill never says to skip a check or a confirmation the person asked for.
5. No secret passes through the agent, and no paid product is the default answer.

## The skills

| Stage | Skill | Read it when |
|---|---|---|
| Product | [plan-product](plan-product/SKILL.md) | A product or feature is still an idea or a plan: understand the problem, write requirements, choose what comes first, test the plan before launch. |
| Design | [design-interface](design-interface/SKILL.md) | Designing, building, restyling or reviewing the look and feel of an interface, web or Apple platforms. |
| Design | [check-accessibility](check-accessibility/SKILL.md) | Building, auditing or fixing anything people see or touch: keyboard, screen readers, contrast, motion, text size, against WCAG 2.2 AA. |
| Architecture | [design-system-of-code](design-system-of-code/SKILL.md) | Splitting code into modules, moving a boundary, designing an interface or HTTP API, changing a contract other code uses. |
| Code | [write-go](write-go/SKILL.md) | Writing, changing or reviewing Go: errors, goroutines, nil and slice safety, command-line tools, secure Go code. |
| Code | [write-swift](write-swift/SKILL.md) | Writing, changing or reviewing Swift and SwiftUI: state, concurrency, performance, navigation. |
| Code | [write-web](write-web/SKILL.md) | Writing, changing or reviewing web UI code: components, state, rendering, bundle size, edge runtimes. |
| Fix | [fix-bugs](fix-bugs/SKILL.md) | Before changing code to fix a bug, a failing test, a red CI check or a regression. |
| Test | [test-code](test-code/SKILL.md) | Writing, changing, reviewing or deleting tests; test-first work; flaky or slow tests; mutation testing. |
| Review | [review-code](review-code/SKILL.md) | Reading a change before it merges (your own, an agent's or a person's) and reporting on it. |
| Review | [get-reviewed](get-reviewed/SKILL.md) | Asking for a review of your own change, writing the commit message or pull request description, answering review comments, or looking at why a review missed something. |
| Security | [secure-code](secure-code/SKILL.md) | While writing code that takes outside input, holds secrets, sets defaults, adds a dependency or calls a model. |
| Security | [audit-security](audit-security/SKILL.md) | Reviewing a change, a pull request or a whole codebase for vulnerabilities, judging whether a finding is real, finding other places a confirmed bug recurs, checking dependencies, CI workflows and release paths. |
| Data | [use-postgres](use-postgres/SKILL.md) | Designing a Postgres schema, tuning a query, writing a migration, running a Postgres server. |
| Operations | [run-servers](run-servers/SKILL.md) | A task touches a remote server, a backup, a certificate, a firewall, an incident or a postmortem. |
| Operations | [ship-releases](ship-releases/SKILL.md) | Preparing or reviewing a release: scope, CI, release notes, version, tag, rollout and rollback. |
| Docs | [write-docs](write-docs/SKILL.md) | Writing or editing technical docs, decision records, READMEs, commit and pull request text, API docs, diagrams, or text an agent will read. |
| Growth | [grow-product](grow-product/SKILL.md) | Getting a product noticed, understood, chosen or paid for: positioning, page copy, editing copy, conversion, pricing, launches, search audits, structured data, app store listings. |
| Standards | [meet-standards](meet-standards/SKILL.md) | Work must follow a recognised standard or be ready for an audit or certification (ISO/IEC 27001, 27701, 42001, ISO 9001, SOC 2, PCI DSS, ASVS, SSDF, SLSA, WCAG, OpenChain, the life cycle standards): what each one is, whether it can be certified, and the evidence the work must leave. |
| Working with agents | [work-with-agents](work-with-agents/SKILL.md) | Work is shared between agents or sessions, or an agent works a long time: plans in files, splitting work, briefs, handover, untrusted content. |
| Working with agents | [write-a-skill](write-a-skill/SKILL.md) | Creating, restructuring, splitting or testing a skill: its folder, header, description, the form of its rules, and proving with a fresh agent that it works. |
| Working with agents | [set-agent-permissions](set-agent-permissions/SKILL.md) | Setting up a coding agent for yourself or a team: permission rules, tool servers and plugins, instruction files, transcripts and telemetry, and whether a rollout is used. |
| Working with agents | [review-a-skill](review-a-skill/SKILL.md) | Before anyone installs, copies or updates a skill, plugin, hook, agent or server config: is it safe to use as text. |

## Which skill wins when two overlap

Each skill ends with a "does not cover" section that names where other work belongs. Those pointers agree with each other. The rows below are the places where two skills touch the same job.

| Overlap | Which one wins |
|---|---|
| Keyboard, focus, screen reader, contrast or text size in a design or in code | `check-accessibility`. `design-interface`, `write-web` and `write-swift` point to it. Where `write-web` or `write-swift` disagrees with it, the stricter rule stands. |
| How an interface looks (color, type, spacing, motion) | The project's design system first, then `design-interface`. `write-web` leaves visual values to them. |
| A ban on a slop pattern against a part the design needs (icons, illustration, motion, micro-interactions, depth) | Both hold. A ban decides the form of a part, never whether the part is there: `design-interface`, `references/taste-and-originality.md` section 9, lists the parts each kind of page needs. A decoration already in place is reworked, not removed, unless the person says so. |
| Words inside an interface (labels, errors, empty states) against page and marketing copy | `design-interface` for interface text. `grow-product` for positioning, conversion and landing copy. `write-docs` points to both. |
| Test process against how to write the test in one language | `test-code` for process. The language skill (`write-go`, `write-swift`, `write-web`) for details of the language. |
| The regression test for a bug | `fix-bugs` says when it is written and that it fails before the fix. `test-code` says how to write it well. |
| Retiring tests when code is deepened or a contract is removed | `test-code` decides whether a test goes. `design-system-of-code` may list old tests as candidates. Deleting a test follows rule 4: the person named the tests, or said yes to the listed ones. Tests of code that the change itself removes go in the same change and are named in its description. |
| Security while writing against security review | `secure-code` while writing. `audit-security` for a finished change, a codebase, supply chain or CI. Each points to the other. |
| General review against security review of a diff | `review-code` for correctness, design and tests. `audit-security` for vulnerabilities and severity. |
| The two sides of a review | `review-code` for the reader: the method and the report. `get-reviewed` for the author: asking, describing the change, answering comments, learning from a miss. Each points to the other. |
| Running contributor code in CI under privileged triggers | `audit-security` decides. `ship-releases` follows it when it builds or changes a pipeline. |
| Doing the work against the evidence a standard expects of it | The skill that does the work decides how it is done. `meet-standards` names the record it leaves and where the record goes; each skill's "Standards this serves" subsection points to it. |
| Module and contract design against Postgres schema and migrations | `design-system-of-code` for the contract and how it changes. `use-postgres` for SQL, indexes and migration mechanics. |
| Release notes and changelogs | `ship-releases` for what they say and the version. `write-docs` for how well the prose reads. Store "what's new" text also goes to `ship-releases`. |
| Runbooks and postmortems | `run-servers` for the content. `write-docs` for prose quality. |
| Decision records | `write-docs` owns the general rules. `design-system-of-code` says when a design needs one. |
| Reading untrusted content, safe use of a skill | `work-with-agents` for reading untrusted content during ordinary work. `review-a-skill` for the safety check of a skill, plugin or server config. |
| Writing a skill, `AGENTS.md` or `CLAUDE.md` | `write-a-skill` owns the mechanics of a skill (structure, header, testing it with an agent). `write-docs` owns the prose of any instruction file, a skill's text included. |
| What an agent may do for a team (permissions, tool servers, plugins, instruction files, measuring a rollout) | `set-agent-permissions`. `review-a-skill` for the safety check of one skill, plugin or server config. `secure-code` for the tool-server configs of a product's own code. |
| Commit and pull request text | `write-docs` owns the layout and the prose (`references/commit-messages.md`, section 6: What and why, Included, How it was checked, Risk, Notes for the reviewer). `get-reviewed` says what a reviewer must find in each part and covers answering comments; it holds no layout of its own. |

## Use a skill with any agent

Nothing to install. Do one of these:

- Copy the skill folder into the place your agent reads skills from.
- Or point the agent at the file: "Read `skills/fix-bugs/SKILL.md` and follow it."

`SKILL.md` is the entry point. Its header tells the agent when to read it. Longer material sits in `references/` and is read only when `SKILL.md` points to it. Several skills can apply to one task: read each one's "does not cover" section when two seem to fit.

## Sources and licenses

- [SOURCES.md](SOURCES.md) lists every source (65 are watched): repository, the commit we reviewed, license, and which skills adapted it or only learned from it. Each skill also has its own `SOURCES.md` with the files taken and what we changed.
- [LICENSES/](LICENSES/) holds the license text of every source we adapted text from, one file per source, named `<owner>__<repo>.txt`.
- A source with no license, or one that forbids commercial use, is read only. Its text is never copied.
- A few reference files are adapted from a CC BY-SA 4.0 source. Each sits in its own marked file, says so at its top, and stays under that license.

## Check the headers

Run:

```
sh skills/check-headers.sh
```

It reads the header of every `SKILL.md` and fails when one is not valid YAML, holds a key other than `name` and `description`, or names another folder. It only reads, needs `python3`, and exits with 1 on a failure. Run it before every commit that touches a header. A description with ": " in it must be quoted, or GitHub and strict readers refuse the header.

## Check for upstream changes

Run:

```
sh skills/check-upstream.sh
```

It asks each source repository for its newest commit and compares it with `upstream.json`. It only reads. It downloads no file and runs nothing from a source. It needs `git` and `python3`, and the network.

| Output line | Meaning |
|---|---|
| `MOVED <repo> reviewed <date> at <old>, now <new>` and a compare link | The source has new commits since we reviewed it. |
| `UNREACHABLE <repo>` | The repository could not be reached: renamed, removed, private or no network. |
| `moved: N, unchanged: N, unreachable: N` | The totals. Sources that have not moved print nothing. |

A moved source is reviewed again before anything is taken: read the difference between the pinned commit and the new one with `review-a-skill`, take what improves a skill, then move the pin in `upstream.json` and `SOURCES.md`. A source is never followed automatically.

## Known limits

These skills were read three times by reviewers who did not write them, and the commands in two of them were tried on test fixtures. That is not the same as proven. What we know is not covered:

**run-servers**

- Its timed revert for a firewall change, `fw-try`, is tested in throwaway containers (`scripts/test-firewall-revert.sh`) for nftables, iptables and ufw, with the three cases that earlier reviews found; it is a second net, and a second way into the host stays the first. It is not tested on a real host after a reboot, nor against firewalld or a cloud provider's firewall. Two nearby cases are covered: going back to the old certificate after a renewal, and the rebind case (moving a service to `127.0.0.1` instead of blocking its port, which does not touch the firewall).
- Several statements about system tools say "verify with the manual page on the server". They mean it: behaviour differs between versions and distributions.
- The sshd procedure covers `sshd_config` and its drop-in files. On a system that starts sshd from a socket unit, the listen address and port are set there.
- `AllowGroups` and `PermitRootLogin no` lock out every automation account that was not listed first.

**review-a-skill**

- A search finds only the wording it names. A check done "only by search" is not a full check; the written result of a review says which checks were done by reading.
- The `show` printer hides the middle of long runs that look like secrets and marks every cut. A short secret inside joined words, and a passphrase made only of words, print in full.
- Letters that look alike across scripts, combining marks and a few invisible letters print as themselves; only the Unicode searches find them.
- The copy made for review leaves out `.git`, matching that exact spelling. A folder named with other letter cases is copied and listed, and its contents are not searched.
- The list of git configuration keys that can name a program is not complete. Read the whole configuration file of a repository that arrives with a skill.
- Hard links are checked on the review copy, where they are already split. Check them on the original folder.
- Text inside the pixels of an image, data appended to a real image, and the history of a repository that arrives with a skill are not reviewed.
- The commands were tried with ripgrep 15 and the `file` and `realpath` of macOS. Other versions and systems may differ.

**Apple platforms (design-interface, check-accessibility, write-swift)**

- API names and the system versions they need are pointers. Confirm each against Apple's documentation for the project's deployment target.

**Sources**

- Each source is pinned to one commit. What a source changed later is not here until it is reviewed again (`check-upstream.sh` says which moved).
- Two sources reached us through another repository's copy; `SOURCES.md` names both.
- Two repositories have no license file at their root. For them the library relies on the license each skill or plugin declares in its own file, quoted in `LICENSES/`.
- Named methods of product management (for example scoring models) are used as ideas; no text of theirs is copied.

If you find a limit that is not listed, or a step that does harm when followed exactly, open an issue: that is the kind of report this library most needs.
