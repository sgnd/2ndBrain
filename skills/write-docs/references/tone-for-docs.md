# Tone for documents: plain, concrete, true

Adapted from miqdadbadjuber/anti-slop (MIT); changed by us. What was taken and what changed: `../SOURCES.md`.

Read this for the prose pass on any document: a README, a decision record, a how-to, a commit body, release text, an instruction file. People read technical text to get something done. Every rule below serves that reader.

## 1. The standard

1. **Say the specific thing.** "Startup dropped from 4 s to 1.2 s on the sample project" tells the reader something. "Much faster startup" does not.
2. **Put someone in the sentence.** "The proxy retries twice." "We removed the v1 endpoint." The passive is right when nobody in particular did it ("the disk was full at 03:00"), and wrong when it hides who made a choice.
3. **Claim only what you checked.** A figure comes with its source and conditions. A statement about code comes from reading that code.
4. **Cut until it hurts, then stop.** Remove a sentence and ask what the reader lost. If nothing, leave it out.
5. **Keep a voice.** Plain is not the same as flat. If the project already writes with some character, keep it. Do not swap a precise word for a common one only because it is rarer.

## 2. Habits that make text read as padded

One habit on its own is harmless. Look for several in one passage: that is what makes a text feel filled in rather than written.

| Habit | Sample | Write instead |
|---|---|---|
| Inflated words | leverage, harness, streamline, turnkey, best-in-class, state-of-the-art, game-changing | Say what the thing does or measures |
| Importance by decree | "plays a crucial role in", "a key milestone", "heralds a shift" | Say what changed and for whom |
| Vague authority | "research suggests", "it is widely known", "many teams find" | Name the source, or drop the sentence |
| Announcing instead of saying | "This section covers...", "Let's take a closer look at" | Start with the content |
| Assistant chatter | "Certainly!", "Hope this clarifies", "Feel free to reach out" | Delete |
| Throat-clearing | "It is worth noting that", "Needless to say", "As you may know" | Say the thing; if it is worth noting, noting it is enough |
| Opening with the era | "Since the dawn of cloud computing", "In the modern software world" | Begin with the subject of the page |
| Threes by reflex | a list padded to three items because three sounds complete | Use as many items as there are |
| Contrast set-ups | "less a tool than a philosophy", "not merely X but Y" | State what it is |
| Rotating names | "the job, the task, the run, the pipeline" for one thing | Pick one name, repeat it |
| Software with a mind | "the engine knows", "the tool thinks about your files" | What it reads, writes or decides, by rule |
| A moral at the end | "Ultimately, clear docs benefit everyone." | Stop at the last useful fact |
| Padded phrases | "in order to", "due to the fact that", "at this point in time" | "to", "because", "now" |
| Hedges in a pile | "might possibly in some cases" | One hedge, where the doubt is real |
| Sweeping scope | "everything from sign-up to the last report" | List what it covers |

Formatting habits with the same effect:

- Bold scattered through a paragraph. Reserve it for the one thing the reader must not miss, a few words at most.
- A bold lead-in on every bullet that repeats the bullet. Use a plain list.
- Title Case On Every Item. Use sentence case.
- Emoji in headings or bullets. Leave them out.
- Quotation marks around ordinary words. Quote only real quotations, titles and defined terms.
- Capital letters for emphasis. Build the emphasis into the sentence.
- Long dashes used as a joint in every other sentence. A full stop, comma, colon or parentheses usually reads better.

## 3. Details you did not get from the source

A made-up detail is worse than a vague sentence, because it looks careful. Do not add a figure, a name, a date, a quotation, a version, a benchmark or a reference that neither the source nor the person gave you. When a sentence seems to need a detail you lack, choose one:

- ask for it;
- write the sentence without it;
- write "not documented" and say where you looked.

If you do not know a fact, say so in the text.

## 4. What to leave alone

Editing can remove the marks of careful writing. Keep:

- repeated technical terms, so the same word always names the same thing;
- precise vocabulary, even when long;
- a short sentence that lands a real point;
- a mix of long and short sentences;
- true qualifiers ("Linux only", "once the cache is warm");
- unusual specifics: the exact error text, a real path, a real figure;
- honest mixed verdicts ("fine for our load; slow past 10,000 rows");
- text that talks about a phrase instead of using it: a quoted error, a style example, the word a section is about;
- the person's own writing, when they supply a sample: match it, do not scrub it.

Correct grammar, a formal tone or a dry style prove nothing about who wrote a text. A few linking words are not a problem. Do not rewrite a passage only because it sounds polished.

## 5. Terms and consistency

- One name per thing across code, documents, messages and the interface; use the name the code uses.
- Define a term in a sentence the first time it appears, then keep it unchanged.
- For a project with its own vocabulary, keep a short glossary and link to it.
- Documents of one kind share one section order, so a reader who has seen one can scan the next.
- Dates as `YYYY-MM-DD`; a space between number and unit (`4 s`, `200 MB`); versions written as the project writes them.

## 6. Layout for scanning

- Answer the reader's first question first.
- Use a table when three or more items share the same fields; use a sentence when two short facts are shorter that way.
- Steps and parallel items go in a list, numbered when the order matters.
- Anything the reader types goes in a code block; names, flags and paths go in inline code.
- Short paragraphs, one idea each. Headings that name the question the section answers.
- A callout is for the one thing that would hurt the reader if missed.

## 7. The three-pass review

1. **Write** it plainly. Imagine it read aloud by someone who knows the subject: does it sound like them?
2. **Check it against the facts.** Delete each sentence the reader would not miss. Then trace every number, name, date and link back to where it came from; fix it or mark it as unknown. A made-up detail is a fault, however natural it reads.
3. **Finish.** Confirm that true qualifiers survived, commands still run, and links into the project still resolve. Web links are checked only with the person's yes, otherwise they are marked "link not checked".

## 8. Checks

- [ ] No inflated words, announcements, assistant chatter, throat-clearing or closing morals.
- [ ] Every sentence that has an actor names it.
- [ ] No figure, name, date or quotation without a source; gaps are stated as gaps.
- [ ] One name per thing, defined once.
- [ ] Bold, quotation marks, capitals and lists are few and each has a reason.
- [ ] True qualifiers and precise words were kept.
- [ ] No emoji.
