# 02. Architecture

## Overview

```
Mobile app (Android, customers)        Desktop app (Windows, retailer/manufacturer/admin)
            \                                   /
             \         Flutter, one codebase   /
              +-------------+---------------+
                            |
                  Firebase Auth (ID tokens)
                            |
        +-------------------+--------------------+
        |                                        |
 Cloud Firestore (reads, rules-protected)   Cloud Functions (all writes, AI, workflows)
        |                                        |
 Cloud Storage (invoices, claim photos)     Gemini API (policy Q&A, claim help)
                                                 |
                                         Cloud Scheduler (daily jobs)
                                         Cloud Messaging (mobile push)
```

## Key decisions

1. **Writes go through Cloud Functions.** Clients may read what rules allow. They never write business records. This makes security testable in one place.
2. **Desktop client** signs in with email and password. If a Firebase plugin is missing or weak on Windows, the desktop app calls HTTPS functions with the user's ID token and reads data through functions. Verify in phase 0.
3. **Customer phone is the identity key.** Warranties can be issued before the customer has an account. A pending link is applied after first OTP sign-in.
4. **Serial uniqueness** is enforced by a `serialRegistry` document whose id is `<manufacturerId>__<normalisedSerial>`, created inside a transaction.
5. **AI is behind functions only.** The key never reaches a device. Prompts are templates. Output is schema-validated.
6. **Explainability is data.** Every workflow run stores its step trace (`workflowRuns`). Every AI recommendation stores an `explanations` record.
7. **Verification level** on every warranty tells users how far to trust it.

## Client structure (Flutter)

```
app/lib/
  main.dart  app.dart
  core/
    theme/        tokens, ThemeData (light and dark)
    router/       go_router config, role guards
    widgets/      shared components (StatusChip, WarrantyCard, EmptyState, ...)
    strings.dart  all user-visible text
    utils/        formatting, date helpers
  data/
    firebase/     auth, firestore, functions clients
    repositories/ one per domain
    models/       immutable models (freezed optional)
  features/
    auth/  wallet/  issuance/  authorisation/  catalogue/
    renewal/  claims/  assistant/  notifications/  admin/
```

- Role shells: `CustomerShell` (bottom navigation, mobile) and `BusinessShell` (left rail or sidebar, desktop). Routing redirects by role.
- Responsive breakpoints: compact under 600 dp, medium 600 to 1099, expanded 1100 and above.

## Backend structure (Cloud Functions, TypeScript)

```
functions/src/
  index.ts
  config.ts                 constants (region, model name, limits)
  domain/                   pure logic: dates.ts, serial.ts, phone.ts, eligibility.ts, verification.ts
  services/                 firestore access, notifications, pdf, qr
  callable/                 one file per callable function
  triggers/                 firestore triggers and scheduled functions
  ai/
    prompts/                versioned templates
    client.ts               model client behind an interface (fake in tests)
    assistant.ts  claimAgent.ts  tools.ts  schemas.ts
  middleware/               auth, role, zod validation, rate limit
functions/test/             unit/ and integration/
```

## Environments
- `local`: Firebase Emulator Suite (auth, firestore, storage, functions). Default for development and tests.
- `demo`: one real Firebase project for the final demo.
- No separate production. State this clearly in the report.

## Observability
- Structured logs with ids only. Function error counts watched in the console.
- `auditLogs` for business events. `workflowRuns` for automation traces. Both visible to admin.

## Failure behaviour
- Model unavailable: assistant replies with a fixed message and a service-centre referral. Claims can still be submitted manually.
- Notification failure: warranty stays valid; failure is logged and retried once.
- Payment (test mode) failure: no change to the warranty.
