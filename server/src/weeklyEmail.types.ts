import type { Mailer } from './types.js'

export type WeeklyTrigger = 'long' | 'time'

export interface WeeklyClosed {
  label: string
  doneKm: number
  plannedKm: number | null
  percent: number | null
  runs: number
  plannedRuns: number | null
  quality: { done: number; planned: number } | null
  long: { doneKm: number; plannedKm: number } | null
  bestScore: number | null
  strength: number
}

export interface WeeklyDay {
  day: string
  weekday: string
  run: string | null
  strength: string[]
}

export interface WeeklyNext {
  label: string
  totalKm: number | null
  phase: string | null
  reason: string | null
  days: WeeklyDay[]
}

export interface WeeklyWatch {
  count: number
  from: string
  to: string
}

export interface WeeklyEmailInput {
  version: 1
  weekStart: string
  publishedAt: string
  trigger: WeeklyTrigger
  closed: WeeklyClosed
  analysis: string
  next: WeeklyNext
  watch: WeeklyWatch | null
}

export type WeeklyEmailParse = { ok: true; value: WeeklyEmailInput } | { ok: false; error: string }

export interface WeeklyEmailEnv {
  mailer: Mailer | undefined
  dataKey: Buffer | undefined
  now: () => Date
}

export type WeeklyEmailClaim = 'claimed' | 'already_sent' | 'rate_limited'
