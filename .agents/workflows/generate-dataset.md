---
description: Generate and validate the TrustTag dataset using scripts, templates, and human review
---
# /generate-dataset

Follow `docs/12-DATASET_PLAN.md`. The dataset must be created by us. Never download or paste a sample dataset.

## Steps
1. Create `dataset/scripts/` with a seeded generator (fixed seed, recorded in `dataset/README.md`) for products, retailers, customers, and warranties. Use fake phones in the pattern `+919000000xxx` only.
2. Create policy files with stable clause ids using the structure in section 3 of the plan. Write the wording in original language. Mark each file `generatedBy`.
3. Create templates for support questions and claim descriptions. When using the model to draft text, keep prompts and outputs in `dataset/drafts/` for review. Never include personal data in prompts.
4. Produce `support_queries.jsonl` and `claims.jsonl` drafts with empty `label` and `referenceAnswer` fields where a person must decide. Tell the user how many need review.
5. Write `dataset/scripts/validate.ts`: check schemas, that every clause id exists, that the phone pattern is fake, no duplicate questions, label balance within tolerance, and the dev/test split (30/70).
6. Run the validator and print a summary.
7. Add or update `dataset/README.md` with generation steps, seeds, review log, and agreement notes.
8. Add `npm run seed:emulator` to load the dataset into the emulators.
