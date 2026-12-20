---
description: Run every automated check (lint, unit, rules, integration, app tests) and report a summary
---
# /run-all-tests

## Steps
1. Functions: `cd functions && npm ci && npm run lint && npm run build && npm test`.
2. Rules and integration: `firebase emulators:exec --only auth,firestore,storage,functions "npm --prefix functions run test:rules && npm --prefix functions run test:integration"`.
3. App: `cd app && flutter pub get && flutter analyze && flutter test`.
4. If emulators and a device are available, ask the user before running `flutter test integration_test`.
5. Print a table: suite, tests run, passed, failed, skipped, duration.
6. For each failure: show the test id, the assertion, the likely cause, and the fix. Fix real bugs in code. If the test is wrong, explain why before changing it.
7. Never delete, skip, or loosen a test just to get a green run.
8. End with one line: "All green" or the list of remaining failures.
