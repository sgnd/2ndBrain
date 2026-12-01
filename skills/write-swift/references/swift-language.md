# Swift language habits, formatting, localisation, hygiene

Read this when you write plain Swift (outside the view tree), format values for display, add user-facing text, or run the final hygiene check.

## Contents

- Modern Swift habits
- Errors and force unwraps
- Formatting values
- Localisation
- Project hygiene
- Checklist

## Modern Swift habits

- Prefer Swift-native strings: `replacing("a", with: "b")` over `replacingOccurrences(of:with:)`.
- Prefer modern Foundation: `URL.documentsDirectory`, `url.appending(path:)`, `Date.now`, `Date(string, strategy: .iso8601)`.
- Prefer static member lookup: `.circle` over `Circle()`, `.borderedProminent` over `BorderedProminentButtonStyle()`.
- `count(where:)` over `filter { }.count`.
- `if let value {` over `if let value = value {`. Omit `return` in single-expression functions. `if` and `switch` can be expressions.
- `Double` over `CGFloat` where the API allows (not in `inout`, optionals and generic containers that require `CGFloat`).
- A type that is repeatedly sorted the same way conforms to `Comparable`, so the order is in one place.
- Prefer `async`/`await` variants of APIs. Do not use Grand Central Dispatch in new code. Rules and exceptions are in `concurrency.md`.
- When `import SwiftUI` is already in the file, `UIImage` and `NSImage` are available without importing UIKit or AppKit.
- Avoid UIKit in a SwiftUI app unless the person asks for it. Adding a third-party package follows rule 4 of `SKILL.md`: the exact change with the pinned version is shown first, and made when the person gave it with a pinned version or says yes to it.
- Put each type in its own file. Use a consistent folder structure by feature.

## Errors and force unwraps

- Avoid `!` and `try!`. If a failure is truly unrecoverable, use `fatalError` with a clear message. Otherwise use `if let`, `guard let`, `??`, `try?` or `do`/`catch`.
- An error caused by a user action is shown to the user (an alert or inline message). `print(error.localizedDescription)` is not handling.
- Throw typed or well-named errors, and keep the message plain. Do not log secrets or personal data.

## Formatting values

Use the format APIs, which follow the user's locale, not hand-built patterns.

| Need | Use |
|---|---|
| Number with fraction digits | `value.formatted(.number.precision(.fractionLength(2)))` or `Text(value, format: ...)`. Not `String(format: "%.2f", value)` |
| Currency | `Text(100, format: .currency(code: "USD"))` |
| A date | `Text(date, format: .dateTime.day().month().year())` |
| A date from a template when you need a formatter | `DateFormatter` with `setLocalizedDateFormatFromTemplate`, using `y` for year, not `dateFormat = "yyyy"`. Fixed formats are fine for API exchange |
| A list of items | `items.formatted()` or `.formatted(.list(type: .or))`. Use `joined(separator:)` only for storage or interchange |
| Person names | `PersonNameComponents` with its formatter, not `"\(first) \(last)"` |
| Filtering text the user typed | `localizedStandardContains()`, not `contains()` or `localizedCaseInsensitiveContains()` |
| Plurals and agreement | `Text("^[\(n) item](inflect: true)")` or a String Catalog plural variation |

Avoid keeping a formatter in a property unless you need one. `Text` with a format is simpler.

## Localisation

- Add text through the project's existing localisation resources. If it uses `.strings` and `.stringsdict`, keep them; do not migrate to a String Catalog unless asked.
- With a String Catalog, add a key for every new user-facing string, with a translator comment, and offer translations for each language the project supports. If generated string symbols are on, use them.
- Context-sensitive words need comments ("Record" as a noun or a verb). Explain every placeholder.
- String literals given to `Text`, `Button`, `Label` are localisation keys already. Do not wrap them in `NSLocalizedString` or `String(localized:)` inside views.
- Outside views, use `String(localized:)`, not `NSLocalizedString`: the older function cannot extract interpolated keys.
- Text that lives in models or other non-view types is `LocalizedStringResource`, not `String`. `Text(someString)` shows a plain string verbatim and nothing translates it.
- In a package or framework, give the bundle: `Text("Reading list", bundle: #bundle)` (`#bundle` needs a newer toolchain; check yours, and in a package the fallback is `.module`). Without it, SwiftUI searches the app's main bundle and text silently stays untranslated.
- Read locale, calendar and time zone from the environment, not from `.current`.
- Interpolate, never concatenate. Do not assemble a sentence from pieces. Put case in the string, not in `.textCase`.
- Some controls in older SDKs (for example `LabeledContent` and the plain `TextField(_:text:)`) do not take a `LocalizedStringResource` title. Check the project's deployment target and the initialisers in its SDK, and wrap the title in `Text` where the control does not accept one.
- A pseudo-locale and a long-string test catch truncation. No skill in this library covers the localisation workflow (missing keys, plural forms, pseudo-locale runs); `design-interface` (`references/interface-copy.md`) covers the interface text itself.

## Project hygiene

- Secrets (API keys, certificates, passwords) never go in the repository. Use the Keychain at run time and the environment or a secret store at build time. `@AppStorage` is not for secrets.
- Comments explain why where logic is not obvious.
- Unit tests cover core logic. UI tests only where a unit test cannot reach. Process: `test-code`.
- If SwiftLint is configured, the code produces no warnings or errors.
- Check that the app declares a launch screen. Report a missing declaration (an Info.plist launch-screen key, a generation build setting, or a storyboard). Leave project-setting changes to the developer.
- A full-screen-only key in Info.plist (`UIRequiresFullScreen`) may no longer prevent resizing on newer SDKs (the sources tie this to one SDK: check the SDK in use). Flag it. Do not delete it unasked: it changes app behaviour.
- If an Xcode-aware MCP is already configured and the person wants it, its preview render and documentation search tools can help. Do not add one without asking.
- Build, run and unit tests: use the repository's scripts or `xcodebuild` with the scheme the project uses.

## Checklist

- [ ] No force unwraps or `try!` without a stated reason.
- [ ] User-facing strings are localisable, with comments and placeholders explained.
- [ ] Dates, numbers, currencies and lists use format APIs.
- [ ] No GCD, no `String(format:)` for display, no `NSLocalizedString` in new code.
- [ ] No secrets in source or in `@AppStorage`.
