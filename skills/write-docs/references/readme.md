# READMEs

Read this when you write a README or improve an existing one. A README is the front door: a stranger decides in about 15 seconds whether the project is for them and how to start. Improving an existing README means making its structure survive a skim, not decorating it. Every element must earn its place. This is not a generator: no banner for a single-tool project, no badge for a service that does not exist, no screenshot placeholder.

If the README is already accurate and easy to scan, say so and propose a smaller change. Do not rewrite for the sake of rewriting. API reference docs are a different document.

## 1. Modes

- **Upgrade** (default): run the whole workflow and rewrite the file.
- **Audit only**: run steps 1 to 3 and the checks in section 6; report findings with line references; do not rewrite.
- **Calibrate**: decide the presentation tier only (section 2) and give reasons.

## 2. Calibrate to the kind of project

Ask only what the repository cannot tell you: the kind of project, the audience (developers evaluating, or users installing), and which claims are true today (version, license, test status).

| Project kind | Tier | What fits |
|---|---|---|
| Single tool or library | Middle | A license badge and a version badge, one diagram if it helps, a few callouts. No banner |
| Collection or list | Fuller | A banner or hero only if it carries real information |
| Framework or methodology | Minimal or fuller | Plain prose can signal confidence |
| Commercial product | Fuller | Brand assets are real; still no invented claims |

Two archetypes cover almost every healthy README:

- **Minimal**: no badges or images, short prose, confidence from clarity. The first line says what it is, the first paragraph says why this one.
- **Full-component**: banner, badges, screenshots, feature list, community section. The page is browsed, not read, and the visuals carry information.

Middle tier may include: a short badge row, one diagram, native callouts, a comparison table, collapsible reference sections, explicit anchors. It does not include banners, sponsor tables, badge walls, animated demos or centred marketing headlines.

To calibrate, compare with two or three well-regarded READMEs of the same kind of project, if the person gives you some. Do not search the network unasked. If you did not compare, say "calibration skipped" and take the middle tier for a single tool. Never claim a comparison you did not make.

Project rules about badges win: when in doubt, keep a license badge and a version badge that match the `LICENSE` file and the latest tag, and nothing else. Badge images load from a third-party host whenever the page is viewed, so never add one for a paid or tracking service.

## 3. Method

1. **Calibrate** (section 2).
2. **Run the 15-second test** (section 4). Each failure is a work item.
3. **Build the fact list.** Mark every version, license, test claim, benchmark, link, badge and screenshot as true, stale or invented. Keep true ones, update stale ones from the repository, delete invented ones. A dead badge is worse than none.
4. **Rewrite in this order:**
   1. Hero: title, one sentence on the value, a short badge row if any, navigation links.
   2. Quick start: install and first use, copy-pasteable, within the first 40 lines.
   3. Why it exists: a comparison table beats adjectives.
   4. How it works: a diagram of seven nodes or fewer.
   5. Proof: real numbers from this repository, with the command that produces them.
   6. Reference material in collapsible sections.
   7. Limits: what the project does not do.
   Put explicit anchors (`<a id="install"></a>`) before headings that use non-ASCII characters or emoji, because automatic anchors for those are unreliable.
5. **Run the lint list** (section 6). Fix every error; justify each warning you keep.
6. **Ask the person to check the render** on the target platform: diagrams, badges, callouts, anchors, tables on a narrow screen. A static check cannot see rendering. Rerun the 15-second test after changes.

## 4. The 15-second test

- [ ] One sentence on the first screen says what the project does and for whom.
- [ ] A copy-pasteable install command appears within the first 40 lines.
- [ ] The title plus the first three sections answer: what is it, why use it, how do I install it.

An unchecked line is a work item. A README that hides its value inside a collapsed section fails the test.

## 4a. The first screen

The first screen is what shows before any scrolling, about 40 lines. It has six parts, in this order. Each is a work item when missing.

| # | Part | Rule | Check |
|---|---|---|---|
| 1 | What it is | One line of about 15 words or fewer, in the user's words, that names the thing and the gain. Not a list of everything it covers | Read it aloud; a stranger can say what the project is |
| 2 | Who it is for | One sentence, right under the line: who uses it and what they bring (their own agent, their own servers) | The sentence names a reader, not a market |
| 3 | A picture or a short demo | A real screenshot of the current interface, or a short block of real terminal output for a command-line tool. A library with no visible output gets a five-line usage example instead | The file exists and was made from the current version |
| 4 | Install | One command, in a code block, that works on the main platform. Other ways go behind a link | Run it, or mark it "not run" |
| 5 | The first three things people do | Three short headings or bullets, each one sentence and one link to its guide ("Ask a bot to fix a bug", "Add a server") | Each leads to something the reader can do in five minutes |
| 6 | Links | Docs, changelog, issues, license, in one row | Every link resolves |

Keep the part about how the project is built, its sources, its limits and its roadmap below the first screen.

Before and after (ours): a first sentence of about 50 words ("Plain-text skills for AI coding agents that cover the whole life of a product, from the first plan to code, tests, review, security, servers, releases and growth, ...") becomes "Skills for AI coding agents: text files an agent reads before it fixes a bug, reviews a change or ships a release." A project that has only a problem paragraph and a six-line feature list before the install command moves the install command up and the feature list below it.

The picture rule has one exception to the "no banner" rule of section 5: a real screenshot of a product with an interface is information, not decoration.

For a deeper upgrade of an existing README (badges, diagrams, callouts, a lint gate), use `readme-polish` if your library has it; this file does not repeat it.

## 5. Components and their limits

| Component | Use when | Skip when |
|---|---|---|
| Badge row (six at most) | License, language or runtime, version, real status | The thing the badge reports does not exist |
| Diagram (Mermaid, seven nodes or fewer) | A flow, a funnel, a decision path | A whole architecture panorama |
| Native callouts (`> [!NOTE]`, `[!TIP]`, `[!IMPORTANT]`, `[!WARNING]`, `[!CAUTION]`) | An install note, real evidence, a risk. One to three per README | Decoration |
| Collapsible `<details>` | Long command reference, file layout, FAQ | The core value, or the install command |
| Comparison table | Before and after, "it is / it is not", three or more items compared | Prose would be shorter |
| Explicit anchors | Non-ASCII or emoji headings | Short English headings |
| Banner image | A collection or commercial project with real assets | A single tool with no design assets |
| Table of contents | A README longer than about 300 lines | A short document |

Syntax:

````markdown
> [!NOTE]
> Operational detail worth reading before the first run.

<details>
<summary>Full command reference</summary>

| Command | Purpose |
|---|---|
| `tool run` | Run the pipeline |

</details>

```mermaid
flowchart LR
    A[input] --> B[validate]
    B --> C[transform]
    C --> D[output]
```
````

Tables: five columns at most (wider ones break on a phone), left-align text, right-align numbers. Images: a relative path to a real file that shows the current interface; a stale screenshot is worse than none; no placeholders or fake dashboards.

Anti-patterns:

- a banner on a single-tool repository;
- more than six badges, or a badge for something that does not exist;
- placeholder images, fake screenshots, "image coming soon";
- a diagram with more than seven nodes;
- tables wider than five columns;
- anchors that depend on automatic slugs for non-ASCII headings;
- the value proposition hidden inside `<details>`;
- stale claims kept because they sound impressive;
- version, license or feature claims that no command can check;
- marketing adjectives (see `tone-for-docs.md`).

## 6. Lint list (do by hand; run any project tool that exists)

| Check | Rule |
|---|---|
| Local links and image paths | Each target file exists |
| Badges | At most six; each points to a real service or file; no placeholders |
| Anchors | Links to `#section` match a heading; non-ASCII headings have explicit anchors |
| Diagrams | Seven nodes or fewer; they render |
| Tables | Five columns or fewer |
| First screen | Install command within the first 40 lines |
| Version | Equals the latest tag and the version file; no version without a tag |
| Commands | Each shown command was run, or is marked not run |
| Claims | Each test, coverage or benchmark claim matches a command the reader can run |
| Limits | A section names what the project does not do |

A second pass reads for honesty:

- [ ] No badge points at a service that does not exist.
- [ ] No placeholder image.
- [ ] No link added that the project does not actually relate to.
- [ ] No sentence claims a feature the code does not have.
- [ ] The first command works as written.

## 7. Proactive triggers

Raise these when you see them, even if you were not asked about the README:

- The first screen has no install command.
- The version in the title or a badge differs from the version file or the latest tag.
- A badge refers to a service the project does not use.
- A diagram has more nodes than the limit.
- A relative link or image points to a file that no longer exists.
- A table has more than five columns.

## 8. Basic structure for a new README

When a project has no README yet, write only what the reader needs, in this order, then stop:

```markdown
# Project name

One sentence on what it does and for whom.

## Quick start
1. Get the code: `git clone <url>`
2. Install: `<command>`
3. Run: `<command>`   (expected result: <what the reader sees>)

## Commands
| Command | What it does |
|---|---|

## How it works
Short overview; link to decision records for the reasoning.

## Limits
What it does not do.

## Contributing
How to propose a change; where the checks run.

## License
Name of the license, link to the file.
```

Every command in it is checked against the project's scripts or documentation, and the expected result is what you saw.

## 9. Output

The rewritten README (or a findings report in audit mode), a short calibration note, the fact list, the lint results, and the items still awaiting a human render check.
