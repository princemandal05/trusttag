# 03. Data Model (Cloud Firestore)

Conventions: ids are Firestore auto-ids unless stated. `*At` fields are UTC timestamps. `*On` fields are `YYYY-MM-DD` strings (India calendar dates). Money is integer paise. Phones are E.164. Every document has `createdAt` and `updatedAt`.

## Enumerations
- `role`: `customer | retailer | manufacturer | admin`
- `businessStatus`: `pending | verified | rejected | suspended`
- `verificationLevel`: `brand_verified | retailer_issued | customer_uploaded`
- `warrantyStatus` (stored): `active | expired | void`. `expiring_soon` is derived (30 days or fewer).
- `claimStatus`: `submitted | in_review | more_info_needed | approved_by_manufacturer | declined_by_manufacturer | closed`
- `claimCategory` (advisory): `manufacturing_defect | accidental_damage | installation_issue | wear_and_tear | out_of_scope`
- `authorisationStatus`: `invited | requested | approved | rejected | revoked`

## Collections

### Custom claims
Set by functions on Auth users: `role` and, for businesses, `businessId` (the manufacturer or retailer document id). Rules use these claims. After a change, force a token refresh.

### users/{uid}
`role`, `displayName`, `phone` (customers), `email` (businesses), `businessId` (retailers and manufacturers), `consent { noticeVersion, acceptedAt }`, `status`, `fcmTokens[]` (mobile).
Client may read own document. Client may update only `displayName`, `fcmTokens`. Role and status are server only.

### manufacturers/{manufacturerId}
`brandName`, `ownerUid`, `contactEmail`, `status (businessStatus)`, `categories[]`.

### retailers/{retailerId}
`shopName`, `ownerUid`, `city`, `contactPhone`, `status (businessStatus)`.

### authorisations/{authId}
`manufacturerId`, `retailerId`, `manufacturerName`, `retailerName`, `manufacturerOwnerUid`, `retailerOwnerUid`, `status (authorisationStatus)`, `categories[]` (empty means all), `initiatedBy ('manufacturer'|'retailer')`, `decidedAt`.
The names and owner uids are denormalised so each side can list and read its authorisations under simple rules.
Unique pair rule: at most one non-revoked authorisation per (manufacturer, retailer).

### products/{productId}
`manufacturerId`, `category`, `brand`, `model`, `defaultWarrantyMonths`, `serialFormat` (regex string), `policyId`, `active`.

### policies/{policyId}
`manufacturerId`, `category`, `version` (integer), `title`, `clauses[] { id, heading, text }`, `exclusions[]` (clause ids), `claimProcedure` (text), `active`.
Clause ids are stable strings such as `2.1`, `3.2`. Never renumber a published version; create a new version.

### plans/{planId}  (renewal and extension)
`manufacturerId`, `category`, `name`, `addMonths`, `pricePaise`, `windowDaysBeforeExpiry`, `windowDaysAfterExpiry`, `active`.

### warranties/{warrantyId}
`manufacturerId`, `retailerId`, `productId`, `productSnapshot { brand, model, category }`, `serialNumber` (normalised), `serialDisplay`, `customerUid` (nullable), `customerPhone`, `purchaseOn`, `warrantyMonths`, `expiresOn`, `status`, `verificationLevel`, `policyId`, `policyVersion`, `invoicePath` (Storage), `qrToken` (random, unguessable), `history[] { type: 'issued'|'renewed'|'voided', at, byUid, fromExpiresOn, toExpiresOn, planId }`, `source ('retailer'|'customer_upload')`.
Client read: customer if `customerUid == uid`; retailer if `retailerId` belongs to them; manufacturer if `manufacturerId` belongs to them; admin all.

### pendingLinks/{phone}
`warrantyIds[]`. Written by server at issuance. Consumed by `linkPendingWarranties` on first sign-in. Client cannot read or write.

### serialRegistry/{manufacturerId__serial}
`warrantyId`, `retailerId`, `createdAt`. Existence means the serial is taken. Server only.

### renewals/{renewalId}
`requestId` (client-generated idempotency key), `warrantyId`, `planId`, `customerUid`, `amountPaise`, `paymentMode ('test')`, `status ('paid'|'failed')`, `fromExpiresOn`, `toExpiresOn`, `receiptPath`.

### claims/{claimId}
`warrantyId`, `customerUid`, `manufacturerId`, `description`, `photoPaths[]`, `status`, `statusHistory[] { status, at, byUid, note }`, `aiCategory` (advisory), `aiConfidence`, `needsHumanReview` (bool), `explanationId`, `routedTo`.

### explanations/{explanationId}
`subjectType ('answer'|'claim')`, `subjectId`, `customerUid`, `manufacturerId`, `factsUsed[] { key, value }`, `clausesUsed[] { policyId, clauseId, text }`, `reasoningSteps[]`, `advisory` (bool), `promptVersion`, `modelName`, `createdAt`.
Readable by the customer who owns the subject and by the manufacturer for claims routed to them.

### workflowRuns/{runId}
`type ('issuance'|'renewal'|'claim_routing'|'reminder')`, `subjectId`, `actorUid`, `startedAt`, `finishedAt`, `outcome ('success'|'rejected'|'error')`, `steps[] { name, status ('ok'|'failed'|'skipped'), detail, at }`, `failureCode`.
This is the explainable workflow trace. The UI shows it as a timeline.

### notifications/{notificationId}
`toUid`, `type`, `title`, `body`, `ref { kind, id }`, `readAt`, `channel[]`.
Client can read own and set `readAt` only.

### auditLogs/{logId}
`actorUid`, `actorRole`, `action`, `subjectType`, `subjectId`, `at`, `meta` (no personal data).
Admin read only.

### flags/{flagId}
`kind ('duplicate_serial_attempt'|'high_volume'|'repeated_failures')`, `retailerId`, `detail`, `at`, `resolvedAt`.

## Indexes (create as needed)
- `warranties`: (`customerUid`, `expiresOn`), (`retailerId`, `createdAt` desc), (`manufacturerId`, `createdAt` desc)
- `claims`: (`customerUid`, `createdAt` desc), (`manufacturerId`, `status`, `createdAt` desc)
- `notifications`: (`toUid`, `createdAt` desc)

## Storage paths
- `invoices/{retailerId}/{warrantyId}/{filename}`: retailer writes via signed upload from a function; customer and retailer of that warranty read.
- `claims/{customerUid}/{claimId}/{filename}`: customer writes (type and size limited by rules); manufacturer routed read via function.
- `receipts/{customerUid}/{renewalId}.pdf`: server writes; owner reads.

## Data deletion and retention
- Customer deletion: remove `users` doc, clear `customerPhone` and `customerUid` from warranties (anonymise), delete claim photos and invoices linked only to that customer, keep audit logs with ids only.
- Retention: audit logs one year (demo: configurable).
