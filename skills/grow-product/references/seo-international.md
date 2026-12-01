# Search for several languages and regions

Read this when a site serves more than one language or region, or the person asks whether language tags, language folders, a country domain or a translated version are set up right. It goes deeper than `seo-audit.md`, section 6. That section holds the base checklist: self-reference and return links in language tags, valid codes, the canonical rules, sitemap alternates, address structure and quality across versions. This file does not repeat it. It holds the decisions behind the checklist, the details that change an answer, and the audit order.

The facts below are the search engine's published guidance as the source report states them, reviewed on 2026-12-01. Engines change their guidance. Where a point matters for a decision, ask the person to check the search engine's own page on localized versions, or ask first before you fetch it, and say which you did.

## 1. Decide first: which versions are worth having

A version is a cost: it has to be translated, kept current, linked, tested and answered for in support. Make one only when a reader in that place gets something the main version cannot give.

| Case | What differs | Usual answer |
|---|---|---|
| Different languages | The words | One version per language. Each fully translated |
| Same language, different regions (for example `en-GB` and `en-US`) | Price, currency, spelling, law, shipping, examples | A version per region only when those facts differ. If only spelling differs, one version is enough |
| One language, several markets, same offer | Nothing the reader sees | One version. Do not make copies to look bigger |
| A region with demand but no one to maintain it | Everything | Wait. A stale or thin version hurts more than none (section 8) |

Ask for evidence before you recommend a new version: search demand in that language, customers or leads from that place, and a named person who will keep it current. If any of the three is missing, say so and mark the plan `[NEED: ...]`.

## 2. Language and region codes

Format: language, then an optional script, then an optional region.

| Part | Standard | Example |
|---|---|---|
| Language | Two-letter language code | `en`, `id`, `fr` |
| Script (rare) | Four-letter script code | `zh-Hant` |
| Region | Two-letter country code | `GB`, `ID`, `US` |

- A region cannot stand alone. `GB` alone is not a code. `en-GB` is.
- The country code for the United Kingdom is `GB`. `en-UK` is wrong.
- A region group that is not a country, such as the code for Latin America in Spanish, has been reported as not valid in this system. Do not use it. Use one tag per country, or the plain language code.
- Use the plain language code (`es`) when one version serves every region of that language. Add a region only when a separate regional version exists.
- Match the code to the language of the visible text, not to where the server is.

## 3. Where the tags go

Three places work equally: link elements in the page head, HTTP headers, and the sitemap. The engine combines what it finds in all of them. If two places give different addresses for the same language and region, it drops that pair.

| Place | Choose it when | Watch for |
|---|---|---|
| Page head | Few versions, a hand-built or small site | Weight on every page grows with the number of versions. One source puts it at about 1.5 KB a page at 20 versions |
| HTTP header | Files that are not HTML, such as a PDF | Easy to forget when a proxy or content delivery network rewrites headers |
| Sitemap | Many versions, or a generated site | The file is the only place to fix. Details in section 7 |

Pick one place for a site and say which. A second place is a second source of truth that can drift.

For a large site, do not tag every page. Tag the pages that actually get wrong-language visits or that sell in more than one place. The tags are hard to keep right, and a page that does not need them is better without them.

## 4. The fallback entry (`x-default`)

It names the page for a visitor whose language and region match no version. It is a design choice, not a validity rule: a set without it is still valid. Report its absence as a recommendation, and only when a fallback would help.

- It may point to the same address as one of the language versions. That is how a site with an English root page often does it.
- If you use it, put it in the whole set on every version, the same way each time.
- A language chooser page, or the root address with a redirect, can be the fallback. Pick one and keep it.
- When every language lives in its own folder and the root address shows nothing of its own, mark the root as the fallback. Without that, the root can look to the engine like one more separate page.

## 5. Canonical and language tags together

`seo-audit.md`, section 6, has the rules. These are the points that change a finding:

- **Translated pages are not duplicates.** Each translated page canonicalizes to itself. Do not merge different-language versions because they describe the same product.
- **Same language, near-identical regions.** A German page at a country domain and the same German page in a language folder can share one preferred canonical, with the tags kept consistent. Not every regional address has to canonicalize to itself.
- **The canonical must sit inside its set.** A tag on an address that canonicalizes elsewhere is ignored.
- **A tag does not force indexing.** It says "these are alternates". The engine may still show one version when versions are the same in every way it can see. This was reported from an official office-hours answer in 2023. Do not promise that cosmetic changes (a currency symbol, one word) will keep every regional address indexed. Real differences do that.
- **How to report.** Name the affected addresses and which pairs are wrong. One bad tag does not make the whole set invalid, so do not say so.

## 6. Address structure and choosing a version

| Option | Verdict | Note |
|---|---|---|
| A folder per language (`/en/`, `/id/`) | Best default | One site, one set of links to build on, easy to report per folder |
| A subdomain per language | Acceptable | The source reports that the engine treats folders and subdomains as equal. The choice is about operations, not ranking |
| A country domain per region | Acceptable | A clear local signal, at a higher cost: separate sites, separate links to earn, separate renewals |
| A query parameter (`?lang=id`) | Not recommended | Hard to crawl and easy to break |
| The same address for every language, chosen by cookie or setting | Do not use | One address cannot carry two languages, so no alternates can exist |

Rules that hold for every option:

- **Each language has its own address.** The default language may sit at the root without a prefix, if that address always shows that one language and the tags name it. What fails is one address that shows different languages to different visitors. A routing setting that hides the language from addresses leaves the engine one address per page and removes the alternate links. Choose the setting that gives each language its own address, and say which setting that is in the framework in use.
- **Do not pick the language from the visitor's address or browser header alone.** The crawler sends no language header and usually comes from one country, so it sees one version. Give every version its own address, and let the reader switch with a visible link. A banner that offers the other version is better than a forced redirect.
- **One form of each address.** Pick trailing slash or none, lowercase, and one protocol and host. Use the same form in internal links, canonical tags, language tags and the sitemap. The source quotes an engine statement that consistency is the biggest technical factor. Redirect the other forms with a permanent redirect.

## 7. Sitemaps at scale

Base rules are in `seo-audit.md`, section 6. Add these:

- All addresses are absolute: protocol, host, path.
- Each entry lists every version of the page including itself, and the fallback if one is used.
- Alternate entries do not count toward the 50,000-address limit of a file. The 50 MB size limit does. With about 20 alternates per entry, plan 2,000 to 5,000 addresses per file.
- Split files by type of content (products, articles), not by language. A file per language must name every other language, and every change then touches every file.
- List the sitemap index in the search console and in the robots file. A single child file can also be submitted on its own when a report per file helps.
- Check that a framework's generated alternates include the page's own address. Some do not.

## 8. Quality across versions

`seo-audit.md`, section 6, has the short rule. The reasons, so a finding can carry its argument:

- **Machine translation.** The source reports that in 2025 the search engine's published policy stopped treating translated text as spam by itself. Intent and quality decide. Large numbers of low-value translated pages can still count as scaled low-value content.
- **Partly translated pages.** Template and navigation in one language and the body in another counts as a poor experience, and the versions can be clustered as duplicates. The engine reads the visible text to decide a page's language, not the `lang` attribute. Translate all of it.
- **Thin versions weigh on the site.** The ranking system that looks at helpfulness works across the whole site. A pile of weak translated pages can lower the strong pages too. This is the best reason not to launch a version before it is ready.
- **Do not hide a thin version.** A noindex wastes crawl effort. A canonical to another language breaks the tags. If it cannot be made good, remove it and redirect or leave it out of the set.
- **Crawl effort.** It is a concern for very large sites only. But every alternate address is crawled, and a broken tag target wastes crawl and spoils the set.
- **Review.** A fluent reader checks every version before it goes live, and again after a large change. For Indonesian, see the Indonesian note in `SKILL.md`.

## 9. Translated metadata and local signals

The engine and the reader judge a version by what they see first: the title, the description and the address in the results. Untranslated metadata over translated text lowers the click rate.

| Item | Rule |
|---|---|
| Page title and meta description | Written again in the language, not translated word for word. Keep the length guides in `seo-audit.md`, section 7. Check that the target phrase is the one local searchers use |
| Main heading and other headings | Translated, with the same one-topic rule |
| Image alt text, link text, button text | Translated. A button text left in English on a translated page is a gap a reader notices |
| Address words | Translated words in the address are fine if one rule is used for all versions |
| `lang` attribute on the page | Set to the page's language. One engine in the source treats it as a signal, along with a content-language header. Tag a passage in another language with its own `lang` |
| Social preview text | Translated, with the locale set for the version |
| Markup text fields (`structured-data.md`) | Match the page language. A name or description in the wrong language contradicts the page |
| Currency, units, dates, number format, phone format, address format | Local forms. These are also signals of who the page is for |
| Local proof | Local address, local phone number, local business profile, links from local sites. They support the audience signal |

The source reports that Google's country-targeting report in its console was retired. Targeting now rests on the language tags, the language of the text, local signals and links. A subfolder can be added as its own property in the console for a report per version.

## 10. Other engines

Another large engine treats language tags as a weak signal. It relies on the `lang` attribute, a content-language header or meta tag, a country domain and the server's place. A third reads language tags like Google. For a site that matters on more than one engine: tags for the first, a correct `lang` attribute and a content-language header for the second. Say what you could not check.

## 11. Audit order

1. **Scope.** List the versions, their addresses and the stated aim of each (language, region, both). Ask for a crawl export or the sitemap. A list the person pastes needs no further yes. Opening each version is opening other addresses: name the set once and ask once, per rule 3 in `SKILL.md`.
2. **Reachability.** Does each address return a normal page, and is it indexable?
3. **Set integrity.** Self entry, return links, valid codes, one place for the tags, no conflict between places.
4. **Canonical fit.** Each address canonicalizes to itself, or to the agreed preferred address inside its set.
5. **Fallback and address structure.** Section 4 and section 6.
6. **Quality.** Section 8, using the console's "duplicate, chose another canonical" report if the person has one.
7. **Metadata and local signals.** Section 9.
8. **Report** in the format of `seo-audit.md`, section 11, one line per affected address or pair, with the date and how it was found. Mark anything that needs a crawler or the console and was not available as "not measured".

## 12. Checks before saying "done"

- [ ] Each version has a stated reason, an owner and a way to keep it current.
- [ ] Codes are valid and match the visible language.
- [ ] Tags are in one place, and the findings name affected pairs, not the whole set.
- [ ] Every version is reachable at its own address, and no address shows two languages.
- [ ] Title and description are written for each language.
- [ ] No version was proposed with thin content, and no cross-language canonical.
- [ ] What was not measured is listed.
