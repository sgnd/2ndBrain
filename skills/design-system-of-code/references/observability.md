# Observability and instrumentation

Adapted from the `observability-and-instrumentation` skill of addyosmani/agent-skills (MIT). The code samples were removed in favour of language-neutral lines, and the data-leaves-the-machine rule is ours. See `../SOURCES.md`.

Code you cannot observe is code you cannot operate. Observability is the ability to answer "what is the system doing and why?" from outside, using the telemetry the code emits. Write instrumentation beside the feature, the way you write tests. If a feature ships without it, the first bug report becomes archaeology instead of a query.

## Where telemetry goes: a decision for the person

Telemetry is data. It carries identifiers, timings and sometimes content, and sending it to another party is a decision about privacy and cost.

- By default write logs to standard output or a local file, and keep metrics and traces local.
- Do not add a hosted collector, a vendor agent, an exporter endpoint or a third-party SDK without the person's decision on where the data goes. Name the destination, what leaves, and who can read it, then ask: sending data to another party is another audience, wider than a request to add logging. A request that names the SDK or collector is the yes to adding it. Before the install runs, show the exact command with the pinned version and what changes in the project files (the manifest and the lockfile, for example). If the person gave that exact command themselves, with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes.
- Before adding any library that "just works" with telemetry, read where it sends data by default. Some send usage statistics or traces to a remote endpoint at start-up.
- Send nothing off the machine on your own initiative: no sample of production logs pasted to a service, no trace uploaded to get a second opinion.
- Never put secrets, tokens, passwords, connection strings or full personal data into logs, metrics or traces. Telemetry pipelines are a classic leak path. Allowlist the fields you log. Do not log whole request bodies.

## When to use this

- You build anything that will run in production.
- You add a service, an endpoint, a background job or an integration.
- An incident took too long to diagnose.
- You set up or review alerts.
- A change adds retries, queues, I/O or cross-service calls.

Not for diagnosing a failure that is happening now (use `fix-bugs`) or for profiling measured slowness. This file covers the instrumentation that makes those faster next time.

## Process

### 1. Define "working" before instrumenting

Telemetry without a question is noise. Write two to four questions on-call will ask:

```
FEATURE: payment retry
QUESTIONS ON-CALL WILL ASK
1. What share of payments succeed on the first attempt, and after a retry?
2. When a payment fails for good, why? (provider error, timeout, validation)
3. Is the provider slower than usual?
Every signal below must help answer one of these.
```

If you cannot name the questions, you are not ready to instrument. You will log everything and learn nothing.

### 2. Choose the signal for each question

| Signal | Answers | Cost | Example |
|---|---|---|---|
| Structured log | What happened in this case? | Per event, grows with traffic | `payment_failed` with the provider error code |
| Metric | How often, how fast, in total? | Fixed per series, cheap to query | p99 latency of provider calls |
| Trace | Where did the time go across parts? | Per request, usually sampled | One slow checkout split by step |

Metrics tell you that something is wrong, traces tell you where, logs tell you why.

### 3. Structured logging

Log events, not prose. Each line is an object with a stable event name and machine-readable fields.

```
bad:   "Payment 42 failed for user 7 after 3 retries"
good:  {"level":"warn","event":"payment_failed","payment_id":"42","provider":"p1",
        "error_code":"card_declined","attempt":3,"request_id":"r-81f"}
```

| Level | Meaning | Action |
|---|---|---|
| error | An invariant broke. Someone may need to act. | Investigate |
| warn | Degraded but handled (retry worked, fallback used) | Watch for trends |
| info | A significant business event (order placed, job finished) | None |
| debug | Diagnostic detail | Off in production by default |

**Correlation id on every line.** Create (or accept) a request id at the edge of the system and attach it to every log line, span and outbound call. Without it you cannot rebuild one request from interleaved logs. Return it in a response header so a user can quote it.

**Name the entry point when several write to one log.** A correlation id identifies a run. It does not say which code path started it. The same job reached from a scheduler, a replay endpoint and a manual command writes interchangeable lines to one sink. Attributing a line then falls back to elimination: reading scheduler history, the process table, a deploy log. That works only while those records exist. Stamp the entry point where the run starts, next to the correlation id, and carry both the same way:

```
scheduler tick           -> fields: entry_point="scheduler",       request_id=<new id>
POST /jobs/{id}/replay   -> fields: entry_point="replay_endpoint", request_id=<request's id>
command-line run         -> fields: entry_point="cli",             request_id=<env id or new id>
```

Use a field name that does not clash with the logging schema in use (some reserve `source`). Both fields must cross the same boundaries as the correlation id (queue metadata, HTTP headers). If a worker re-derives the entry point, it guesses. A field that merely correlates with an entry point is a hint, not an attribution: anything that can start the job can reproduce it.

### 4. Metrics

For request-driven services, measure RED on every endpoint and every external dependency: Rate (requests per second), Errors (failure rate), Duration (a histogram, not an average). For resources (queues, pools, hosts) measure USE: Utilisation, Saturation, Errors.

```
http_request_duration_seconds   histogram   labels: method, route_template, status_class
buckets (seconds): 0.05 0.1 0.25 0.5 1 2.5 5
status_class is "2xx", not "200"
```

**Cardinality is the failure mode.** Every distinct combination of label values is its own time series. Labels come from small fixed sets: route template, status class, provider name. Unbounded values do not belong in labels.

```
fine as a label:     route="/tasks/{id}"   status_class="5xx"   provider="p1"
never as a label:    user_id, email, request_id, full URL, error message text
```

Track percentiles, never only averages. An average hides the one percent of users having a terrible time. Read p50, p95 and p99 from histograms.

### 5. Distributed traces

Use an open standard for traces (OpenTelemetry is the common one) so you can change backends later. Add spans around meaningful units of work (`apply_discounts`, `charge_provider`) with the attributes on-call will filter by. Carry context across every asynchronous boundary (HTTP headers, queue message metadata), or the trace ends at the gap. Sample at a low rate by default and keep all errors where your backend supports tail sampling. Where the traces go is the decision described at the top.

### 6. Alerts

Alert on symptoms users feel, not on causes.

```
symptom (page):                    cause (dashboard, no page):
error rate above 1% for 5 min      CPU at 85%
p99 latency above 2 s              one instance restarted
queue age above 10 min             disk at 70%
```

Cause alerts fire when nothing is wrong and miss failures you did not predict. Symptom alerts fire when users are hurt, whatever the cause.

Rules for every alert:

1. It is actionable. If the answer is "ignore, it heals itself", delete it.
2. It links to a runbook, even three lines.
3. Its threshold and duration come from an objective or from history, not from a guess.
4. Two severities only: page (users affected, act now) and ticket (degraded, act this week). A third tier becomes noise.

**A minimum runbook, three lines:**

```
Runbook: high error rate on /tasks
Means:       the database connection pool is probably exhausted, or a bad deploy.
First check: count client backends in the database activity view and compare with the pool limit.
Escalate to: the on-call rotation for the database.
```

Add steps only when the first check cannot decide. A five-step runbook for the three common causes beats a twenty-step one that gets skimmed. Update the runbook when you close the incident that used it.

### 7. Check the telemetry itself

Instrumentation is code and can be wrong. Before saying done, trigger the paths and read the real output.

- Force an error in a test environment. Find it by request id. Confirm the fields are structured, not `[object Object]`.
- Send test traffic. Confirm metric series appear with the expected labels and sane values.
- Follow one request across parts in the trace viewer. No broken spans.
- Fire each new alert once (lower the threshold for a moment). Confirm it reaches the right channel and the runbook link works.

## Common rationalisations

| Rationalisation | Reality |
|---|---|
| "I will add logging after it works" | After becomes after the first incident, the most expensive time to find you are blind. |
| "More logs is more observability" | Unstructured noise slows incidents. Three queryable events beat three hundred prose lines. |
| "Printing to the console is fine for now" | You cannot filter, correlate or alert on it. A structured logger costs five minutes once. |
| "We will look at dashboards when it breaks" | Dashboards built with no question show everything except the answer. |
| "Alert on everything, tune later" | A noisy pager trains people to ignore it. |
| "A user id label makes debugging easier" | It also makes the metrics store fall over. Put it in logs and traces. |
| "Tracing is overkill for two services" | Two services already raise cross-service latency questions that logs cannot answer. |

## Red flags

- A change with retries, queues or external calls and no new telemetry.
- Log lines built by string joining instead of fields.
- No correlation id.
- One log fed by a scheduler, a webhook and manual runs with no field that names which.
- Metric labels that carry user ids, URLs or error text.
- Latency tracked as an average only.
- Alerts that fire daily and get acknowledged with no action.
- Cause alerts paging people while the user-facing error rate is not watched.
- Secrets, tokens or whole request bodies in logs.
- A telemetry library added with a default remote endpoint nobody chose.

## Checks before saying done

- [ ] The on-call questions are written and each signal maps to one.
- [ ] All log output is structured, with stable event names and a correlation id on every line.
- [ ] Each log written by more than one entry point carries an entry-point field, set at the start of the run and carried with the correlation id.
- [ ] No secrets, tokens or unredacted personal data appear in any line (check real output).
- [ ] RED metrics exist for each new endpoint and external dependency, with bounded labels.
- [ ] Latency is a histogram and p95 and p99 can be read.
- [ ] One request can be followed end to end without broken spans.
- [ ] Each new alert is symptom-based, has a runbook link and was test-fired once.
- [ ] The person decided where telemetry is sent, or it stays local.
- [ ] An induced failure in a test environment was located using telemetry alone.
