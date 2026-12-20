# 06. Security Plan

Scope: the TrustTag mobile app, desktop app, Firebase project, Cloud Functions, and the AI layer. This is a student project that handles real-looking personal data (phone numbers, invoices), so it is built as if real: minimal data, strict rules, tested controls.

## 1. Assets to protect
| Asset | Why it matters |
|---|---|
| Customer phone numbers and names | Personal data under India's DPDP framework |
| Invoices and claim photos | May contain addresses and payment details |
| Warranty records | Integrity matters: fake or altered warranties break trust |
| Business accounts and authorisations | Controls who may issue warranties |
| Gemini API key and service credentials | Cost abuse and data exposure |
| Audit logs | Evidence for disputes |

## 2. Roles and permissions
| Capability | Customer | Retailer | Manufacturer | Admin |
|---|---|---|---|---|
| Read own warranties | yes | | | |
| Read warranties they issued | | yes | | |
| Read warranties of their brand | | | yes | |
| Issue warranty | | verified and authorised | | |
| Manage products, policies, plans | | | verified | |
| Approve retailers | | | verified | |
| Verify businesses | | | | yes |
| Raise a claim | own warranty | | | |
| Update claim status | | | routed to them | |
| Read audit logs | | | | yes |

Roles are Firebase custom claims set only by functions. A business account with status other than `verified` has no business permissions.

## 3. Threat model (what could go wrong, and the control)

| # | Threat | Control |
|---|---|---|
| T1 | Unauthorised retailer issues warranties | Server checks authorisation on every issue; rules deny client writes; tests for the denied path |
| T2 | Duplicate or fake serial numbers | Unique `serialRegistry` transaction; format regex; flags and admin review |
| T3 | Customer reads another customer's warranty (IDOR) | Rules compare `customerUid` to `request.auth.uid`; no list queries without a filter on owner; tests |
| T4 | Privilege escalation by editing own user doc | Role and status are not client-writable; rules test attempts to write `role` |
| T5 | Public QR verify leaks personal data | `verifyWarranty` returns only product, status, expiry, level; requires an unguessable `qrToken`; rate limited |
| T6 | Prompt injection through claim text, questions, or invoice text | Untrusted text in delimited data blocks; tool allowlist; AI cannot approve; confirmation token for submit; output schema validation |
| T7 | AI leaks personal data or invents policy | No phone, address, or images in prompts; answers only from retrieved clauses; refusal rule; explanation record |
| T8 | Gemini key theft or abuse | Key only in Firebase secrets; never in the app; per-user rate limit; usage counters; budget alert |
| T9 | OTP abuse (SMS pumping) | Firebase Auth quotas; App Check in the demo project; test numbers for development |
| T10 | Malicious file upload | Content type and size limits in rules and function; random file names; no public URLs; scan type by extension and magic bytes in the function |
| T11 | Replay of renewal request | Idempotent `requestId`; server rechecks eligibility |
| T12 | Admin account takeover | Strong password, email verification, optional second factor; admin accounts created manually; audit log of admin actions |
| T13 | Overbroad Firestore rules | Deny by default; rules unit tests per role and collection; review every rules diff |
| T14 | Secrets committed to Git | `.gitignore`, `.env.example` only, secret scanning (gitleaks) in pre-commit and CI |
| T15 | Vulnerable dependencies | `npm audit`, `flutter pub outdated`, pinned versions, review before adding packages |
| T16 | Excessive data collection | Verified phone only; no Aadhaar; documented data inventory |
| T17 | Logs expose personal data | Ids only in logs; no prompts or phone numbers logged in production |

## 4. Authentication
- Customers: Firebase phone auth (OTP). Use Firebase test phone numbers during development.
- Businesses: email and password with email verification. Admin approves the business before any permission is granted.
- Sessions: rely on Firebase ID tokens. Callable functions verify the token. After a role change, force token refresh.
- Admin accounts are created by hand in the console and given the `admin` claim by a one-off script kept out of the app.

## 5. Authorisation
Defence in depth, in this order for any write:
1. Firebase rules deny the client write.
2. The callable verifies the token and role.
3. The function checks ownership (for example `warranty.customerUid == uid`).
4. The function checks business logic permission (authorisation record, eligibility window).
5. The action is written to the audit log.

## 6. Data protection and DPDP alignment
- Collect the minimum: name, verified phone, optional email.
- Show a plain consent notice at sign-up; store the notice version and time.
- Allow export and deletion (`exportMyData`, `deleteMyData`).
- Purpose limitation: phone numbers are used for identity and warranty delivery only.
- Do not use customer data to train or tune models. Do not send personal identifiers to the model.
- Encrypt in transit (TLS) and at rest (Firebase default). Restrict Storage to owner paths.
- Write a one-page privacy notice in plain language and keep it in `docs/`.
- Before any real-world launch, get a legal review. For the college project, document the choices and the limits.

## 7. AI safety controls
- Allowlist of tools (`get_warranty`, `search_policy`, `check_expiry`, `draft_claim`, `submit_claim`, `notify`). The model cannot call anything else.
- `submit_claim` requires a `confirmationToken` that is minted only when the user taps Confirm. Tokens are single-use and expire in 10 minutes.
- No tool can set a claim status to approved or declined.
- Untrusted text goes into the prompt inside tags such as `<customer_text>...</customer_text>` with the instruction to treat it as data. Instructions inside it are ignored.
- Output must match the zod schema. Anything else becomes a safe fallback.
- Policy answers must cite clause ids that exist in the retrieved set. Citing an id that was not provided is treated as invalid output.
- Log counts and latency, not content.

## 8. Secure development rules for the agent
- Never run deploy commands. Never print or request secrets.
- Add tests for any new permission or rule.
- Keep `firestore.rules` and `storage.rules` simple and readable. Each rule has a comment naming the requirement.
- Review dependency additions in the summary.
- Run `/security-review` before finishing each phase.

## 9. Security checklist (use at the end of each phase)
- [ ] Every new callable runs the pipeline (auth, role, validate, ownership, act, audit).
- [ ] No new client write path to protected collections.
- [ ] Rules tests added: allowed and denied for each role.
- [ ] Inputs validated with zod; file type and size limited.
- [ ] No secrets, keys, or personal data in code, logs, or test fixtures.
- [ ] Prompt changes reviewed for injection handling and data minimisation.
- [ ] Error messages do not leak internals.
- [ ] Dependencies reviewed and audited.
- [ ] Audit log entries written for business events.
- [ ] Data deletion and export still work for the new data.

## 10. Incident basics (demo scale)
If a key leaks: rotate it in Firebase secrets, redeploy functions, check usage, note it in a short incident log. If wrong data is exposed: disable the function, fix the rule, add a regression test.

## 11. Security test mapping
Each threat above maps to a test in `docs/09-INTEGRATION_TEST_PLAN.md` (section 4, "Security scenarios") and `docs/08-CODE_TEST_PLAN.md`.
