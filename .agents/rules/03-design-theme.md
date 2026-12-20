---
trigger: glob
globs: "app/lib/**/*.dart"
---
# Design rules (summary)

The full spec is `docs/05-DESIGN_THEME.md`. Read it before building or changing any screen.

- Use only the tokens in `app/lib/core/theme/`. Never write a raw colour, font size, radius or spacing number inside a widget.
- 8-point spacing grid (4 allowed for tight cases). Left edges must align exactly. Check alignment at mobile (360 dp) and desktop (1280 px) widths.
- Calm, professional, high-contrast. One primary colour. Status colours only for status.
- Borders instead of shadows. No gradients, no glass effects, no emoji as icons, no decorative illustrations.
- Fonts: IBM Plex Sans for text, IBM Plex Mono for serial numbers, warranty IDs and codes.
- Every screen needs loading (skeleton), empty, and error states with plain-language text.
- Real content in layouts. No "Lorem ipsum" and no placeholder names like "John Doe" in anything the user will see; use dataset records.
- After any UI change run `/ui-polish-check`.
