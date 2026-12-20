# 15. Git, Quality Gates, and Delivery

## Branches
- `main`: always green and demo-ready.
- `phase/<n>-<name>`: one branch per build phase. Merge after the phase checklist passes.
- Short-lived `fix/<topic>` and `docs/<topic>` branches when needed.

## Commit messages
Format: `type(scope): short summary`, with a requirement id when relevant.
Types: `feat`, `fix`, `test`, `docs`, `refactor`, `chore`, `security`.
Examples:
- `feat(issuance): issue warranty with run trace (FR-ISS-01..07)`
- `test(rules): deny client writes to serialRegistry (SEC-06)`
- `security(ai): escape tags in customer text (UT-AI-02)`

## Pull request or merge checklist
- [ ] Linked requirement ids
- [ ] `flutter analyze`, `flutter test`, `npm run lint`, `npm test` pass
- [ ] Rules tests pass if rules or data shape changed
- [ ] Integration tests for the phase pass on the emulator
- [ ] Security checklist (`docs/06` section 9) reviewed
- [ ] UI checklist (`docs/05` section 11) reviewed for UI changes
- [ ] Docs updated; `docs/DECISIONS.md` has an entry for any changed decision
- [ ] No secrets, no personal data in fixtures

## Definition of done (project level)
1. All functional requirements in `docs/01` are implemented or listed as deferred with a reason.
2. All tests pass on a clean clone using only the README steps.
3. AI evaluation run is saved in `docs/eval-results.md`.
4. Security checklist is complete with notes.
5. Demo script rehearsed twice.
6. Report and presentation include the architecture, workflow trace, explanation panel, test results, and limitations.

## Release and demo prep
- Create a `demo` Firebase project. Deploy only when you say so, from your own terminal: rules first, then functions, then app builds.
- Build Android APK (`flutter build apk`) and Windows build (`flutter build windows`).
- Seed demo data with `npm run seed:emulator` (emulator) or a guarded production seed script that refuses to run without a confirmation flag.
- Keep a recorded backup video of the demo in case the network fails.

## Report mapping (for the project report)
| Report section | Source in this repo |
|---|---|
| Requirements | `docs/01` |
| System design | `docs/02`, `docs/03`, `docs/04` |
| UI design | `docs/05` and screenshots |
| Security | `docs/06` |
| Testing | `docs/07`, `docs/08`, `docs/09` and test output |
| AI and workflow | `docs/10`, `docs/11`, `docs/eval-results.md` |
| Dataset | `docs/12` and `dataset/README.md` |
| Limitations and future scope | Brief, section 2, and `docs/DECISIONS.md` |
