# Accessibility

WCAG 2.2 and ISO/IEC 40500. The testing method is in `check-accessibility`; this file covers the claim and the records.

## 1. What the standards are

- **WCAG 2.2** is a W3C Recommendation of 2023. It has success criteria at levels A, AA and AAA, grouped under four principles (perceivable, operable, understandable, robust). Level AA is the usual target in law and contracts.
- **ISO/IEC 40500:2025** adopts the WCAG 2.2 text as an international standard; the earlier 40500:2012 was WCAG 2.0 (w3.org/WAI/news/2025-10-21/wcag22-iso).
- Neither is certified. Conformance is a claim the organisation makes and stands behind. Some companies sell audits and badges; those are opinions, not certificates.
- WCAG is written for web content. For native apps, its principles and most criteria apply in spirit; laws and procurement rules in some regions point to their own standards for software (for example EN 301 549 in the EU; not verified here).

## 2. Making a conformance claim

WCAG sets rules for a claim: it names the version and level, the pages or screens it covers (a complete process counts as a whole: if one step fails, the process fails), the date, and the technologies relied on. A claim covers whole pages; a page with one failing criterion does not conform at that level.

Steps:

1. List the screens and complete processes in scope (sign-up, sign-in, payment, settings, the main tasks).
2. Test each with `check-accessibility`: automated checks plus keyboard, screen reader, zoom and contrast checks by hand. Automated tools find only part of the failures.
3. Record the result per criterion and per screen (`evidence-templates.md`, accessibility test record).
4. Fix, retest, and keep the record.
5. Publish an accessibility statement (template in `evidence-templates.md`): what is claimed, known exceptions with dates for fixing, how to report a barrier, and the date of the last test.

## 3. What an auditor or a buyer asks for

- [ ] The accessibility statement, dated, with its scope.
- [ ] The test record per screen and criterion, with the method (automated, manual, assistive technology and version).
- [ ] Known failures with planned fix dates.
- [ ] Proof that accessibility is checked on each change to the interface (a line in the change record or a CI check).
- [ ] How users report a barrier, and the response to reports received.
