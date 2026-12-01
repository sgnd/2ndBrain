# App store review-risk pass

Read this before you submit an Apple platform app (iOS first; macOS notes at the end), or when a build was rejected. It is a report-only review: find likely rejection reasons and ways to make the review easier, from the point of view of the person who reviews the app. It changes no code in the first pass.

The store's published guidelines change over time. Do not quote a guideline number or claim a requirement is current from memory. Ask the person for the current wording, or label the point "unverified against the current guidelines". Topics are named below; numbers appear only where the source named them.

## 1. Rules for the pass

- Change no code. Offer a patch plan only after the report, if the person wants it.
- Review the code and project files. Give prioritised, concrete recommendations.
- Do not invent features, and do not claim something exists without evidence (a file and line, a symbol, a screen, a setting, an endpoint).
- Where you lack information, give a best-effort recommendation and mark what is an assumption and what check is still unverified. Unavailable evidence is not proof of a violation.
- The aim is fast approval with the least risk of a second review.

## 2. What to look at

| Area | Files and places |
|---|---|
| Metadata and configuration | `Info.plist`, entitlements, signing capabilities, `PrivacyInfo.xcprivacy` (privacy manifest), permission usage strings, URL schemes, associated domains, App Transport Security settings, background modes, push, tracking, app groups, keychain groups, widgets and live activities |
| Money | In-app purchase and subscription code (StoreKit), restore flow, paywall text and gating, any "buy on the website" or external payment link |
| Accounts | Login requirement, third-party sign-in (Sign in with Apple rule), account creation and in-app account deletion, demo mode, review test account |
| Content and safety | User-generated content, messaging, sharing, external links; filtering, reporting, blocking, published contact, removal path; claims about health, money or safety |
| Technical quality | Crash risks, background-task misuse, network and offline error handling, blank or dead-end screens, third-party SDK compliance (analytics, ads, attribution) |
| First run and reviewability | What the app is for in the first minute, whether the core loop works without special setup, restore purchases visible, pricing and trial terms clear |

## 3. Order of work

1. **Find the app's core.** Purpose, the top three user flows, what is required to use it (account, permissions, purchase). Identify the build system and minimum OS version.
2. **Flag the likely rejections first.** Permission usage strings missing or vague; privacy issues (collecting data without disclosure, tracking, fingerprinting); broken purchase flows (no restore, misleading price); a login wall with no explanation; claims that need substantiation; misleading UI, hidden features, incomplete app.
3. **Walk the compliance checklist** across privacy, payments, accounts, content and platform use (section 4).
4. **Then suggest improvements that reduce reviewer friction**: clearer onboarding, reviewer notes, demo data, test instructions.

## 4. Hotspots

**Privacy and tracking**

- Analytics or identifiers collected without disclosure; device identifiers used improperly.
- No privacy policy where one is required.
- Missing privacy manifests for SDKs that need them.
- More permissions than the feature needs; permissions requested at launch with no reason.

**Permissions**

- A missing `NS*UsageDescription` string for any permission the app really requests.
- Strings that say only "need camera" instead of what the feature does with it.

**Payments**

- Digital goods and features use in-app purchase.
- Paywall text states the price, recurrence, trial length and how to restore.
- Restore purchases works and is visible.
- Pushing users to an external payment for digital features: the rules depend on the storefront and change often. Verify the current rules for each storefront with the person; do not state a rule from memory.
- Reviewers have rejected for this (unverified against the current guidelines): do not write "free" or other price words in the app name, subtitle, keywords, screenshots or previews, even when the app is free (including text rendered inside a screenshot's UI, such as a button label).

**Accounts**

- If an account is required, the app explains why.
- If accounts can be created, deletion is reachable in the app.
- Third-party login may bring a requirement to offer an equivalent privacy-focused login option (Sign in with Apple is one such option). Verify the current login guideline with the person.

**User-generated content** (check each against actual code paths)

- Users agree to the terms **before** they can register or sign in, not merely find them somewhere. A prompt shown only to signed-in users after an update does not count; fresh installs and new sign-ups must meet it.
- The terms say there is no tolerance for objectionable content or abusive users.
- The agreement control starts unchecked and needs a deliberate action. A pre-checked box or implied consent is a finding.
- Reports of objectionable content are acted on within 24 hours; look for the moderation workflow or a commitment in the reviewer notes, not only the word "timely".
- Acting on a valid report means removing the content and ejecting the user who posted it.
- Blocking a user also notifies the developer (creates a report or moderation event), and the blocked user's content disappears from the blocker's feed at once, without a refresh or relaunch.
- Contact information for support is published.

**Completeness**

- Empty app, placeholder screens, dead ends.
- Network failures with no error handling.
- Onboarding that leaves the reviewer unable to find the point of the app.

**Claims**

- Health or medical claims without proper framing; financial advice without disclaimers; safety or emergency claims.

**Conditional checks** (only when they apply)

- Spam and differentiation: judge only from the shipped experience and listing; do not infer from a common purpose or a sparse description. Mention repeated low-effort submissions only with evidence.
- Live activities or other Apple services used for customer messaging: read the actual triggers, content, destinations and stop controls for spam or unsolicited messages. Do not infer a violation from use of the API alone.

## 5. Evidence standard

Every finding cites at least one of: file path and line range, class or function name, screen or route name, a specific setting in `Info.plist` or entitlements, an endpoint (domain and path). If a check depends on something outside the repository (screenshots, store listing text, server behaviour), mark it **Unverified** and name the smallest piece of evidence that would settle it.

## 6. Severity and effort

| Level | Meaning |
|---|---|
| P0 | Very likely rejection, or the app does not work for a reviewer |
| P1 | A common rejection reason, or serious reviewer friction |
| P2 | Risky pattern, unclear compliance, quality concern |
| P3 | Nice to have |

Typical P0 or P1: crash on launch; a permission requested with no usage string; a subscription paywall with no restore; a login wall with no explanation or demo path; the reviewer cannot reach the core value without special setup and no notes.

Typical P2 or P3: better empty states, clearer onboarding text, offline handling, a "why we ask" screen before a permission prompt.

Rate effort as S, M or L and confidence as high, medium or low.

## 7. Report structure

1. **Summary** (5 to 10 bullets): what the app is for, the top three approval risks, the top three quick wins.
2. **Risk register**, one row per finding:

| Priority | Area | Finding | Why a reviewer might reject it | Evidence | Recommendation | Effort | Confidence |
|---|---|---|---|---|---|---|---|

3. **Details**, grouped by privacy and data, permissions and entitlements, money, accounts, content and links, stability and performance, reviewability. Each finding says what you saw, why it is an issue, what to change, and how to verify.
4. **Reviewer's walk-through**: install and launch, first-run clarity, required permissions, access to core features, purchase and restore, links and support and legal pages, edge cases (offline, empty state), with pass or fail for each.
5. **Draft reviewer notes** for the submission form: steps to reach key features, any test account (placeholders, never real credentials in the report), unusual permissions explained, how to test purchases, demo mode if there is one.
6. **Next pass** (only after the report, only if the person wants it): code changes or a patch plan, wording for permission prompts and paywalls, a pre-submission checklist.

Do not put real credentials, tokens or personal data in the draft notes: the notes are shared and stored. Say where the person should add them.

## 8. macOS and other store targets

For a macOS app outside the store, notarisation and the hardened runtime matter more than review rules; for the Mac store, sandbox entitlements and the permission strings are the common rejection points. The same method applies: read entitlements and `Info.plist`, compare each entitlement with a feature that needs it, and flag the extras. For other stores, replace the guideline topics with that store's policy topics and keep the evidence standard.

## 9. Checks before handing over the report

- [ ] No code was changed.
- [ ] Every finding has evidence or is marked unverified.
- [ ] Guideline wording is either supplied by the person or marked unverified.
- [ ] Findings are ranked P0 to P3 with effort and confidence.
- [ ] Draft notes contain placeholders, not secrets.
