# Market research that can be checked

Read this before a plan carries a market size, a growth figure, a competitor table, or any claim with a number from outside. The aim is a report whose claims, calculations and assumptions can be audited by someone who was not there.

Adapted from the market-research method of K-Dense's scientific-agent-skills (MIT). See `SOURCES.md`. Its scripts and report templates are left out; this file keeps the method as text.

## 1. Rules

1. **Define before sizing.** Fix the product, customer, geography, channel, period, measure, unit, currency and base year, and the category system you use.
2. **Map every claim.** Each factual or numeric claim has an ID and points to the exact sources behind it.
3. **Separate kinds of statement.** Fact, estimate, calculation, forecast, opinion, recommendation. Do not write an estimate as a fact, a scenario as a prediction, or an interview theme as how common something is.
4. **Prefer primary evidence.** Official statistics, regulator records and filed company disclosures before secondary summaries.
5. **Keep the uncertainty.** Keep source conflicts, revisions, ranges and limits in the report.
6. **Make it repeatable.** Keep inputs in a table so someone else can recompute the result.
7. **Collect lawfully.** No deception, no personal data you do not need, no getting around access limits, no confidential material.

Do not imitate or imply a link to a consulting or research brand, invent citations, quotes, shares or paid-report figures, present TAM, SAM or SOM as one certain truth, treat a framework or a good-looking chart as evidence, or give investment, legal, tax or regulatory advice. Each of these makes a reader trust something that was not checked, or that you are not qualified to give.

## 2. The research contract

Settle these with the person before you start. Ask a focused question when a missing choice would change the result a lot. Otherwise state a provisional scope and go on.

- The decision, the audience, the deadline, and how big a difference would matter.
- The market boundary: what is in, what adjacent things are out.
- Who buys, who pays, who uses. At which step of the value chain.
- Geography, and how imports, exports and channels count.
- History window, forecast window, and the date of the last data pull.
- The measure: revenue, spend, units, capacity, users. Gross or net. Stock or flow.
- Currency, base year, nominal or real.
- Which sources are allowed, and whether primary research (surveys, interviews) is in scope.

## 3. Where to look, in order

1. Law, regulator decisions, official filings, official statistics.
2. A company's own filings or first-party disclosures.
3. A survey or study with methods you can inspect.
4. Institutional or peer-reviewed research built on identifiable data.
5. An industry association with disclosed coverage.
6. A reputable secondary summary.
7. A paid estimate you accessed lawfully, with scope and method you can inspect.
8. News and commentary: leads and dated events only, never a size estimate.

The best source differs by claim. A company filing is the authority on that company's revenue, not on the market's size. Prefer the national statistics agency or central bank for industry, labor, prices and population. Check definitions before comparing countries.

## 4. The source ledger

Give each source an ID (S-001, S-002 ...) and record: title, publisher, link or stable ID, type, publication date, retrieval date, the original producer when you reached it through an aggregator, geography, population covered, period, vintage, currency and base year, measure and unit, category system and version, status (preliminary, revised, final), method and limits, and license or terms.

If the publication date is not stated, write "not stated". Do not guess.

## 5. The claim ledger

Give each claim an ID (C-001 ...) and record: the exact text, the kind of statement, the source IDs, where it appears in the report, the as-of date, geography, unit, confidence, and the calculation or assumption IDs.

Rules:

- One citation at the end of a paragraph does not support unrelated sentences. Split claims that rest on different evidence.
- A calculation cites its inputs, not a source that never published the result.
- An aggregator and the source it repeats are not two independent confirmations.
- An interview theme is not how common something is.
- No public evidence of a feature means "unknown", not "no".

When two sources disagree: compare definitions, period, geography, currency, unit and sample. Decide whether they truly conflict or measure different things. Prefer the one closest to the original observation. If both remain plausible, show a range. Write the conflict and your rule for choosing. Do not average incompatible estimates, because the result matches neither definition.

## 6. Sizing a market as scenarios

**Do not add** manufacturer revenue to distributor or end-customer spend, production plus imports plus sales without a trade and stock reconciliation, parent plus subsidiary revenue, a bundle plus its parts, gross output plus value added, installed base plus yearly transactions, or overlapping segments. Give every component one disjoint coverage key and one shared denominator.

Compute two ways, independently:

```
Top-down:   TAM = sum of in-scope components that do not overlap
Bottom-up:  TAM = customers x addressable share x quantity per customer per year x price per unit
```

Then apply assumptions to each scenario:

```
SAM = TAM x share we can serve
SOM = SAM x share we can obtain
```

Use at least two really different scenarios (low, base, high is usual). State the time horizon, limits, evidence and assumptions. SOM is not a revenue promise. Report both methods, the gap between them as a share of their midpoint, what explains the gap, and which assumptions move the answer most. Do not average two methods that measure different things.

## 7. Forecasts

Mark which periods are observed, which are estimated and which are forecast. Record frequency, units, seasonal adjustment, breaks in the category system and the data vintage. For each scenario give a growth path or the equations behind it, the assumptions about demand, price, supply, rules, competition and timing, the evidence, and the conditions that would make the scenario wrong. Do not call scenario bounds confidence intervals. Do not attach probabilities unless you have a tested probability model.

Show the range by year, which assumption moves the end result most, and the value at which the conclusion flips.

## 8. Surveys and interviews

Disclose who paid, the target group, how people were found, mode and language, dates, number of respondents and per subgroup, weighting, response rate, the exact wording, precision and limits. Compare wording, answer options, order, group and mode before you read a trend across two waves. A changed question can look like a demand shift. If the wording changed, mark the break and report the waves separately.

AI-written "respondents" are simulations, not people. Label them so.

Do not collect more personal data than you need. Keep names and raw recordings out of the report. Do not use research as disguised selling. Do not pressure people to reveal an employer's or customer's secrets.

## 9. Competitors and concentration

Define product and geography from the customer's point of view first. Use lawful public evidence on one product edition, one geography and one date. Build one complete matrix and mark each cell with its source or "unknown". For shares, say what is measured (revenue, units, users), the denominator, the period, the remainder, and how much of the market the sources cover. Concentration measures are descriptive screens, not legal conclusions.

## 10. Units and definitions

Before you combine numbers, align geography, period, stock or flow, gross or net, unit and denominator. Convert currency with a named source and rate rule. Align base year and nominal or real. Keep the version of the category system. Record every conversion as a calculation.

## 11. Release gate for a market claim

- [ ] Boundary, category system, denominator, geography and period are stated.
- [ ] Every numeric claim maps to exact sources.
- [ ] Dates, method and limits of each source are recorded.
- [ ] Currency, base year, nominal or real, and units are consistent.
- [ ] The two sizing methods use disjoint coverage and are reconciled.
- [ ] TAM, SAM, SOM and forecasts are shown as scenarios with sensitivity.
- [ ] Survey or interview evidence carries its method, privacy and inference limits.
- [ ] Competitor evidence is lawful, dated and scoped, with "unknown" used honestly.
- [ ] Source conflicts and revisions stay visible.
- [ ] No invented figure, no personal data, no brand impersonation, no investment-advice framing.

A report that passes the gate still needs a human to read the sources behind the headline numbers. A tidy table does not prove a source says what the table claims.
