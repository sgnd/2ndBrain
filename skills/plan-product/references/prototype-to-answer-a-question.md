# Prototype to answer a question

Read this when a plan or a design hangs on one question that is cheaper to try than to argue about: "does this state model hold up?" or "what should this look like?". A prototype is throwaway code that answers one question. The question decides its shape. It is also the "cheapest test" of an assumption in `test-the-plan.md`.

## 1. Pick the question

| The question | The shape | What you build |
|---|---|---|
| Does this logic, state model or data shape hold up in the hard cases? | Logic prototype | One self-contained HTML file with buttons that push the model through cases |
| What should this look like? | UI prototype | Several structurally different variants of one page, switched by a link parameter |

Write the question in one sentence at the top of the prototype, where a reader sees it, and again in your report.

When the question is unclear, choose by the code around it (a backend module: logic; a page or component: UI), write the assumption at the top, and carry on. The two shapes are so different that a wrong choice wastes the whole prototype.

## 2. Rules for both shapes

1. **Throwaway and marked.** Put it near the module or page it is about, follow the project's own folder and routing convention, and give it a name with the word "prototype" in it, so a casual reader cannot mistake it for production.
2. **Easy to start.** One file to open, or one command the person types in the project's own task runner. Give the person the path or the command. Do not open a browser or a window on their screen yourself.
3. **State in memory.** Persistence is something the prototype may be checking, never something it depends on. If the question is about persistence, use a local scratch file whose name says to delete it. Never use a real or shared database.
4. **No polish.** No tests, no error handling beyond what makes it run, no abstractions, no new dependency, nothing fetched at run time (no script or stylesheet from a web address). `test-code` agrees: exploration needs no tests.
5. **Show the state.** After every action, or every switch of variant, draw the full relevant state, so the person sees what changed.
6. **Read-only.** A variant that needs a write calls a stub. The question is about the model or the look, not about the backend.

## 3. A logic prototype

Put the logic that answers the question in one small pure module inside the file: a reducer, a state machine with explicit states and transitions, a few pure functions over plain data, or a class when the logic really owns internal state. Choose by what fits the question, not by what is easiest to wire to the page. The module touches no page element and no button handler. The page calls it and nothing flows back. That is what lets the validated module move into the real code later while the page is thrown away.

The page is plain HTML, CSS and script in one file, with no framework, bundler or server, so it opens with a double click and can be sent by mail. Write it for a person who is not a developer: every label uses the words of the domain, not the words of the code. From top to bottom:

1. The title and the question, in one line.
2. The current state, as labelled fields (not a raw dump), redrawn after every click, with a note on what just changed.
3. Free-play buttons, one per action, always available, so anyone can try any order.
4. Guided walkthroughs, one tab per scenario. Each tab says in plain words what the scenario sets up and what to watch for, then lists the buttons to press in order. Starting a walkthrough resets to a known state, so it runs the same way every time.

Choose scenarios that are hard to reason about on paper: the happy path, a tricky edge case, and an attempt at something that must be illegal. Keep the look restrained: one accent colour, no animation.

The useful moments are "wait, that should not be possible" and "I assumed it would work the other way". Those are faults in the idea, which is what the prototype is for. Add the actions or scenarios the person asks for.

## 4. A UI prototype

Prefer to show the variants on the page that already exists, switched by a `variant` parameter in the address. The real header, data, density and permissions stay, and only the drawing changes. A page on its own hides problems that a populated one shows. This also holds for something that has no page yet but belongs inside one (a new card on a settings page): mount the variants in the host page. Make a separate throwaway page only when nothing nearby can host it, and check that first.

Steps:

1. **Plan in one line**, in the prototype: "Three variants of the settings page, switched by `variant`, on the existing settings page." Use 3 variants, and at most 5, because more stop being different and become noise.
2. **Make them structurally different**: a different layout, a different order of information, a different main control. A change of colour or wording is a tweak, not a variant. If two drafts come out alike, redo one with a rule that forbids what they share (for example, no grid of cards).
3. **Share data and the project's components, not the layout.** A shared header is fine. A shared page layout defeats the point.
4. **Add a switcher.** A small bar fixed at the bottom of the page with a previous button, the variant's name and a next button. It changes the `variant` parameter, so the link can be shared and survives a reload. The arrow keys work too, except while a text field has focus. Give the buttons names a screen reader can read (`check-accessibility`). Make the bar look unlike the page, and show it only in development builds, so a stray merge cannot put it in front of users.
5. **Hand it over** with the address and the `variant` values. The best feedback is usually "the header of B with the sidebar of C", which is the design the person wanted.

## 5. After the answer

1. **Write the answer down**: the question, the verdict, and for a UI the variant chosen and why. Put it where the decision lives (the plan, a decision record, the ticket).
2. **Move the decision into the real code, rewritten.** The validated logic module goes into the real module with tests (`test-code`). The winning variant is rebuilt properly, because it was written without tests or error handling.
3. **Keep the prototype out of the change.** Do not stage it, do not commit it, and do not delete it on your own. Tell the person where it is. If they want it kept as evidence, they say where (a branch, an archive folder) and you do exactly that.
4. A ticket may quote the one part of a prototype that says a decision more exactly than words (a state machine, a schema), as `slice-into-tickets.md` allows.

## Checks

- [ ] The question is written at the top of the prototype and in the report.
- [ ] The shape fits the question: one file for logic, at least three structurally different variants for UI.
- [ ] No test, no new dependency, nothing fetched at run time, no real or shared data store.
- [ ] The state is drawn after every action or switch.
- [ ] The answer is written where the decision lives.
- [ ] The prototype is not in the change, and the person knows where it is.
