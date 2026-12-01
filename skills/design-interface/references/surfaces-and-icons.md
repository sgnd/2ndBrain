# Surfaces and icons

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

Polish for radius, depth, edges, materials and icons. It applies after the interaction is sound, and a polish finding never outranks a broken interaction. Use the project's radius, elevation and icon set first. A deliberate convention (a style with no shadows) is a choice. The same detail done two ways inside one project is a defect.

This file also adapts text from nutlope/hallmark (interaction reference, MIT), emilkowalski/skills (apple-design, MIT) and jakubkrehel/skills (the better-ui skill, MIT, pin 672ae44ace6a: the concentric radius formula, image outlines and icon stroke values). See `../SOURCES.md`.

## 1. Corners

Where nested surfaces share an even inset:

```
outer radius = inner radius + padding + border width
```

A card with 8px padding around a 12px-radius inner surface has a 20px outer radius. The same radius on both layers looks wrong at the corners. Past about 24px of padding, or with deliberately uneven padding, treat the layers as separate surfaces and keep each one's own radius token.

Use one radius per nesting level, drawn from a scale. Do not give every element the same large radius regardless of hierarchy.

## 2. Depth

- Depth carries meaning (layering, state, what floats), not decoration. One elevation scale for cards, sheets and modals. No random shadow values.
- Where a border exists only to fake depth, replace it with layered, transparent shadows. Keep borders for dividers, table cells, selected states and form inputs (an input edge needs 3:1 non-text contrast).
- A shadow has an offset and a soft blur. A zero-offset colored halo is decoration. Overly soft grey shadows under every card are a tell.
- In forced-colors mode shadows disappear. Put `border: 1px solid transparent` under a shadow ring so an edge remains.
- Animated shadows repaint every frame. See `motion.md`.
- In dark themes use lighter surfaces and hairline rings instead of drop shadows. See `color-and-themes.md`.

## 3. Edges and images

- Content images get a 1px outline inset by 1px at about 10 percent pure black in light themes and 10 percent pure white in dark. Use pure black or white, not a palette tint, or the tint shows as a colored fringe. Skip transparent artwork such as logos and illustrations.
- Reserve image space: give width and height, or an aspect ratio, so nothing jumps when it loads. Use `object-fit: cover` for any aspect ratio. Have a fallback for a broken image.
- Do not stand in a geometric mask (a circle or radial cutout) for an organic subject edge. Derive a real alpha matte, or omit the effect.
- No hand-drawn browser or OS window as decoration, and no fake terminal chrome around nothing.

## 4. Materials and translucency

- Translucent bars and sheets (blur plus a semi-transparent fill) let content scroll beneath. Use them for chrome that floats over content, not as decoration.
- Weight encodes hierarchy: heavier or darker materials separate structural regions, lighter ones draw attention to controls. Do not stack a light translucent surface on another, legibility collapses.
- Bigger surfaces read thicker: stronger blur and a deeper shadow than small chips.
- Over a translucent surface do not use flat gray text. Use higher contrast and slightly heavier weight, and put color on a solid layer.
- A scroll edge fade where content meets floating chrome beats a hard 1px divider.
- Respect the user's settings: reduced transparency means a more solid fill, increased contrast means near-solid backgrounds and a defined border. See `check-accessibility`.
- Blur marks background dismissal for modals and sheets, not decoration.
- On native, use system materials, not a hand-built imitation. See `native-apple.md`.

## 5. Optical alignment of controls

- A button with text and an icon takes about 2px less padding on the icon side, then adjust by eye.
- Fix asymmetric glyphs in the SVG, not with per-use offsets.
- Hit areas can be larger than the visible element. Extend with a pseudo-element on the button or label (not on a form control, which does not render pseudo-elements reliably) or give the box a minimum size. Do not let extended hit areas overlap another control.
- Decorative layers painted over controls (glows, gradient scrims) take `pointer-events: none`, or the control looks live and does nothing.

## 6. Icons

- One icon family per surface and one stroke style: do not mix filled and outline at the same hierarchy level, or thick and thin strokes, or emoji and glyphs as structural icons.
- Stroke follows the text beside it, measured in rendered pixels: about 1.5px next to regular text at 14 to 16px, 2px next to medium or semibold, 2.5px next to bold. An icon drawn on a 24 grid and shown at 16px scales its stroke by 16/24, so use the library's absolute-stroke option or `vector-effect: non-scaling-stroke`.
- Size icons from tokens (small, medium 24, large). Inline icons at 1em to 1.25em of the adjacent text so the pair scales together.
- Draw with `currentColor` and drive state from CSS color and opacity. No separate asset per state. Outline is the default, fill marks the active state.
- Icons that carry meaning need 3:1 contrast. Decorative ones carry no information.
- Meaning and naming of icons for assistive technology is in `check-accessibility`.
- Under right-to-left, mirror only icons whose meaning follows reading direction.
- Use real brand marks from the brand's official assets, never a redraw and never recolored unofficially.
- Native uses the platform symbol set, not a web icon set. See `native-apple.md`.
- Pressed state must not shift layout bounds. Use color, opacity or a small scale on the control itself.

## 7. Hover

- Put hover-only styling behind `(hover: hover) and (pointer: fine)`. On touch, `:hover` latches after a tap and reads as a stuck selected state.
- Design hover, pressed and focus together, so that each reads as clearly stronger than the resting state. A control with one of them missing looks half finished.
- Hover is a hint, never the only way to reach a function. A "..." menu that appears only on hover is unreachable on touch and by keyboard.

## 8. Scroll containment

Scrollable dialogs, drawers, menus and side panels get `overscroll-behavior: contain` so scrolling past the end does not scroll the page behind.

## 9. Checks

| Pattern | Fix |
|---|---|
| Padded parent and child with the same radius | Add the padding to the outer radius |
| A shadow ring with no border beside it | Add `border: 1px solid transparent` |
| An outline color on an image taken from the palette | Pure black or white at about 10 percent |
| Hardcoded `fill` or `stroke` colors in icon SVGs | `currentColor` |
| `:hover` rules outside the hover media query | Move them in |
| Scrollable overlay with no `overscroll-behavior` | `contain` |
| Glow or scrim over controls without `pointer-events: none` | Add it |
| Mixed icon families on one toolbar | One family |
