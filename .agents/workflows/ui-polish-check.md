---
description: Check changed screens against the TrustTag design theme and fix every miss
---
# /ui-polish-check

Follow `docs/05-DESIGN_THEME.md`. Use the `flutter-ui-review` skill.

## Steps
1. List the screens and widgets changed. Run them at 360 dp wide (mobile) and at 1280 px wide (desktop).
2. Search the changed Dart files for raw colours, font sizes, radii, or spacing numbers instead of tokens. List every one and replace with a token.
3. Check spacing is on the 8-point grid and that left edges and baselines align across sibling elements. Report any 1 to 3 px drift.
4. Confirm loading (skeleton matching the final layout), empty, and error states exist.
5. Check text contrast and that status is shown with a label, not only colour.
6. Confirm serials, warranty ids, and codes use IBM Plex Mono.
7. Look for banned patterns: gradients, glass effects, emoji icons, heavy shadows, centred body text, placeholder content, vague copy.
8. Check all user-visible text comes from `strings.dart` and is plain and short.
9. Take screenshots or run golden tests at both widths and show them.
10. Fix every unchecked item from the checklist in section 11 of the design doc. Report what changed.
