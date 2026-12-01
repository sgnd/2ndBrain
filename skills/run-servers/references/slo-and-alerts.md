# Reliability targets and alerts (SLIs, SLOs, error budgets)

Read this when you decide what to alert on, when someone asks "how reliable must it be", or when a release decision depends on how much failure the service can still absorb. Many "targets" are a number nobody believes, copied onto every service. This reference ties a target to what users feel, turns it into a budget, and says what happens when the budget is spent.

## 1. Words

| Term | Meaning | Example |
|---|---|---|
| SLI | A measurable signal of what a user experiences | Share of requests that succeed |
| SLO | A target for the SLI over a window | 99.9% over 28 days |
| Error budget | 100% minus the SLO: how much failure is allowed | 0.1% of requests, about 40 minutes of full outage in 28 days |
| Burn rate | How fast the budget is being spent, as a multiple of the even pace | 14.4 means the whole 30-day budget is gone in 2 days |
| SLA | A promise to customers with consequences | Separate document, set looser than the SLO |

The SLO is tighter than any SLA, so you notice and fix trouble before you owe anyone anything.

## 2. Choose the SLI by the user test

Ask: when this signal turns bad, will a user notice? If the answer is "maybe", it is an internal metric, not an SLI.

| Signal | User notices? | Use as SLI? |
|---|---|---|
| Share of requests that fail (5xx, timeouts) | Yes | Yes |
| Share of requests slower than a threshold | Yes | Yes |
| Login or checkout success rate | Yes | Yes |
| Age of the newest data on a dashboard | Yes | Yes (freshness) |
| CPU or memory use | No | No: capacity metric |
| Restart count | Not until too late | No |
| Database query time | Indirectly | Only if it dominates user latency |

Common SLI shapes:

| Kind | Good events | Total | Use when |
|---|---|---|---|
| Success rate | Non-error responses | All requests | Request-driven services |
| Latency | Responses under the threshold | All requests | Speed is part of the experience |
| Availability over time | Time up | Time in window | Always-on systems with no request unit |
| Freshness | Data younger than the threshold | All data points | Value depends on recency |
| Correctness | Correct outputs | All outputs | Quality matters and ground truth exists |

Define each SLI exactly: what is counted, what counts as good, what is excluded (health checks, bots, internal callers), and where it is measured (load balancer, service edge, client). Write it as a query someone else could run. Write the ratio so higher is better: `(total - errors) / total`. Usually a 4xx is the caller's fault and does not count as bad, except where your own rate limiting (429) or authorisation errors are caused by you.

A success that takes 30 seconds is a failure for the user. Pair a success SLI with a latency SLI where speed matters. Pick the latency threshold from measured data (for example, the level your good days stay under), not from a guess.

Separate journeys with different stakes. "The API is 99.9%" averages checkout with browsing and hides both.

## 3. Choose the target from data

1. Measure the SLI for at least 30 days.
2. Choose a target the service has really sustained, slightly looser than your best recent window at first. A 99.99% target on a service that has never held it makes every blip a breach and every alert noise.
3. Pick a window: 28 days (four whole weeks, so weekends are counted equally) is a good default. Under 7 days is mostly noise; over 90 days gives slow feedback.
4. Write down an owner and the date of the next review. Review quarterly; services change faster than yearly.

## 4. Error budget arithmetic

```text
budget fraction = 1 - target
budget minutes  = budget fraction x window days x 24 x 60
budget requests = budget fraction x requests in window
```

| Target | 7 days | 28 days | 30 days | 90 days |
|---|---|---|---|---|
| 99% | 100.8 min | 403.2 min | 432 min | 1296 min |
| 99.5% | 50.4 | 201.6 | 216 | 648 |
| 99.9% | 10.08 | 40.32 | 43.2 | 129.6 |
| 99.95% | 5.04 | 20.16 | 21.6 | 64.8 |
| 99.99% | 1.008 | 4.032 | 4.32 | 12.96 |

At 99.999% over 30 days the allowance is about 26 seconds. That needs redundancy across regions, automatic failover and a team to run it. For a small service it is not an honest target.

## 5. Burn-rate alerts

Alerting on "error rate above 5% for 5 minutes" is noisy at low traffic and blind at high traffic. Alert on how fast the budget is being spent, over two windows at once:

```text
burn rate = observed bad fraction / allowed bad fraction
threshold = budget share to spend x SLO window hours / alert window hours
```

For a 30-day (720-hour) window:

| Alert | Long window | Short window | Burn-rate threshold | Budget spent when it fires | Action |
|---|---|---|---|---|---|
| Fast burn | 1 h | 5 min | 14.4 | 2% | Page |
| Slow burn | 6 h | 30 min | 6 | 5% | Page |
| Ticket | 3 days | 6 h | 1 | 10% | Ticket |

Check the arithmetic: 0.02 x 720 / 1 = 14.4; 0.05 x 720 / 6 = 6; 0.10 x 720 / 72 = 1. For a 28-day window (672 hours) the same shares and windows give 13.44, 5.6 and about 0.93. The target changes the allowed bad fraction, not these multipliers.

The alert fires only when **both** windows exceed the threshold. The long window filters spikes; the short window makes the alert clear quickly after the fault ends. In Prometheus-style syntax, for a 99.9% target:

```text
# fast burn: page
( error_ratio:rate1h > 14.4 * (1 - 0.999) )
and
( error_ratio:rate5m > 14.4 * (1 - 0.999) )
```

(Where `error_ratio:rate1h` and `error_ratio:rate5m` are recording rules for the share of bad events.) Adapt the metric names and label selectors to your system. Skip burn-rate paging for batch jobs (measure each run instead), for services with no history, and for internal tools where a ticket is enough.

## 6. Budget policy

A policy with no consequence is decoration. Write what happens at each state, in advance, and follow it:

| State | Budget left | Action |
|---|---|---|
| Healthy | Above 50% | Normal work; experiments allowed |
| Caution | 25 to 50% | Lower the risk of changes; no chaos experiments |
| Critical | Under 25% | Freeze risky releases; reliability work first |
| Spent | None | Only fixes that improve reliability ship; postmortem; review whether the SLO is right |

Another simple form for a small team: above 20% ship normally; 0 to 20% slow rollouts, no high-risk change; spent, feature freeze until the window recovers. Use the form you will really follow.

"Freeze" means: no production deploys except reliability fixes; every release needs the owner's sign-off; rollouts of new features pause. If breaches are frequent, the SLO is too tight or the system needs investment. Fix one of the two.

The budget starts a conversation with numbers: "we have 35% left, two rollbacks would spend it; ship behind a flag and ramp in steps with auto-abort on the burn-rate alert."

## 7. SLO review checklist

Flag these in any SLO document:

- [ ] Target 99.99% or higher with no evidence the service can hold it.
- [ ] Target at or below 99% with a user-facing SLI (probably the wrong SLI).
- [ ] Window under 7 or over 90 days.
- [ ] SLI vague ("everything is OK") or based on CPU or memory.
- [ ] No owner, no review date.
- [ ] No policy for what happens when the budget is spent.
- [ ] Single-window alert only.
- [ ] SLO and SLA mixed in one document, or SLO equal to SLA.
- [ ] Bot, health-check or internal traffic counted in the numbers.

## 8. Alerts that do not need a target

For a small service without SLOs, start with symptoms that a person must act on:

- the service answers a synthetic request from outside (uptime check, from two places);
- the error ratio over 10 minutes is above a threshold you chose from history;
- certificates expire in under 14 days (`edge-firewall-tls-proxy.md`);
- the newest successful backup is older than its window (`backups-and-restore.md`);
- disk use above 85% and inode use above 85%;
- the queue is older than its tolerance.

Each page should say what to look at first. A page with no action is deleted or turned into a ticket.
