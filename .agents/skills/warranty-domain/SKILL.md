---
name: warranty-domain
description: TrustTag domain knowledge. Use when working on warranties, serial numbers, authorisation, renewals, claims, or verification levels, to keep terms and business rules consistent.
---
# Warranty domain knowledge

## Glossary
- **Manufacturer (company):** the brand that owns product catalogue, policies, and plans, and approves retailers.
- **Retailer:** a shop approved by a manufacturer. Issues warranties at the point of sale.
- **Customer:** the buyer. Identified by a verified mobile number.
- **Warranty:** a record linking a product serial to a customer, with purchase date, period, expiry date, verification level, and history.
- **Policy:** manufacturer terms split into clauses with stable ids.
- **Plan:** a renewal or extension offer defined by the manufacturer.
- **Verification level:** `brand_verified`, `retailer_issued`, `customer_uploaded`.

## Invariants (must always hold)
1. A serial number is registered once per manufacturer (serial registry transaction).
2. A retailer can issue only for manufacturers and categories that approved it, and only when the retailer account is verified.
3. `expiresOn = addMonthsClamped(purchaseOn, months)`. Valid through the end of that date in India time.
4. Renewal before expiry extends from the old expiry. Renewal after expiry extends from the renewal date. Void warranties cannot be renewed.
5. TrustTag never approves or rejects a manufacturer's claim. The AI never decides.
6. Only the manufacturer changes a claim status.
7. A record is `brand_verified` only if the manufacturer is on the platform and approved the retailer.
8. Customer-facing verification (`verifyWarranty`) shows no personal data.
9. Money is in paise. Phones are E.164. Dates are `YYYY-MM-DD` India dates.

## Statuses
- Warranty: `active`, `expired`, `void` (stored). "Expiring soon" is derived at 30 days or fewer.
- Claim: `submitted`, `in_review`, `more_info_needed`, `approved_by_manufacturer`, `declined_by_manufacturer`, `closed`.

## Wording rules for user-facing text
- Say "Brand verified", "Retailer issued", "Uploaded by you".
- Never say TrustTag "guarantees" or "approves" a claim.
- Say what happened and what to do next, in short plain sentences.

## Where details live
Data: `docs/03-DATA_MODEL.md`. Functions: `docs/04-API_CONTRACTS.md`. Tests: `docs/08` and `docs/09`.
