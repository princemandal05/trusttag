# TrustTag: Agent Instructions

You are building TrustTag, a digital warranty and product ownership platform for a final-year BSc IT project. Read this file fully, then read the docs listed under "Where to look" before starting any task.

## What we are building

- Four roles: customer, retailer, manufacturer, admin.
- Manufacturers register products, warranty policies and renewal plans, and approve retailers.
- Authorised retailers issue a digital warranty to a customer's account, identified by a verified mobile number.
- Customers keep all warranties and invoices in one wallet, can renew or extend eligible warranties, and use an AI assistant for questions and claims.
- Customers use a **mobile app (Android)**. Retailers, manufacturers and admins use a **desktop app (Windows)**. One Flutter codebase.

## Stack (do not change without asking)

- Flutter (Dart) with Riverpod and go_router.
- Firebase: Authentication, Cloud Firestore, Cloud Storage, Cloud Functions (Node.js, TypeScript), Cloud Messaging (mobile only).
- Google Gemini API, called only from Cloud Functions.
- Tests: `flutter_test` and `mocktail`; Vitest and `@firebase/rules-unit-testing` for functions and rules; Firebase Emulator Suite for integration tests.

## Repository layout

```
trusttag/
  AGENTS.md
  .agents/               rules, workflows, skills
  docs/                  specs (source of truth)
  app/                   Flutter project (lib/core, lib/features, lib/data)
  functions/             Cloud Functions (src/, test/)
  dataset/               generation scripts and generated data
  firestore.rules  storage.rules  firebase.json
```

## Golden rules

1. **Server decides, client displays.** All writes to warranties, authorisations, claims, plans, renewals and roles happen in Cloud Functions. Firestore rules deny client writes to those collections.
2. **Never trust the client.** Re-check role, authorisation, serial and eligibility on the server every time.
3. **No secrets in code or in the app.** The Gemini key lives in Firebase secrets. Use `.env.example` for names only.
4. **The AI assists, it never decides.** It cannot approve or reject a claim. Consequential actions need an explicit user confirmation step.
5. **Every AI answer is grounded and explained.** It uses retrieved policy clauses and the warranty record, and stores an explanation record.
6. **Test first or test with the code.** No feature is done without tests (see `docs/07`, `docs/08`, `docs/09`).
7. **Follow the design theme exactly** (`docs/05-DESIGN_THEME.md`). No improvised colours, fonts or spacing.
8. **Small steps.** Plan, implement one slice, run tests, show a summary. Do not refactor unrelated code.

## Commands

```
# app
cd app && flutter pub get && flutter analyze && flutter test
# functions
cd functions && npm ci && npm run lint && npm run build && npm test
# everything against emulators
firebase emulators:exec --only auth,firestore,storage,functions "npm --prefix functions run test:integration"
```

Run these before saying a task is done.

## Definition of done (every task)

- Code compiles, `flutter analyze` and `npm run lint` are clean.
- Unit tests added or updated, and all tests pass.
- Security checklist in `docs/06-SECURITY.md` section 9 reviewed for the touched area.
- UI matches the design theme, with loading, empty and error states.
- Docs updated if behaviour or data shape changed.
- A short summary of what changed, what was tested, and what is left.

## Never do these

- Never deploy (`firebase deploy`) or run commands that change cloud data unless the user says so in that message.
- Never weaken a security rule to make a test pass. Fix the test or the logic.
- Never log phone numbers, invoice contents or full prompts in production logs.
- Never send phone numbers, addresses or invoice images to the model.
- Never invent manufacturer policy text. Policy text comes from the dataset or from the manufacturer's own upload.
- Never claim a warranty is "brand-verified" unless the manufacturer registered it (see verification levels in `docs/03`).

## Where to look

| Need | File |
|---|---|
| What and why | `docs/00-PROJECT_BRIEF.md` |
| Features and acceptance criteria | `docs/01-REQUIREMENTS.md` |
| Architecture | `docs/02-ARCHITECTURE.md` |
| Firestore data | `docs/03-DATA_MODEL.md` |
| Cloud Functions contracts | `docs/04-API_CONTRACTS.md` |
| Look and feel | `docs/05-DESIGN_THEME.md` |
| Security | `docs/06-SECURITY.md` |
| Test strategy, unit tests, integration tests | `docs/07`, `docs/08`, `docs/09` |
| AI design and prompts | `docs/10-AI_SPEC.md` |
| Automation workflows | `docs/11-WORKFLOW_AUTOMATION_SPEC.md` |
| Dataset | `docs/12-DATASET_PLAN.md` |
| Phase-by-phase prompts | `docs/13-BUILD_PLAN.md` |
| Setup, Git, delivery | `docs/14`, `docs/15` |
