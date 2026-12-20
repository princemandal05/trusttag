# 04. Cloud Functions Contracts

All callable functions: region from `config.ts`, `enforceAppCheck` optional in demo. Every function runs the same pipeline: **authenticate, check role, validate input (zod), check ownership or authorisation, act, write audit log, return**.

## Error codes
Return `HttpsError` with these stable `code` details (client maps to messages in `strings.dart`).

| Code | Meaning |
|---|---|
| `unauthenticated` | Not signed in |
| `permission-denied` | Wrong role, not owner, account not verified |
| `invalid-argument` | Failed validation (field named in details) |
| `RETAILER_NOT_AUTHORISED` | No approved authorisation for this manufacturer or category |
| `PRODUCT_NOT_FOUND` | Product missing or inactive |
| `SERIAL_FORMAT_INVALID` | Serial does not match the product's format |
| `SERIAL_ALREADY_REGISTERED` | Duplicate serial for this manufacturer |
| `PURCHASE_DATE_INVALID` | In the future or before the product's launch rules |
| `RENEWAL_NOT_ELIGIBLE` | Outside the plan window or warranty void |
| `ALREADY_PROCESSED` | Idempotent repeat (returns the original result) |
| `AI_UNAVAILABLE` | Model failed after one retry (fallback text returned) |
| `RATE_LIMITED` | Too many requests |

## Callable functions

| Function | Caller | Input | Output |
|---|---|---|---|
| `registerBusiness` | new business | `{ kind: 'retailer'\|'manufacturer', name, city?, contact }` | `{ businessId, status: 'pending' }` |
| `adminDecideBusiness` | admin | `{ businessId, kind, decision: 'verified'\|'rejected'\|'suspended', note? }` | `{ ok }` and sets role claim |
| `inviteRetailer` | manufacturer | `{ retailerContact, categories? }` | `{ authId }` |
| `requestAuthorisation` | retailer | `{ manufacturerId, categories? }` | `{ authId }` |
| `decideAuthorisation` | manufacturer | `{ authId, decision: 'approved'\|'rejected'\|'revoked' }` | `{ ok }` |
| `upsertProduct` | manufacturer | product fields | `{ productId }` |
| `upsertPolicy` | manufacturer | policy fields (creates new version) | `{ policyId, version }` |
| `upsertPlan` | manufacturer | plan fields | `{ planId }` |
| `getUploadUrl` | retailer, customer | `{ purpose: 'invoice'\|'claim_photo', warrantyId?, contentType, sizeBytes }` | `{ uploadUrl, path }` |
| `listAuthorisedProducts` | retailer | `{ manufacturerId? }` | `{ products[] }` limited to manufacturers and categories that approved this retailer |
| `getWarrantyTerms` | customer, retailer, manufacturer (with access) | `{ warrantyId }` | `{ policyTitle, clauses[], claimProcedure }` |
| `getDocumentUrl` | owner, issuing retailer | `{ kind: 'invoice'\|'receipt', warrantyId or renewalId }` | `{ url (short-lived) }` |
| `issueWarranty` | retailer | `{ customerPhone, productId, serialNumber, purchaseOn, invoicePath? }` | `{ warrantyId, expiresOn, verificationLevel, runId }` |
| `addCustomerWarranty` | customer | `{ brand, model, serialNumber, purchaseOn, warrantyMonths, invoicePath? }` | `{ warrantyId }` (level `customer_uploaded`) |
| `linkPendingWarranties` | customer (after sign-in) | `{}` | `{ linkedCount }` |
| `verifyWarranty` | public (QR) | `{ warrantyId, qrToken }` | `{ brand, model, status, expiresOn, verificationLevel }` only |
| `listEligiblePlans` | customer | `{ warrantyId }` | `{ plans[] }` |
| `purchaseRenewal` | customer | `{ requestId, warrantyId, planId, testPaymentToken }` | `{ renewalId, toExpiresOn, receiptPath }` |
| `askAssistant` | customer | `{ warrantyId, question }` | `{ answer, clauseIds[], explanationId, refused }` |
| `startClaimDraft` | customer | `{ warrantyId, description, photoPaths? }` | `{ draftId, summary, expiryCheck, matchedClauses[], suggestedCategory, explanationId, confirmationToken }` |
| `submitClaim` | customer | `{ draftId, confirmationToken }` | `{ claimId, status }` |
| `updateClaimStatus` | manufacturer | `{ claimId, status, note? }` | `{ ok }` |
| `exportMyData` | customer | `{}` | `{ downloadPath }` |
| `deleteMyData` | customer | `{ confirm: true }` | `{ ok }` |

## Triggers and schedules
| Name | Type | Behaviour |
|---|---|---|
| `onWarrantyCreated` | Firestore create | Notify customer, schedule reminder metadata, write run step |
| `dailyExpiryReminders` | Schedule, daily 09:00 IST | Find warranties at 30, 7, 1 days before expiry, notify once each (idempotent) |
| `onClaimCreated` | Firestore create | Route to manufacturer, notify both, write run steps |
| `onClaimStatusChanged` | Firestore update | Notify customer, append history |
| `dailyHousekeeping` | Schedule | Mark expired warranties, resolve old drafts, flag anomalies |

## Idempotency
- `issueWarranty`: duplicate prevented by the serial registry transaction.
- `purchaseRenewal`: `requestId` stored in `renewals`; repeat returns the original result with `ALREADY_PROCESSED` detail.
- Reminders: a `remindersSent` map on the warranty (`d30`, `d7`, `d1`).

## issueWarranty server steps (the live workflow)
1. Authenticate and check role is `retailer` and business `verified`.
2. Validate input; normalise phone and serial.
3. Load product; check active.
4. Check authorisation for (manufacturer, retailer, category).
5. Check serial format.
6. Transaction: create `serialRegistry` doc (fails if exists), create warranty, update `pendingLinks` or set `customerUid` if the phone belongs to a user.
7. Compute `expiresOn`; set verification level (`brand_verified` if manufacturer is verified and registered; else `retailer_issued`).
8. Audit log and `workflowRuns` document with a step per check, including failures.
9. Return result. Trigger handles notification.

Each step appends to the run trace so the UI can show the explainable timeline.
