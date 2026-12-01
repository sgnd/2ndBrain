# Skill library

This is a set of agent skills for the whole life of a product in a small team: from the first idea and the design, through code, tests, review and security, to servers, releases, docs and growth. A skill is plain text. An AI agent reads it before it does a kind of work, so that the work follows the same method each time.

Most of what is here was learned from skills other people published. We say where each part came from, at which commit, under which license, and what we changed. The library watches 62 sources. We install nobody's plugin, hook or script. Each skill is a folder of text files you can read in a few minutes.

## Safety rules

Every skill follows these rules (full list in `SPEC.md`, section 1).

1. Text only: `SKILL.md` and reference `.md` files. No hook, no script that runs by itself, no plugin or server config, no binary.
2. The header of `SKILL.md` holds `name` and `description` only. Nothing is fetched from a URL at run time.
3. A skill never tells the agent to install a tool or add a server without asking the person first, and it pins the version when it names one.
4. A skill never tells the agent to commit, push, publish, deploy, pay, delete or send unless the person asked, and never to skip a confirmation.
5. No secret passes through the agent, and no paid product is the default answer.

## The skills

| Stage | Skill | Read it when |
|---|---|---|
| Product | [plan-product](plan-product/SKILL.md) | A product or feature is still an idea or a plan: understand the problem, write requirements, choose what comes first, test the plan before launch. |
| Design | [design-interface](design-interface/SKILL.md) | Designing, building, restyling or reviewing the look and feel of an interface, web or Apple platforms. |
| Design | [check-accessibility](check-accessibility/SKILL.md) | Building, auditing or fixing anything people see or touch: keyboard, screen readers, contrast, motion, text size, against WCAG 2.2 AA. |
| Architecture | [design-system-of-code](design-system-of-code/SKILL.md) | Splitting code into modules, moving a boundary, designing an interface or HTTP API, changing a contract other code uses. |
| Code | [write-go](write-go/SKILL.md) | Writing, changing or reviewing Go: errors, goroutines, nil and slice safety, command-line tools. |
| Code | [write-swift](write-swift/SKILL.md) | Writing, changing or reviewing Swift and SwiftUI: state, concurrency, performance, navigation. |
| Code | [write-web](write-web/SKILL.md) | Writing, changing or reviewing web UI code: components, state, rendering, bundle size, edge runtimes. |
| Fix | [fix-bugs](fix-bugs/SKILL.md) | Before changing code to fix a bug, a failing test, a red CI check or a regression. |
| Test | [test-code](test-code/SKILL.md) | Writing, changing, reviewing or deleting tests; test-first work; flaky or slow tests; mutation testing. |
| Review | [review-code](review-code/SKILL.md) | Reading a change before it merges, asking for a review, or answering review comments. |
| Security | [secure-code](secure-code/SKILL.md) | While writing code that takes outside input, holds secrets, sets defaults, adds a dependency or calls a model. |
| Security | [audit-security](audit-security/SKILL.md) | Reviewing a change, a pull request or a whole codebase for vulnerabilities, judging whether a finding is real, finding other places a confirmed bug recurs, checking dependencies, CI workflows and release paths. |
| Data | [use-postgres](use-postgres/SKILL.md) | Designing a Postgres schema, tuning a query, writing a migration, running a Postgres server. |
| Operations | [run-servers](run-servers/SKILL.md) | A task touches a remote server, a backup, a certificate, a firewall, an incident or a postmortem. |
| Operations | [ship-releases](ship-releases/SKILL.md) | Preparing or reviewing a release: scope, CI, release notes, version, tag, rollout and rollback. |
| Docs | [write-docs](write-docs/SKILL.md) | Writing or editing technical docs, decision records, READMEs, commit and pull request text, API docs, diagrams, or text an agent will read. |
| Growth | [grow-product](grow-product/SKILL.md) | Getting a product noticed, understood, chosen or paid for: positioning, page copy, editing copy, conversion, pricing, launches, search audits, structured data, app store listings. |
| Working with agents | [work-with-agents](work-with-agents/SKILL.md) | Work is shared between agents or sessions, or an agent works a long time: plans in files, splitting work, briefs, handover, untrusted content, building and testing a skill. |
| Working with agents | [review-a-skill](review-a-skill/SKILL.md) | Before anyone installs, copies or updates a skill, plugin, hook, agent or server config: is it safe to use as text. |

## Which skill wins when two overlap

Each skill ends with a "does not cover" section that names where other work belongs. Those pointers agree with each other. The rows below are the places where two skills touch the same job.

| Overlap | Which one wins |
|---|---|
| Keyboard, focus, screen reader, contrast or text size in a design or in code | `check-accessibility`. `design-interface`, `write-web` and `write-swift` point to it. Where `write-web` or `write-swift` disagrees with it, the stricter rule stands. |
| How an interface looks (color, type, spacing, motion) | The project's design system first, then `design-interface`. `write-web` leaves visual values to them. |
| Words inside an interface (labels, errors, empty states) against page and marketing copy | `design-interface` for interface text. `grow-product` for positioning, conversion and landing copy. `write-docs` points to both. |
| Test process against how to write the test in one language | `test-code` for process. The language skill (`write-go`, `write-swift`, `write-web`) for details of the language. |
| The regression test for a bug | `fix-bugs` says when it is written and that it fails before the fix. `test-code` says how to write it well. |
| Retiring tests when code is deepened or a contract is removed | `test-code` decides whether a test goes. `design-system-of-code` may list old tests as candidates. Deleting a test needs the person's yes. |
| Security while writing against security review | `secure-code` while writing. `audit-security` for a finished change, a codebase, supply chain or CI. Each points to the other. |
| General review against security review of a diff | `review-code` for correctness, design and tests. `audit-security` for vulnerabilities and severity. |
| Running contributor code in CI under privileged triggers | `audit-security` decides. `ship-releases` follows it when it builds or changes a pipeline. |
| Module and contract design against Postgres schema and migrations | `design-system-of-code` for the contract and how it changes. `use-postgres` for SQL, indexes and migration mechanics. |
| Release notes and changelogs | `ship-releases` for what they say and the version. `write-docs` for how well the prose reads. Store "what's new" text also goes to `ship-releases`. |
| Runbooks and postmortems | `run-servers` for the content. `write-docs` for prose quality. |
| Decision records | `write-docs` owns the general rules. `design-system-of-code` says when a design needs one. |
| Reading untrusted content, safe use of a skill | `work-with-agents` for reading untrusted content during ordinary work. `review-a-skill` for the safety check of a skill, plugin or server config. |
| Writing a skill, `AGENTS.md` or `CLAUDE.md` | `work-with-agents` owns the mechanics of a skill (structure, header, testing it with an agent). `write-docs` owns the prose of any instruction file, a skill's text included. |

## Use a skill with any agent

Nothing to install. Do one of these:

- Copy the skill folder into the place your agent reads skills from.
- Or point the agent at the file: "Read `skills/fix-bugs/SKILL.md` and follow it."

`SKILL.md` is the entry point. Its header tells the agent when to read it. Longer material sits in `references/` and is read only when `SKILL.md` points to it. Several skills can apply to one task: read each one's "does not cover" section when two seem to fit.

## Sources and licenses

- [SOURCES.md](SOURCES.md) lists every source (60 are watched): repository, the commit we reviewed, license, and which skills adapted it or only learned from it. Each skill also has its own `SOURCES.md` with the files taken and what we changed.
- [LICENSES/](LICENSES/) holds the license text of every source we adapted text from, one file per source, named `<owner>__<repo>.txt`.
- A source with no license, or one that forbids commercial use, is read only. Its text is never copied.
- A few reference files are adapted from a CC BY-SA 4.0 source. Each sits in its own marked file, says so at its top, and stays under that license.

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
