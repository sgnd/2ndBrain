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

Reason: the HTML parser ends a script element at the first closing script tag it sees, before any JSON parser runs. Without the replacement, a string containing a closing script tag followed by new markup breaks out of the JSON-LD and runs in your page.

**Write the replacement so it survives the string literal.** In JavaScript and Python source, `"\u003c"` written with one backslash is already turned into `<` by the language, so a replacement written that way replaces `<` with `<` and changes nothing. Escape the backslash itself:

```js
// JavaScript: '\\u003c' in the source is the six characters \u003c in the output
const json = JSON.stringify(data).replace(/</g, '\\u003c');
```

```python
# Python: "\\u003c" in the source is the six characters \u003c in the output
json_text = json.dumps(data).replace("<", "\\u003c")
```

Or use a serializer that does it itself: Go's `encoding/json` writes `<` as `\u003c` by default, and PHP's `json_encode` does with the `JSON_HEX_TAG` flag. `JSON.stringify` and Python's `json.dumps` have no such option.

**Check the rendered page, not the code.** Reading the code that builds the markup does not prove what the server sends. Look at the page source as the server sends it (the person saves it or pastes it, or says yes to a `curl` of an address you name first, or uses the browser's "view page source"; not the developer tools' element tree, which shows the page after parsing). Inside each `<script type="application/ld+json">` element, between its opening tag and its `</script>`, there must be no raw `<` at all, and the text must parse as JSON: a block that ends early is the break-out itself. To prove the escape works and not only that today's data has no `<`, render a page whose data holds one, on a local or preview build (a test product named `a</script>b`): its source must show `a\u003c/script>b`. A short check of a saved page (`page.html`), which reports each block:

```python
# run as: python3 -I check_jsonld.py page.html
import json, re, sys
page = open(sys.argv[1], encoding="utf-8", errors="replace").read()
tags = re.finditer(r"<script\b((?:[^>\"']|\"[^\"]*\"|'[^']*')*)>(.*?)</script", page, re.S | re.I)
blocks = [m.group(2) for m in tags if re.search(r"application/ld\+json", m.group(1), re.I)]
for i, body in enumerate(blocks, 1):
    try:
        json.loads(body)
        ok = "<" not in body
    except ValueError:
        ok = False
    print(i, "ok" if ok else "FAIL: a raw < or the block ends early")
if not blocks:
    print("no JSON-LD block found")
```

The expected text differs by serializer, and each form is correct: Go's `encoding/json` also escapes the greater-than sign (`a</script>b`), and PHP's `json_encode` with `JSON_HEX_TAG` writes an upper-case `C`, escapes `>` too and escapes the slash (`a<\/script>b`). What matters is no raw `<` and valid JSON. The opening tag may carry other attributes, in any order and with quoted values that hold `>`; the check reads them.

The check sees only what the server sends. JSON-LD that a script adds after the page loads is not in that source, so the check prints "no JSON-LD block found" or misses that block. For such a page, read the rendered element tree instead. Either ask the person to open the page in the browser's inspector, or open the page yourself in a browser that runs scripts when the person gave you its address for this task. Then find each `application/ld+json` script element, copy its outer HTML into a file and run the same check on it; and read the script that adds it: it must set the element's `textContent`, not build it inside an `innerHTML` string, where the same break-out applies.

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
