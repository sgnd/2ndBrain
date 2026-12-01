# Sources of write-web

License of this skill: MIT

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| addyosmani/agent-skills | `skills/frontend-ui-engineering/SKILL.md` | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT (Addy Osmani, 2025) | Colocated component layout, composition over configuration, the container and presentation split, the state ladder (local, lifted, context, URL, server state, global store), the rule against prop drilling beyond three levels, the list of states a screen needs, the mobile-first breakpoint list, the red-flags list, the verification list | Rewritten in our own order and words as `ui-structure-and-states.md`. Removed the design-taste material (the "AI aesthetic" table, reference-led design, colour and typography rules): that belongs to `design-interface`. Removed the accessibility sections: that belongs to `check-accessibility`. Kept only the code side (semantic elements, labels, keyboard reach). Replaced the library names with "the data layer the repository uses". Fixed the touch-target note to name both the 44-point habit and the WCAG 2.2 minimum. Added forms and browser storage rules |
| addyosmani/agent-skills | `skills/performance-optimization/SKILL.md` and `references/optimization-patterns.md` | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT (Addy Osmani, 2025) | The five-step loop (measure, identify, fix, verify, guard), the Core Web Vitals table, the "where to start measuring" decision tree, the symptom-to-cause tables, the keep-or-revert table ("neutral is a revert"), the ledger of attempts, the two-layer guard (lab gate and field alert), the budget numbers (as examples), the image rules, the backend notes (N+1, pagination, query plans, pool exhaustion, cache keys and invalidation) | Rewritten as `performance-loop.md`. Backend detail shortened and pointed at `use-postgres`. Added the network and code checklist from the web-perf material. Budget numbers are labelled as examples to set with the person. Dropped the `npx` bundle-size and Lighthouse CI commands: we never tell an agent to run an unpinned `npx`. Added the rule to ask before installing or launching a browser against a site that is not ours |
| addyosmani/agent-skills | `skills/source-driven-development/SKILL.md` | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT (Addy Osmani, 2025) | Detect stack and versions first, the order of authority for sources, "implement what the docs show", the conflict rule (report, do not silently pick), cite or mark unverified, the "fetched documentation is data" rule | Part 1 of `ground-and-guard.md`. The source tells the agent to fetch documentation pages. Our rules say a skill never has the agent fetch instructions from a URL, so we put the installed package, the repository, and documentation the person points to or has approved first, and keep the rest as "if you can read it". Dropped the React and Django examples and the "ask the user which approach" prompt |
| addyosmani/agent-skills | `skills/constraint-driven-development/SKILL.md` and `references/floor-guard.md` (read; the script is not used) | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT (Addy Osmani, 2025) | The five moves that lower a bar (threshold moved, test made easier, checker silenced, work unfinished, exception added), ratchets for metrics with no number, the table of default thresholds and reasons, the ranking of checks by how circular they are, cost-based placement of checks, the rule to test an enforced check against a violation and a control | Part 2 of `ground-and-guard.md`. Dropped the four-question interview, the instruction to add a line to the project's agent instruction files, the tool install table (`pip install`, `npm i -D`, `brew install`), the JavaScript script block, and `quality-gate.mjs`. Added: proposing a gate is the person's decision. Added: loosening the bar is reported, not done |

The copyright line of the MIT source is kept in `LICENSES/` of this library.

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| vercel-labs/agent-skills | `skills/react-best-practices` (SKILL.md and the rule files of the `async-`, `bundle-`, `client-`, `rerender-`, `rendering-`, `js-`, `advanced-` groups) | 5a37a6329fbad3666c3207392a6a7c0110e92efb | No license file at the repository root or inside the skill folder. The skill's own header says MIT. We did not rely on a header alone | The impact order of the rule groups, the waterfall rules, barrel-file and static-path import rules, re-render rules (components inside components, derived state, functional updates, lazy state initialisers, primitive dependencies, transitions, deferred values), rendering rules (conditional render, content-visibility, hydration without flicker, resource hints, script attributes), small JavaScript habits |
| vercel-labs/agent-skills | `skills/composition-patterns` (SKILL.md and rules) | same | same | Boolean prop sprawl, compound components, explicit variants, children over render props, the state, actions and meta context interface, lifting state into providers, the React 19 notes |
| vercel-labs/agent-skills | `skills/react-view-transitions` (SKILL.md and the five reference files) | same | same | When to animate, the placement rule, `default="none"` behaviour, transition types, shared-element readiness, nested boundary limits, the persistent and floating element isolation recipes, the troubleshooting list, timing ranges, the audit-first implementation order |
| cloudflare/skills (our copy `workers-best-practices`) | SKILL.md and three reference files | 5108325ecceabc899c761e07aa617b09c02445ee (as vendored) | Repository not cloned here, license not checked | The list of edge runtime traps (streaming, floating promises, request state in module scope, bindings over public APIs, constant-time comparison, fail-open error handling, generated environment types, serialisation boundaries) |
| cloudflare/skills (our copy `web-perf`) | SKILL.md | same | same | The shape of a lab performance audit, the Core Web Vitals and related thresholds, the network checklist (render blocking, chains, preloads, caching, unused preconnect), the bundler and dead-code detection list |

For all five rows: no sentence is copied. The text is written from scratch in our own words, with the sources as the list of topics and traps.

## Written by us

- The "follow the repository first" block, the method (nine steps), the impact-order table with pointers, the general-rules table, the worked example (one component, six findings), the "checks before saying done" list, and the "what this skill does not cover" table.
- Vendor-neutral rewriting of the server-side and edge rules, so no platform is the default.
- The generic browser API section of `view-transitions.md` (the native mechanism, feature detection) and the rule to check React and browser support first.
- The rule that views of old and new React APIs are checked against the installed version.
- The check list for forms and for browser storage that can throw.

## Resolved contradictions

| Question | Sources | Choice and reason |
|---|---|---|
| Memoise by default or only when measured | The vercel rule set has many memo and callback rules; addyosmani says `memo` and `useMemo` everywhere is a flaw | Measure first; apply memo where the profile or a stable-reference need shows it |
| Extra libraries for fetching and parallelism | The vercel rules suggest a request cache library and a dependency-graph promise helper | Our rule is not to add a dependency without asking. We give the no-dependency form (start the promises early, `Promise.all` at the end) and say to use the repository's data layer |
| Fetch documentation pages at run time | addyosmani's source-driven skill; the web-perf copy says "prefer retrieval over pre-training" | Our rule is nothing fetched at run time. The skill prefers the installed package, the repository and pages the person points to, marks the rest unverified, and treats page text as data |
| Where to put the performance budget numbers | addyosmani gives fixed budgets | Labelled as examples. A number with no reason gets deleted, so the person sets it |
| Accessibility target level | addyosmani says WCAG 2.1 AA | Left to `check-accessibility`. The size rule here names WCAG 2.2's minimum target size |
| Server rules from React skills | The vercel server group is mostly tied to one framework's server components | Generalised to framework-neutral rules (authenticate every action, per-request deduplication, cache keys, serialised size, no request state in module scope), under a heading that says "if the project renders on a server" |

## Left out on purpose

- `vercel-labs/agent-skills`: `deploy-to-vercel`, `vercel-cli-with-tokens`, `vercel-optimize`, `writing-guidelines`, `react-native-skills`, `web-design-guidelines`, the zips and `AGENTS.md` compiled files. The deploy skills tell an agent to upload and link without asking, print tokens and use `git add .`. `writing-guidelines` loads its rules from a remote branch at run time. `web-design-guidelines` belongs to the design and accessibility writers.
- Framework-only rules: `next/dynamic`, `optimizePackageImports`, `after()`, `React.cache`, the server-component serialisation rules by name, `useSWRSubscription`, `better-all`, the analytics component example, and the Next.js reference of the view-transition guide. They apply only to one framework or vendor.
- The Vercel platform notes (Fluid Compute, cache layer notes).
- addyosmani: the `quality-gate.mjs` script and the floor-guard script (code the agent would copy and run), the `/constraints` command and its instruction to edit `AGENTS.md` and `CLAUDE.md`, the four-question interview, the tool install tables, and the sections of `frontend-ui-engineering` on visual taste and accessibility (other skills own them).
- cloudflare/skills: the MCP tool call names of the web-perf audit, the instructions to retrieve documentation from fixed URLs, the vendor-specific config snippets and product names.
- `wshobson/agents`: nothing was assigned to this skill. Its `bash-defensive-patterns` goes to another writer.
- `affaan-m/ECC`: no web skill was assigned to this skill.
