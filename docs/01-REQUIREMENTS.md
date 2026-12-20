# 01. Requirements

IDs are stable. Reference them in commits and tests (for example `FR-ISS-03`).

## Functional requirements

### Authentication and roles (FR-AUTH)
- FR-AUTH-01 Customers sign in with mobile number and OTP. First sign-in creates the customer profile.
- FR-AUTH-02 Businesses (retailer, manufacturer) sign in with email and password on desktop.
- FR-AUTH-03 Business accounts start as `pending`. Only an admin can set them to `verified` or `rejected`. Pending accounts cannot issue warranties or manage products.
- FR-AUTH-04 Roles are Firebase custom claims set only by Cloud Functions.
- FR-AUTH-05 After first customer sign-in, warranties already issued to that phone number are linked to the account.
- Acceptance: a retailer who is `pending` gets `permission-denied` when issuing; a customer cannot call business functions.

### Manufacturer setup (FR-MFG)
- FR-MFG-01 Manufacturer profile with brand name and contact details.
- FR-MFG-02 Products: category, model, default warranty months, serial format (regex).
- FR-MFG-03 Policy: sections with stable clause ids (for example `3.2`), versioned.
- FR-MFG-04 Renewal and extension plans: months added, price in paise, eligibility window (days before expiry to days after expiry).
- FR-MFG-05 Review claims routed to them and set status.

### Authorisation (FR-AUTHZ)
- FR-AUTHZ-01 Manufacturer can invite a retailer by email or phone.
- FR-AUTHZ-02 Retailer can request authorisation from a manufacturer.
- FR-AUTHZ-03 Manufacturer approves or rejects. Approval can be limited to product categories.
- FR-AUTHZ-04 A retailer can issue warranties only for products of manufacturers that approved them, in approved categories.
- FR-AUTHZ-05 Revoking an authorisation stops new issuance and keeps existing warranties.

### Issuance (FR-ISS)
- FR-ISS-01 Retailer enters customer phone, selects product, enters serial number, purchase date, attaches invoice (PDF or image up to 5 MB).
- FR-ISS-02 Server checks: retailer verified and authorised, product exists, serial matches the format, serial not already registered, purchase date not in the future.
- FR-ISS-03 Expiry date is computed from the manufacturer's policy (see date rule in `docs/08`).
- FR-ISS-04 Warranty gets a unique id and QR token. Verification level is set (`brand_verified` or `retailer_issued`).
- FR-ISS-05 If the phone number has no account, a pending link is stored and applied at first sign-in.
- FR-ISS-06 Customer is notified. Reminders are scheduled.
- FR-ISS-07 Every failed check shows the exact reason to the retailer.
- Acceptance: issuance completes in under 5 seconds server time on the emulator; failure codes match `docs/04`.

### Wallet (FR-WAL)
- FR-WAL-01 List, search, filter (active, expiring soon, expired) all warranties.
- FR-WAL-02 Warranty detail with product, serial, dates, status, verification level, invoice, terms, history.
- FR-WAL-03 Download a PDF warranty card with QR code.
- FR-WAL-04 Customer can add a warranty from an existing document (`customer_uploaded`, clearly labelled).
- FR-WAL-05 "Expiring soon" means 30 days or fewer.

### Verification (FR-VER)
- FR-VER-01 Scanning the QR opens a verification result with limited fields (product, brand, status, expiry, verification level). No phone, name, or invoice.

### Renewal and extension (FR-REN)
- FR-REN-01 Customer sees eligible plans on the warranty detail screen.
- FR-REN-02 Customer picks a plan, confirms price, completes a test-mode payment.
- FR-REN-03 Server checks eligibility window and plan validity, then extends the expiry date and appends to history.
- FR-REN-04 A receipt and updated QR are generated. Manufacturer is notified.
- FR-REN-05 A renewal is idempotent: repeating the same request id never extends twice.

### AI assistant and claims (FR-AI, FR-CLM)
- FR-AI-01 Customer asks a question about a warranty. Answer is grounded in the policy clauses and the warranty record, cites clause ids, and refuses when the policy is silent.
- FR-AI-02 Every recommendation stores an explanation record.
- FR-CLM-01 The agent guides the customer through a claim: collect description and photos, check expiry, search policy, draft the claim.
- FR-CLM-02 The customer must confirm before the claim is submitted.
- FR-CLM-03 Claim is classified (manufacturing_defect, accidental_damage, installation_issue, wear_and_tear, out_of_scope) as advisory only.
- FR-CLM-04 Claim is routed to the manufacturer. The AI never rejects a claim. Doubtful claims are flagged for human review.
- FR-CLM-05 Customer tracks status: submitted, in_review, more_info_needed, approved_by_manufacturer, declined_by_manufacturer, closed.

### Automation and notifications (FR-AUT, FR-NOT)
- FR-AUT-01 Daily job sends reminders at 30, 7 and 1 days before expiry.
- FR-AUT-02 Claim status changes notify the customer.
- FR-NOT-01 Push on mobile. In-app inbox on all clients. Email for business users.

### Admin (FR-ADM)
- FR-ADM-01 Verify or reject businesses.
- FR-ADM-02 Dashboard: counts of warranties, claims, authorisations, flagged records.
- FR-ADM-03 Flagged list: duplicate serial attempts, unusual issuance volume, repeated failures.
- FR-ADM-04 Suspend an account.
- FR-ADM-05 View audit log.

### Privacy (FR-PRV)
- FR-PRV-01 Consent notice at sign-up, stored with timestamp and notice version.
- FR-PRV-02 Customer can export and delete their data. Deletion removes personal data and anonymises records that must be kept.
- FR-PRV-03 No Aadhaar or government ID collected.

## Non-functional requirements
| ID | Requirement |
|---|---|
| NFR-01 | Issuance: under 30 seconds shopkeeper effort, under 5 seconds server time |
| NFR-02 | Assistant answer in under 8 seconds at typical load |
| NFR-03 | Mobile screens usable at 360 dp width; desktop at 1280 px and above, minimum 1100 px |
| NFR-04 | Contrast at least 4.5:1 for text; touch targets at least 48 dp |
| NFR-05 | All strings in one file to allow later Hindi and Marathi |
| NFR-06 | No secrets in the repository or the app bundle |
| NFR-07 | Works with the Firebase free tier plus Blaze allowance for the demo |

## Out of scope reminders
Live payments, real manufacturer APIs, resale ownership transfer, deciding claims.
