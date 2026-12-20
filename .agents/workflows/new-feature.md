---
description: Build one feature slice end to end with tests, security review, and docs
---
# /new-feature

Use for any feature after Phase 0. The user gives the requirement ids (for example FR-ISS-01..07).

## Steps
1. Read the requirement ids in `docs/01-REQUIREMENTS.md`, plus the matching parts of `docs/03`, `docs/04`, `docs/05`, `docs/06`, and the test ids in `docs/08` and `docs/09`.
2. Write a short plan: data touched, functions, screens, tests, security impact. Wait for approval.
3. Write the domain logic first as pure functions with unit tests.
4. Add the callable function with the standard pipeline: authenticate, role, zod validation, ownership or authorisation, act, audit log.
5. Update Firestore or Storage rules only if needed. Add rules tests (allowed and denied per role).
6. Add repository and provider code in the app, then the screens using the design tokens. Include loading, empty, and error states.
7. Add widget tests (and a golden test for new shared components).
8. Run `/run-all-tests`. Fix failures. Never weaken a test.
9. Run `/security-review` for the touched area and `/ui-polish-check` for UI changes.
10. Update docs if behaviour or data shape changed. Add a line to `docs/DECISIONS.md` for any changed decision.
11. Summarise: requirement ids covered, tests added, results, open issues. Do not commit unless asked.
