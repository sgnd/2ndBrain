# Cost of serving: splitting AI model spend by product, team and key

Adapted from the `llm-cost-allocation` skill of costory-io/finops-skills (Apache-2.0). Changed by us: shortened to the method, rewritten in our own words, vendor paragraph and scripts removed, dated prices, header names and version labels left out so the text does not go stale. Check each provider's current documentation for endpoints, fields and prices.

Read this when a product pays an outside AI model provider per use, and someone asks what each product, feature, team or key costs, wants to charge back or show costs, has token counts but no money, or sees a gap between their own math and the invoice. It supports pricing: you cannot price an AI product without knowing its cost to serve.

Everything here is read-only. It reads reporting data. It changes nothing at the provider.

## 1. Two kinds of data

An invoice says what the provider charged. Finance wants it by team or product. Between them are two kinds of data that providers expose separately:

| Kind | What it holds | Typical grouping |
|---|---|---|
| Usage data | Token counts per time bucket | By key, workspace or project, model, service tier, and sometimes the user behind a request |
| Cost data | Money, usually per day | By workspace or project, sometimes also by key (check the provider's newer reporting) |

Rules:

1. **Take money from the provider's cost report** whenever it can group the way you need. That is what you are billed.
2. **Rebuild cost from usage times a price book** only when the cost report cannot answer: it cannot group by key, history is outside its window, a split needs more groupings than one request allows, you need a split per feature from your own request logs, or you want a "what would this cost on another model" estimate.
3. **Always reconcile**: computed total against the provider's total for the same period, the gap as a percent, and the named causes. Never hide a gap. Never scale it away in silence.

## 2. Set up

- **Access.** Reporting usually needs an organization-level admin key. Such a key often has full access to the admin interface, not only to reports. So give the job its own key with an expiry date, keep it in a secrets manager, rotate it, and prefer short-lived credentials or a read-only analytics scope where the provider offers one. A key made for ordinary requests does not work for reporting.
- **Secrets.** Keys go in environment variables set by the person, in their shell. Do not paste a key into the chat, echo it, write it to a file or a command line, or put it in an address. If a person pastes one, tell them to rotate it. Do not run reporting calls yourself with a key you were given in text. Give the person the call to run.
- **Price book.** A machine-readable list of per-token prices, pinned to a version (a commit or a dated copy) for each month you price, because list prices are overwritten when they change. Archive the version with the output. Layer your own overrides on top for negotiated rates and for models or modes the list lacks.
- **Mapping.** A small table the owner keeps, the only place where "who owns this" lives:

```
kind,id,team
api_key,<key id>,search
workspace,<workspace id>,support-bot
project,<project id>,growth
```

Match by key first, then by workspace or project. Anything else goes into an explicit UNMAPPED row. Per-feature splits need one key, workspace or project per feature. If several features share a key, the provider cannot split them and you need your own request logs.

## 3. Pricing traps

Each is a place where "tokens times the input price" is wrong. Check the provider's current price page for the actual multipliers.

- **Cache writes** are priced above normal input, and may have more than one duration class. **Cache reads** are priced below normal input, at a rate that differs by model. Use the per-model figure, never a fixed ratio.
- **Uncached input counts** may or may not include cache tokens, depending on the provider. Read the field definition. Do not add cache tokens and price them all at the input rate.
- **Batch** work is cheaper and stacks with caching. If batch rows were priced at full rate, the overstatement is the full-rate cost minus the batch-rate cost. That equals the batch-priced amount only when the batch discount is 50 percent (full rate is twice the batch rate); with another discount, compute it from the real rates.
- **Long prompts** may cost more per token above a size threshold, and a report that aggregates per bucket may hide which requests crossed it.
- **Data location options** can add a surcharge on every token class.
- **Premium speed or priority modes** have their own prices that a public price book may lack. Add overrides, or the rows stay flagged. Requests under a capacity commitment may show usage but no token cost, because the fee is billed separately.
- **Tool fees** (web search per thousand calls, code execution by container hour, hosted sessions by hour) may appear in the cost data and not in token usage. They show up as a positive gap.
- **Training and tuning** is a cost line, not usage.
- **Other endpoints** (embeddings, images, audio, vector stores) have their own usage data. A calculator that prices only text completions will show them as a gap.

## 4. Reconcile

Print this next to every allocation:

```
computed (estimate, list price)   <amount>    price book: <version>
provider-reported                 <amount>    <report>, <period>
gap                               <amount> (<percent>)
```

Gap = (computed - provider) / provider. As a rule of thumb, not a provider threshold: within about 2 percent is pricing noise. Above about 5 percent means a trap above was missed.

Likely causes by sign:

- **Computed higher**: commitment usage priced at list while the provider shows zero; negotiated discounts (the provider may show a list amount against the billed amount); a price book newer or older than the month.
- **Computed lower**: costs with no usage rows (tools, hosted sessions, other endpoints); unpriced models or modes; long-prompt surcharges hidden by aggregation; cache writes with no price in the book.
- **Timing**: reporting data refreshes in hours and can be revised for days after month end. Close a month after the revision window. Credits are usually not subtracted.
- **Scope**: some plans' usage reports leave out parts that the cost report includes, so they cannot be reconciled against each other.

For a chargeback, bill the provider-reported amount. If you only have computed per-key costs, allocate the provider's total pro rata to the computed shares and show the gap as its own line. Never present an estimate as billed money.

## 5. Report

```
# AI model spend by team: <provider(s)>, <period>

## Summary
<total billed, top three teams with share, unmapped share, the gap>

## By team
| Team | Provider-reported | Computed (estimate) | Share | Top model | Notes |
| UNMAPPED | ... (always shown, even when zero)

## By key, workspace or project (top 20)

## Reconciliation
<computed against provider, gap percent, named causes, price book version, flag count>

## Before you act
<unmapped keys to assign, shared keys to split, unpriced rows, a period still open for revision>
```

Rules for the numbers:

- Label every figure: provider-reported (billed, from a cost report), computed estimate (usage times price book, at list price unless overridden), or measured (token counts).
- Show UNMAPPED and "no key" (test consoles, some hosted sessions, short-lived credentials) explicitly. Never fold them into the largest team.
- Keep the price book version and the mapping version with the output, so a month can be recomputed the same way.
- Changes such as removing seats or setting spend limits are decisions for the person. Present them. Do not run them.

## 6. When you cannot run it yourself

If you have no access to the person's environment, write out the complete, filled-in call or query in your answer, with their period and names already substituted, so they can run it as it is. Then read the output they paste back using the rules above.

Spend through a cloud provider's marketplace or model service shows up in that cloud's billing export, not in the model provider's reports. Use the cloud billing export and split by project, resource or deployment, since labels may not reach the model line items.
