---
description: Phase 0 scaffold of the TrustTag repository (Flutter app, functions, rules, theme, tests)
---
# /scaffold-project

Goal: create the project skeleton with no business features. Follow `docs/13-BUILD_PLAN.md`, Prompt 0.

## Steps
1. Read `AGENTS.md`, every file in `docs/`, and every rule in `.agents/rules/`. Summarise in five lines what you will build and what you will not.
2. Show a plan (files, packages, commands). Wait for approval.
3. Create `app/` (Flutter, Android and Windows). Add only the packages listed in Prompt 0.
4. Create `functions/` (Node 20, TypeScript strict, ESLint, Vitest, zod). Copy `functions-starter/` code and tests, and make `npm test` pass.
5. Copy the rules from `firebase-config/` to the repo root. Create `firebase.json` with the emulator ports from `docs/14-ENVIRONMENT_SETUP.md`.
6. Implement the theme tokens and shared widgets from `docs/05-DESIGN_THEME.md`.
7. Add `strings.dart`, the router skeleton, `.gitignore`, `.env.example`.
8. Run `flutter analyze`, `flutter test`, `npm run lint`, `npm test`. Fix failures.
9. Report: files created, commands run, results, and anything you could not verify (for example Windows plugin support). Add a line to `docs/DECISIONS.md` for anything you decided.

## Do not
Deploy, add unlisted packages, or add business features.
