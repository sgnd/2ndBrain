# Shaping an article from raw notes

Read this when the person hands you a pile of raw material (fragments, a transcript, a messy draft, bullet lists) and wants a finished article, post or long document. The exploring is done. The pile is fixed. Your job is to commit to a structure and fill it, one block at a time, with the person steering. You do not edit the raw file: it is read-only.

This is adapted from the "writing-shape" skill in mattpocock/skills (MIT), an in-progress skill at the commit we read. See `SOURCES.md`.

## 1. The loop

1. **Read the pile** in full before doing anything else. Form a sense of what is in it and what is missing.
2. **Settle the prerequisites.** Agree with the person what the reader already knows when they start. Those concepts are **grounded** from the beginning. Everything else must be grounded by a block before a later block can lean on it (section 2).
3. **Offer two or three candidate openings.** Each should imply a different thesis or angle. Show all of them and let the person pick or combine. The chosen opening decides what the rest must do.
4. **Grow block by block.** Given the opening, ask what the reader needs to hear next, and pull material from the pile to answer. The next block may rely only on concepts already grounded and grounds new ones as it lands. Choose the form of each block on purpose: paragraph, list, table, callout, quote, code block (section 4).
5. **Write each agreed block to the article file at once.** Do not batch. The person sees the article take shape.
6. **Repeat until the person says it is done.**

Re-read the article file from disk before every write, because the person may have edited it. Never overwrite blindly. To change a paragraph, edit that paragraph in place and leave the rest. Do not add platform formatting or front matter that was not asked for. If the person did not say where to save the article, ask once and remember the path.

## 2. Grounding

A **concept** is grounded when the reader either arrived knowing it or met it in an earlier block. A block that leans on an ungrounded concept loses the reader. The unit is the idea, not the word: a block can lean on an idea the reader lacks even with no jargon in sight. Where the concept has a name (a term), grounding it means landing the idea and the term together.

Keep a running list of what is grounded. When you ask "what does the reader need next?", an ungrounded concept that the next move needs is the answer: ground it first. The same discipline applies one level down: if the pile lacks material, name the gap.

The lever is what you require up front versus what you ground inside the article. Ask too much of the reader and you shut people out. Ground too much inside and the opening drowns in definitions. Settle it with the person when you set the prerequisites.

## 3. Mining the pile

Treat the raw material as a quarry, not a script. Pull a fragment, rework it to fit the paragraph around it, place it. A fragment can be split across paragraphs, merged with another, or paraphrased. The pile's job is to be mined; the article's job is to read in one voice.

If something the article needs is not in the pile, say so: "We need an example here and the pile has none. Give me one now, or we cut this section." Do not invent it (`tone-for-docs.md`, section 3).

## 4. Choosing a form, out loud

Weigh these with the person, briefly, instead of choosing silently.

| Choice | Guide |
|---|---|
| Prose or list | Prose carries an argument; lists carry parallel items. If the items are not truly parallel, use prose. If they are, a list is faster to scan |
| Inline or callout | A tip, warning or aside goes in a callout only if it would derail the argument inline |
| Table or repeated structure | If the same shape repeats three or more times with the same fields, use a table; otherwise prose with a bold lead |
| Quote or paraphrase | Quote when the original wording is the point; paraphrase when only the idea matters |
| Code block or inline code | Multi-line, runnable or illustrative: a block. A single token or name: inline |

## 5. Questions that keep the article honest

Ask them of each block, and of the person when a block is weak:

- What does this paragraph do for the reader that the last one did not?
- If I cut this, what breaks?
- Is this prose, or should it be a list? Why prose?
- This sentence does two jobs: split it or choose one.
- The opening promised X and we have drifted to Y. Either rethread it or change the opening.

Push back on weak transitions. A paragraph that does not earn its place is cut.

## 6. Out of scope

- Finding new material that is not in the pile (name the gap and ask).
- Editing the raw file.
- Publishing, platform-specific formatting, or adding front matter that was not requested.

## 7. Checks

- [ ] The pile was read in full before drafting.
- [ ] Prerequisites were agreed; every later concept was grounded before it was used.
- [ ] The opening was chosen from real alternatives.
- [ ] Each block was written to the file as agreed, and the file was re-read before each write.
- [ ] Gaps were named, not filled with invention.
- [ ] The raw file is unchanged.
- [ ] The finished text passes the prose pass in `tone-for-docs.md`.
