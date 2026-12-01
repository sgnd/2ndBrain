License of this file: CC BY-SA 4.0

Author of the source text: Trail of Bits. Source: https://github.com/trailofbits/skills, files `workflows/analyzing-results.md` and `references/input-formats.md` in `plugins/mutation-testing/skills/mutation-testing/`, commit 149d7b21f406. License: https://creativecommons.org/licenses/by-sa/4.0/

This file is adapted from that text and stays under CC BY-SA 4.0. Changes we made: the six phases were kept but shortened and reworded; the "when not to use" part and the pointers to other skills of that project were dropped; the rationalizations were left out because `mutation-testing-cc-by-sa.md` already holds them; of the output formats, the C and C++ tools are kept in a short table and the smart-contract tool was left out; the rule to write the report to a fixed file name was changed to "when the person asks for a file". Nothing here implies that Trail of Bits endorses this text. The rest of the `test-code` skill is MIT; this file is not mixed into it, and anyone who reuses this file must keep this notice and the CC BY-SA 4.0 license.

# Analyzing the results of a mutation campaign

Read this when someone hands you the results of a campaign (survivors with file, line and change) and wants to know which survivors are real gaps in the tests and what to do about them. It is the procedure. The criteria live in `mutation-testing-cc-by-sa.md` (equivalence, the short tiers, the excuses to reject), in `mutation-report-and-severity-cc-by-sa.md` (the long tiers and the report layout) and, for hunting real bugs, in `mutation-bug-hunter-cc-by-sa.md`.

It does not run a mutation tool and it does not write the missing tests. It recommends. It also does not choose a tool.

## The six phases

### Phase 1: Read the input

1. Find the format. Most tools write JSON or CSV whose field names are clear. When the structure is not obvious, read the first 50 lines before you go on.
2. Confirm that it is mutation output: file paths, line numbers and a status.
3. For each survivor take: file, line, original code, mutated code, operator if given. Keep only the survivors (status "survived", "uncaught" or "alive").

Formats that are not self-describing:

| Tool | Where the survivors are | Anchor |
|---|---|---|
| mull (C, C++) | JSON in the mutation-testing-elements form: `files.<path>.mutants[]`, with `mutatorName`, `location.start.line`, `status`. Also SQLite (tables `mutant`, `mutation_point`, `mutation_result`) and HTML | Mutator names start with `cxx_` (for example `cxx_ge_to_lt`). Export SQLite to CSV or JSON first |
| dextool (C, C++) | JSON, SQLite or HTML: `file`, `line`, `operator`, `original`, `mutation`, `status` | Operator codes follow the usual names: AOR (arithmetic), ROR (relational), LCR (logical connector), SDL (statement deletion), UOI (unary insertion). Keep `"status": "alive"` |

These layouts may change between tool versions. If the real file differs, trust the file.

Exit: a list of survivors.

### Phase 2: Get the context

Group the survivors by source file, so that you read each file once. At each mutation site find out: what the code does, which types are involved, whether the code can run, and whether it is security-sensitive, money-related, business logic or only observability.

Exit: context for every survivor.

### Phase 3: Filter the equivalent mutants

Apply the five checks in `mutation-testing-cc-by-sa.md` to each survivor: type context, reachability, consumption, semantic comparison, a try at a distinguishing test. Put each survivor in one of three classes:

- equivalent: the behavior is identical;
- testing gap: an observable difference that the tests miss;
- unresolved: the checks are uncertain. Write down the evidence that is missing.

The patterns that look equivalent and are not (a boundary change, a loop bound, a removed event, swapped non-commutative operands, undefined behavior) are real findings.

Exit: every survivor is equivalent, a gap or unresolved.

### Phase 4: Give each gap a tier

Use the tiers in `mutation-report-and-severity-cc-by-sa.md`, by what the mutated code does. Explain uncertain impact instead of raising the tier. The tier ranks the work on the tests; it is not the severity of a vulnerability.

Exit: every gap has a tier.

### Phase 5: Analyze the gap in the tests

For each real survivor:

1. **Find the test file that should cover it.** Follow the language's habit: a `_test` file next to the source, a `test_` file, a `tests` folder, a test module in the same file, a mirrored folder. When the habit does not hold, search for imports of the mutated module.
2. **Read the tests that touch the code** and find the case that should have caught the change.
3. **Say why it did not:** a missing assertion, a branch no test runs, a missing edge case, too little variety in the inputs, or a test that runs the code and never checks its output.
4. **Say how to close the gap:** which assertion, which input, which branch.

If no test touches the mutated code at all, say that: it is a stronger finding than a weak assertion.

Exit: every gap has a test file, an explanation and a recommendation.

### Phase 6: Report

Follow the layout in `mutation-report-and-severity-cc-by-sa.md`. Write it to a file only when the person asks for one. Keep it as long as the findings need: each finding gets its context, its gap and its recommendation, and nothing is repeated in a summary.

## Rules for the whole analysis

- Analyze every survivor one by one. Do not skip, summarize or batch them: each gets context, an equivalence check, a tier, a gap and a recommendation.
- Work in tier order (1 and 2 first), so that the most valuable work is done if time runs out.
- Save your progress to a working file if the session may end before the analysis does.
- Write formally, in the third person, active voice, present tense. Use code format for paths and names. Describe a test change in words.
