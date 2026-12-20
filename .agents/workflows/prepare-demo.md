---
description: Prepare and rehearse the TrustTag final demo on the emulator or the demo project
---
# /prepare-demo

Use the demo script in `docs/09-INTEGRATION_TEST_PLAN.md` section 6.

## Steps
1. Run `/run-all-tests` and stop if anything fails.
2. Reset emulator data and run `npm run seed:emulator`.
3. Check that the seeded accounts, products, policies, plans, and warranties support every step of the demo, including one warranty close to expiry for the reminder step and one expired warranty for the claim step.
4. Launch the Android app and the Windows app against the emulators. Verify sign-in with a test phone number and a business email account.
5. Walk through the ten demo steps and note timing. List anything slow, unclear, or visually off.
6. Run `/ui-polish-check` on the demo screens.
7. Run the AI evaluation (`npm run eval:ai`) only if the user has set a real key in the shell. Save results to `docs/eval-results.md`.
8. Produce a one-page demo checklist and a fallback plan (recorded video, screenshots) in `docs/DEMO.md`.
9. Do not deploy. Do not use real personal data.
