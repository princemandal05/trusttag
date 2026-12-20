# 07. Testing Strategy

## Goals
1. Prove the business rules are right (dates, serials, eligibility, authorisation).
2. Prove the security rules hold for every role.
3. Prove the live workflow works end to end on the emulator.
4. Prove the AI layer is grounded, safe, and explainable, without depending on the real model in automated tests.

## The test pyramid for this project
| Level | Tool | What it covers | When it runs |
|---|---|---|---|
| Unit (functions) | Vitest | Pure domain logic, prompt builders, schema validation | Every save and every commit |
| Unit (Flutter) | `flutter_test`, `mocktail` | Formatters, providers, repositories with fakes, widget logic | Every commit |
| Widget tests | `flutter_test` | Key components: StatusChip, WarrantyCard, ExplanationPanel, forms | Every commit |
| Rules tests | `@firebase/rules-unit-testing` + emulator | Firestore and Storage rules for each role | Every commit that touches rules or data |
| Integration (backend) | Vitest + Emulator Suite | Callable functions, triggers, workflows | Before each phase is closed |
| Integration (app) | `integration_test` + emulators | Main user journeys in the app | Before milestones and the demo |
| AI evaluation | Node script + real model (manual) | Answer quality, refusal, claim classification against the dataset | Before the demo and when prompts change |
| Manual exploratory | Checklist in `docs/09` | Look, feel, alignment, keyboard, copy | Each UI phase |

## Rules of the road
- **Fixed clock.** Domain functions take `now` as a parameter. Tests pass a fixed date. No test reads the real clock.
- **Fake model.** `ModelClient` is an interface. Unit and integration tests use `FakeModelClient` that returns canned, schema-valid or schema-invalid output.
- **Emulator only.** Integration tests must refuse to run if `FIREBASE_AUTH_EMULATOR_HOST` is not set.
- **Test data.** Use dataset fixtures in `functions/test/fixtures/`. No real phone numbers. Use `+919000000001` style numbers.
- **Naming.** `describe('issueWarranty')` and `it('rejects when retailer is not authorised')`. IDs from the test plans in the test name or a comment (for example `UT-DATE-03`).
- **Coverage targets (planning goals).** Domain logic 95%+, callable functions 80%+, security rules 100% of rules have an allowed and denied test. Do not chase coverage numbers at the cost of meaningful tests.
- **Bug policy.** Every fixed bug gets a regression test first.

## Commands
```
cd functions
npm test                   # unit tests
npm run test:rules         # rules tests (starts emulators)
npm run test:integration   # emulator integration tests
cd ../app
flutter analyze
flutter test
flutter test integration_test   # with emulators running
```

## Evaluation (AI) in short
Run `npm run eval:ai` with a real key (kept in your environment, not the repo). It reads `dataset/eval/support_queries.jsonl` and `dataset/eval/claims.jsonl`, calls the assistant, and prints:
- Answer correctness (against reference answers, reviewed by a person for a sample)
- Citation validity (cited clause ids exist and are relevant)
- Refusal accuracy (when the policy is silent)
- Claim category accuracy and the count of wrongly flagged genuine claims
Results go to `docs/eval-results.md` for the report. The numbers in the report must come from these runs.

## Exit criteria for the project
- All unit, rules, and integration tests pass on a clean clone.
- AI evaluation run recorded.
- Demo script (`docs/09`, section 6) rehearsed twice without a failure.
