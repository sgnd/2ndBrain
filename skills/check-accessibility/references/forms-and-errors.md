# Forms and errors

Use the project's form components and validation first. Written in our own words, informed by a form accessibility skill whose license we could not check, and by rules in `ui-ux-pro-max` and `hallmark` (MIT) and the `cognitive-accessibility` skill (MIT). See `../SOURCES.md`.

## 1. Labels

Every control has a programmatic label: `<label for>` pointing at the input's `id`, or a wrapping `<label>`. A placeholder disappears on typing and usually fails contrast, so it is never the label. It may show an example of the format.

```html
<label for="email">Email</label>
<input id="email" type="email" autocomplete="email" />

<label><input type="checkbox" /> Send me updates</label>
```

- Label and control share one hit target: no dead zone between a checkbox and its text.
- Required fields use the native `required` plus a visible mark that is explained once per form ("* required"). Not color alone. Show whether a field is required or optional the same way everywhere.
- Show format rules and eligibility before submission, not in the error afterward. Show password rules before the person types.
- Group related fields in a `fieldset` with a `legend` (a radio group, an address).
- Helper text is tied to the field with `aria-describedby`.

## 2. Autocomplete and input types

A valid `autocomplete` token on fields about the person is a requirement (1.3.5). Pair it with a meaningful `name`, a real `<form>` and no fake inputs, so password managers and one-time-code autofill work.

| Field | `autocomplete` |
|---|---|
| Name | `name`, or `given-name` and `family-name` |
| Email | `email` |
| Phone | `tel` |
| Address | `street-address`, `address-line1`, `postal-code`, `country` |
| Card | `cc-number`, `cc-exp`, `cc-csc`, `cc-name` |
| Sign in | `username`, `current-password` |
| Sign up or reset | `username`, `new-password` |
| One-time code | `one-time-code` |

Prefix with a section where relevant (`shipping street-address`).

| Input | Use |
|---|---|
| Email, URL, phone | `type="email"`, `url`, `tel` |
| PIN, card number, code | `type="text" inputmode="numeric"` (text semantics, no spinner) |
| Amounts | `type="text" inputmode="decimal"` |
| A true numeric quantity | `type="number"` |

Turn spellcheck off for emails, codes and usernames. Use `enterkeyhint` so the return key names its action. On touch devices keep input height at least 44px and font size 16px or more.

## 3. Errors

The full pattern:

```html
<label for="email">Email</label>
<input id="email" type="email" autocomplete="email"
       aria-invalid="true" aria-describedby="email-error" />
<p id="email-error">Enter an email address that includes @.</p>
```

- `aria-invalid="true"` on the failing field, removed as soon as the value is valid. The error text and the error styling go at the same time.
- `aria-describedby` links the field to its inline error so it is announced with the field.
- The error is next to its field, with an icon or text, never only a red border.
- Say what is wrong, why, and how to fix it: "Enter an email address that includes @", not "Invalid input". No blame: "The password doesn't match" over "You entered the wrong password".
- On a failed submit: with several errors, focus a linked error summary at the top and keep the inline errors. With one error or no summary, focus the first invalid field. The focus move is the announcement.
- When you render your own errors, put `novalidate` on the form so native validation does not block your handler.
- A failed submit shows the form again with every entered value kept, passing and failing.
- A persistent error stays until fixed or dismissed. Auto-dismissing toasts are for non-critical confirmations only.
- Reserve `role="alert"` for a form-level error that is not tied to a field.
- Accept free text and validate afterward. Do not filter characters as people type. Trim spaces, ignore hyphens and brackets in numbers and codes, accept accents and apostrophes in names.
- Never block paste, including passwords, confirmations and one-time codes.

## 4. When to validate

- After the first blur with a value, then on every input to clear the error as soon as it is fixed.
- Report empty required fields at submit. Do not flag a field before the person has finished with it.
- Keep submit enabled. Disable it only while the request is in flight. A destructive confirmation whose label states its one requirement ("type the project name") may keep its button disabled until that is met.
- Check legal, financial and data-changing submissions: they must be reversible, checked, or confirmed by the person before finishing (3.3.4).

## 5. Submit behavior

- While the request runs, show a spinner beside the original label ("Save" with a spinner), not a bare spinner. The label tells assistive technology which button is busy.
- Mark the pending button `aria-disabled="true"` and ignore repeat clicks in the handler. Native `disabled` on the focused button drops focus to the page.
- Success goes through a polite status message. On failure, focus moves as above.
- Warn before navigating away with unsaved changes, and never when nothing changed. A re-render or hydration must not reset a typed value or move focus out of the field.
- Long forms save drafts so an accidental dismissal does not lose work. Confirm before dismissing a sheet with unsaved changes.
- A multi-step form shows progress, allows back, and keeps earlier answers.

## 6. Sign-in and multi-step flows (WCAG 2.2)

- Redundant entry (3.3.7, level A): information the person already gave in the same process is pre-filled or selectable, except when re-entry is essential (a memory game), for security (confirm a new password) or no longer valid. Billing address "same as shipping" is the pattern.
- Accessible authentication (3.3.8, AA): no step may require a cognitive function test (remembering a password, solving a puzzle, transcribing characters) unless it offers an alternative method, a mechanism that helps (paste, a password manager), a test that is only recognizing objects, or personal content the person provided. Fails: blocking paste on a password field, a distorted-text CAPTCHA with no alternative (an audio version the person must transcribe does not count), security questions that need exact recall. Passes: password manager support, a passkey or an email link, a checkbox-style challenge. The enhanced version (3.3.9, AAA) removes the object and personal-content exceptions.
- Consistent help (3.2.6, A): a help link, contact or chat repeated on several pages keeps the same place relative to other content.
- Time limits (2.2.1): warn at least 20 seconds before a session expires and let the person extend it, at least ten times the default, or turn it off. Exceptions: real-time events and essential limits.

## 7. Checks

| Pattern in the code | Fix |
|---|---|
| A placeholder as the only label | A visible label |
| A control with no `<label>` and no name | Add a bound label |
| `disabled={!isValid}` on submit | Keep it enabled and validate on submit |
| A red border as the only error cue | Add an icon and text, `aria-invalid`, description |
| A status message region mounted together with its text | Render the empty region first, then change its text |
| `onPaste` with `preventDefault` | Remove it |
| `autocomplete="off"` on a login or address field | Use the right token |
| Errors only at the top, far from the fields | Inline errors, plus a linked summary if there are several |
| The form cleared on a failed submit | Keep every value |
