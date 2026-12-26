export const MICROS_PER_USD = 1_000_000

export const NANOS_PER_MICRO = 1000

export const DAYS_PER_WEEK = 7

export const NARRATIVE = {
  route: 'narratives/generate',
  kinds: ['workout'],
  maxBodyBytes: 32 * 1024,
  maxPerMonth: 40,
  maxPerDay: 3,
  maxPerAccountPerDay: 2,
  maxMicrosPerMonth: 3_200_000,
  historyMonths: 12,
  maxPerWorkout: 2,
  inProgressMinutes: 10,
  keyPattern: /^[0-9a-f]{64}$/,
  reservedRunsPerWeek: 6,
  quotaTimeZone: 'America/Los_Angeles',
  lockKey: 'narrative_generation',
  limits: {
    facts: 80,
    blocks: 20,
    blockFacts: 20,
    fact: 240,
    blockId: 64,
    blockTitle: 80,
    summaryOutput: 1500,
    blockOutput: 800,
  },
} as const

export const CREDIT = {
  amountPattern: /^\d{1,6}(\.\d{1,6})?$/,
  datePattern: /^\d{4}-\d{2}-\d{2}$/,
} as const

export const GEMINI = {
  url: 'https://generativelanguage.googleapis.com/v1beta/interactions',
  revision: '2026-05-20',
  model: 'gemini-helium',
  thinkingLevel: 'medium',
  maxInputTokens: 36 * 1024,
  maxOutputTokens: 8192,
  inputNanosPerToken: 1500,
  outputNanosPerToken: 7500,
  timeoutMs: 100_000,
} as const
