import type { PLAN_CHANGE_EMAIL } from './planChangeEmailConstants.js'

export type PlanChangeKind = (typeof PLAN_CHANGE_EMAIL.kinds)[number]

export interface PlanChangeWorkout {
  title: string
  summary: string | null
  km: number | null
  pace: string | null
}

export interface PlanChange {
  day: string
  before: PlanChangeWorkout | null
  after: PlanChangeWorkout | null
}

export interface PlanChangeEmailInput {
  eventId: string
  occurredAt: string
  kind: PlanChangeKind
  reason: string
  planLabel: string | null
  changes: PlanChange[]
}

export type PlanChangeEmailParse = { ok: true; value: PlanChangeEmailInput } | { ok: false; error: string }

export type PlanChangeEmailClaim = 'claimed' | 'already_sent' | 'rate_limited'
