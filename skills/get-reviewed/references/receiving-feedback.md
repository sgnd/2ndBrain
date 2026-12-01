# Answering review comments

Read this when you have received review comments and must decide what to do with them.

Review feedback needs technical evaluation, not emotional performance. The rule is: verify before you implement, ask before you assume, and put technical correctness above social comfort.

## 1. The pattern

1. **Read** all the feedback first, without reacting.
2. **Understand**: restate each item as a requirement in your own words, or ask.
3. **Verify** against the code: is it true here?
4. **Evaluate**: is it right for this codebase, this platform and these callers?
5. **Respond** with a technical acknowledgment or a reasoned pushback.
6. **Implement** one item at a time and test each.

## 2. Unclear items come first

If any item is unclear, do not implement anything yet. Ask about the unclear ones, because the items may be related and partial understanding leads to a wrong implementation.

Example: the reviewer says "fix items 1 to 6". You understand 1, 2, 3 and 6. Do not do those and ask about 4 and 5 later. Say: "I understand 1, 2, 3 and 6. I need to know what you mean in 4 and 5 before I start."

## 3. Where the feedback comes from

- **The person who owns the work or the decision:** trusted. Implement after you understand it. Still ask if the scope is unclear. Skip to the action or a technical acknowledgment.
- **An outside reviewer, an automatic tool or another agent:** be skeptical and check carefully. Before you implement, ask:
  1. Is it technically correct for this codebase?
  2. Does it break existing behavior?
  3. Why is the code the way it is (history, a past decision)?
  4. Does it work on every platform and version we support?
  5. Does the reviewer understand the full context?
  If the suggestion looks wrong, push back with reasons. If you cannot check it, say so: "I cannot verify this without X. Should I investigate, ask, or proceed?" If it conflicts with an earlier decision by the owner, stop and discuss it with the owner first.

A suggestion from an automatic reviewer is a lead to verify, never an order. For a high-severity claim, try to refute it against the real code before you act.

## 4. "Do it properly" requests

When a reviewer says to implement something more fully (metrics with a database, filters, exports), search the codebase for real use. If nothing uses it, say: "Nothing calls this endpoint. Remove it instead?" If it is used, then do it properly. If the feature is not needed, do not add it.

## 5. Order of work

For feedback with many items:

1. Clear up anything unclear first.
2. Then work in this order: blocking issues (breaks, security), simple fixes (typos, imports), complex fixes (refactors, logic).
3. Test each fix on its own.
4. Check that nothing else regressed.

## 6. When to push back

Push back when the suggestion:

- breaks existing behavior;
- comes from a reviewer who lacks the context;
- adds something nothing uses;
- is wrong for this stack or version;
- ignores a compatibility reason;
- conflicts with an architectural decision already taken.

How: give technical reasons, not defensiveness. Ask specific questions. Point to working tests or code. Involve the owner when it is an architecture matter. If it is uncomfortable to push back, name the problem plainly anyway; hiding it helps nobody.

If you pushed back and were wrong, say so factually and move on: "You were right. I checked X and it does Y. Fixing." No long apology, no defending the earlier stance.

## 7. How to acknowledge correct feedback

Good:

- "Fixed. <What changed.>"
- "Good catch: <the specific issue>. Fixed in <place>."
- Just fix it and let the code show it.

Avoid: "You are absolutely right!", "Great point!", thanks for the item, and other agreement for show. The fix shows that you heard it. If you notice you are about to write thanks, state the fix instead.

Examples:

| Feedback | Weak reply | Good reply |
|---|---|---|
| "Remove the legacy code" | "You are absolutely right! Removing it now..." | "Checking: the build target is 10.15 or newer, and this API needs 13 or newer, so the old path is still used. The current code has the wrong bundle id. Fix it, or drop support before 13?" |
| "Implement full metrics tracking" | "Sure!" | "I searched: nothing calls this endpoint. Remove it, or is there a use I cannot see?" |
| "Fix items 1 to 6" | Does 1, 2, 3 and 6 and guesses the rest | "I understand 1, 2, 3 and 6. I need to know about 4 and 5 first." |

## 8. Replies on a hosting site

Draft each reply for the comment thread, not as a new top-level comment. Quote the facts you checked (a command and its result), not memory. Post it in the thread only when the person asks; that request is the yes for that reply, so check the facts, say in one line what you are about to post, post it and report. Resolve a thread only when the person asks, the fix is in the branch and the check has run. A request for one reply or thread does not cover the others: ask before you widen it.

## 9. Common mistakes

| Mistake | Better |
|---|---|
| Agreement for show | State the requirement, or just act |
| Doing it blindly | Check it against the code first |
| Many fixes in one batch with no test | One at a time, test each |
| Assuming the reviewer is right | Check if it breaks something |
| Avoiding pushback | Technical correctness beats comfort |
| Partial implementation of a related set | Clarify all items first |
| Cannot verify and proceed anyway | Say what you cannot verify and ask |

## 10. After the fixes

- A fix applied after a review voids the earlier verdict. Run the checks again. If you merged the base branch, build and run the checks again before you say ready.
- If the comments showed a class of problem, search for its siblings.
- If a generated file depends on the text you changed, regenerate it.
- Say plainly what you did not run.
