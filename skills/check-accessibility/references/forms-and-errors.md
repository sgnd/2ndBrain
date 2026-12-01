# Forms and errors

Use the project's form components and validation first. This file adapts rules of jakubkrehel/skills (the better-accessibility skill, MIT, pin 672ae44ace6a), nextlevelbuilder/ui-ux-pro-max-skill (MIT), nutlope/hallmark (MIT) and the `cognitive-accessibility` skill of Community-Access/accessibility-agents (MIT). Where a rule also appears in the web design guidelines of vercel-labs/agent-skills (no license), it was rewritten from scratch here. See `../SOURCES.md`.

## 1. Labels

Every control has a programmatic label: `<label for>` pointing at the input's `id`, or a wrapping `<label>`. A placeholder disappears on typing and usually fails contrast, so it is never the label. It may show an example of the format.

```html
<label for="email">Email</label>
<input id="email" type="email" autocomplete="email" />

<label><input type="checkbox" /> Send me updates</label>
```

- Make the label part of the click target. Pressing the words beside a checkbox or radio button must toggle it, with no gap between the two that swallows a click.
- Required fields use the native `required` plus a visible mark that is explained once per form ("* required"). Not color alone. Show whether a field is required or optional the same way everywhere.
- Show format rules and eligibility before submission, not in the error afterward. Show password rules before the person types.
- Group related fields in a `fieldset` with a `legend` (a radio group, an address).
- Helper text is tied to the field with `aria-describedby`.

## 2. Autocomplete and input types

A valid `autocomplete` token on fields about the person is a requirement (1.3.5). Autofill and password managers look for genuine fields inside a real `<form>` with meaningful `name` attributes, so build the form that way and avoid look-alike widgets that only imitate an input.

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

Spell correction damages values such as email addresses, codes and usernames: set `spellcheck="false"` on those fields. Set `enterkeyhint` so the phone's return key shows the action it performs. On touch devices make inputs at least 44px tall, with text at 16px or more so iOS Safari does not zoom in on focus (verify on the version you target).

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
- Leave the submit button usable until the person submits. It may be inactive only while a request is running (section 5 says how to mark that). A destructive confirmation may stay inactive until the one thing its label asks for is typed, for example the project name.
- Check legal, financial and data-changing submissions: they must be reversible, checked, or confirmed by the person before finishing (3.3.4).

## 5. Submit behavior

- While the request runs, show a spinner beside the original label ("Save" with a spinner), not a bare spinner. The label tells assistive technology which button is busy.
- Mark the pending button as described in `keyboard-focus-aria.md`, section 10 (not native `disabled`), and ignore repeat activations.
- Success goes through a polite status message. On failure, focus moves as above.
- If leaving the page would lose edits, ask first, and only when something actually changed. A re-render or hydration pass must not wipe what the person typed or pull focus out of their field.
- Long forms save drafts so an accidental dismissal does not lose work. Confirm before dismissing a sheet with unsaved changes.
- A multi-step form shows progress, allows back, and keeps earlier answers.

## 6. Sign-in and multi-step flows (WCAG 2.2)

- Redundant entry (3.3.7, level A): information the person already gave in the same process is pre-filled or selectable, except when re-entry is essential (a memory game), for security (confirm a new password) or no longer valid. Billing address "same as shipping" is the pattern.
- Accessible authentication (3.3.8, AA): no step may require a cognitive function test (remembering a password, solving a puzzle, transcribing characters) unless it offers an alternative method, a mechanism that helps (paste, a password manager), a test that is only recognizing objects, or personal content the person provided. Fails: blocking paste on a password field, a distorted-text CAPTCHA with no alternative (an audio version the person must transcribe does not count), security questions that need exact recall. Passes: password manager support, a passkey or an email link, a checkbox-style challenge, unless it falls back to a cognitive test such as a puzzle. The enhanced version (3.3.9, AAA) removes the object and personal-content exceptions.
- Consistent help (3.2.6, A): a help link, contact or chat repeated on several pages keeps the same place relative to other content.
- Time limits (2.2.1): offer at least one of three options. Turn off: the limit can be switched off. Adjust: the limit can be set to a range of at least ten times the default. Extend: warn at least 20 seconds before the session expires, let the person extend it with a simple action, and allow that at least ten times. Exceptions: real-time events and essential limits.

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
