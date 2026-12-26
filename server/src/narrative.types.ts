import type { NARRATIVE } from './narrativeConstants.js'
import type { Fetcher } from './types.js'

export type NarrativeKind = (typeof NARRATIVE.kinds)[number]

export interface NarrativeBlockInput {
  id: string
  title: string
  facts: string[]
}

export interface NarrativeInput {
  kind: NarrativeKind
  key: string
  facts: string[]
  blocks: NarrativeBlockInput[]
  backfill: boolean
}

export interface NarrativeOutput {
  summary: string
  blocks: { id: string; text: string }[]
}

export type NarrativeParse = { ok: true; value: NarrativeInput } | { ok: false; error: string }

export type NarrativeLimit = 'daily_limit' | 'monthly_limit' | 'account_limit' | 'backfill_limit'

export type NarrativeConflict = 'in_progress' | 'already_generated'

export type NarrativeClaim =
  | { ok: true; id: string }
  | { ok: false; status: 429; reason: NarrativeLimit }
  | { ok: false; status: 409; reason: NarrativeConflict }

export interface NarrativeClaimRow {
  id: string | null
  total: number
  month: number
  over_budget: boolean
  in_progress: boolean
  generations: number
}

export interface NarrativeCharge {
  inputTokens: number | null
  outputTokens: number | null
  costMicros: number
  estimated: boolean
}

export type NarrativeResult =
  | { ok: true; charge: NarrativeCharge; output: NarrativeOutput }
  | { ok: false; charge: NarrativeCharge; reason: string }

export interface NarrativeMonthRow {
  month: string
  texts: number
  spent: number
  failed: number
  estimated: number
}

export interface NarrativeMonth {
  month: string
  spentUsd: number
  texts: number
}

export interface NarrativePurchase {
  totalMicros: number
  day: string
}

export type NarrativePurchaseParse = { ok: true; value: NarrativePurchase | null } | { ok: false; error: string }

export interface NarrativeCredit {
  totalUsd: number
  remainingUsd: number
  expiresOn: string
}

export interface NarrativeSpending extends NarrativeMonth {
  limitUsd: number
  textLimit: number
  averageUsd: number
  failed: number
  estimated: number
  history: NarrativeMonth[]
  credit: NarrativeCredit | null
}

export interface NarrativePrompt {
  instructions: string
  input: string
  schema: Record<string, unknown>
}

export interface NarrativeEnv {
  apiKey: string | undefined
  fetcher: Fetcher
  now: () => Date
  timeoutMs: number
}
