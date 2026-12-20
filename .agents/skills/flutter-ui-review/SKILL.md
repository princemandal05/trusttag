---
name: flutter-ui-review
description: Review Flutter screens and widgets in TrustTag against the design theme (tokens, 8-point grid, states, alignment, banned patterns). Use after any UI change.
---
# Flutter UI review

Source of truth: `docs/05-DESIGN_THEME.md`.

## Method
1. **Tokens.** Search changed files for `Color(0x`, `fontSize:`, `BorderRadius.circular(` with a number, `EdgeInsets` with literal numbers, and `SizedBox(height:`/`width:` literals. Each must be a token (`AppColors`, `AppSpace`, `AppRadius`, text theme).
2. **Grid and alignment.** Values must be multiples of 4, mostly 8. Sibling elements share the same left edge. Rows align baselines (use `CrossAxisAlignment.baseline` for text rows). Check at widths 360 and 1280.
3. **Layout rules.** Mobile: 16 dp padding, bottom navigation. Desktop: 240 px sidebar, content max width 1200, 32 px padding, table rows 48 high.
4. **States.** Skeleton, empty, error exist. Skeleton matches the final layout.
5. **Typography.** IBM Plex Sans for text; IBM Plex Mono for serials, ids, codes. Left-aligned text.
6. **Colour and contrast.** Status uses label plus colour. Text contrast at least 4.5:1.
7. **Banned patterns.** Gradients, glass blur, emoji icons, large shadows, centred body text, placeholder content, vague marketing copy.
8. **Copy.** From `strings.dart`, plain and short.
9. **Accessibility.** Semantic labels on icons, 48 dp targets on mobile, keyboard focus on desktop, 130% text scale without clipping.

## Output
A checklist with pass or fail per item, the files and lines that fail, and the fix applied. Add or update golden tests for shared components.
