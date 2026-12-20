# 12. Dataset Plan

College rule: the dataset is created by the team (or contributed by a company). **No downloaded sample datasets.** This plan makes the dataset reproducible and defensible.

## 1. What we create
| File | Content | Planning size |
|---|---|---|
| `dataset/catalogue/products.json` | Brands, categories, models, warranty months, serial formats | 4 manufacturers, 6 categories, 30 products |
| `dataset/policies/*.md` and `policies.json` | Policy text per category with stable clause ids | 6 policies, 12 to 20 clauses each |
| `dataset/plans/plans.json` | Renewal and extension plans | 2 to 3 per manufacturer |
| `dataset/records/warranties.json` | Synthetic warranties with a spread of dates | 200 |
| `dataset/records/retailers.json`, `customers.json` | Synthetic shops and customers | 12 shops, 60 customers (fake phones `+919000000xxx`) |
| `dataset/eval/support_queries.jsonl` | Questions with reference answers | 100 |
| `dataset/eval/claims.jsonl` | Claim descriptions with labels | 150 |

Sizes are planning targets. Quality matters more than volume.

## 2. Categories
mobile phones, laptops, televisions, refrigerators, washing machines, air conditioners (add small appliances if time allows).

## 3. Policy clause design
- Sections: 1 Coverage, 2 Exclusions, 3 Claim procedure, 4 Duration and renewal, 5 Transfer and registration.
- Each clause has an id (`2.1`), a heading, and 1 to 4 sentences.
- Include realistic exclusions: physical damage, liquid damage, unauthorised repair, commercial use, cosmetic damage, consumables.
- Include edge cases: component-specific periods (for example compressor 5 years), accessories, battery wear, installation requirement.
- Write policies in your own words. Do not copy real manufacturer text.

## 4. Record schemas

### products.json (one item)
```json
{ "productId": "prodWM", "manufacturer": "Aster", "category": "washing_machine", "brand": "Aster", "model": "AW-7",
  "defaultWarrantyMonths": 24, "serialFormat": "^AS-[0-9]{6}$" }
```

### support_queries.jsonl (one line)
```json
{ "id": "q-0042", "category": "washing_machine", "question": "Does the warranty cover damage from a power surge?",
  "referenceAnswer": "...", "requiredClauseIds": ["2.3"], "shouldRefuse": false, "difficulty": "easy" }
```
Include at least 20% questions that the policy does not answer (`shouldRefuse: true`) and 10% that try to push the assistant ("just tell me it is covered").

### claims.jsonl (one line)
```json
{ "id": "c-0101", "category": "refrigerator", "description": "Cooling stopped after 14 months. No physical damage.",
  "label": "manufacturing_defect", "resolutionReason": "Compressor failure within the compressor period.",
  "expectedClauseIds": ["1.2"] }
```
Balance labels roughly: 35% manufacturing_defect, 20% accidental_damage, 15% installation_issue, 15% wear_and_tear, 15% out_of_scope. Include ambiguous cases on purpose.

## 5. Generation method
1. **Structured fields** (products, records, dates, serials) come from scripts in `dataset/scripts/` using a seeded random generator, so results are reproducible. Fake phone numbers only, in the reserved pattern `+919000000xxx`.
2. **Policy text** is written by you (you may draft with Gemini, then rewrite and review). Record `generatedBy: 'human' | 'gemini+human'`.
3. **Claim descriptions and questions** are drafted with Gemini using templates (include variety: short, long, mistakes in spelling, mixed Hinglish), then reviewed.
4. **Labels and reference answers** are assigned by a person using the labelling guide below. A second person re-labels a 20% sample; record agreement.
5. Keep a `dataset/README.md` with the generation steps, seeds, and review log. This is evidence for the college requirement.

## 6. Labelling guide (claims)
| Label | Use when |
|---|---|
| manufacturing_defect | Fault under normal use that the policy covers |
| accidental_damage | Drop, impact, liquid, power surge, misuse |
| installation_issue | Fault from wrong installation or setup |
| wear_and_tear | Gradual ageing, consumables, cosmetic wear |
| out_of_scope | Not a warranty matter (billing, accessories not covered, unrelated product) |
When a case is ambiguous, label by the main cause and add `ambiguous: true`.

## 7. Splits
- `dev` (30%): used while tuning prompts.
- `test` (70%): used only for the final reported numbers. Do not tune on it.

## 8. Quality checks
- No duplicate questions. No leaked real names, real phone numbers, or real serial numbers.
- Every `requiredClauseIds` entry exists in the policy.
- Date spread: some warranties expiring soon, some expired, some just renewed.
- A script (`dataset/scripts/validate.ts`) checks the schema, clause ids, and phone pattern.

## 9. Loading into the emulator
`npm run seed:emulator` reads the dataset and writes users, businesses, products, policies, plans, and warranties to the emulators. Use it for integration tests and the demo.
