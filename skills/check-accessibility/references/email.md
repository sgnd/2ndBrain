# Accessible HTML email

Email renders under tight limits: little CSS, no script, and every client differs. Use the project's email templates and its email tool first. Adapted from the `email-accessibility` and `kb-email-accessibility` skills of Community-Access/accessibility-agents (MIT). See `../SOURCES.md`.

## 1. Constraints

Support changes. The table is an undated snapshot of a public email-support site, as read in our source (reviewed 2026-12-01). Recheck every cell you rely on on the public site before depending on it, and recheck the Outlook for Windows `role` and `aria-label` cells first, which look doubtful.

| Feature | Gmail | Outlook for Windows | Apple Mail | Yahoo | Outlook.com |
|---|---|---|---|---|---|
| Semantic HTML (`nav`, `main`) | Partial | No | Yes | No | Partial |
| `role` attribute | Yes | Yes | Yes | Partial | Yes |
| `aria-label`, `aria-hidden` | Yes | Yes | Yes | No | Yes |
| `<style>` blocks | Partial | Partial | Yes | Yes | Yes |
| External CSS, JavaScript | Stripped | Stripped | Stripped | Stripped | Stripped |
| CSS grid and flexbox | Yes | No | Yes | Yes | Yes |
| `<button>` | Yes | No | Yes | Partial | Partial |
| `tabindex` | Stripped | Stripped | Yes | Stripped | Stripped |

Outlook for Windows renders with the Word engine, not a browser engine.

One source said Gmail and Yahoo strip ARIA attributes and `role`, while its own table said Gmail supports them. We therefore treat ARIA as progressive enhancement and make meaning work with plain semantic HTML alone. Check support before relying on any attribute.

## 2. Structure

- `lang` on the `html` element. A descriptive `title`. Include the XHTML namespace if a client needs it.
- A logical source order: the reading order follows the HTML source, because grid reordering is not available. A single column is the most accessible. For multi-column, set direction and cell order carefully. For right to left, set `dir="rtl"` on the root and reverse the cell order.
- Real headings (`h1` to `h6`) in order. Headings work in most clients even where other semantics are stripped.
- Layout tables carry `role="presentation"` and `cellspacing="0" cellpadding="0" border="0"`. Data tables do not take that role: they need header cells, `scope` and a caption.

## 3. Images

- Every `img` has `alt`. Decorative images use an empty `alt`, present, not omitted.
- Set explicit `width` and `height` so layout holds when images are blocked. Images are blocked by default in many clients, so alt text is the only fallback.
- `display: block` on images to avoid gaps in Outlook.
- Style the alt text on the `img` itself (font size, family, color), because some clients show it with those styles.
- Do not put essential information only in an image. Do not use a JPEG with a white background for dark mode: use a transparent PNG.

## 4. Links and buttons

- Link text is descriptive. No "click here" or "read more".
- Always underline links in text. Color alone cannot mark a link (1.4.1).
- Put styles inline on the `a`, because some clients strip `<style>`.
- Buttons use the bulletproof pattern: a table cell with a background and padding, and a link that fills it, so it works in every client.
- Targets are at least 24 by 24 CSS px (2.5.8), and 44 by 44 is our target.

## 5. Color, type, dark mode

- Contrast 4.5:1 for text in both light and dark. Inline styles. Body at least 14px, line height about 1.5.
- Dark mode: set the color scheme meta tags and a dark media query. Some clients invert colors on their own, so test. An Outlook.com attribute exists to stop unwanted inversion: use it where needed and test.
- Test contrast in both modes.

## 6. Screen reader behavior

- The email reads in source order after linearization. Check it by reading the HTML in order.
- A hidden preheader is a common technique: it must be meaningful, not filler.
- A preheader and alt text styled for blocked images are best practice, not requirements.

## 7. Checklist

| Check | WCAG | Priority |
|---|---|---|
| All layout tables have `role="presentation"` | 1.3.1 | Critical |
| All images have a meaningful or empty `alt` | 1.1.1 | Critical |
| Link text is descriptive | 2.4.4 | Serious |
| Text contrast 4.5:1 | 1.4.3 | Serious |
| Language set on the root | 3.1.1 | Serious |
| Heading order logical | 1.3.1 | Moderate |
| Links underlined | 1.4.1 | Moderate |
| Dark mode contrast verified | 1.4.3 | Moderate |
| The preheader is meaningful | best practice | Minor |
| Alt text styled for blocked images | best practice | Minor |

Frameworks that generate email markup (a markup-language compiler, a responsive email framework) need the same checks on their output, not only on their input.
