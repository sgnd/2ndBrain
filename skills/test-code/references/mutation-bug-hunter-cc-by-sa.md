License of this file: CC BY-SA 4.0

Author of the source text: Trail of Bits. Source: https://github.com/trailofbits/skills, file `workflows/bug-hunter.md` in `plugins/mutation-testing/skills/mutation-testing/`, commit 149d7b21f406. License: https://creativecommons.org/licenses/by-sa/4.0/

This file is adapted from that text and stays under CC BY-SA 4.0. Changes we made: the steps were reordered and shortened; the command lines were reduced to the idea (the tool's own help has the flags); the example finding was recast in neutral pseudocode; the routing and the pointers to other skills of that project were left out. Nothing here implies that Trail of Bits endorses this text. The rest of the `test-code` skill is MIT; this file is not mixed into it, and anyone who reuses this file must keep this notice and the CC BY-SA 4.0 license.

# Hunting bugs with surviving mutants

Read this when a mutation campaign has finished and the question is "is there a real bug behind the survivors?". A shorter version of the method is in `mutation-testing-cc-by-sa.md`; this file has the steps with their exits, the bug classes by mutation type and the write-up.

## The principle

A survivor shows a blind spot in the tests. Bugs hide in blind spots. A missing test is not a bug: it is a place to look.

The result you want is a confirmed bug with a reproduction. Report a survivor as a bug only after you read the code behind it and found something wrong. If you only want to rank gaps in the tests themselves, use the report in `mutation-report-and-severity-cc-by-sa.md`.

Use this for security review, code review, risk assessment of old code and checks before a release. It does not teach how to write the tests, and it does not judge test quality.

## Before you start

- A finished campaign with results you can read.
- The scope of the campaign and its inconclusive results (timeouts, skips). Write them down before you use any score to choose where to look.

## The steps

### Step 1: Find the risky code

1. Get the overview and list the files with survivors.
2. Cross the list with how sensitive the code is. Authorization, cryptography, parsing and input validation, and core business rules deserve a look whatever the score. Recently changed code with a low score deserves the most attention.
3. Pull the survivors for those areas only.

Rank the files in this order:

1. critical code with a low score;
2. critical code at any score (a high score in cryptography is still worth reading);
3. core logic with a low score;
4. everything else.

Exit: an ordered list of files.

### Step 2: Order the survivors inside each file

| Order | Survivors |
|---|---|
| Look at once | Error replacement in authorization, cryptography, parsing or validation; several error-replacement survivors on consecutive lines; "condition forced true" and "condition forced false" both surviving in security code; a removed statement on an authorization check |
| Look at next | Error replacement on error-handling paths; forced conditions in complex conditionals; removed statements on state changes; any function with several survivors |
| Lower priority | A single operator change; utilities; dead code (dead code is cleanup, not a bug) |

Exit: an ordered list of survivors.

### Step 3: Investigate each one

1. **Read the original code and the mutated copy.** Learn the intended behavior from the code around it. A defect the tool put in the mutant is not evidence about the original.
2. **Find out why it is untested.** The usual reasons, each pointing to a different kind of bug:
   - dead code (never called);
   - new code with tests not yet written;
   - an edge case no test triggers;
   - an error path behind tests that only walk the happy path;
   - a gap between unit tests and integration tests.
3. **Assess the risk.** Can outside input reach this code? What happens if it is wrong? Does it sit on a security boundary?
4. **Look for the bug class that fits the change:**

   | Survivor | Look for |
   |---|---|
   | Error replacement | Walk the path by hand. Check error handling and input validation for paths that quietly succeed |
   | Condition forced true or false | Run the branch no test runs. Look for off-by-one errors and unhandled empty or null values |
   | Removed statement | Is the statement needed at all? Does its state change really happen? |
   | Operator change | Is the comparison or arithmetic the one intended? Test the boundary |

5. **Try to reproduce.** Write a small test that shows the wrong behavior, run it and confirm the effect. A suspicion you could not reproduce is a likely bug, not a confirmed one.

Exit: each survivor is a confirmed bug, a likely bug, dead code, or correct code with weak tests.

### Step 4: Write the findings

Each finding has: the location; the evidence (the survivor, and what your own test showed); the issue; the impact and its severity; the reproduction; the fix.

Classify each one:

| Class | Meaning | Where it goes |
|---|---|---|
| Confirmed | Reproduced, impact verified | The bug list |
| Likely | Strong evidence, not reproduced | The bug list, marked as likely |
| Dead code | No input can reach it | A cleanup recommendation |
| Not a bug | The code is right and the tests are weak | A test-gap note |

Example, shortened:

```
Bug: expired tokens are accepted
Location: auth/verify, line 78
Evidence: the error path at line 78 is untested (an error-replacement
  survivor); a token that expired an hour ago verifies successfully.
Issue: the expiry comparison is inverted. It returns "expired" for tokens
  that are still valid and accepts expired ones. No test covered the error path.
Impact: expired tokens stay valid indefinitely. Severity: critical.
Reproduction: test "expired token is rejected": make a token that expired
  an hour ago; assert that verifying it returns the expired error.
  It fails today.
Fix: reverse the comparison on line 78 and keep the test.
```

Close with a short summary: the campaign numbers, the count per class, the confirmed bugs with location and severity, and what to do next.

## Patterns that tend to mean something

| Pattern | What it can mean | What to do |
|---|---|---|
| Several error-replacement survivors in a row | A block that never runs, or tests that tolerate errors | Check both whether the code runs and what the tests assert; decide if it is reachable in supported use |
| Forced-true and forced-false both survive on one line | The tests cannot tell the two outcomes apart: the condition never runs, or both branches run with no assertion on the difference | Look at the results for that line, then run both outcomes and assert on the difference |
| Survivors in catch blocks and error returns | The failure modes are not checked at all | Ask which errors can happen, whether an attacker can cause them, and whether they leak data or crash the process |
| Many mixed survivors in one security-sensitive file | Weak tests across the whole file | Read the logic by hand and look for ways around the checks, instead of going one survivor at a time |

## Working well

- One file or area at a time. Look at the top 10 to 20 survivors. The goal is high-impact findings, not complete coverage of a big result.
- Write a summary as you go, so you do not need to hold every finding in your head.
- When there are too many survivors, start with error replacement in authorization, cryptography and validation, prefer clusters over single survivors, and accept that some areas stay unexamined. Say which.
- When you cannot tell whether untested code is wrong, test it: write the reproduction, run the path and compare the real behavior with the intended one.
- If the code is right and only the tests are weak, say so. That is a legitimate result.
- If you find no bug, report that together with the scope and the unresolved cases. It does not show the area is free of bugs.
