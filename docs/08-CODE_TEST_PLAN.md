# 08. Code Test Plan (unit tests)

Test IDs are used in test names. Each row is one or more `it(...)` cases. The domain code lives in `functions/src/domain/`. A working starter for dates, serials, and phones is in `functions-starter/`.

## 1. Dates (`domain/dates.ts`)
**Rule:** `expiresOn = addMonthsClamped(purchaseOn, months)`. If the target month has fewer days, use its last day. The warranty is valid through the end of `expiresOn` in India time. Example: purchase 01 Nov 2026 with 12 months expires 01 Nov 2027.

| ID | Case | Expected |
|---|---|---|
| UT-DATE-01 | 12 months from 2026-11-01 | 2027-11-01 |
| UT-DATE-02 | 1 month from 2026-01-31 | 2026-02-28 |
| UT-DATE-03 | 1 month from 2024-01-31 (leap year) | 2024-02-29 |
| UT-DATE-04 | 12 months from 2024-02-29 | 2025-02-28 |
| UT-DATE-05 | 24 months from 2026-12-31 | 2028-12-31 |
| UT-DATE-06 | Invalid date string | throws a typed error |
| UT-DATE-07 | `daysUntil(expiresOn, now)` on the expiry day | 0 |
| UT-DATE-08 | `isExpired` on the expiry day (India time, 23:59) | false |
| UT-DATE-09 | `isExpired` the day after | true |
| UT-DATE-10 | `isExpiringSoon` at 30 days and 31 days | true, false |
| UT-DATE-11 | UTC vs India date boundary (UTC 19:00 on the 4th is the 5th in India) | uses India date |

## 2. Serial numbers (`domain/serial.ts`)
| ID | Case | Expected |
|---|---|---|
| UT-SER-01 | normalise ` sn-82xx19 ` | `SN-82XX19` |
| UT-SER-02 | normalise removes inner spaces and zero-width characters | cleaned |
| UT-SER-03 | matches format `^SN-[0-9]{2}[A-Z]{2}[0-9]{2}$` | true for valid |
| UT-SER-04 | rejects empty and too long (over 40) | false |
| UT-SER-05 | registry id is `<manufacturerId>__<normalised>` | stable string |
| UT-SER-06 | invalid regex stored by a manufacturer does not crash (safe compile) | returns false and logs a code |

## 3. Phone numbers (`domain/phone.ts`)
| ID | Case | Expected |
|---|---|---|
| UT-PH-01 | `9000000001` | `+919000000001` |
| UT-PH-02 | `+91 90000 00001` | `+919000000001` |
| UT-PH-03 | `09000000001` | `+919000000001` |
| UT-PH-04 | `12345` | invalid |
| UT-PH-05 | starts with 5 (not a valid Indian mobile) | invalid |
| UT-PH-06 | mask for display `+91 ******0001` | masked |

## 4. Authorisation and eligibility (`domain/eligibility.ts`, `domain/authorisation.ts`)
| ID | Case | Expected |
|---|---|---|
| UT-AUTH-01 | approved authorisation, all categories | allowed |
| UT-AUTH-02 | approved but category not in list | `RETAILER_NOT_AUTHORISED` |
| UT-AUTH-03 | status `requested`, `invited`, `rejected`, `revoked` | `RETAILER_NOT_AUTHORISED` |
| UT-AUTH-04 | retailer `pending` or `suspended` | `permission-denied` |
| UT-ELG-01 | plan window 30 days before to 60 days after, 10 days before expiry | eligible |
| UT-ELG-02 | 31 days before expiry | not eligible |
| UT-ELG-03 | 61 days after expiry | not eligible |
| UT-ELG-04 | warranty `void` | not eligible |
| UT-ELG-05 | new expiry when renewing before expiry extends from the old expiry; renewing after expiry extends from the renewal date | correct dates |

## 5. Verification level (`domain/verification.ts`)
| ID | Case | Expected |
|---|---|---|
| UT-VER-01 | manufacturer verified and registered, retailer authorised | `brand_verified` |
| UT-VER-02 | manufacturer not on the platform, retailer issued | `retailer_issued` |
| UT-VER-03 | customer upload | `customer_uploaded` |

## 6. AI domain code (`ai/`)
| ID | Case | Expected |
|---|---|---|
| UT-AI-01 | prompt builder output contains no phone number, address, or invoice text | pass |
| UT-AI-02 | untrusted text is wrapped in the data tags and tag-like text inside it is escaped | pass |
| UT-AI-03 | valid model JSON parses to the schema | pass |
| UT-AI-04 | invalid JSON retried once, then fallback message | pass |
| UT-AI-05 | answer cites a clause id that was not retrieved | treated as invalid output |
| UT-AI-06 | retriever returns clauses for "water damage" from the exclusions section | contains the exclusion clause |
| UT-AI-07 | retriever returns empty set for an unrelated question; assistant refuses | `refused: true` |
| UT-AI-08 | claim tool list has no approve or decline tool | pass |
| UT-AI-09 | `submit_claim` without a valid confirmation token | rejected |
| UT-AI-10 | confirmation token expires after 10 minutes and works once | pass |
| UT-AI-11 | explanation record contains facts, clause ids, steps, advisory flag | pass |

## 7. Callable function unit tests (with fakes)
| ID | Case | Expected |
|---|---|---|
| UT-FN-01 | every callable rejects unauthenticated calls | `unauthenticated` |
| UT-FN-02 | every callable validates input with zod and names the bad field | `invalid-argument` |
| UT-FN-03 | `issueWarranty` run trace has one step per check in order | pass |
| UT-FN-04 | `purchaseRenewal` repeated with the same `requestId` | single extension, `ALREADY_PROCESSED` |
| UT-FN-05 | `verifyWarranty` response has only allowed fields | pass |

## 8. Flutter unit and widget tests
| ID | Case | Expected |
|---|---|---|
| UT-APP-01 | date formatter prints `01 Nov 2027` | pass |
| UT-APP-02 | status derivation: active, expiring soon, expired from dates and a fixed now | pass |
| UT-APP-03 | `StatusChip` shows label and colour for each state | pass |
| UT-APP-04 | `WarrantyCard` shows serial in the mono style and truncates long names without overflow at 360 dp | pass |
| UT-APP-05 | `ExplanationPanel` renders facts, clauses, steps, and the Advisory chip | pass |
| UT-APP-06 | router redirects by role (customer cannot open business routes) | pass |
| UT-APP-07 | forms show field errors from the server error codes | pass |
| UT-APP-08 | golden tests for the warranty card and status chip at 360 dp and 1280 px | pass |

## 9. Starter test code

### Date tests (Vitest)
```ts
import { describe, it, expect } from 'vitest';
import { addMonthsClamped, isExpired, daysUntil } from '../src/domain/dates';

describe('dates', () => {
  it('UT-DATE-01 adds 12 months', () => {
    expect(addMonthsClamped('2026-11-01', 12)).toBe('2027-11-01');
  });
  it('UT-DATE-02 clamps to the end of a shorter month', () => {
    expect(addMonthsClamped('2026-01-31', 1)).toBe('2026-02-28');
  });
  it('UT-DATE-03 handles leap years', () => {
    expect(addMonthsClamped('2024-01-31', 1)).toBe('2024-02-29');
  });
  it('UT-DATE-08 is not expired on the expiry day in India time', () => {
    const now = new Date('2027-11-01T17:00:00Z'); // 22:30 IST on 1 Nov
    expect(isExpired('2027-11-01', now)).toBe(false);
  });
  it('UT-DATE-09 is expired the day after', () => {
    const now = new Date('2027-11-01T19:00:00Z'); // 00:30 IST on 2 Nov
    expect(isExpired('2027-11-01', now)).toBe(true);
  });
  it('UT-DATE-07 counts zero days on the expiry day', () => {
    const now = new Date('2027-11-01T05:00:00Z');
    expect(daysUntil('2027-11-01', now)).toBe(0);
  });
});
```

### Rules test sketch (Firestore)
```ts
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { readFileSync } from 'node:fs';
import { beforeAll, afterAll, describe, it } from 'vitest';

let env: Awaited<ReturnType<typeof initializeTestEnvironment>>;

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: 'trusttag-test',
    firestore: { rules: readFileSync('../firestore.rules', 'utf8') },
  });
});
afterAll(() => env.cleanup());

describe('warranties rules', () => {
  it('SEC-RULE-01 customer reads own warranty', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('warranties/w1').set({ customerUid: 'c1', retailerId: 'r1', manufacturerId: 'm1' });
    });
    const db = env.authenticatedContext('c1', { role: 'customer' }).firestore();
    await assertSucceeds(db.doc('warranties/w1').get());
  });
  it('SEC-RULE-02 another customer cannot read it', async () => {
    const db = env.authenticatedContext('c2', { role: 'customer' }).firestore();
    await assertFails(db.doc('warranties/w1').get());
  });
  it('SEC-RULE-03 nobody can write a warranty from the client', async () => {
    const db = env.authenticatedContext('c1', { role: 'customer' }).firestore();
    await assertFails(db.doc('warranties/w9').set({ customerUid: 'c1' }));
  });
});
```

## 10. Definition of done for a unit test
Deterministic, no network, fixed clock, one behaviour per test, clear name, ID in the name or a comment.
