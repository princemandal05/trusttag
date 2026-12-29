export interface PolicyClause {
  readonly id: string;
  readonly heading: string;
  readonly text: string;
}

const SYNONYMS: Readonly<Record<string, readonly string[]>> = {
  water: ['liquid', 'spill', 'moisture', 'wet', 'rain', 'flood'],
  liquid: ['water', 'spill', 'moisture', 'wet'],
  drop: ['physical', 'crack', 'broken', 'shatter', 'impact', 'accidental'],
  crack: ['physical', 'drop', 'broken', 'screen', 'accidental'],
  screen: ['display', 'panel', 'physical', 'crack'],
  battery: ['charge', 'charging', 'power', 'drain'],
  surge: ['voltage', 'power', 'electrical', 'short'],
  motor: ['compressor', 'drum', 'cooling', 'defect'],
  repair: ['unauthorised', 'unauthorized', 'tamper', 'third-party', 'service'],
  claim: ['procedure', 'submit', 'invoice', 'step', 'how'],
  renew: ['extend', 'extension', 'renewal', 'window', 'plan'],
};

const STOP_WORDS: ReadonlySet<string> = new Set([
  'is',
  'are',
  'the',
  'a',
  'an',
  'my',
  'in',
  'on',
  'of',
  'to',
  'for',
  'and',
  'or',
  'does',
  'do',
  'can',
  'will',
  'this',
  'that',
  'it',
  'with',
  'about',
  'what',
  'be',
]);

function tokenise(text: string): Set<string> {
  const tokens = text
    .toLowerCase()
    .replace(/[^a-z0-9\s]/g, ' ')
    .split(/\s+/)
    .filter((t) => t.length >= 2 && !STOP_WORDS.has(t));

  const expanded = new Set<string>(tokens);
  for (const token of tokens) {
    const syns = SYNONYMS[token];
    if (syns) {
      for (const s of syns) expanded.add(s);
    }
  }
  return expanded;
}

/**
 * Simple, deterministic keyword + synonym retriever over versioned policy clauses.
 * Always keeps top-scoring clauses (including matching exclusion clauses).
 */
export function retrieveClauses(
  clauses: readonly PolicyClause[],
  question: string,
  exclusions: readonly string[] = [],
  k = 4,
): PolicyClause[] {
  if (clauses.length === 0 || k <= 0) return [];
  const queryTokens = tokenise(question);
  const exclusionSet = new Set(exclusions);

  const scored = clauses.map((clause) => {
    const headingTokens = tokenise(clause.heading);
    const bodyTokens = tokenise(clause.text);
    let score = 0;
    for (const q of queryTokens) {
      if (headingTokens.has(q)) score += 3;
      if (bodyTokens.has(q)) score += 1;
    }
    if (score > 0 && exclusionSet.has(clause.id)) {
      score += 1; // Always prioritise relevant exclusion clauses.
    }
    return { clause, score };
  });

  scored.sort((a, b) => b.score - a.score);
  const hits = scored.filter((item) => item.score > 0).slice(0, k);
  return hits.map((item) => item.clause);
}
