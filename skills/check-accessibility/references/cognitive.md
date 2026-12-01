# Cognitive accessibility

For people with cognitive, learning and neurological differences, including attention, memory, reading, anxiety and acquired conditions. These help everyone, and they matter most for sign-in, forms, errors, onboarding and anything with a time limit. Use the project's voice and glossary first.

Adapted from the `cognitive-accessibility` skill of Community-Access/accessibility-agents (MIT), without its question phases and findings format. The criteria are from WCAG 2.2 and the W3C guidance on making content usable for people with cognitive and learning disabilities. See `../SOURCES.md`.

## 1. Plain language

Apply to instructions, error messages, tooltips and interface text.

1. Short sentences. Flag anything over 25 words. Aim for 15 to 20.
2. Active voice. "You submitted the form", not "The form was submitted".
3. Common words. Flag jargon, Latin abbreviations ("i.e.", "viz."), legal phrasing. Give the plain alternative.
4. Positive phrasing. No double negatives.
5. One term per concept. Not "sign in" on one screen and "log in" on the next.
6. Expand an abbreviation on first use (3.1.4, AAA).
7. Reading level (3.1.5, AAA): general content at about grade 8 or lower, legal or medical content at grade 10 or lower with a plain summary at grade 6 to 8, technical documentation at grade 12 or lower. Check with a standard readability formula. Treat these as targets for our content, not as the criterion's text.

## 2. Instructions and multi-step flows

- Break instructions into numbered steps. One action per step. The same visual structure every time.
- Show progress in a multi-step flow ("Step 2 of 4") and allow back without losing entries.
- Do not make the person remember something from one screen to use on another without showing or repeating it (the memory bridge).
- Headings and labels describe their content (2.4.6). "Date of birth", not "DOB" or "Field 1". Generic headings such as "Details" or "Section 2" fail.
- Instructions needed to complete a form are visible before the step that needs them (3.3.2): format hints, required marks, password rules.
- Consistent navigation and identification (3.2.3, 3.2.4): navigation keeps its order and place, and the same function keeps the same label and icon.
- Consistent help (3.2.6, A): help and contact keep their place.
- Redundant entry (3.3.7, A) and accessible authentication (3.3.8, AA): see `forms-and-errors.md`.

## 3. Errors

Every error message does four things:

1. Identifies the problem ("Email address is not valid").
2. Explains the cause ("Email addresses must include @").
3. Provides a solution ("Enter your email in this format: name@example.com").
4. Avoids blame ("The password doesn't match", not "You entered the wrong password").

Keep what the person typed. See `forms-and-errors.md`.

## 4. Time

- Timing adjustable (2.2.1, A): offer at least one of three options. Turn off: the limit can be switched off. Adjust: the limit can be set to a range of at least ten times the default. Extend: warn at least 20 seconds before expiry, let the person extend with a simple action, and allow it at least ten times. Exceptions: real-time events, essential limits, and limits over 20 hours.
- Findings pattern: a session that expires with no warning fails. A warning with no way to extend fails. A very short timeout (under five minutes, our own threshold and not a criterion) for a non-financial app is a warning.
- Pause, stop, hide (2.2.2, A): auto-updating, blinking, scrolling and auto-advancing content has a mechanism. Blinking over five seconds has a stop. Auto-advance stops when the person interacts with it.
- Do not interrupt critical forms with pop-ups, fly-ins or notifications.

## 5. Distraction and attention

- Auto-playing video, animation or audio has a pause or stop.
- Background video is off by default where focus and reading are needed.
- Do not put everything on one screen: one primary action, progressive disclosure, no wall of options. See `design-interface` (cognitive load).
- Avoid motion and flashing. Respect reduced motion.
- Keep the layout stable. Content that shifts as it loads makes people lose their place.
- Do not use visual noise to carry hierarchy.

## 6. Authentication

No step of sign-in may need a cognitive function test unless there is an alternative, a helping mechanism, an object-recognition test or a test on personal content the person provided (3.3.8, AA). Allow paste and password managers. Offer a passkey, an email link or a code that can be pasted. Do not use security questions that need exact recall. A CAPTCHA needs a non-cognitive alternative. The enhanced version (3.3.9, AAA) removes the object and personal-content exceptions.

## 7. Error prevention for important submissions (3.3.4, AA)

For legal commitments, money, and changing or deleting data, at least one of: reversible, checked (errors can be corrected), or confirmed (reviewed before final submission). Prefer undo over confirmation where recovery is safe.

## 8. Severity mapping for findings

| Severity | Fits |
|---|---|
| Critical | A level A or AA failure that blocks the task outright (a sign-in that cannot be completed, 3.3.8) |
| Serious | Other level A failures (2.2.1, 3.2.6, 3.3.2, 3.3.7) and level AA failures (3.3.4, 3.3.8) |
| Moderate | AAA items with a real effect (reading level, error message quality) |
| Minor | Small consistency or labeling issues, plain-language advice |
