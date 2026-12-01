# Interface copy

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

Adapted from anthropics/skills, `frontend-design` (Apache-2.0); changed by us.

Words in an interface exist to make it easier to understand and use. They are design content, not decoration. Bring the same minimalism to copy that you bring to spacing and color. For marketing and conversion copy read `grow-product`. For product voice, follow the project's own voice and glossary.

This file adapts the clarify reference of the first source and the writing section of the second, and the plain-language checks of Community-Access/accessibility-agents (MIT) and the better-writing skill of jakubkrehel/skills (MIT, pin 672ae44ace6a). Informed by, but not copied from, the web design guidelines of vercel-labs/agent-skills (no license, so its passages were rewritten from scratch). See `../SOURCES.md`.

## 1. Read the whole path

Read the entire interaction path, not isolated strings. Look for:

- ambiguous nouns, verbs and actions;
- internal jargon and assumed knowledge;
- vague labels, outcomes and system states;
- missing consequences, recovery or timing;
- inconsistent terms and capitalization;
- repeated headings, intros, helper text and confirmations;
- text that breaks at realistic widths or in translation;
- a tone that ignores stress, risk, success or urgency.

Infer the audience and task from the product and surrounding UI. Ask before changing a factual claim, legal meaning or a term that may be domain-specific.

## 2. Set the message hierarchy

For each state decide: the one fact the person needs now; the action available next; the supporting context that changes the decision; the right tone for this moment. Say each idea once. If the heading explains the state, the intro adds new information or goes.

## 3. Rewrite by function

### Actions and navigation

- A specific verb and object when the outcome is not obvious: "Save changes", not "Submit". Describe what will happen, not the gesture.
- One name per concept through the whole flow. The button that says "Publish" produces a message that says "Published".
- Name nav items for their contents ("Progress", "Library"), not vague umbrellas.
- Destructive actions name the object and the consequence. Prefer undo to confirmation when recovery is safe. When you must confirm, put the action name on both the message and the button, not "Yes", "No", "OK" or "Submit".

### Forms

- Persistent labels. A placeholder is an example, not a label.
- Put format and eligibility rules before submission, not in an error afterward. Password rules are shown before typing.
- Required and optional marked the same way everywhere, and not by color alone.
- Say why you ask only when it is not obvious.
- Validation says what needs attention and how to fix it, without blaming. "The password doesn't match" over "You entered the wrong password".
- Keep the instruction near its field and make errors reachable by assistive technology (see `check-accessibility`).

### Errors and permissions

An actionable error answers three things: what failed, why (when known and useful), how to recover or what alternative remains. No internal code as the main message. Do not promise a cause or a fix the system cannot know. For privacy, payment, deletion, access loss and blocked work, be serious: warmth is welcome, jokes are not. Errors do not apologize and are never vague about what happened.

### Loading, empty and success

- Loading names the real operation and sets an honest expectation when the wait is long. Never invent progress.
- An empty state separates first use, no results, filters, permissions and failure. It explains the state and gives the next useful action. An empty screen is an invitation to act.
- Success confirms the finished outcome and mentions the next consequence only when it changes what to do. Routine success is brief.

### Help text

- Helper text answers an implied question instead of restating the control.
- Link text makes sense out of context ("View billing history", not "click here"). Icon-only controls have names.
- Use progressive disclosure for uncommon detail.

## 4. Voice, structure, localization

- Voice stays consistent. Tone adapts to the moment. Plain verbs, sentence case, active voice, no filler. Keep a short glossary when inconsistency spans the product ("sign in" or "log in", not both).
- Plain language: aim for sentences of 15 to 20 words, flag anything past 25. Avoid double negatives, idioms, Latin abbreviations and legal phrasing.
- Write counts as digits ("12 unread messages", not "twelve"). Talk to the person as "you". Do not make the product speak as "I" or "we" unless the project's voice already does.
- Write complete translatable messages, not concatenated fragments. Keep variables and numbers structured so translators can reorder them. Allow expansion rather than abbreviating early.
- Alt text conveys the image's information. Use empty alt for decoration. Screen-reader names match the visible label and outcome.
- Do not rely on punctuation, color or iconography alone to carry a message.
- Sentence case for headings and buttons is our default. If the project uses title case, follow the project.
- Typographic characters: the ellipsis character, curly quotes, non-breaking spaces between a number and its unit.

## 5. Verify

Read the flow in context and test:

- comprehension without hidden product knowledge;
- actionability at errors, empty states and decision points;
- factual accuracy and consistent terms;
- scanability at target widths and 200 percent zoom;
- long names, translation growth, plurals and dynamic values;
- accessible names and announced state changes;
- tone for the consequence and emotional context.

The final copy is as short as it can be without losing meaning or recovery.
