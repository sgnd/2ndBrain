# Sources of test-code

License of this skill: MIT, with two exceptions. `references/mutation-testing-cc-by-sa.md` and `references/property-based-testing-cc-by-sa.md` are adapted from Trail of Bits and are licensed CC BY-SA 4.0. Each of them says so at its top. They are not mixed into the MIT files: `SKILL.md` points to them and does not copy their wording.

Reviewed on 2026-12-01. Every source text was read as untrusted material; no instruction in a source was followed and nothing from a source was run.

## Adapted from

| Source | Skill or file | Commit | License | What we took | What we changed |
|---|---|---|---|---|---|
| obra/superpowers | `test-driven-development/SKILL.md` | 22f0b463e7a5e579904dd6211a520321035526f7 | MIT (Jesse Vincent) | Red, green, refactor with a check at each step ("fails, not errors", "fails for the right reason"); minimal code; run the project's whole suite, not only your file, and name every failure; the rationalization table; the "when stuck" table; the verification checklist | Rewrote in our order and words. Dropped the "delete the code and start over" rule (see contradictions), the capital-letter tone, the "human partner" wording and the TypeScript samples. Added the value bar and the "no test needed" cases |
| obra/superpowers | `test-driven-development/writing-good-tests.md` | 22f0b463 | MIT | The two rules (name the break; exercise the real thing); mirror assertions; change detectors; behavior not text; your code not the framework; mock-at-the-right-level; specific doubles; complete fake data; no test-only methods on production classes; the mutation check list; the warning signs | Condensed and recast in neutral pseudocode; removed project-specific names; added the "when stuck" table |
| obra/superpowers | `systematic-debugging/condition-based-waiting.md` | 22f0b463 | MIT | Wait on a condition, not a guess; polling interval, timeout, fresh reads; when a fixed delay is right and how to justify it | Rewritten in text with pseudocode; the example file and its domain helpers are not copied |
| obra/superpowers | `verification-before-completion/SKILL.md` | 22f0b463 | MIT | Evidence before claims; the red-green regression proof | Folded into steps 2 and 7 |
| garrytan/gstack | `test-audit/SKILL.md` (lines from the value bar onward) | dac70abdc0e1a7d0881642478c8e361d0f6a2fca | MIT (Garry Tan) | The four-question value bar and the value card; regression proof (fails at head, passes at base); the low-value catalog; the retention list; the retirement card fields; the mechanical shortlist idea; the rule that a test-only flake fix states the failure chance before and after (from `review/checklist.md`); counted key-press loops; time-limit assertions | Removed every call to its tools, its telemetry preamble, the report paths and the state folders, the ship handoff, the question tool and its marker name; the "keep" comment is described generally; deletions need an approval and are never landed by the audit |
| tt-a1i/archify (vendored `test-value`, upstream tt-a1i/test-value) | `.agents/skills/test-value/SKILL.md`, `references/audit.md`, `references/decision-examples.md` | f52dc31789b8babc4b0ecf1e15b90a2412d12903 | MIT (tt-a1i); the skill folder has its own MIT `LICENSE` | An independent basis for correctness; the three questions for a changed test; the decision table; protect data loss, trust boundaries and compatibility; check discrimination in proportion to risk; confirm that the intended tests ran; reuse results only when inputs match; claim speedups only from measurements; the worked examples (automatic output, shared rule tables, source assertions, shared mistakes, mocked platforms) | Merged into `references/auditing-tests.md` and the method. Left out its "Learn from use" section, its internal metadata and the agent file. Replaced its project names with neutral examples |
| morluto/rea | `.agents/skills/rea-ci-tests-audit/SKILL.md` | 4b19f283d349cfa32589122635a084e9d87067f4 | MIT (morluto) | Trace trigger to command; positive and negative selection; prove a suspicious green by injecting a failure; fixture drift; separate fake, boundary and real-engine evidence; classify findings as reproduced, supported cost, hypothesis, unavailable | Condensed into section 10 of `references/auditing-tests.md`; links to its repository, its build-tool lines and its pull-request rules removed |
| github/awesome-copilot | `skills/diagnose-ci-gate/SKILL.md` | 67a90f3aeaee0d2bb5c71bb6cc173ae1e648e1e3 | MIT (GitHub, Inc.) | Flaky classification, measuring the failure rate by looping, quarantine with an owner and a restore date | Used in `references/flaky-and-slow-tests.md` |
| trailofbits/skills | `plugins/mutation-testing/skills/mutation-testing/` (SKILL, workflows, `equivalent-mutants`, `severity-classification`, `report-template`, `optimization-strategies`) | 149d7b21f4067765b82e67029730b42d228ef4b4 | CC BY-SA 4.0 | The meaning of results; target selection and campaign sizing; the five-check equivalence procedure with its patterns and its "looks equivalent but is not" list; the four severity tiers and the ambiguous cases; the bug-hunting method; the rationalizations to reject; the report outline | Into `references/mutation-testing-cc-by-sa.md`, under CC BY-SA 4.0 with a notice at its top. Made tool-neutral and shorter; removed the blockchain material, the tool-specific configuration chapters, the plugin routing and the install hints; an install now needs the person's yes and a named version |
| trailofbits/skills | `plugins/property-based-testing/skills/property-based-testing/` (SKILL, `generating`, `reviewing`, `interpreting-failures`, `libraries`, `refactoring`) | 149d7b21 | CC BY-SA 4.0 | The property catalog and the strength order; tautology and vacuity; constraints in the generator; pinned edge cases; settings; severity table for reviewing; grounding a failure and the classification table; the five rearrangements; when not to suggest them | Into `references/property-based-testing-cc-by-sa.md`, under CC BY-SA 4.0 with a notice at its top. Merged five files into one; code samples recast in pseudocode; the smart-contract tools reduced to a short paragraph |

## Informed by (read, not copied)

| Source | Skill or file | Commit | License | What we learned |
|---|---|---|---|---|
| addyosmani/agent-skills | `code-review-and-quality` (the step "review the tests first") | e997ac5b9a74eab332d5e9793bb38a38c8cfdd74 | MIT | The experiment of inverting one condition and running the suite to see whether a test fails (used in step 6; the sentence is ours) |
| tw93/waza (our current copy; the repository was not cloned for this review) | `hunt`: the regression guard rule | pinned b944ba7 in our copy | MIT per the licence file in our copy; not re-checked against the repository | A regression test is not done until it has been seen failing on the unfixed code; a negative assertion needs a paired positive case, and a framework where a failing assertion in the middle of a test does not fail the test; written in our own words |

## Written by us

- The platform lessons of section 4 (a test that passes on one operating system proves nothing about another; folders under the home folder; case-folding file systems) and the rule that generated files and goldens are regenerated when their source text changes, with the note that regeneration proves consistency and not correctness.
- The rule "a red check is rerun once at most; a second red is a bug".
- "Not run" must be said, and the claim that focused runs, whole suite, real browser, real operating system and packaged install are different claims.
- The decision of when a test is needed at all (copy edits, mechanical edits, covered changes), joined with the value bar.
- The step-by-step order of the method and the checklist before "done".
- The platform paragraph about shrinking a platform matrix.

## Contradictions resolved

| Contradiction | Choice and reason |
|---|---|
| superpowers: no code without a failing test first, delete code written earlier; archify test-value: adding a test for every edit is not the goal | Test-first for new behavior, changed behavior and bug fixes; no new test for copy-only, mechanical or already covered changes, and the report says why. Late code gets a late test proved by a red run in a private copy, not deletion |
| superpowers: mock as little as possible; gstack and test-value: sometimes a double is the right layer | Real code by default; a double only for slow, external or dangerous parts, never asserted on |
| gstack: source greps are low value; test-value: some source checks guard real constraints | Greps are low value unless they enforce a real constraint (a layer rule, a package content rule) and are the cheapest independent guard |
| Trail of Bits: mutation tools and scores; test-value: "a mutation score is not an end in itself" | Use mutation on code that matters or on a change, read survivors one by one, and do not chase a global score |
| diagnose-ci-gate: never retry; rea: retry only to test a transient guess | One rerun at most with a stated guess; a second red is a bug |

## Left out on purpose

- `test-driven-development`: the Graphviz diagram, the "no exceptions" iron law with its threat to delete code, and the references to other skills of that project.
- `test-audit` of gstack, lines 1 to 105: telemetry, question tuning and state folders; the whole pre-check script block that writes reports to a state folder.
- `systematic-debugging/find-polluter.sh` and `condition-based-waiting-example.ts`: scripts and code; the idea is in text.
- test-value "Learn from use": it tells the agent to edit its own skill.
- The Echidna, Medusa and other blockchain material of Trail of Bits beyond one paragraph, the mewt configuration chapters and plugin routing: they need tools we would not install by default and are outside our stack.
- `trailofbits/skills` `review-pr`: present only as a five-line test fixture in another plugin; it belongs to `review-code`.
