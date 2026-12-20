# 11. Workflow Automation Specification

All workflows write a `workflowRuns` document. Each step has a name, status (`ok`, `failed`, `skipped`), a one-line detail, and a time. The app shows this as the workflow timeline (`docs/05`). This is the explainable workflow.

## 1. Workflow catalogue
| Workflow | Trigger | Main steps |
|---|---|---|
| Warranty issuance (live demo) | Callable `issueWarranty` | validate, authorise, check product, check serial format, register serial, create warranty, compute expiry, set level, link customer, notify |
| Renewal and extension | Callable `purchaseRenewal` | check ownership, check plan, check window, test payment, extend expiry, write history, make receipt and QR, notify |
| Claim routing | Firestore create on `claims` | classify, attach clauses, route to manufacturer, notify both |
| Expiry reminders | Scheduler daily 09:00 IST | find warranties at 30, 7, 1 days, notify once each |
| Housekeeping | Scheduler daily | mark expired, clean old drafts, raise anomaly flags |

## 2. The live automation workflow: warranty issuance

```
Retailer submits form
  -> 1 Authenticate and check role and verified status
  -> 2 Validate input (zod), normalise phone and serial
  -> 3 Load product (active?)
  -> 4 Check retailer authorisation for manufacturer and category
  -> 5 Check serial format
  -> 6 Transaction: reserve serial, create warranty, link customer or store pending link
  -> 7 Compute expiry from the policy
  -> 8 Set verification level
  -> 9 Write audit log
  -> 10 Trigger: notify customer, schedule reminders
Result: warranty visible in the customer wallet
```
Failure at any step stops the run, records which step failed and why, and returns a stable error code.

### Step trace example (success)
```
1 Retailer verified              ok      Retailer "Metro Electronics" is verified
2 Input valid                    ok      Phone and serial normalised
3 Product found                  ok      Aster AW-7 washing machine
4 Authorisation                  ok      Approved for washing_machine on 12 Oct 2026
5 Serial format                  ok      Matches ^AS-[0-9]{6}$
6 Serial registered              ok      AS-123456 reserved
7 Expiry computed                ok      24 months from 01 Nov 2026 is 01 Nov 2028
8 Verification level             ok      brand_verified
9 Customer linked                ok      Pending link stored for +91******0001
10 Notification                  ok      Sent
```
(The detail text never contains full phone numbers.)

### Step trace example (failure)
```
4 Authorisation                  failed  Not approved by Aster for category television
```

## 3. Reminders
- A scheduled function selects warranties where `expiresOn` equals today + 30, + 7, + 1 (India date) and where the matching key is missing from `remindersSent`.
- It notifies, then sets `remindersSent.d30` (or `d7`, `d1`) in the same batch. Running twice does nothing the second time.

## 4. Claim routing rules
1. Claim created: copy `manufacturerId` from the warranty.
2. If `needsHumanReview` or the expiry check failed, mark the claim with a review flag (visible to the manufacturer).
3. Notify the manufacturer and the customer.
4. Status changes only by the manufacturer through `updateClaimStatus`.
Nothing here auto-declines a claim.

## 5. Optional: n8n front for the demo
The same issuance flow can be drawn in n8n as nodes (webhook, HTTP request to a function, IF nodes for each check, notification node) to show the workflow visually. Treat it as a diagram of the real flow, not a second implementation. The source of truth is the Cloud Functions code.

## 6. Reliability
- Idempotency keys: serial registry, `requestId`, `remindersSent`.
- Retries: notification sending retries once. Failures are recorded on the run, not fatal.
- Timeouts: functions set explicit timeouts. AI calls have a 15 second limit.

## 7. Tests
See `docs/09` scenarios IT-ISS-*, IT-REN-*, IT-CLM-*, IT-AUT-*. Every workflow has a happy path, at least two failure paths, and an idempotency test.
