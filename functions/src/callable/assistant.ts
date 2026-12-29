import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import { z } from 'zod';

import { GeminiRestClient, type ModelClient } from '../ai/client.js';
import { buildPolicyAnswerPrompt, POLICY_ANSWER_PROMPT_VERSION } from '../ai/prompts.js';
import { retrieveClauses, type PolicyClause } from '../ai/retriever.js';
import { firestoreDocIdSchema } from '../infra/query_guard.js';
import { SCALING_PROFILES } from '../infra/scaling.js';
import { getOptionalSecret, serverSecrets } from '../infra/secrets.js';
import { runCallablePipeline } from '../middleware/pipeline.js';
import { getDb } from '../services/firebase.js';

export const askAssistantSchema = z
  .object({
    warrantyId: firestoreDocIdSchema,
    question: z.string().trim().min(3, 'Question is too short').max(500),
  })
  .strict();

export const policyAnswerOutputSchema = z.object({
  answer: z.string().trim().min(1).max(1200),
  clauseIds: z.array(z.string().trim().min(1)).max(10),
  refused: z.boolean(),
});

export interface AssistantWarrantyRecord {
  readonly id: string;
  readonly customerUid: string | null;
  readonly manufacturerId?: string;
  readonly brand: string;
  readonly model: string;
  readonly purchaseOn: string;
  readonly expiresOn: string;
  readonly status: string;
  readonly verificationLevel: string;
  readonly policyId?: string;
}

export interface AssistantPolicyRecord {
  readonly id: string;
  readonly clauses: readonly PolicyClause[];
  readonly exclusions: readonly string[];
}

export interface AssistantRepo {
  getWarranty(warrantyId: string): Promise<AssistantWarrantyRecord | null>;
  getPolicy(policyId: string): Promise<AssistantPolicyRecord | null>;
  saveExplanation(params: {
    subjectType: 'answer';
    subjectId: string;
    customerUid: string;
    manufacturerId?: string;
    factsUsed: Array<{ key: string; value: string }>;
    clausesUsed: Array<{ policyId: string; clauseId: string; text: string }>;
    reasoningSteps: string[];
    advisory: boolean;
    promptVersion: string;
    modelName: string;
  }): Promise<string>;
}

export function createFirestoreAssistantRepo(): AssistantRepo {
  const db = getDb();
  return {
    async getWarranty(warrantyId) {
      const snap = await db.collection('warranties').doc(warrantyId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      const snapshot = (d['productSnapshot'] as Record<string, unknown> | undefined) ?? {};
      return {
        id: snap.id,
        customerUid: typeof d['customerUid'] === 'string' ? d['customerUid'] : null,
        ...(typeof d['manufacturerId'] === 'string' ? { manufacturerId: d['manufacturerId'] } : {}),
        brand: String(snapshot['brand'] ?? ''),
        model: String(snapshot['model'] ?? ''),
        purchaseOn: String(d['purchaseOn'] ?? ''),
        expiresOn: String(d['expiresOn'] ?? ''),
        status: String(d['status'] ?? 'active'),
        verificationLevel: String(d['verificationLevel'] ?? 'customer_uploaded'),
        ...(typeof d['policyId'] === 'string' ? { policyId: d['policyId'] } : {}),
      };
    },

    async getPolicy(policyId) {
      const snap = await db.collection('policies').doc(policyId).get();
      if (!snap.exists) return null;
      const d = snap.data() ?? {};
      return {
        id: snap.id,
        clauses: Array.isArray(d['clauses']) ? (d['clauses'] as PolicyClause[]) : [],
        exclusions: Array.isArray(d['exclusions']) ? (d['exclusions'] as string[]) : [],
      };
    },

    async saveExplanation(params) {
      const ref = await db.collection('explanations').add({
        ...params,
        createdAt: FieldValue.serverTimestamp(),
      });
      return ref.id;
    },
  };
}

function createRuntimeModelClient(): ModelClient | null {
  const apiKey = getOptionalSecret('GEMINI_API_KEY', serverSecrets.geminiApiKey);
  if (!apiKey) return null;
  return new GeminiRestClient({ apiKey });
}

const FALLBACK_REFUSAL_ANSWER =
  'I could not find this answer in your registered warranty policy. Please contact the authorised service centre for confirmation.';

const FALLBACK_AI_UNAVAILABLE =
  'The AI assistant is temporarily unavailable. Please review your warranty clauses or contact the authorised service centre.';

export async function handleAskAssistant(
  req: { auth?: { uid: string; token: Record<string, unknown> } | null; data: unknown },
  deps: { repo: AssistantRepo; model: ModelClient | null },
) {
  return runCallablePipeline(
    req,
    {
      name: 'askAssistant',
      schema: askAssistantSchema,
      roles: ['customer'],
      timeoutMs: 30_000,
    },
    async ({ uid, input }) => {
      const warranty = await deps.repo.getWarranty(input.warrantyId);
      if (!warranty || warranty.customerUid !== uid) {
        throw new HttpsError('permission-denied', 'Warranty record not accessible.');
      }

      const policy = warranty.policyId ? await deps.repo.getPolicy(warranty.policyId) : null;
      const retrieved = policy
        ? retrieveClauses(policy.clauses, input.question, policy.exclusions, 4)
        : [];
      const retrievedIds = new Set(retrieved.map((c) => c.id));

      const factsUsed = [
        { key: 'product', value: `${warranty.brand} ${warranty.model}` },
        { key: 'status', value: warranty.status },
        { key: 'expiresOn', value: warranty.expiresOn },
        { key: 'verificationLevel', value: warranty.verificationLevel },
      ];

      // Refuse cleanly when no policy clauses match (IT-AI-02).
      if (!policy || retrieved.length === 0) {
        const explanationId = await deps.repo.saveExplanation({
          subjectType: 'answer',
          subjectId: warranty.id,
          customerUid: uid,
          ...(warranty.manufacturerId ? { manufacturerId: warranty.manufacturerId } : {}),
          factsUsed,
          clausesUsed: [],
          reasoningSteps: ['No matching policy clauses found for this question; refused safely.'],
          advisory: true,
          promptVersion: POLICY_ANSWER_PROMPT_VERSION,
          modelName: 'deterministic-guard',
        });
        return {
          answer: FALLBACK_REFUSAL_ANSWER,
          clauseIds: [],
          explanationId,
          refused: true,
        };
      }

      if (!deps.model) {
        const explanationId = await deps.repo.saveExplanation({
          subjectType: 'answer',
          subjectId: warranty.id,
          customerUid: uid,
          ...(warranty.manufacturerId ? { manufacturerId: warranty.manufacturerId } : {}),
          factsUsed,
          clausesUsed: retrieved.map((c) => ({ policyId: policy.id, clauseId: c.id, text: c.text })),
          reasoningSteps: ['GEMINI_API_KEY not configured; returned matching clauses without LLM call.'],
          advisory: true,
          promptVersion: POLICY_ANSWER_PROMPT_VERSION,
          modelName: 'unavailable',
        });
        return {
          answer: FALLBACK_AI_UNAVAILABLE,
          clauseIds: retrieved.map((c) => c.id),
          explanationId,
          refused: true,
        };
      }

      const prompt = buildPolicyAnswerPrompt(
        {
          brand: warranty.brand,
          model: warranty.model,
          purchaseOn: warranty.purchaseOn,
          expiresOn: warranty.expiresOn,
          status: warranty.status,
          verificationLevel: warranty.verificationLevel,
        },
        retrieved,
        input.question,
      );

      // Try up to 2 times; reject hallucinated clause IDs (UT-AI-05, IT-AI-03).
      let parsedOutput: z.infer<typeof policyAnswerOutputSchema> | null = null;
      for (let attempt = 0; attempt < 2; attempt += 1) {
        try {
          const raw = await deps.model.generateJson(prompt);
          const candidate = policyAnswerOutputSchema.safeParse(JSON.parse(raw));
          if (!candidate.success) continue;
          const allCitedValid = candidate.data.clauseIds.every((id) => retrievedIds.has(id));
          if (!allCitedValid) continue;
          parsedOutput = candidate.data;
          break;
        } catch {
          // Retry once, then fall back safely.
        }
      }

      if (!parsedOutput) {
        const explanationId = await deps.repo.saveExplanation({
          subjectType: 'answer',
          subjectId: warranty.id,
          customerUid: uid,
          ...(warranty.manufacturerId ? { manufacturerId: warranty.manufacturerId } : {}),
          factsUsed,
          clausesUsed: retrieved.map((c) => ({ policyId: policy.id, clauseId: c.id, text: c.text })),
          reasoningSteps: ['Model output failed schema or citation validation twice; returned safe fallback.'],
          advisory: true,
          promptVersion: POLICY_ANSWER_PROMPT_VERSION,
          modelName: deps.model.modelName,
        });
        return {
          answer: FALLBACK_AI_UNAVAILABLE,
          clauseIds: [],
          explanationId,
          refused: true,
          errorCode: 'AI_UNAVAILABLE',
        };
      }

      const citedClauses = retrieved
        .filter((c) => parsedOutput.clauseIds.includes(c.id))
        .map((c) => ({ policyId: policy.id, clauseId: c.id, text: c.text }));

      const explanationId = await deps.repo.saveExplanation({
        subjectType: 'answer',
        subjectId: warranty.id,
        customerUid: uid,
        ...(warranty.manufacturerId ? { manufacturerId: warranty.manufacturerId } : {}),
        factsUsed,
        clausesUsed: citedClauses,
        reasoningSteps: [
          `Retrieved ${retrieved.length} candidate clause(s).`,
          `Validated ${parsedOutput.clauseIds.length} cited clause ID(s) against retrieved set.`,
        ],
        advisory: true,
        promptVersion: POLICY_ANSWER_PROMPT_VERSION,
        modelName: deps.model.modelName,
      });

      return {
        answer: parsedOutput.answer,
        clauseIds: parsedOutput.clauseIds,
        explanationId,
        refused: parsedOutput.refused,
      };
    },
  );
}

/** Firebase Functions v2 export: grounded AI warranty Q&A. */
export const askAssistant = onCall(
  { ...SCALING_PROFILES.aiAssistant, secrets: [serverSecrets.geminiApiKey] },
  (request) =>
    handleAskAssistant(
      { auth: request.auth, data: request.data },
      { repo: createFirestoreAssistantRepo(), model: createRuntimeModelClient() },
    ),
);
