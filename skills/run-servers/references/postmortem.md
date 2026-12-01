# Postmortems

Read this when you write the review of an incident, a failed release or a near miss. A postmortem turns one bad day into a fix that lasts. It is blameless: it asks what conditions let the failure happen, not who failed.

## 1. When to write one

- A user-facing outage or degradation longer than about 15 minutes.
- Data loss, a security incident, a leaked credential.
- A near miss that would have been serious with slightly worse luck.
- A failure mode nobody had seen, or one that needed unusual manual action to fix.
- A release that had to be rolled back.

Small incidents get the short form (section 5). Skipping them hides patterns.

## 2. Blameless means

| Blame-focused | Blameless |
|---|---|
| Who caused this? | What conditions allowed this? |
| Someone made a mistake | The system allowed this mistake |
| Hide information | Share what we learned |

The test of a good cause is that fixing it would help the next person too. "The engineer ran the wrong command" fails that test. "The production and staging shells look the same, and nothing asked for confirmation before a delete" passes it. Name roles, not people, in the document unless a person chose to be named.

## 3. Timing

| When | What |
|---|---|
| During the incident | Keep the running log (`incident-response.md`). It becomes the timeline. |
| Within 2 days | Draft with timeline and impact while memory is fresh |
| Within 5 working days | Review with the people involved; finalise; create tracked action items |
| Two to four weeks later | Check the actions are done and working |

The sources gave different windows (72 hours, "day 3 to 5", 48 hours for publishing). This one separates a fast draft from a slower, checked final, because facts need confirming and the draft is cheap to correct.

## 4. The standard document

```markdown
# Postmortem: <short title>

Date of incident: <YYYY-MM-DD>   Status: draft | in review | final
Severity: <SEV level>            Duration: <hh:mm> (<start UTC> to <end UTC>)
Authors: <roles or names>

## Summary
Two to four sentences: what broke, for whom, for how long, and the main cause.

## Impact
- Who or what was affected, with numbers where you have them (requests failed, users, orders, data lost).
- What was not affected (say so; readers worry).
- Money or support load, only if measured.

## Timeline (all times UTC, from logs and the clock)
| Time | Event | Source |
|---|---|---|
| 14:23 | Deploy v2.3.4 finished | deploy log |
| 14:31 | First alert: error rate above 5% | alerting |
| 14:41 | Declared SEV2 | incident log |
| 14:58 | Rollback started | deploy log |
| 15:18 | Error rate normal; resolved | metrics |

## What happened
Narrative in plain words. Cause chain, with the evidence for each link.

## Causes
- Trigger: what started it (the change or event).
- Contributing conditions: what let the trigger do harm (missing test, alert threshold too high, missing review, unclear runbook).
- Why it was not caught earlier.

## Detection
What found it, how long after it began, what would have found it sooner.

## Response
What worked. What slowed us (finding the cause, getting access, rollback time).

## Where we got lucky
Things that limited the damage by chance. These are the next outage.

## Action items
| Priority | Action | Type | Owner | Due | Tracker |
|---|---|---|---|---|---|
| P0 | Add a test for X | prevent | <role> | <date> | <id> |
| P1 | Lower alert threshold to Y | detect | <role> | <date> | <id> |
| P2 | Write the rollback steps | mitigate | <role> | <date> | <id> |

## Appendix
Graphs, log excerpts (redacted), related incidents.
```

Rules for the document:

- **Every timeline row has a source.** A time without a log line or clock reading is a guess; mark it `~` and say so.
- **Times are UTC**, in one format. If logs came from machines with different clocks, say which skew you found.
- **Numbers are measured.** "About 12,000 users" needs the query that produced it. Do not invent money figures; leave the line out if nobody measured.
- **Do not fabricate certainty.** "Unknown: why the cache flush happened at 10:00" is a valid and useful line.
- **Secrets stay out**: redact tokens, addresses of customers, internal hostnames if the document leaves the team.

## 5. The short form (minor incidents)

```markdown
# Quick postmortem: <title>
Date: <YYYY-MM-DD>   Duration: <n> min   Severity: <level>

What happened: <two sentences>
Timeline: <four to six lines with UTC times>
Cause: <one sentence for the trigger, one for the condition that let it matter>
Fix now: <what restored service>
Fix later: <action, owner, date, tracker>
Lesson: <one line>
```

## 6. Finding causes: five whys, used carefully

Ask "why" until you reach something you can change. Rules that keep it honest:

- Each answer has evidence (a log line, a diff, a graph), not a story.
- Stop at conditions, not at a person's carelessness. If the chain ends with "someone should have noticed", ask why the system relied on noticing.
- Real incidents rarely have one chain. Draw two or three if the evidence shows them, and give each its own action.
- Count the contributing factors, not only the root: a trigger plus a missing safeguard plus a slow detection is three places to improve.

Example chain (service outage after a deploy):

1. Why did requests fail? The database connection limit was reached. (Metric: 100 of 100 connections.)
2. Why? Each request opened a new connection instead of using the pool. (Diff in the repository layer.)
3. Why did the change get through? The review focused on the bug fix, and no test exercises pool behaviour. (Review thread; test list.)
4. Why was it not seen sooner? The alert on connection use triggers at 90%, after errors had begun. (Alert rule.)

Actions: add a test that fails when the pool is bypassed (prevent); alert at 70% (detect); canary the deploy (mitigate).

## 7. Good action items

- **One owner, one date, one tracker item.** An action without these will not happen.
- **Type**: prevent (stops the cause), detect (finds it sooner), mitigate (reduces harm). A set with only "be more careful" is empty.
- **Small enough to finish.** Split "improve monitoring" into the alerts you will add.
- **Checkable.** Write the evidence that will show it is done ("alert fires in the staging drill").
- **Verified later**: at the follow-up, check that the action did what it was meant to, not only that the ticket closed.

## 8. Running the review meeting (when a team exists)

60 minutes: open with the blameless reminder (5); walk the timeline and fill gaps (15); discuss causes, what let it happen, what would have prevented it (20); agree actions with owners and dates (15); close by restating the lessons and the follow-up date (5). Redirect personal blame to the system. Record dissent. Time-box side topics.

For a one-person shop, the meeting is a pause: write the document the next day, read it back, and put the actions in the same tracker as other work.

## 9. Anti-patterns

| Anti-pattern | Why it fails | Instead |
|---|---|---|
| Blame game | Stops people reporting problems | Name conditions |
| Shallow analysis | Same incident returns | Ask why until the answer is changeable |
| No action items, or vague ones | Nothing improves | Owner, date, tracker, evidence |
| Actions never checked | Illusion of progress | Follow-up date in the document |
| Writing it weeks later | Timeline from memory | Draft within two days from the log |
| Timeline times from memory | Wrong ordering, wrong duration | Clock and log times only |
| Skipping small incidents | Misses patterns | Short form |

## 10. Checks before publishing

- [ ] Summary says what broke, for whom, how long, and the main cause.
- [ ] Every timeline row has a UTC time and a source.
- [ ] Causes are conditions with evidence; none ends at "human error".
- [ ] "Where we got lucky" is filled in honestly.
- [ ] Each action has owner, date, type, tracker item and a way to check it.
- [ ] No secrets, tokens or private data in the text or attachments.
- [ ] Prose passes the `write-docs` checks: plain words, facts that can be verified, no filler.
