import type { Mailer } from './types.js'

export type WeeklyTrigger = 'long' | 'run' | 'time' | 'manual'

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

export interface WeeklyEmailV1 {
  version: 1
  weekStart: string
  publishedAt: string
  trigger: WeeklyTrigger
  closed: WeeklyClosed
  analysis: string
  next: WeeklyNext
  watch: WeeklyWatch | null
}

export type WeeklyDayStatus = 'done' | 'partial' | 'missed' | 'off' | 'extra' | 'upcoming'

export type WeeklyStrengthSource = 'MFIT' | 'Treinador'

export interface WeeklyEntry {
  title: string
  detail: string | null
}

export interface WeeklyClosedDay {
  day: string
  weekday: string
  planned: WeeklyEntry | null
  done: WeeklyEntry | null
  score: number | null
  status: WeeklyDayStatus
}

export interface WeeklyClosedStrength {
  day: string
  weekday: string
  source: WeeklyStrengthSource
  title: string
  done: string | null
  upcoming: boolean
}

export interface WeeklyWeekScore {
  score: number
  headline: string
  aboveExpected: boolean
  execution: number | null
  volume: number | null
  strength: { done: number; planned: number } | null
  sleepMinutes: number | null
  history: number[]
}

export interface WeeklyClosedV2 extends WeeklyClosed {
  days: WeeklyClosedDay[]
  strengthDays: WeeklyClosedStrength[]
  strengthSummary: string | null
  weekScore: WeeklyWeekScore | null
}

export interface WeeklySection {
  title: string
  text: string
}

export interface WeeklyStep {
  text: string
  zone: string | null
}

export interface WeeklyRun {
  day: string
  weekday: string
  title: string
  steps: WeeklyStep[]
}

export interface WeeklyStrengthSession {
  day: string
  weekday: string
  title: string
  source: WeeklyStrengthSource
  minutes: number | null
  exercises: string[]
}

export interface WeeklyNextV2 {
  label: string
  totalKm: number | null
  phase: string | null
  reason: string | null
  runs: WeeklyRun[]
  restDays: string | null
  strength: WeeklyStrengthSession[]
}

export interface WeeklyWatchV2 extends WeeklyWatch {
  runs: number
  strength: number
}

export interface WeeklyEmailV2 {
  version: 2
  weekStart: string
  publishedAt: string
  trigger: WeeklyTrigger
  closed: WeeklyClosedV2
  analysis: WeeklySection[]
  next: WeeklyNextV2
  watch: WeeklyWatchV2 | null
}

export type WeeklyEmailInput = WeeklyEmailV1 | WeeklyEmailV2

export type WeeklyEmailParse = { ok: true; value: WeeklyEmailInput } | { ok: false; error: string }

export interface WeeklyEmailEnv {
  mailer: Mailer | undefined
  dataKey: Buffer | undefined
  siteUrl: string
  now: () => Date
}

export type WeeklyEmailClaim = 'claimed' | 'already_sent' | 'rate_limited'

export interface MailCta {
  button: string
  footer: string
}
