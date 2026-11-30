import { DAY_PATTERN } from './constants.js'
import { WEEKLY_EMAIL } from './weeklyEmailConstants.js'
import type { WeeklyClosed, WeeklyDay, WeeklyEmailParse, WeeklyNext, WeeklyTrigger, WeeklyWatch } from './weeklyEmail.types.js'

const L = WEEKLY_EMAIL.limits

type Fields = Record<string, unknown>

function asObject(value: unknown): Fields | undefined {
  return typeof value === 'object' && value !== null && !Array.isArray(value) ? (value as Fields) : undefined
}

function isText(value: unknown, max: number): value is string {
  return typeof value === 'string' && value.trim().length > 0 && [...value].length <= max
}

function isLabel(value: unknown): value is string {
  return isText(value, L.label) && !WEEKLY_EMAIL.lineBreakPattern.test(value)
}

function isNumber(value: unknown, max: number): value is number {
  return typeof value === 'number' && Number.isFinite(value) && value >= 0 && value <= max
}

function isCount(value: unknown, max: number): value is number {
  return isNumber(value, max) && Number.isInteger(value)
}

function isNull(value: unknown): value is null | undefined {
  return value === null || value === undefined
}

function isDay(value: unknown): value is string {
  if (typeof value !== 'string' || !DAY_PATTERN.test(value)) return false
  const date = new Date(`${value}T00:00:00Z`)
  return !Number.isNaN(date.getTime()) && date.toISOString().startsWith(value)
}

function isMonday(value: string): boolean {
  return new Date(`${value}T00:00:00Z`).getUTCDay() === 1
}

function isPublishedAt(value: unknown): value is string {
  return typeof value === 'string' && WEEKLY_EMAIL.publishedAtPattern.test(value) && !Number.isNaN(Date.parse(value))
}

function nullable<T>(value: unknown, check: (value: unknown) => T | undefined): T | null | undefined {
  return isNull(value) ? null : check(value)
}

function parseClosed(value: unknown): WeeklyClosed | undefined {
  const closed = asObject(value)
  if (closed === undefined) return undefined
  const plannedKm = nullable(closed.plannedKm, (item) => (isNumber(item, L.km) ? item : undefined))
  const percent = nullable(closed.percent, (item) => (isCount(item, L.percent) ? item : undefined))
  const plannedRuns = nullable(closed.plannedRuns, (item) => (isCount(item, L.runs) ? item : undefined))
  const bestScore = nullable(closed.bestScore, (item) => (isCount(item, L.score) ? item : undefined))
  const quality = nullable(closed.quality, (item) => {
    const object = asObject(item)
    return object !== undefined && isCount(object.done, L.quality) && isCount(object.planned, L.quality)
      ? { done: object.done, planned: object.planned }
      : undefined
  })
  const long = nullable(closed.long, (item) => {
    const object = asObject(item)
    return object !== undefined && isNumber(object.doneKm, L.longKm) && isNumber(object.plannedKm, L.longKm)
      ? { doneKm: object.doneKm, plannedKm: object.plannedKm }
      : undefined
  })
  if (
    !isLabel(closed.label) ||
    !isNumber(closed.doneKm, L.km) ||
    !isCount(closed.runs, L.runs) ||
    !isCount(closed.strength, L.strength) ||
    plannedKm === undefined ||
    percent === undefined ||
    plannedRuns === undefined ||
    bestScore === undefined ||
    quality === undefined ||
    long === undefined
  ) {
    return undefined
  }
  return { label: closed.label.trim(), doneKm: closed.doneKm, plannedKm, percent, runs: closed.runs, plannedRuns, quality, long, bestScore, strength: closed.strength }
}

function parseDay(value: unknown): WeeklyDay | undefined {
  const day = asObject(value)
  if (day === undefined || !isDay(day.day) || !isText(day.weekday, L.weekday)) return undefined
  const run = nullable(day.run, (item) => (isText(item, L.run) ? item.trim() : undefined))
  const tags = isNull(day.strength) ? [] : day.strength
  if (run === undefined || !Array.isArray(tags) || tags.length > L.strengthTags || !tags.every((tag) => isText(tag, L.strengthTag))) {
    return undefined
  }
  return { day: day.day, weekday: day.weekday.trim(), run, strength: (tags as string[]).map((tag) => tag.trim()) }
}

function parseNext(value: unknown): WeeklyNext | undefined {
  const next = asObject(value)
  if (next === undefined || !isLabel(next.label) || !Array.isArray(next.days) || next.days.length > L.days) return undefined
  const totalKm = nullable(next.totalKm, (item) => (isNumber(item, L.km) ? item : undefined))
  const phase = nullable(next.phase, (item) => (isText(item, L.phase) ? item.trim() : undefined))
  const reason = nullable(next.reason, (item) => (isText(item, L.reason) ? item.trim() : undefined))
  const days = next.days.map(parseDay)
  if (totalKm === undefined || phase === undefined || reason === undefined || days.some((day) => day === undefined)) return undefined
  return { label: next.label.trim(), totalKm, phase, reason, days: days as WeeklyDay[] }
}

function parseWatch(value: unknown): WeeklyWatch | null | undefined {
  return nullable(value, (item) => {
    const watch = asObject(item)
    return watch !== undefined && isCount(watch.count, L.watchCount) && isDay(watch.from) && isDay(watch.to) && watch.from <= watch.to
      ? { count: watch.count, from: watch.from, to: watch.to }
      : undefined
  })
}

export function parseWeeklyEmail(text: string): WeeklyEmailParse {
  let raw: unknown
  try {
    raw = JSON.parse(text)
  } catch {
    return { ok: false, error: 'invalid_json' }
  }
  const body = asObject(raw)
  if (body === undefined) return { ok: false, error: 'invalid_json' }
  if (body.version !== WEEKLY_EMAIL.version) return { ok: false, error: 'invalid_version' }
  if (!isDay(body.weekStart) || !isMonday(body.weekStart)) return { ok: false, error: 'invalid_week_start' }
  if (!isPublishedAt(body.publishedAt)) return { ok: false, error: 'invalid_published_at' }
  if (!WEEKLY_EMAIL.triggers.some((trigger) => trigger === body.trigger)) return { ok: false, error: 'invalid_trigger' }
  const closed = parseClosed(body.closed)
  if (closed === undefined) return { ok: false, error: 'invalid_closed' }
  if (!isText(body.analysis, L.analysis)) return { ok: false, error: 'invalid_analysis' }
  const next = parseNext(body.next)
  if (next === undefined) return { ok: false, error: 'invalid_next' }
  const watch = parseWatch(body.watch)
  if (watch === undefined) return { ok: false, error: 'invalid_watch' }
  return {
    ok: true,
    value: {
      version: WEEKLY_EMAIL.version,
      weekStart: body.weekStart,
      publishedAt: body.publishedAt,
      trigger: body.trigger as WeeklyTrigger,
      closed,
      analysis: body.analysis.trim(),
      next,
      watch,
    },
  }
}
