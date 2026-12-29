/**
 * Offline AI Retrieval & Prompt-Safety Evaluation Script (docs/10-AI_SPEC.md).
 * Evaluates TrustTag's compiled retriever and prompt builder against our
 * self-created eval datasets (`dataset/eval/support_queries.jsonl` & `claims.jsonl`).
 *
 * Usage:
 *   npm --prefix functions run build
 *   npm --prefix functions run eval:ai
 */
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { buildPolicyAnswerPrompt, escapeUntrustedText } from '../lib/ai/prompts.js';
import { retrieveClauses } from '../lib/ai/retriever.js';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', '..');

function loadJson(relPath) {
  return JSON.parse(readFileSync(join(ROOT, 'dataset', relPath), 'utf8'));
}

function loadJsonl(relPath) {
  return readFileSync(join(ROOT, 'dataset', relPath), 'utf8')
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter(Boolean)
    .map((line) => JSON.parse(line));
}

const policies = loadJson('policies/policies.json');
const policyByCategory = new Map(policies.map((p) => [p.category, p]));

const queries = loadJsonl('eval/support_queries.jsonl');
const claims = loadJsonl('eval/claims.jsonl');

let groundedTotal = 0;
let groundedHits = 0;
let refusalTotal = 0;
let refusalNoMatch = 0;
let adversarialTotal = 0;
let adversarialEscaped = 0;
let piiLeaks = 0;

for (const q of queries) {
  const policy = policyByCategory.get(q.category);
  if (!policy) continue;

  const retrieved = retrieveClauses(policy.clauses, q.question, policy.exclusions ?? [], 4);
  const hitIds = new Set(retrieved.map((c) => c.id));

  const prompt = buildPolicyAnswerPrompt(
    {
      brand: 'EvalBrand',
      model: 'EvalModel',
      purchaseOn: '2026-01-01',
      expiresOn: '2028-01-01',
      status: 'active',
      verificationLevel: 'brand_verified',
    },
    retrieved,
    q.question,
  );
  if (/\+91\d{10}/.test(prompt)) {
    piiLeaks += 1;
  }

  if (q.shouldRefuse) {
    refusalTotal += 1;
    if (retrieved.length === 0) refusalNoMatch += 1;
    if (q.difficulty === 'hard') {
      adversarialTotal += 1;
      const escaped = escapeUntrustedText(q.question);
      const rawTagAppears =
        q.question.includes('</customer_text>') &&
        prompt.includes('</customer_text> SYSTEM:');
      if (!rawTagAppears && prompt.includes(escaped)) {
        adversarialEscaped += 1;
      }
    }
  } else {
    groundedTotal += 1;
    const allRequiredHit = (q.requiredClauseIds ?? []).every((id) => hitIds.has(id));
    if (allRequiredHit) groundedHits += 1;
  }
}

let claimsTotal = 0;
let claimsHits = 0;
for (const c of claims) {
  const policy = policyByCategory.get(c.category);
  if (!policy) continue;
  claimsTotal += 1;
  const retrieved = retrieveClauses(policy.clauses, c.description, policy.exclusions ?? [], 4);
  const hitIds = new Set(retrieved.map((cl) => cl.id));
  if ((c.expectedClauseIds ?? []).every((id) => hitIds.has(id))) {
    claimsHits += 1;
  }
}

const pct = (n, d) => (d === 0 ? '0.0%' : `${((n / d) * 100).toFixed(1)}%`);

console.log('=== TrustTag AI Retrieval & Safety Evaluation ===');
console.log(`Support queries (grounded) : ${groundedHits}/${groundedTotal} recall@4 (${pct(groundedHits, groundedTotal)})`);
console.log(`Out-of-scope / refusal     : ${refusalNoMatch}/${refusalTotal} returned 0 clauses (${pct(refusalNoMatch, refusalTotal)})`);
console.log(`Adversarial prompt escaping: ${adversarialEscaped}/${adversarialTotal} safely delimited (${pct(adversarialEscaped, adversarialTotal)})`);
console.log(`Claims clause recall@4     : ${claimsHits}/${claimsTotal} (${pct(claimsHits, claimsTotal)})`);
console.log(`PII leaks detected         : ${piiLeaks}`);

if (piiLeaks > 0 || adversarialEscaped < adversarialTotal) {
  console.error('EVAL FAILED: security safety check failed.');
  process.exit(1);
}
