# Tone for documents: plain, concrete, true

Read this for the prose pass on any document: a README, a decision record, a how-to, a commit body, release text, an instruction file. Technical writing is read by people who want to do something. Everything here serves that reader: say the fact, name the actor, show the command, stop.

This reference was written from scratch. Its ideas come from reading a published set of rules on machine-sounding prose (see `SOURCES.md`, "Informed by"); no text was copied.

## 1. The standard

1. **Concrete over abstract.** "Cuts startup from 4 s to 1.2 s on the sample project" beats "dramatically improves performance".
2. **A named actor.** Say who or what does the thing: "The proxy retries twice", "we removed the old endpoint". Passive voice is fine when the actor is unknown or unimportant ("the server was restarted at 03:00"), not as a default that hides who did what.
3. **Facts you can check.** A number has a source and a condition. A claim about the code was checked against the code.
4. **The least words that carry it.** Cut a sentence, then check whether anything is lost. If not, it stays cut.
5. **Voice allowed.** Plain does not mean lifeless. Keep a real voice if the project has one. Do not flatten a precise word just because it is uncommon.

## 2. Patterns to cut

Look for clusters, not single instances. One of these is nothing. Several together make a text read as padded or generated.

| Pattern | Example | Instead |
|---|---|---|
| Inflated words | unlock, elevate, empower, seamless, robust, cutting-edge, revolutionary, game-changer, journey, landscape (abstract) | The concrete thing the feature does |
| Significance inflation | "marks a pivotal moment", "a testament to", "ushers in a new era" | Say what changed |
| Unsupported trust claims | "trusted by thousands", "industry-leading", "world-class" | Name a real customer or number, or cut |
| Weasel attribution | "experts say", "studies show", "many believe" | Name the source or cut |
| Authority tropes | "at its core", "what really matters is", "fundamentally" | State the point |
| Signposting | "let's dive in", "here's what you need to know", "in this section we will explore" | Start with the content |
| Chat leftovers | "I hope this helps", "let me know if you have questions", "great question" | Delete |
| Fake candour | "honestly?", "real talk", "here's the thing" | Say it |
| Temporal runway | "in today's fast-paced world", "in an ever-evolving landscape" | Begin with the subject |
| Forced triples | "innovation, inspiration and insights" when there are two real items | Use the count the content has |
| Formula contrasts | "it's not just X, it's Y"; tacked-on fragments such as "no guessing" | State what it is |
| Aphorisms | "X is the language of Y" | State the claim precisely |
| Staccato drama | a run of fragments to build a punchline | One plain sentence |
| Takeaway theatre | "read that again", "the message is clear", "let that sink in" | Let the fact stand |
| Synonym cycling | "the checkout, the process, the flow" for one thing | Repeat the clearest word |
| False ranges | "from first click to final invoice and everything between" | List what it handles |
| Mind verbs for tools | "the dashboard understands your needs" | What it displays or does |
| Upbeat closers | "the future looks bright" | End on the last real fact |
| Filler | "in order to", "due to the fact that", "it is important to note that" | "to", "because", cut |
| Stacked hedges | "could potentially perhaps" | One qualifier where uncertainty is real |

Formatting habits that read as machine-made:

- Bold on many terms in a paragraph. Use bold for the rare thing the reader must not miss; two or three terms per paragraph at most; never whole sentences.
- A bolded label at the start of every list item that repeats the item. Use a plain list.
- Every word capitalised in list items. Use sentence case.
- Emoji in headings or bullets. Leave them out.
- Quotation marks around ordinary words (scare quotes). Quote only real quotations, titles and terms being defined.
- ALL CAPS for emphasis inside a paragraph. Build emphasis into the sentence.
- Em dashes as a connector. A period, comma, colon or parentheses nearly always reads better.

## 3. Never invent

A made-up specific is worse than a vague statement, because it looks honest. Do not add a number, name, date, quote, version, benchmark or citation that is not in the source or given by the person. When a sentence needs a real detail you do not have:

- ask for it; or
- write the plain version without it; or
- write "not documented" and say where you looked.

When you do not know a fact, say you do not know it. Do not fill the gap with a plausible guess.

## 4. What to keep

Do not "clean" these. They are signs of care, and over-editing destroys them.

- Technical repetition that keeps terms stable (the same word for the same thing).
- Precise vocabulary, even if long.
- One short emphatic sentence where it lands a real point.
- Different sentence lengths. Alternating short and long reads like a person.
- Real qualifiers ("on Linux only", "when the cache is warm").
- Specific, unusual detail: a real error message, a real path, a real number.
- Honest mixed judgements ("works for our case; fails above 10,000 rows").
- Quotations, titles and examples where a phrase is being discussed, not used.
- A person's own voice sample, when the person gives one. Match its habits instead of scrubbing them.

Perfect grammar, formal register or a dry style are not evidence of anything. A few transition words are not a tell. Do not rewrite text because it merely sounds polished.

## 5. Terms and consistency

- One name per thing across code, documents, messages and the interface. Pick the name the code uses.
- Define a term once, at first use, in a sentence, and use it unchanged afterwards.
- Keep a short glossary when a project has terms that outsiders will not know; link to it instead of re-defining.
- Same order of sections in documents of the same kind. A reader who knows one decision record can scan any other.
- Dates as `YYYY-MM-DD`. Units written with a space (`4 s`, `200 MB`). Versions written the way the project writes them.

## 6. Layout for scanning

- The answer to the reader's first question comes first.
- A table for facts that share a shape (three or more items with the same fields). Prose when two short facts would be shorter that way.
- A list for steps and parallel items; numbered when order matters.
- A code block for anything typed. Inline code for names, flags and paths.
- Short paragraphs, one idea each. Headings that say what the section answers.
- A callout (note, warning) sparingly, for the thing that would hurt the reader if missed.

## 7. A short draft-audit-final loop

1. **Draft** plainly. Read it aloud, or imagine it read aloud: does it sound like a person who knows the subject?
2. **Audit** with two questions. What makes this read as padded or generated? Does it state any fact, name, number, date or citation that is not in the source? Fix what you find; a fabricated specific is a defect even when it sounds natural.
3. **Final.** Check qualifiers survived, commands still run, links resolve.

## 8. Checks

- [ ] No inflated words, filler, signposting, chat leftovers or upbeat closers.
- [ ] Each sentence has a clear actor where one exists.
- [ ] No number, name, date or quote that lacks a source; gaps are stated as gaps.
- [ ] Terms are consistent; each is defined once.
- [ ] Bold, quotation marks, capitals and lists are used sparingly and for a reason.
- [ ] Real qualifiers and precise vocabulary were kept.
- [ ] No emoji.
