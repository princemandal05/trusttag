---
trigger: glob
globs: "functions/src/ai/**/*.ts,functions/src/domain/ai/**/*.ts"
---
# AI layer rules

Spec: `docs/10-AI_SPEC.md`.

- Prompts live in `functions/src/ai/prompts/` as versioned template files. Never build a prompt by ad-hoc string concatenation inside a function.
- Every prompt has: role and boundaries, a context block of labelled clauses and facts, a task block, an output JSON schema, and a refusal rule.
- Model output is parsed and validated with zod. Invalid output is retried once, then replaced by a safe fallback ("please contact the authorised service centre").
- Cite clause ids in every answer. If no clause supports an answer, say so. Do not guess.
- Temperature is low (0 to 0.3) for claims and policy answers.
- The model name is one constant in `functions/src/ai/config.ts`.
- Store an `explanations` record for every recommendation: facts used, clause ids used, reasoning steps, `advisory: true` for model judgments.
- Cache answers by (policyVersion, normalisedQuestion). Respect rate limits and log usage counts, not content.
- Never include phone numbers, addresses or invoice images in a prompt.
