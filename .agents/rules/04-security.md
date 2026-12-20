---
trigger: always_on
---
# Security rules (summary)

The full plan is `docs/06-SECURITY.md`. These are hard rules.

1. Roles come from Firebase Auth custom claims set only by Cloud Functions. Never read a role from a client-writable field.
2. Firestore rules: deny by default. Clients cannot write to `warranties`, `authorisations`, `claims`, `plans`, `renewals`, `serialRegistry`, `auditLogs`, `explanations`, `workflowRuns`, or to the role fields of `users`.
3. Every callable function starts with: authenticate, check role, validate input with zod, check ownership or authorisation, then act.
4. Secrets only through Firebase secrets or environment config. Never commit `.env`, keys, or service account files.
5. Customer data is minimal: name, verified phone, optional email. No Aadhaar, no government IDs, ever.
6. Treat all free text (claim descriptions, support questions, invoice text) as untrusted input. It goes into prompts only inside clearly delimited data blocks, and never decides which tools run.
7. The AI layer has an allowlist of tools. None of them can approve a claim. `submit_claim` needs a one-time confirmation token created by the user's explicit tap.
8. Do not send phone numbers, addresses, or invoice images to the model.
9. File uploads: check type and size, store under the owner's path, never serve them publicly.
10. Add an audit log entry for: business verification, authorisation decisions, warranty issuance, renewals, claim submission and status changes, role changes, data deletion.
11. After changing `firestore.rules` or `storage.rules`, run the rules tests and show the result.
12. If a task seems to need a weaker rule or a bypass, stop and ask.
