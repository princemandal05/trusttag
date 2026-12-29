# TrustTag Self-Created Dataset

Created solely by the TrustTag team in accordance with `docs/12-DATASET_PLAN.md`. **No downloaded sample datasets or real manufacturer policy texts were used.**

## Provenance & Seed
- Generator: `dataset/scripts/generate_dataset.mjs`
- Deterministic PRNG seed: **`20261229`** (Mulberry32)
- Fictional brands: **Aster**, **KovaiTech**, **Narmada Appliances**, **Vayu Electronics**
- Phone numbers: reserved synthetic pattern **`+919000000xxx`** (customers) and **`+919000001xxx`** (shops)
- Policy text author tag: `generatedBy: "human"`

## Contents
| File | Count | Purpose |
|---|---|---|
| `catalogue/manufacturers.json` | 4 | Verified brand profiles |
| `catalogue/products.json` | 30 | 5 products × 6 categories with serial regex |
| `policies/policies.json` | 6 | 12 stable clauses each (`1.1`–`5.1`) |
| `plans/plans.json` | 12 | Renewal/extension plans (prices in integer paise) |
| `records/retailers.json` | 12 | Synthetic retail shops |
| `records/customers.json` | 60 | Synthetic customer accounts |
| `records/warranties.json` | 200 | Synthetic warranties (`brand_verified`, `retailer_issued`, `customer_uploaded`) |
| `eval/support_queries.jsonl` | 100 | 63 grounded, 25 refusal, 12 adversarial prompt-injection |
| `eval/claims.jsonl` | 150 | Balanced advisory claim categories (35/20/15/15/15%) |

## Regenerate
```powershell
node dataset/scripts/generate_dataset.mjs
```

## Seed into Live Firestore (`trusttag-app`)
```powershell
$env:GOOGLE_APPLICATION_CREDENTIALS="C:\keys\trusttag-key.json"
node functions/scripts/seed_firestore.mjs
```
