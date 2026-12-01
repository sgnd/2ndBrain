# Contrast, tokens and targets

Adapted from pbakaus/impeccable (Apache-2.0); changed by us.

Check at the token level before an interface exists, then on the rendered pair. Adapted from the `design-system-auditor` and `kb-design-system` skills of Community-Access/accessibility-agents (MIT) with its sample values, and the audit text of the source named above. See `../SOURCES.md`. The project's own tokens come first: audit them, do not replace them.

## 1. Thresholds

| Use | AA | AAA | Notes |
|---|---|---|---|
| Normal text (under 18pt, or under 14pt bold) | 4.5:1 | 7:1 | Most body text |
| Large text (18pt or 24px and up, or 14pt bold or about 18.67px bold and up) | 3:1 | 4.5:1 | Headings, display |
| UI components (borders of inputs, icons that carry meaning) | 3:1 | none | Against adjacent colors (1.4.11) |
| Focus indicator | 3:1 against adjacent colors (1.4.11) | 2.4.13: 3:1 between focused and unfocused, area of a 2px perimeter | 2.4.13 is AAA |
| Placeholder text | 4.5:1 | none | Counts as normal text |
| Disabled control | exempt | exempt | A documented exemption. Still say why it is unavailable |
| Logo or brand name | exempt | exempt | |
| Decorative content | exempt | exempt | Mark it decorative |

Do not round a failing ratio up to the threshold. 4.48 fails.

## 2. The formula

For each channel `C` from 0 to 255, `c = C / 255`, then `c_lin = c / 12.92` if `c <= 0.04045`, otherwise `((c + 0.055) / 1.055) ^ 2.4`. Relative luminance is `L = 0.2126 R + 0.7152 G + 0.0722 B` on the linear values. Contrast is `(L_lighter + 0.05) / (L_darker + 0.05)`.

```js
function luminance(hex) {
  const c = hex.replace('#', '').match(/.{2}/g)
    .map(h => parseInt(h, 16) / 255)
    .map(v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4));
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}
function contrast(a, b) {
  const [l1, l2] = [luminance(a), luminance(b)];
  return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
}
// contrast('#6B7280', '#FFFFFF') is about 4.83:1 (passes AA, fails AAA)
// contrast('#9CA3AF', '#FFFFFF') is about 2.54:1 (fails)
```

Tokens stored as HSL must be converted to sRGB first. Tokens stored as `oklch()` or wide-gamut colors must be converted to sRGB before computing. Compute the ratio, do not estimate.

## 3. Measure the rendered pair

- Measure a foreground against the background it actually renders on, not the page background: include opacity, an image behind it, a translucent surface.
- Text over a photo or gradient: measure the worst region. Add a scrim or move the text.
- Measure every state: hover, active, focus, selected, error, disabled where it still carries meaning.
- Measure in each theme and with increased-contrast settings.
- When a pair fails, report the pair, the measured value and the threshold it misses. Fix lightness (the channel contrast responds to), not hue. Leave the colors alone unless asked, and re-measure after.

## 4. Known failures worth knowing

On a white background:

| Pair or token | Value | Ratio | Result |
|---|---|---|---|
| A common placeholder gray | `#9CA3AF` | 2.54:1 | Fails |
| A common mid gray | `#6B7280` | 4.83:1 | Passes AA, fails AAA |
| A common orange for warnings | `#ed6c02` | 3.11:1 | Fails for normal text |
| A light orange | `#ff9800` | 2.16:1 | Fails badly |
| An informational blue | `#0288d1` | 3.86:1 | Fails for normal text |
| An amber | `#FBBF24` | 1.67:1 | Never as text |
| A yellow | `#FACC15` | 1.53:1 | Never as text |
| A default red for text | about `hsl(0 84% 60%)` | about 3.8:1 | Fails for text, passes 3:1 for large text and UI |

Compliant replacements for text on white: `#6B7280` for `#9CA3AF` (4.83:1, or `#595959` at 7:1 for AAA), `#b45309` for the orange (5.02:1), `#92400e` for the amber (7.09:1), `#713f12` for the yellow (8.67:1), `#b91c1c` for the red (6.47:1). Keep the bright amber and yellow for backgrounds, not text. These are examples of values measured on white: re-measure on your own background.

## 5. Token-level audit

Find the token files (`tokens.json`, `tokens.css`, `variables.css`, theme files, the styling tool's config). Read each. Then check four kinds.

Color pairs:

- List every foreground and background pair the system defines and the component states that use them. Compute each ratio against its requirement.
- Check muted and placeholder text first. They fail most.
- Dark theme separately.

Focus ring tokens:

- A visible outline token exists, about 2px wide, offset from the element, 3:1 against adjacent colors, in both themes. No global `outline: none`.
- A violation list: `:focus { outline: none }`, `outline: 0`, `outline-color: transparent`, `:focus-visible { box-shadow: none; outline: none }`.

Spacing and target-size tokens:

- Minimum button height is vertical padding times two plus line height. 8px padding with a 20px line height gives 36px: passes the 24px AA floor, misses a 44px target. 12px padding and a 20px line height gives 44px.
- Icon-only controls: an icon size token under 24px alone fails 2.5.8 unless spaced or padded.
- Our design target is 44 by 44.

Motion tokens:

- Duration and easing tokens exist and a reduced-motion variant exists. A spinning or pulsing animation token is wrapped for reduced motion.
- A single global reset that sets durations to near zero is a last-resort fallback because it removes useful feedback.

Severity of token findings:

| Finding | Severity |
|---|---|
| A text token under 3:1 | Critical |
| A normal-text token between 3:1 and 4.49:1 | Serious |
| A text token between 4.5:1 and 6.99:1 with an AAA target | Minor |
| A UI component token under 3:1 | Serious |
| No focus ring at all | Critical |
| Focus ring contrast under 3:1 | Serious |
| Focus ring under 2px (2.4.13, AAA) | Minor |
| A touch target token under 24 by 24 | Serious |
| A touch target token under 44 by 44 | Minor |
| No reduced-motion handling in tokens | Minor |
| A placeholder under 4.5:1 | Serious |
| A disabled token under 3:1 | Note only (exempt) |

## 6. Forced colors, increased contrast and similar settings

- Forced colors (Windows high contrast): shadows vanish, so give shadowed surfaces a transparent border. Backgrounds become system colors. Do not carry meaning in background color alone. Do not turn off the color adjustment unless you verified the control.
- Increased contrast preference: provide a stronger value for each theme separately, not one override for both.
- Reduced transparency: raise opacity and drop blur on translucent surfaces.
- Do not rely on color alone: errors need an icon or text, a link in text needs an underline or other cue, a chart series needs a pattern, shape or direct label.

## 7. Tools

State which you used. In a component workshop, an accessibility add-on can run these checks per story. Command line tools that fetch packages, and such add-ons, follow the install rule in `SKILL.md`: show the exact command with the pinned version and the file changes, and run it when the person gave that exact command themselves, with a pinned version, or says yes to the one shown, without asking again. A command without a pinned version is shown again with the version pinned and waits for a yes. The axe rules have no rule for focus indicators, so check the indicator manually or in a browser test.
