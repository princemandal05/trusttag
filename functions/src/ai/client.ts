import { CircuitBreaker, DEFAULT_BREAKER_CONFIGS } from '../infra/circuit_breaker.js';
import { API_TIMEOUTS_MS, withTimeout } from '../infra/timeout.js';

export const DEFAULT_GEMINI_MODEL = 'gemini-2.0-flash';

export interface ModelClient {
  readonly modelName: string;
  generateJson(prompt: string): Promise<string>;
}

/** Deterministic fake model client for unit tests (never calls Gemini API). */
export class FakeModelClient implements ModelClient {
  readonly modelName = 'fake-model-v1';
  private readonly respond: (prompt: string) => string | Promise<string>;

  constructor(respond: (prompt: string) => string | Promise<string>) {
    this.respond = respond;
  }

  async generateJson(prompt: string): Promise<string> {
    return this.respond(prompt);
  }
}

/**
 * Server-side Google Gemini REST client guarded by timeout + circuit breaker.
 * The API key stays exclusively in Cloud Functions / Secret Manager.
 */
export class GeminiRestClient implements ModelClient {
  readonly modelName: string;
  private readonly apiKey: string;
  private readonly breaker: CircuitBreaker;

  constructor(options: { apiKey: string; modelName?: string; breaker?: CircuitBreaker }) {
    if (!options.apiKey || options.apiKey.trim().length === 0) {
      throw new Error('GEMINI_API_KEY is required for GeminiRestClient');
    }
    this.apiKey = options.apiKey.trim();
    this.modelName = options.modelName ?? DEFAULT_GEMINI_MODEL;
    this.breaker = options.breaker ?? new CircuitBreaker(DEFAULT_BREAKER_CONFIGS.geminiApi);
  }

  async generateJson(prompt: string): Promise<string> {
    const endpoint = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(this.modelName)}:generateContent`;

    return this.breaker.execute(() =>
      withTimeout(
        async (signal) => {
          const response = await fetch(endpoint, {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': this.apiKey,
            },
            body: JSON.stringify({
              contents: [{ role: 'user', parts: [{ text: prompt }] }],
              generationConfig: {
                responseMimeType: 'application/json',
                temperature: 0.1,
              },
            }),
            signal,
          });
          if (!response.ok) {
            throw new Error(`Gemini API HTTP ${response.status}`);
          }
          const json = (await response.json()) as {
            candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
          };
          const text = json.candidates?.[0]?.content?.parts?.[0]?.text;
          if (!text) {
            throw new Error('Gemini API returned empty response');
          }
          return text;
        },
        API_TIMEOUTS_MS.aiAssistant,
        'gemini_generate',
      ),
    );
  }
}
