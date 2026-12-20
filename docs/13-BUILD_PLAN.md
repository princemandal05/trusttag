# 13. Build Plan: Phase-by-Phase Prompts for Antigravity

How to use this file:
- One phase per conversation. Open the Agent Manager, choose **Planning** mode, paste the prompt, and **read the Implementation Plan before approving**.
- After each phase: run `/run-all-tests`, run `/security-review`, review the diff, commit with the phase name.
- If the agent drifts (new libraries, big refactors, skipped tests), stop it and paste: "Follow AGENTS.md. Stay inside this phase. Add tests for everything you change."
- Time estimates are planning guesses for a solo developer working part-time. Adjust to your calendar.

| Phase | Goal | Rough time |
|---|---|---|
| 0 | Scaffold, tooling, emulators, theme, CI basics | 3 to 4 days |
| 1 | Auth, roles, business verification, rules v1 | 1 week |
| 2 | Manufacturer and retailer authorisation, products, policies, plans | 1 week |
| 3 | Warranty issuance workflow and customer wallet (live automation) | 1.5 weeks |
| 4 | Notifications and reminders | 3 to 4 days |
| 5 | AI assistant, retrieval, explanations | 1.5 weeks |
| 6 | Claims and the claim agent | 1.5 weeks |
| 7 | Renewal and extension | 4 to 5 days |
| 8 | Admin dashboard, flags, audit log, privacy features | 1 week |
| 9 | Dataset, evaluation, polish, demo | 1.5 weeks |

---

## Prompt 0: Scaffold

```
Read AGENTS.md and every file in docs/ and .agents/rules/. Then do Phase 0 only.

Goal: create the project skeleton and tooling, with no business features yet.

Do:
1. Create the Flutter project in app/ with Android and Windows targets (package name com.trusttag.app).
   Add: flutter_riverpod, go_router, firebase_core, firebase_auth, cloud_firestore,
   firebase_storage, intl, google_fonts, mocktail (dev). Do not add other packages without asking.
2. Create functions/ (Node 20, TypeScript strict, ESLint, Vitest, zod, firebase-admin, firebase-functions).
   Add npm scripts: lint, build, test, test:rules, test:integration.
3. Copy functions-starter/ (domain code and tests) into functions/ and make the tests pass.
4. Copy firebase-config/firestore.rules and storage.rules to the repo root and add firebase.json
   with emulators for auth, firestore, storage, functions (ports in docs/14).
5. Implement the design tokens and ThemeData exactly as in docs/05-DESIGN_THEME.md section 10 (light and dark),
   plus shared widgets: StatusChip, EmptyState, SkeletonBlock, InlineError.
6. Create lib/core/strings.dart and the go_router skeleton with role-based redirect (stub roles).
7. Add .gitignore, .env.example, and a pre-commit config with gitleaks (or document how to add it).

Constraints: no deploy commands. No secrets. Keep each file small.
Finish with: files created, commands run, test results, and anything you could not verify.
Before writing code, show your plan.
```
Exit check: `flutter analyze`, `flutter test`, `npm test` pass; emulators start; the theme preview screen matches docs/05.

---

## Prompt 1: Auth, roles, business verification

```
Do Phase 1 from docs/13-BUILD_PLAN.md only. Read docs/01 (FR-AUTH), docs/03, docs/04, docs/06.

Build:
- Callable functions: registerBusiness, adminDecideBusiness (sets custom claims), linkPendingWarranties (stub that returns 0 for now).
- Middleware for the standard pipeline: auth, role check, zod validation, error mapping to the codes in docs/04.
- Firestore rules v1 for users, manufacturers, retailers (see docs/03 and docs/06): deny by default, no client writes to role or status.
- App: customer phone OTP sign-in screen with consent notice, business email/password sign-in and registration,
  admin screen to verify pending businesses, role-based shells (CustomerShell bottom navigation; BusinessShell sidebar).
- Use the design theme exactly. Include loading, empty, error states.

Tests required: UT-FN-01, UT-FN-02, rules tests SEC-04, SEC-05, SEC-06 for these collections, IT-BIZ-01, widget tests for the sign-in forms, UT-APP-06.
Show the plan first. Do not deploy.
```

## Prompt 2: Authorisation and catalogue

```
Do Phase 2 only. Read FR-MFG and FR-AUTHZ in docs/01 and docs/03.

Build callable functions: inviteRetailer, requestAuthorisation, decideAuthorisation, upsertProduct, upsertPolicy (new version each time), upsertPlan.
Build desktop screens: manufacturer dashboard (products, policies with clause editor, plans, retailer requests), retailer view of their authorisations.
Rules for authorisations, products, policies, plans.

Tests: UT-AUTH-01..04, IT-AUTHZ-01..03, rules allowed/denied for each collection and role.
```

## Prompt 3: Issuance workflow and wallet (the live automation)

```
Do Phase 3 only. This is the most important phase. Read docs/04 (issueWarranty), docs/11 section 2, docs/05 (warranty card, timeline).

Build:
- domain/dates.ts, serial.ts, phone.ts, verification.ts (start from functions-starter), and issueWarranty with the exact steps and trace in docs/11.
- workflowRuns documents with one step per check, and an app timeline widget.
- getUploadUrl for invoices; verifyWarranty; addCustomerWarranty; linkPendingWarranties (real).
- Retailer desktop screen "Issue warranty" optimised for speed (keyboard flow, product search, serial, date, invoice) and a result view with the timeline.
- Customer mobile wallet: list with search and filters, detail screen, PDF card with QR, verification badge.

Tests: all UT-DATE, UT-SER, UT-PH, UT-VER; IT-ISS-01..09; IT-WAL-*; IT-VER-*; SEC-01..03, SEC-07, SEC-12; APP-01, APP-02, APP-06, APP-07; widget and golden tests for WarrantyCard and StatusChip.
Measure issuance time on the emulator and report it.
```

## Prompt 4: Notifications and reminders

```
Do Phase 4 only. Read FR-AUT, FR-NOT, docs/11 sections 3 and 6.
Build onWarrantyCreated, dailyExpiryReminders (idempotent via remindersSent), dailyHousekeeping, in-app notification inbox, FCM registration on mobile only.
Tests: IT-AUT-01, IT-AUT-02, UT date tests for reminder windows, notification widget tests.
```

## Prompt 5: AI assistant

```
Do Phase 5 only. Read docs/10 fully and docs/06 section 7.
Build: ModelClient interface, GeminiClient, FakeModelClient; retrieval (keyword + synonyms); versioned prompt template policy-answer.v1;
zod schemas; askAssistant with caching and rate limit; explanation records; mobile Assistant screen with the Explanation panel.
Tests: UT-AI-01..07, UT-AI-11, IT-AI-01..03, SEC-09, SEC-10, SEC-14, APP-03. No automated test may call the real API.
Create the manual eval script (npm run eval:ai) that reads dataset/eval/*.jsonl.
```

## Prompt 6: Claims and the claim agent

```
Do Phase 6 only. Read FR-CLM, docs/10 sections 4 to 6, docs/06 section 7, docs/11 section 4.
Build: tools with an allowlist, claim-draft.v1 prompt, startClaimDraft, submitClaim with single-use confirmation tokens,
onClaimCreated routing, updateClaimStatus, claim screens (customer) and claim review (manufacturer).
The AI must never approve or decline. Doubtful or expired cases are flagged for human review.
Tests: UT-AI-08..10, IT-CLM-01..05, SEC-08, APP-04.
```

## Prompt 7: Renewal and extension

```
Do Phase 7 only. Read FR-REN, docs/04, docs/08 section 4 (UT-ELG), docs/11 workflow table.
Build: listEligiblePlans, purchaseRenewal (test payment token, idempotent requestId, transaction), receipt PDF with new QR,
renewal UI on the warranty detail screen, manufacturer notification.
Tests: UT-ELG-01..05, UT-FN-04, IT-REN-01..04, SEC-13, APP-05.
```

## Prompt 8: Admin, flags, audit, privacy

```
Do Phase 8 only. Read FR-ADM, FR-PRV, docs/06.
Build: admin dashboard with counts, flagged records, audit log viewer, account suspension; exportMyData and deleteMyData; consent record screen; privacy notice page.
Tests: IT-PRV-01, IT-PRV-02, SEC-15..17, APP-09, APP-10.
Then run the full security checklist in docs/06 section 9 and report any gaps.
```

## Prompt 9: Dataset, evaluation, polish, demo

```
Do Phase 9 only. Read docs/12 and docs/09 sections 6 and 7.
Build dataset scripts, validation, and seed:emulator. Help me generate drafts with templates; I will review and label.
Run the AI evaluation and write docs/eval-results.md. Run the manual exploratory checklist and fix alignment and copy issues using /ui-polish-check.
Prepare the demo seed and rehearse the demo script. Report anything that fails.
```

---

## Tips for steering the agent
- If it proposes a new package, ask why and whether a simpler option exists.
- If it wants to edit rules, ask it to show the rules test that proves the change.
- If a screen looks generic, run `/ui-polish-check` and ask it to fix every unchecked item.
- Keep a `docs/DECISIONS.md` log. When you or the agent change a decision, add one line with the date and the reason.
- Commit after every green phase. If a phase goes wrong, reset to the last green commit and retry with a smaller prompt.
