# Structured data (JSON-LD)

Read this when the person wants to add, fix or check structured data, asks which type fits a page, whether some markup is allowed, whether a rich result is possible, or has errors in the search console. For the wider audit, read `seo-audit.md`.

## 1. Assess first

1. **Page type**: what kind of page, what is its main content, what rich results could apply.
2. **Current state**: existing markup, errors, rich results already showing.
3. **Goal**: which search appearance, and what it is worth to the business. Or a different consumer of the markup (an assistant, a feed).
4. Read the context file for the business facts.

## 2. Principles

1. **Accuracy first.** The markup must describe content that is visible on the page. Do not mark up what does not exist. Keep it current when the content changes.
2. **Use JSON-LD.** It is the format search engines recommend, and the easiest to maintain. Put it in the head or at the end of the body.
3. **Follow the engine's guidelines.** Use only markup the engine supports for the appearance you want. Avoid spam tactics.
4. **Validate everything** before you deploy and watch the console after.

## 3. Check feature support before you write code

Schema.org vocabulary being valid does not mean a search engine will show a feature for it. Before writing markup for a requested appearance, read the engine's current gallery of supported structured data.

As of late 2026 it was reported that: FAQ rich results stopped showing in Google in 2026; how-to rich results were retired in September 2023; and the sitelinks search box was retired in November 2024, so a site search action cannot bring it back, although website markup still supports site names. Confirm each against the engine's current documents before you tell anyone.

When a feature is gone, the type can still describe matching visible content for other consumers. Say that, ask which consumer needs it, and do not recommend adding it to win a retired appearance. A missing report for a retired type, or a test tool not detecting it, is not a broken setup. Do not remove unrelated supported markup.

## 4. Common types

| Type | Use for | Core properties |
|---|---|---|
| Organization | Company home or about page | name, url |
| WebSite | Home page, site identity | name, url |
| Article | Posts and news | headline, image, datePublished, author |
| Product | Product pages | name, image, offers |
| SoftwareApplication | App or software pages | name, offers |
| FAQPage | Visible question and answer content (see section 3) | mainEntity (question and answer pairs) |
| HowTo | Tutorials (see section 3) | name, step |
| BreadcrumbList | Pages with breadcrumbs | itemListElement |
| LocalBusiness (most specific subtype) | A real location | name, address |
| Event | Events and webinars | name, startDate, location |

Recommended extras: Organization (logo, sameAs links to profiles, contact point); Article (dateModified, publisher, description); Product (sku, brand, ratings, reviews); BreadcrumbList items need position, name and the page address.

Core properties are the usual ones, not a list of what a search engine requires. Some types have no required property at all, and others need one of several (for example Product needs `name` plus one of a review, an aggregate rating or offers). Always check the engine's page for the exact required and recommended fields of the feature you aim at (verify against Google Search Central for each feature).

### Examples

Organization:

```json
{
  "@context": "https://schema.org",
  "@type": "Organization",
  "name": "Example Company",
  "url": "https://example.com",
  "logo": "https://example.com/logo.png",
  "sameAs": ["https://www.linkedin.com/company/example"]
}
```

Software with a price:

```json
{
  "@context": "https://schema.org",
  "@type": "SoftwareApplication",
  "name": "Example Notes",
  "applicationCategory": "BusinessApplication",
  "operatingSystem": "Web",
  "offers": {
    "@type": "Offer",
    "price": "9.00",
    "priceCurrency": "USD"
  }
}
```

Several types on one page, tied together with `@graph` and stable identifiers:

```json
{
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "Organization",
      "@id": "https://example.com/#organization",
      "name": "Example Company",
      "url": "https://example.com"
    },
    {
      "@type": "WebSite",
      "@id": "https://example.com/#website",
      "url": "https://example.com",
      "name": "Example",
      "publisher": { "@id": "https://example.com/#organization" }
    }
  ]
}
```

Dates are ISO 8601. Addresses are full. Enumerated values match the vocabulary exactly. Prices in the markup match the price shown on the page.

## 5. Safe embedding

When you insert JSON-LD into HTML as raw text, JSON escaping alone does not stop a string that contains a script-closing tag from ending the script element early, and that lets whoever controls the string (a product name, a review, a user's bio) inject their own markup into your page. So, at the point where you put the serialized JSON into the page, replace every less-than sign `<` in it with the six characters backslash, `u`, `0`, `0`, `3`, `c`, written `\u003c`. Those six characters are a valid JSON escape for the less-than sign, so a JSON parser gives back the original text, and the browser's HTML parser never sees a `<` inside the script element.

Reason: the HTML parser ends a script element at the first closing script tag it sees, before any JSON parser runs. Without the replacement, a string containing a closing script tag followed by new markup breaks out of the JSON-LD and runs in your page. Check the result after you save this file or the code that does it: the six characters must be there, and not a bare `<` (print the bytes with `od -c` or search for the backslash form).

Do this at the HTML boundary. Do not delete legitimate characters from the data. In a framework that renders on the server, build the markup from data on the server, so a crawler that does not run scripts still sees it.

## 6. Validate and monitor

- **Rich-result test** of the search engine: checks only features that engine supports, and runs scripts.
- **Schema validator**: checks syntax for every type, whether or not a search engine shows a feature.
- **Search console**: enhancement reports for supported features. A retired type may have no report.

Common errors: missing required properties; invalid values (bad date format, relative address, wrong enumeration); a mismatch with the visible page. Validation proves structure, not display, and not ranking.

A static fetch cannot prove the absence of markup that scripts add (see the caution in `seo-audit.md`).

## 7. Local business markup

Use the most specific accurate subtype and a stable identifier per real location. Match the visible facts: location address, public phone, hours, coordinates. Do not mark service cities as invented branches. Do not publish a hidden home address through markup. A business that cannot publish an address cannot meet the address requirement of the local rich result: say so, protect privacy, and do not invent an address or promise eligibility from a service-area property alone. Self-serving review markup on a page does not earn review stars just because the page shows testimonials. Do not copy a profile rating into markup as a shortcut.

## 8. Pricing pages

Mark each plan as an offer with its real price and currency, so the numbers are in a form a machine can read. Keep the visible price in the page text too. See the pricing page teardown in `pricing.md`.

## 9. Output

1. The complete JSON-LD block.
2. A testing checklist:
   - [ ] The requested appearance is currently supported, or another consumer of the markup is named
   - [ ] It validates in the schema validator, and supported features pass the rich-result test
   - [ ] Required-field errors are resolved; recommended-field warnings reviewed
   - [ ] It matches the visible page
   - [ ] All required properties are present
3. Notes on where it goes in the templates, and who maintains the source data.

Questions to ask: What type of page? What rich results are hoped for? What data fills the markup? Is there markup already? What is the tech stack?
