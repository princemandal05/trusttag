---
trigger: always_on
---
# Testing rules (summary)

Full detail: `docs/07-TESTING_STRATEGY.md`, `docs/08-CODE_TEST_PLAN.md`, `docs/09-INTEGRATION_TEST_PLAN.md`.

- Write the test with the feature. A feature without tests is not done.
- Domain logic (dates, serials, phone numbers, eligibility, prompt building, schema validation) is pure and has unit tests with edge cases.
- Security rules are tested with `@firebase/rules-unit-testing`: every collection gets an "allowed" case and a "denied" case for each role.
- Integration tests run against the Firebase Emulator Suite, never against the real project.
- AI code is tested with a fake model client. Unit tests must not call the real Gemini API. Real-model checks are a separate manual evaluation script.
- Use a fixed clock in tests (inject `now`). No tests that depend on the real date.
- Test names describe behaviour: `rejects_issuance_when_retailer_not_authorised`.
- When a bug is fixed, add a test that fails without the fix.
- Never delete or loosen a failing test to get a green run. Explain and fix.
