import { PLAN_CHANGE_EMAIL } from './planChangeEmailConstants.js'
import type { PlanChange, PlanChangeEmailParse, PlanChangeKind, PlanChangeWorkout } from './planChangeEmail.types.js'
import { asObject, isDay, isLine, isNull, isNumber, isPublishedAt } from './weeklyEmailValidate.js'

const L = PLAN_CHANGE_EMAIL.limits

function optionalLine(value: unknown, max: number): string | null | undefined {
  if (isNull(value)) return null
  return isLine(value, max) ? value.trim() : undefined
}

function isKind(value: unknown): value is PlanChangeKind {
  return PLAN_CHANGE_EMAIL.kinds.some((kind) => kind === value)
}

function parseWorkout(value: unknown): PlanChangeWorkout | null | undefined {
  if (isNull(value)) return null
  const workout = asObject(value)
  if (workout === undefined || !isLine(workout.title, L.title)) return undefined
  const summary = optionalLine(workout.summary, L.summary)
  const pace = optionalLine(workout.pace, L.pace)
  const km = isNull(workout.km) ? null : isNumber(workout.km, L.km) ? workout.km : undefined
  if (summary === undefined || pace === undefined || km === undefined) return undefined
  return { title: workout.title.trim(), summary, km, pace }
}

function parseChange(value: unknown): PlanChange | undefined {
  const change = asObject(value)
  if (change === undefined || !isDay(change.day)) return undefined
  const before = parseWorkout(change.before)
  const after = parseWorkout(change.after)
  if (before === undefined || after === undefined || (before === null && after === null)) return undefined
  return { day: change.day, before, after }
}

function parseChanges(value: unknown): PlanChange[] | undefined {
  if (!Array.isArray(value) || value.length === 0 || value.length > L.changes) return undefined
  const changes = value.map(parseChange)
  if (changes.some((change) => change === undefined)) return undefined
  return (changes as PlanChange[]).sort((left, right) => left.day.localeCompare(right.day))
}

export function parsePlanChangeEmail(text: string): PlanChangeEmailParse {
  let raw: unknown
  try {
    raw = JSON.parse(text)
  } catch {
    return { ok: false, error: 'invalid_json' }
  }
  const body = asObject(raw)
  if (body === undefined) return { ok: false, error: 'invalid_json' }
  if (typeof body.eventId !== 'string' || !PLAN_CHANGE_EMAIL.eventIdPattern.test(body.eventId)) return { ok: false, error: 'invalid_event_id' }
  if (!isPublishedAt(body.occurredAt)) return { ok: false, error: 'invalid_occurred_at' }
  if (!isKind(body.kind)) return { ok: false, error: 'invalid_kind' }
  if (!isLine(body.reason, L.reason)) return { ok: false, error: 'invalid_reason' }
  const planLabel = optionalLine(body.planLabel, L.planLabel)
  if (planLabel === undefined) return { ok: false, error: 'invalid_plan_label' }
  const changes = parseChanges(body.changes)
  if (changes === undefined) return { ok: false, error: 'invalid_changes' }
  return {
    ok: true,
    value: { eventId: body.eventId.toLowerCase(), occurredAt: body.occurredAt, kind: body.kind, reason: body.reason.trim(), planLabel, changes },
  }
}
