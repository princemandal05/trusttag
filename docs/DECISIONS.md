# Decisions Log

One line per decision: date, decision, reason. Add a line whenever you or the agent change something that affects the design.

| Date | Decision | Reason |
|---|---|---|
| (start) | Flutter + Firebase + Gemini; mobile for customers, Windows desktop for business and admin | Solo project, one codebase, free-tier friendly |
| (start) | All business writes go through Cloud Functions | Security rules stay simple and testable |
| (start) | Desktop uses email sign-in and HTTPS; verify Firebase Windows plugin support in Phase 0 | Phone auth and push may be unavailable on desktop |
| (start) | Renewals use test-mode payment | No live payments in scope |
| 2026-12-06 | `firebase_core` (^5.2.0), `firebase_auth` (^7.1.0), `cloud_firestore` (^7.2.0), and `firebase_storage` (^14.1.0) all include Windows C++ plugins (`*PluginCApi`); full Windows native build requires enabling Windows Developer Mode for symlinks | Verified via `pubspec.yaml` plugin declarations in pub cache; desktop phone OTP and FCM remain mobile-only per `docs/02` |
| 2026-12-06 | Derived dark-mode soft/info/onPrimary colours (`primarySoft` `#1E2B42`, `onPrimary` `#0F1319`, `successSoft` `#132D22`, `warningSoft` `#332312`, `dangerSoft` `#361918`, `info` `#7CB4F0`, `infoSoft` `#16263A`, `neutralSoft` `#232934`) | `docs/05` dark table omitted soft/info/onPrimary hexes; derived tokens keep >= 4.5:1 contrast with dark foregrounds |
| 2026-12-20 | Built full clickable frontend prototype across all 4 roles using local mock dataset records and existing `docs/05-DESIGN_THEME.md` tokens (no Dribbble screenshot provided) | User requested frontend-first full prototype with DigiLocker-style wallet layout; backend Firebase integration stays for Phases 1–9 |
