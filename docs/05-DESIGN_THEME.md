# 05. Design Theme

The goal: a calm, exact, professional product that does not look machine-made. Trust is the feeling. Every pixel is on a grid, every colour has a job, and nothing is there only for decoration.

## 1. Principles
1. **Clarity over decoration.** If an element does not help the user do or understand something, remove it.
2. **Exact alignment.** Everything sits on the 8-point grid. Left edges line up. Baselines line up in rows. Check at 360 dp and at 1280 px.
3. **Quiet colour.** One primary colour. Status colours only for status. Neutral surfaces.
4. **Real content.** Layouts are designed with real product names, serial numbers, and dates from the dataset.
5. **States are part of the design.** Loading, empty, error, and success are designed, not afterthoughts.
6. **Plain language.** Short sentences. No jargon. Tell the user what happened and what to do next.

## 2. What to avoid (the "machine-made" look)
- Purple or blue-to-purple gradients, glow effects, glassmorphism, neon accents.
- Emoji used as icons or bullets. Stock 3D blobs and generic illustrations.
- Every card with a big shadow and a huge radius. Use borders and modest radii.
- Centre-aligned everything. Use left alignment for text and data.
- Vague marketing copy ("Supercharge your warranties!"). Use direct labels ("Add warranty").
- Random font mixing. Two families only, as below.
- Inconsistent padding between similar elements.
- Placeholder content: "Lorem ipsum", "John Doe", "Company Name".

## 3. Colour tokens

### Light
| Token | Hex | Use |
|---|---|---|
| `primary` | `#1F3864` | Primary buttons, links, active navigation |
| `primaryHover` | `#2F5496` | Hover and pressed |
| `primarySoft` | `#E6ECF7` | Selected row, subtle highlight |
| `onPrimary` | `#FFFFFF` | Text on primary |
| `background` | `#F6F7F9` | App background |
| `surface` | `#FFFFFF` | Cards, sheets, tables |
| `border` | `#D9DDE3` | 1 px borders and dividers |
| `textPrimary` | `#1B1F24` | Main text |
| `textSecondary` | `#4B5563` | Supporting text |
| `textTertiary` | `#6B7280` | Hints, captions (not for essential info) |
| `success` | `#1E7B4F` | Active warranty, approved |
| `successSoft` | `#E6F4EC` | Success chip background |
| `warning` | `#B45309` | Expiring soon, needs attention |
| `warningSoft` | `#FDF1E1` | Warning chip background |
| `danger` | `#B42318` | Errors, declined, destructive |
| `dangerSoft` | `#FDEAE8` | Error background |
| `info` | `#1D5FA8` | Claim in review, neutral notices |
| `infoSoft` | `#E5EFFA` | Info background |
| `neutralSoft` | `#ECEEF1` | Expired chip background |

### Dark
| Token | Hex |
|---|---|
| `primary` | `#8FB0E8` |
| `primaryHover` | `#A9C3EE` |
| `background` | `#0F1319` |
| `surface` | `#171C24` |
| `border` | `#2A313C` |
| `textPrimary` | `#E6E9EE` |
| `textSecondary` | `#B4BBC6` |
| `textTertiary` | `#8D96A3` |
| `success` | `#4CC38A` |
| `warning` | `#F0A04B` |
| `danger` | `#F07A70` |

Rules: text contrast at least 4.5:1, large text and icons at least 3:1. Verify every foreground and background pair with a contrast checker and record the results in `docs/05-DESIGN_THEME.md` notes. Never convey status by colour alone: always pair colour with a label or icon.

## 4. Typography
- **IBM Plex Sans** for all UI text. **IBM Plex Mono** for serial numbers, warranty ids, QR tokens, and codes. Load with the `google_fonts` package, or bundle the font files for offline demos.
- Use tabular figures for dates and numbers in tables.

| Style | Size / line height | Weight | Use |
|---|---|---|---|
| `display` | 28 / 36 | 600 | Screen titles (desktop) |
| `title` | 22 / 28 | 600 | Section titles, mobile screen titles |
| `heading` | 18 / 24 | 600 | Card titles, dialog titles |
| `body` | 16 / 24 | 400 | Default text |
| `bodySmall` | 14 / 20 | 400 | Table cells, supporting text |
| `label` | 14 / 20 | 500 | Buttons, form labels, chips |
| `caption` | 12 / 16 | 400 | Helper text, timestamps |
| `mono` | 14 / 20 | 500 (Plex Mono) | Serials, ids |

Text is left-aligned. Line length for paragraphs: 60 to 80 characters. No all-caps except tiny section labels with letter spacing 0.04em.

## 5. Spacing, shape, elevation
- **Spacing scale (dp):** 4, 8, 12, 16, 24, 32, 48, 64. Use 8-multiples by default.
- **Page padding:** mobile 16; desktop 32.
- **Radius:** cards 8, inputs and buttons 6, chips 999 (pill), dialogs 12.
- **Borders:** 1 px `border`. **Elevation:** none for cards. Dialogs and menus use one subtle shadow (`0 4 16 rgba(0,0,0,0.08)`).
- **Icons:** Material Symbols Outlined, 20 dp in dense UI, 24 dp elsewhere, one weight (400). Icons always have a text label or a tooltip.

## 6. Layout
### Mobile (customer, 360 dp and up)
- Bottom navigation with 4 items: Wallet, Assistant, Claims, Profile.
- Single column. Cards full width inside 16 dp padding.
- Touch targets at least 48 x 48 dp. 8 dp gap between targets.

### Desktop (business and admin, 1100 px and up)
- Fixed left sidebar 240 px wide with the product name, navigation, and the signed-in account at the bottom.
- Content area with max width 1200 px, 32 px padding, top bar 64 px high with page title (left) and primary action (right).
- Tables: row height 48, header 40, zebra none, hover `primarySoft`, numeric columns right-aligned, dates in `DD MMM YYYY`.
- Forms: single column 560 px wide for simple forms; two columns at 24 px gap for long forms. Labels above inputs. Primary button bottom-left, secondary beside it.
- Minimum window width 1100 px. Below that, collapse the sidebar to icons.

## 7. Components

### Primary button
Height 44 (mobile) or 40 (desktop), radius 6, `primary` fill, `onPrimary` label, 16 px horizontal padding. Disabled: `neutralSoft` fill, `textTertiary` label. Loading: spinner replaces label, width unchanged.

### Secondary button
Same size, 1 px `border`, `textPrimary` label, `surface` fill. Destructive: `danger` text, same shape.

### Text field
Height 48, radius 6, 1 px `border`, focus 2 px `primary`. Label above, helper or error text below (error uses `danger` and an icon). Never use placeholder text as the label.

### Status chip
Pill, 24 high, 8 px horizontal padding, `label` size 12 weight 500, with a 6 px leading dot.
| State | Background | Text | Label |
|---|---|---|---|
| Active | `successSoft` | `success` | Active |
| Expiring soon | `warningSoft` | `warning` | Expiring in N days |
| Expired | `neutralSoft` | `textSecondary` | Expired |
| In review | `infoSoft` | `info` | In review |
| Declined | `dangerSoft` | `danger` | Declined |

### Verification badge
Small outlined badge next to the product name: "Brand verified" (shield-check icon, `success`), "Retailer issued" (storefront icon, `textSecondary`), "Uploaded by you" (upload icon, `textSecondary`). Tapping it explains in one sentence what the level means.

### Warranty card (mobile list item)
- Container: `surface`, 1 px `border`, radius 8, padding 16.
- Row 1: product name (`heading`) left, status chip right.
- Row 2: brand and model (`bodySmall`, `textSecondary`).
- Row 3: "Serial" label (`caption`) then the serial in `mono`.
- Row 4: "Purchased 01 Nov 2026" left, "Expires 01 Nov 2027" right (`bodySmall`).
- Vertical gaps 8. Entire card is one tap target.

### Warranty detail screen
Header with product, verification badge, status chip. Key facts in a two-column definition list (label `textSecondary`, value `textPrimary`). Sections in order: Coverage, Documents (invoice, PDF card, QR), Renewal options, History, Claims. A single primary action at the bottom: "Raise a claim" or "Renew warranty".

### Explanation panel (explainable AI)
A bordered panel titled "How this was decided". Three parts: **Facts used** (key and value list), **Policy clauses** (clause id in mono plus the quoted clause text), **Reasoning** (numbered short steps). If the result is a model judgment, show an "Advisory" chip and the line "A person at the manufacturer makes the final decision."

### Workflow timeline (explainable workflow)
Vertical timeline for a `workflowRuns` record: each step has a small circle (check for ok, cross for failed, dash for skipped), the step name, a one-line detail, and the time. Failed step is highlighted with `dangerSoft`.

### Tables (desktop)
Header `textSecondary` label style, bottom border, sortable columns show an arrow. Empty table shows the empty state component with a clear action.

### Empty state
Icon (24 dp, `textTertiary`), one-line title, one-line explanation, optional action button. Left-aligned inside the content column. No illustrations.

### Loading
Skeleton blocks that match the final layout (same heights and widths). No full-screen spinners except for sign-in.

### Error
Inline message near the cause using `danger` text and an icon, plus a retry action when relevant. Use the error-code messages from `strings.dart`.

### Dialogs
Radius 12, max width 480, title (`heading`), one paragraph, actions right-aligned (secondary then primary). Destructive actions say exactly what will happen ("Delete my data").

## 8. Motion
150 to 200 ms, ease-out, only to show change of state (expand, appear, selection). No decorative animation, no parallax, no bouncing.

## 9. Accessibility
- Semantic labels on all icons and images. Support text scaling to 130% without clipping.
- Focus order follows reading order. Desktop: visible focus ring, full keyboard navigation, shortcuts for the common actions (Ctrl+N new warranty).
- Never rely on colour alone. Minimum target 48 dp on mobile.

## 10. Flutter token skeleton
Create `app/lib/core/theme/tokens.dart` and generate `ThemeData` from it. Do not scatter literals.

```dart
import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();
  static const primary = Color(0xFF1F3864);
  static const primaryHover = Color(0xFF2F5496);
  static const primarySoft = Color(0xFFE6ECF7);
  static const background = Color(0xFFF6F7F9);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFD9DDE3);
  static const textPrimary = Color(0xFF1B1F24);
  static const textSecondary = Color(0xFF4B5563);
  static const textTertiary = Color(0xFF6B7280);
  static const success = Color(0xFF1E7B4F);
  static const successSoft = Color(0xFFE6F4EC);
  static const warning = Color(0xFFB45309);
  static const warningSoft = Color(0xFFFDF1E1);
  static const danger = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFFDEAE8);
  static const info = Color(0xFF1D5FA8);
  static const infoSoft = Color(0xFFE5EFFA);
  static const neutralSoft = Color(0xFFECEEF1);
}

class AppSpace {
  const AppSpace._();
  static const double xs = 4, s = 8, m = 12, l = 16, xl = 24, xxl = 32, xxxl = 48;
}

class AppRadius {
  const AppRadius._();
  static const double input = 6, card = 8, dialog = 12, pill = 999;
}
```

Build `AppTheme.light()` and `AppTheme.dark()` from these. Set `useMaterial3: true`, `visualDensity: VisualDensity.standard`, card theme with 1 px border and zero elevation, input theme with the border radius above, and text theme from the typography table.

## 11. Design review checklist (used by `/ui-polish-check`)
- [ ] Only tokens used. No raw hex, font size, or spacing numbers in widgets.
- [ ] Spacing is on the 8-point grid. Left edges align at 360 dp and 1280 px.
- [ ] Loading, empty, and error states exist and match the final layout.
- [ ] Text contrast checked. Status shown with label as well as colour.
- [ ] Serial numbers and ids use the mono style.
- [ ] No emoji, gradients, glass effects, or decorative shadows.
- [ ] Copy is plain, short, and uses `strings.dart`.
- [ ] Keyboard and screen reader basics work on desktop.

## 12. Modern App-Feel Update (2026-12-20)
To give the Android wallet app a polished, trustworthy fintech/DigiLocker feel while keeping desktop calm and clear:
- **Hero surfaces:** Deep navy (`#0E2144` to `#2855A3`) hero banners on the Login header, Customer Wallet summary pass, and Warranty Detail digital certificate card.
- **Depth & radii:** Soft ambient card shadows (`AppDecorations.softShadow`), `16 dp` card radius, `24 dp` hero radius, `12 dp` input/button radius, and tinted surface-muted form inputs.
- **Brand identity:** Squircle brand monogram badges on issued warranty cards and color-tinted icon boxes for categories and KPI tiles.
- **Mobile chat & navigation:** Distinct user/assistant chat bubbles, collapsible "How this was decided" explanation panel, and pill-indicator bottom navigation bar.
- **Morphism layer (performance-safe):** Selective glassmorphism (`GlassSurface`, subtle frosted blur with specular border) on static hero overlays, floating bottom navigation bar, and chat composer; soft dual-shadow neumorphism (`AppDecorations.neuCard`, `AppDecorations.neuPressed`) on raised cards, role tiles, and category tiles. Blur is never stacked inside scrolling list items.
- **Shady dim pastel palette (2026-12-20):** Low-saturation dusty pastels (`#3D526F` slate blue, `#263244`→`#445873` twilight hero, `#4A7372` dusty sage, `#5F5A82` smoky lavender, `#3E6E58` muted eucalyptus, `#8A6238` dim ochre, `#944B4E` muted rose-clay) over soft mist (`#EAECEF` light / `#14171D` dark) while preserving ≥ 4.5:1 text contrast.
- **YouTube UI Style (2026-12-20):** Pure `#FFFFFF` (light) / `#0F0F0F` (dark) flat canvas, `#F2F2F2` / `#272727` rounded pill chips & search bar, `#FF0033` brand accent red, `#065FD4` info/link blue, crisp `12 dp` thumbnail-style warranty feed cards with bottom-right dark status badges, circular brand avatars, `1 px` hairline dividers, and a flat docked bottom navigation bar. No blur/morphism orbs or heavy shadows.
- **Claymorphism + Glassmorphism Compact UI (2026-12-20):** Soft cool clay canvas (`#E9EDF5` light / `#11151E` dark), matte gradient clay cards with `1.5 px` light rim (`border`) and dual ambient shadows, `BackdropFilter(sigma: 12)` frosted `GlassSurface` strictly on static chrome (login form card, bottom nav bar, assistant composer — never inside scrolling lists), coral-red (`#E63956`) selected clay pills, `hairline` (`#D5DCE8` / `#2D3548`) structural dividers, compact `Wrap` role pills, fixed `112 dp` card thumbnails, and responsive 1/2/3-column wallet grid (`640`/`1000 px`).
- **Red Neon Boundaries & Obsidian Dark Theme (2026-12-20, active):** Subtle dimmed crimson neon rim/bloom tokens (`neonBorder`, `neonGlow`, `neonGlowSoft`, `1.2 px` border width, higher-opacity `glassSurface` to avoid pink bleed in light mode) applied uniformly across cards, pills, inputs, dividers, badges, icon halos, outlined buttons, dialogs, and shell chrome; deep obsidian dark palette (`#0B0D12` canvas, `#141821` surface, `#FF2A54` crimson accent, high-contrast `#F5F7FB`/`#B3BDCE` text), balanced 2×2 equal-width role pills, and flush-aligned login checkbox/note rows.
- **Clay 3D Mini Assets & Floating Elements (2026-12-20):** Bundled 5 theme-matched claymorphism product/shield images under `app/assets/images/` (`AppAssets`, `ClayAssetThumb` with icon fallback) displayed in the Sign-In hero header, Wallet Home greeting, and `WarrantyCard` thumbnails, paired with non-looping ambient `FloatingAmbientBackdrop` trust chips on wide screens (`>= 860 px`).
