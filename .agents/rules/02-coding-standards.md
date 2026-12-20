---
trigger: glob
globs: "**/*.dart,functions/src/**/*.ts"
---
# Coding standards

## General
- Small files and small functions. One responsibility each. Name things by what they do.
- No dead code, no commented-out blocks, no TODO without a short reason and an owner.
- Handle errors explicitly. Never swallow an exception silently.
- Dates: store timestamps in UTC. Business dates (purchase date, expiry date) are calendar dates in `Asia/Kolkata` and are stored as ISO strings `YYYY-MM-DD`.
- Money: store integers in paise, never floating point rupees.
- Phone numbers: normalise to E.164 (`+91XXXXXXXXXX`) before any comparison or storage.

## Dart and Flutter
- Null safety everywhere. Prefer `final`. Use `const` constructors where possible.
- State with Riverpod (`AsyncNotifier` for loading data). No business logic inside widgets.
- Feature-first folders: `lib/features/<feature>/{data,domain,presentation}`. Shared code in `lib/core`.
- Widgets: no widget file over about 250 lines. Extract named widgets, not helper methods that return widgets.
- Navigation with go_router and role-based redirects.
- Use the theme (`Theme.of(context)` and `AppTokens`) for every colour, text style and spacing value. No hard-coded values in widgets.
- All user-visible strings go through one `strings.dart` file so wording can be reviewed in one place.

## TypeScript (Cloud Functions)
- `strict: true`. No `any`. Validate every function input with `zod` before using it.
- Functions are thin: validate, authorise, call a pure service function, return. Business rules live in `src/domain/` as pure functions that are easy to test.
- Use Firestore transactions for anything that must be unique or consistent (serial registration, renewals).
- Return typed errors with stable codes (see `docs/04-API_CONTRACTS.md`). Never return raw internal errors to the client.
- Structured logs with ids only (warrantyId, claimId). No personal data in logs.

## Dependencies
- Add a dependency only when needed. Pin versions. Explain why in the summary.
