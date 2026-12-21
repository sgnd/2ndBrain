# Taste and originality

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

Adapted from anthropics/skills, `frontend-design` (Apache-2.0); changed by us.

How to avoid the generated look: a floor of rules every page keeps, a plan-then-review pass, and rules for marketing and company pages. This is about decisions, not decoration. When the brief or the project's design system pins a direction, follow it exactly. The brief's own words win, including when it asks for one of the looks below. The rules for app screens are lighter than for marketing pages, and section 5 says which apply where.

The craft floor bans come from pbakaus/impeccable. Also adapted from the `frontend-design` skill of anthropics/skills (Apache-2.0 per its own license file; changed by us), nutlope/hallmark (floor and brand rules, MIT), Leonxlnx/taste-skill (house rules and checklist, MIT), miqdadbadjuber/anti-slop (the slop tells and dashboard defaults, MIT, pin 6437589dbe16) and VoltAgent/awesome-design-md (the comparison checklist, MIT, pin fcc702849322). The scripts, dealing steps, dealt palettes, asset kits and hook of those sources are left out. See `../SOURCES.md`.

## 1. Ground it in the subject

The industry, subject matter, materials and vocabulary of the thing are where distinctive choices come from. Open with the most characteristic thing in the subject's world, in the form that fits: a headline, an image, a live demo, an interactive moment. The default treatment (a big number with a small label, supporting stats and a gradient accent) is only right when it truly is the best option.

Show, do not describe. A page about a product shows the real product doing its one job, big, at true size, not an abstract mood. A product page shows the product whole in few sections, a different picture each section, and pictures every promise in the headline (a bike with a child seat shows the seat). A place (cafe, guesthouse, shop) leads with real photographs. If none exist, use clearly marked stand-ins and list them in the report for the client to replace. No stock photograph passed off as the client's product, people or place.

## 2. What defaults look like

AI-generated design clusters on a few looks. All of them are legitimate for some brief. They are defaults when they appear regardless of subject.

1. A warm cream background with a high-contrast serif display and a terracotta accent.
2. A near-black background with one acid-green or vermilion accent.
3. A broadsheet layout: hairline rules, zero radius, dense newspaper columns.
4. The SaaS card kit: identical rounded cards, one radius on everything regardless of hierarchy, the same soft grey shadow, gradient washes.
5. Template chrome: a tracked all-caps eyebrow above every heading, meta strings joined by middle dots, labels built as "WORD, spaced dash, fragment", pure black replaced by a tinted near-black, monospace for small labels, an arrow appended to every link.

Where the brief pins a look, follow it. Where an axis is free, do not spend that freedom on one of these.

## 3. The plan, then the review

Work in two passes.

Pass one, a compact plan from the brief:

- Color: 4 to 6 named values (hex or OKLCH). Describe the base palette.
- Type: the typefaces and their roles. One family or two. If two, make them clearly distinct.
- Layout: the concept in one sentence, plus a quick ASCII wireframe to compare options. State the alignment (left, centered, justified).
- Principles: what makes this page unique.

Pass two, a review of the plan against the brief: work through a similar prompt in your head. If any part of the plan reads like the default you would produce for any similar page, revise that part and say what changed and why. Only then write code.

While coding, watch selector specificity so section and element rules do not cancel each other (padding and margin between sections is the usual victim).

## 4. Restraint

- Spend boldness in one place. Let one element be the memorable thing. Keep everything around it quiet and disciplined.
- Restraint is about where boldness goes, not about how many parts the page has. A page still carries every part of section 9 that fits its kind.
- A decoration that does not serve the brief is reworked until it does: its tokens, its timing, its tie to the subject. Removing a decoration, entrance, icon or illustration that is already there needs the person's word, and the report lists each one removed.
- Visual structure is information. Borders, numbering, labels and dividers should encode something about the content. Numbered markers (01, 02, 03) are right only when the content truly is a sequence.
- One authored moment, two on a long page: a single page-load sequence or a single reveal lands better than scattered effects. A fade-and-slide-up on every section and a hover lift on a card that links nowhere are the generic default. The hover and press layer on linked cards and controls (section 6, rule 7) is required. Motion that answers an action and shows what changed is welcome.
- Typography carries personality. Choose faces for this brief, not the ones you would reach for on any project. Follow a classic type scale, intentional weights and widths. When type is the visual element, treat it as an active part of the design.
- Do not accent a single word or phrase in a headline with italic, bold or color. Do not use all caps for labels or add labels above content that needs none.
- Keep line lengths under about 80 characters. Serif body gets slightly more line height than sans.
- Build to a quality floor without announcing it: responsive down to mobile, visible keyboard focus, reduced motion respected, harmonious accessible color.
- Take screenshots of your own work and critique them when you can.
- If you have a place to jot what you tried, do it, so the next pass tries something new.

## 5. The floor

Rules that hold for every page, whatever the style. The brief can override a style choice but not these.

| # | Rule |
|---|---|
| 1 | Every color and every font goes through a token declared once. No literal color or `font-family` past the token block |
| 2 | No `transition: all`. No animating `width`, `height`, `top` or `left`, except a measured accordion height (see `motion.md`) |
| 3 | Never one italic word inside a roman heading |
| 4 | Find and fix the element that overflows sideways first. Only as a last guard clip horizontal overflow on both `html` and `body` with `clip` rather than `hidden` (check browser support), and do not use `100vw` for widths |
| 5 | Grid tracks that hold images use `minmax(0, 1fr)`. Display headings can break long words and shrink |
| 6 | Every interactive element has a visible `:focus-visible` state that appears instantly |
| 7 | Every animation has a reduced-motion fallback, and content is visible with scripting off |
| 8 | No invented metric, testimonial, logo wall or case-study count. Ask before replacing factual copy or adding a claim |
| 9 | No eyebrow, and no label in tracked capitals or small caps. Labels, captions, table heads, tags and nav links are the body face, a step smaller, sentence case, untracked |
| 10 | No middle-dot meta strings, no arrow glued to link text, no status dot that marks no state |
| 11 | No purple-to-blue gradient, no card inside a card, no emoji as an icon, no hand-drawn browser or OS window |
| 12 | The hero's headline, one sentence and the primary action are all visible without scrolling at 1280 by 800 |
| 13 | Marketing pages only: about 80 words on any one screen. The hero's text is the headline, one sentence and its actions |
| 14 | Marketing pages only: the container is capped and centered. At very wide screens the gutters grow, the measure and the grids do not |
| 15 | No emblem tied to militarism, supremacy or a hate movement as ornament (rising-sun rays, the Confederate battle flag, Nazi-era insignia, or a stylized variant of one). Use a neutral form. Factual documentation stays as it is |

Rules 9, 12, 13 and 14 are marketing rules. In app UI a tracked small-caps section label may be part of the system, and the first screen shows the work, not a headline. The project's own design system decides.

## 6. Pages for a company, shop or place

Use for landing and company sites. Skip for app screens.

1. **The kind of business decides the page.** Software, hardware, a game, a physical product, a service people hire, and a place people visit have different shapes. A maker that also opens its door (a studio, a bakery with a web shop) is a place: its shop becomes the goods section. Say the kind on the first line of the plan.
2. **One section per screen.** The hero alone on the first screen. Each section one or two screens tall at a laptop size. Stacked content longer than two screens splits into two sections, shorter than about a half screen merges into its neighbor or gets its picture. This is a house look that makes pages read calmly. Skip it where the content is a long document.
3. **Equal left and right content edges.** Every block sits on the container lines or the grid columns. Nothing drifts to one side.
4. **The hero fits the first screen.** A headline of seven words or fewer, one sentence of about twelve words or fewer, one or two actions. The picture ends inside the hero or clearly bleeds on purpose. Never a first screen cut by a visual at the fold.
5. **Plain words.** The h1 names the category and the buyer or the place. One hard fact on the first screen. A noun in every heading. Buttons are a verb and an object. A heading's grey second half is its own sentence. No slogan, no stock line.
6. **Real facts only.** Addresses: street and district only, no postcode or coordinates unless the client gave them. No registry or tax numbers, no phone number in a real format unless supplied. Assumed facts (opening hours, prices) are marked as assumed. A form says it sends only if it does.
7. **A hover and press layer on everything linkable**: a linked card lifts about 2px, a photo zooms 1.02 to 1.03 inside its frame, buttons step 1px on hover and press 1px down with a scale near 0.985 (a marketing-page exception to the 0.95 to 0.98 band in `motion.md`), underlines draw, with 120 to 180ms and a single ease-out. No tilt, no carousels, no timed tabs, no bounce.
8. **Scrolling moves nothing** except an authored moment inside its own section. No card that fades in as it scrolls, no parallax on text, no scroll-jacking.
9. **Shader effects and scenes only on technical subjects** (software, AI, developer tools, gaming, hardware). A cafe, bakery, guesthouse or shop gets photographs.
10. **Equal weight is a bug.** One primary button style, one container width, one column gap, one radius per nesting level, and no more centered heading groups than left-aligned ones.
11. **No caption under a decorative picture.** A picture that informs has alt text and, where useful, a caption. Credits go in one footer line.
12. **A logo or known product icon keeps its own full colors.** Never a drawn look-alike.
13. **Never a stand-in or placeholder left on a finished page.**

Before building a design from scratch, compare it with how real, well-made sites in the same category handle the same job (where the action sits, what sections they are built around, how they end), and write down each gap. Take from them the depth of detail and the choices they state openly. Never copy a brand's colors, fonts, logo, wording or layout signature. A page that could be mistaken for another company's is a defect.

## 7. Content honesty

- If the brief has no content, you write the copy and placeholder content, and copy can make a design feel as templated as the layout does. Write from the end user's side: name things by what they understand, not by how the system is built.
- Stats, activity feeds, testimonials and tables are real or absent. A fabricated activity feed or four stat cards with invented numbers and invented deltas make an empty product look busy and are the strongest sign a screen was generated.
- A dashboard built for a job puts the one decision the person makes on that screen first. If the job is "spot the failing job and retry it", the failing jobs are the page and the stat row is a footnote. A chart answers a question that goes in its title. Pick table columns from the decision the person makes in that table.
- Leave unknown cells empty or use a placeholder that says what belongs there. Fake names such as `John Doe` read fine in a mockup and fall apart on contact with a real user.
- An empty product shows an honest empty state that says what to do first.
- A product page shows the product as it will ship. A part that is not built yet stays in its place with a "Coming soon" label: never hidden, never hedged ("early", "no date yet", "where it is going"), never written as a plan. What the page shows as working is true of the shipped version. No invented number, review or customer, as above.

## 8. After the build

Ask of every finished page and screen:

1. Beside the best comparable products, does it read as a professional company site or app?
2. Is anything tilted, staggered, cut or overlapping without a reason?
3. Is the first screen the work itself, not a mood?
4. Which single element is the memorable one, and is everything else quiet enough?
5. Which part of section 9 is missing, and what would you rework?

Then name what the client still has to supply: photographs, logos, real numbers, text. A page that carries stand-ins says where they are.

## 9. Required parts: rich, not bare

Removing slop leaves a gap, and a page with only the gap reads as unfinished: stiff, flat, no icons, nothing that moves. A professional designer adds the parts below. They are required where the table says so, and a missing one is a finding. The slop rules decide the form of each part (no generic AI glyph, no stock character, no fade on every card), never whether the part is there.

| Part | Marketing or product page | App screen |
|---|---|---|
| Icons | One family, one stroke, from the project's design system where it has one. An icon for every feature point, step, action, navigation item and status. Where the family has none that fits, draw one in its style | One family. An icon for every navigation item, tool action and status; a label beside it where the meaning is not certain |
| Illustration | A hero picture and two or three section illustrations, one style and one palette, that are not screenshots: how it works, the flow of its data, its parts, the world it works in. For a technical subject (software, infrastructure, networks, devices) an isometric or layered scene of that world fits: the person's device, the product, the systems behind it. Each is drawn from the real product (its docs or code): no invented component, integration, step or number (floor rule 8). A place, a physical product or a game shows its photographs or its world instead (sections 1 and 6) | In the empty state, the first run and the success state, in the product's style |
| Motion | The hero enters once on load. One authored moment, two on a long page, each inside its own section: a diagram that runs, the product doing its job (a session that types itself, a confirmation that is pressed). A moment may start once when its section comes into view; a fade on every card or section stays a tell (section 6, rule 8). A reduced-motion version of each | State changes: open, close, add, remove, reorder, following the gate in `motion.md` |
| Micro-interactions | Every control answers: hover, press, focus. A copy button shows a short confirmation; a form field shows its state as the person types | The same, plus drag, toggle and selection feedback |
| Depth | An elevation scale in use: a framed product view, layers, shadow and overlap instead of flat boxes, at least one change of ground between sections | The elevation scale for menus, sheets and dialogs |
| States | Every state of `states.md` that the page has | Every state of `states.md` |
| The real product | Shown large on the first screens: its real interface or session, with content true to its docs or code. The report cites the source of each command, output or screen | The real data of the screen's job |
| Page parts | Install or the one main action, a FAQ of the questions buyers really ask, the footer. Proof only where it is real (section 7) | Not required |

Before the build, list in the plan (section 3) which form each part takes on this page. After the build, check each one in the render. A page that is not slop and not bare passes both lists of `SKILL.md`.

A design delivered as frames (in a design tool or as a mockup) also carries:

- the motion beside each frame: every entrance, moment and micro-interaction with its duration and easing;
- the key states as frames of their own: default, hover, pressed, and the confirmed state of an action (copied, sent);
- desktop and phone width, light and dark for the direction it recommends;
- a report that reads the earlier rounds first and says what it keeps, answers each point of the feedback, and names every rule it overrode and why.
