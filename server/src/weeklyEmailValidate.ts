import { DAY_PATTERN } from './constants.js'
import { WEEKLY_EMAIL } from './weeklyEmailConstants.js'
import type {
  WeeklyClosed,
  WeeklyClosedDay,
  WeeklyClosedStrength,
  WeeklyClosedV2,
  WeeklyDay,
  WeeklyDayStatus,
  WeeklyEmailParse,
  WeeklyEntry,
  WeeklyNext,
  WeeklyNextV2,
  WeeklyRun,
  WeeklySection,
  WeeklyStep,
  WeeklyStrengthSession,
  WeeklyStrengthSource,
  WeeklyTrigger,
  WeeklyWatch,
  WeeklyWatchV2,
  WeeklyWeekScore,
} from './weeklyEmail.types.js'

const L = WEEKLY_EMAIL.limits
const D = WEEKLY_EMAIL.limitsDetailed

type Fields = Record<string, unknown>

export function asObject(value: unknown): Fields | undefined {
  return typeof value === 'object' && value !== null && !Array.isArray(value) ? (value as Fields) : undefined
}

function isText(value: unknown, max: number): value is string {
  return typeof value === 'string' && value.trim().length > 0 && [...value].length <= max
}

export function isLine(value: unknown, max: number): value is string {
  return isText(value, max) && !WEEKLY_EMAIL.lineBreakPattern.test(value)
}

function isLabel(value: unknown): value is string {
  return isLine(value, L.label)
}

export function isNumber(value: unknown, max: number): value is number {
  return typeof value === 'number' && Number.isFinite(value) && value >= 0 && value <= max
}

function isCount(value: unknown, max: number): value is number {
  return isNumber(value, max) && Number.isInteger(value)
}

export function isNull(value: unknown): value is null | undefined {
  return value === null || value === undefined
}

export function isDay(value: unknown): value is string {
  if (typeof value !== 'string' || !DAY_PATTERN.test(value)) return false
  const date = new Date(`${value}T00:00:00Z`)
  return !Number.isNaN(date.getTime()) && date.toISOString().startsWith(value)
}

export function planWeekStart(weekStart: string): string {
  const date = new Date(`${weekStart}T00:00:00Z`)
  if (date.getUTCDay() !== WEEKLY_EMAIL.sundayDay) return weekStart
  return new Date(date.getTime() + WEEKLY_EMAIL.dayMs).toISOString().slice(0, 10)
}

function isWeekStartDay(value: string): boolean {
  return WEEKLY_EMAIL.weekStartDays.includes(new Date(`${value}T00:00:00Z`).getUTCDay())
}

export function isPublishedAt(value: unknown): value is string {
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

function isStatus(value: unknown): value is WeeklyDayStatus {
  return WEEKLY_EMAIL.dayStatuses.some((status) => status === value)
}

function isSource(value: unknown): value is WeeklyStrengthSource {
  return WEEKLY_EMAIL.strengthSources.some((source) => source === value)
}

function optionalLine(value: unknown, max: number): string | null | undefined {
  return nullable(value, (item) => (isLine(item, max) ? item.trim() : undefined))
}

function list<T>(value: unknown, max: number, parse: (item: unknown) => T | undefined): T[] | undefined {
  const items = isNull(value) ? [] : value
  if (!Array.isArray(items) || items.length > max) return undefined
  const parsed = items.map(parse)
  return parsed.some((item) => item === undefined) ? undefined : (parsed as T[])
}

function dayFields(value: unknown): { object: Fields; day: string; weekday: string } | undefined {
  const object = asObject(value)
  if (object === undefined || !isDay(object.day) || !isLine(object.weekday, L.weekday)) return undefined
  return { object, day: object.day, weekday: object.weekday.trim() }
}

function parseEntry(value: unknown): WeeklyEntry | null | undefined {
  return nullable(value, (item) => {
    const entry = asObject(item)
    const detail = entry === undefined ? undefined : optionalLine(entry.detail, D.entryDetail)
    return entry !== undefined && isLine(entry.title, D.entryTitle) && detail !== undefined ? { title: entry.title.trim(), detail } : undefined
  })
}

function parseClosedDay(value: unknown): WeeklyClosedDay | undefined {
  const fields = dayFields(value)
  if (fields === undefined) return undefined
  const { object } = fields
  const planned = parseEntry(object.planned)
  const done = parseEntry(object.done)
  const score = nullable(object.score, (item) => (isCount(item, L.score) ? item : undefined))
  if (planned === undefined || done === undefined || score === undefined || !isStatus(object.status)) return undefined
  return { day: fields.day, weekday: fields.weekday, planned, done, score, status: object.status }
}

function parseClosedStrength(value: unknown): WeeklyClosedStrength | undefined {
  const fields = dayFields(value)
  if (fields === undefined) return undefined
  const { object } = fields
  const done = optionalLine(object.done, D.strengthDone)
  const upcoming = isNull(object.upcoming) ? false : object.upcoming
  if (!isSource(object.source) || !isLine(object.title, D.strengthTitle) || done === undefined || typeof upcoming !== 'boolean') return undefined
  return { day: fields.day, weekday: fields.weekday, source: object.source, title: object.title.trim(), done, upcoming }
}

function parseWeekScore(value: unknown): WeeklyWeekScore | undefined {
  const score = asObject(value)
  if (score === undefined) return undefined
  const count = (item: unknown, max: number) => (isCount(item, max) ? item : undefined)
  const execution = nullable(score.execution, (item) => count(item, L.score))
  const volume = nullable(score.volume, (item) => count(item, L.percent))
  const sleepMinutes = nullable(score.sleepMinutes, (item) => count(item, D.sleepMinutes))
  const strength = nullable(score.strength, (item) => {
    const object = asObject(item)
    return object !== undefined && isCount(object.done, L.strength) && isCount(object.planned, L.strength)
      ? { done: object.done, planned: object.planned }
      : undefined
  })
  const history = list(score.history, D.scoreHistory, (item) => count(item, L.score))
  if (
    !isCount(score.score, L.score) ||
    !isLine(score.headline, D.headline) ||
    typeof score.aboveExpected !== 'boolean' ||
    execution === undefined ||
    volume === undefined ||
    sleepMinutes === undefined ||
    strength === undefined ||
    history === undefined
  ) {
    return undefined
  }
  return {
    score: score.score,
    headline: score.headline.trim(),
    aboveExpected: score.aboveExpected,
    execution,
    volume,
    strength,
    sleepMinutes,
    history,
  }
}

function parseClosedV2(value: unknown): WeeklyClosedV2 | undefined {
  const base = parseClosed(value)
  const closed = asObject(value)
  if (base === undefined || closed === undefined) return undefined
  const days = list(closed.days, D.closedDays, parseClosedDay)
  const strengthDays = list(closed.strengthDays, D.strengthDays, parseClosedStrength)
  const strengthSummary = optionalLine(closed.strengthSummary, D.summary)
  const weekScore = nullable(closed.weekScore, parseWeekScore)
  if (days === undefined || strengthDays === undefined || strengthSummary === undefined || weekScore === undefined) return undefined
  return { ...base, days, strengthDays, strengthSummary, weekScore }
}

function parseSection(value: unknown): WeeklySection | undefined {
  const section = asObject(value)
  return section !== undefined && isLine(section.title, D.sectionTitle) && isText(section.text, D.sectionText)
    ? { title: section.title.trim(), text: section.text.trim() }
    : undefined
}

function parseAnalysisV2(value: unknown): WeeklySection[] | undefined {
  if (!Array.isArray(value) || value.length < D.sectionsMin) return undefined
  return list(value, D.sectionsMax, parseSection)
}

function parseStep(value: unknown): WeeklyStep | undefined {
  const step = asObject(value)
  const zone = step === undefined ? undefined : optionalLine(step.zone, D.zone)
  return step !== undefined && isLine(step.text, D.stepText) && zone !== undefined ? { text: step.text.trim(), zone } : undefined
}

function parseRun(value: unknown): WeeklyRun | undefined {
  const fields = dayFields(value)
  if (fields === undefined) return undefined
  const steps = list(fields.object.steps, D.steps, parseStep)
  if (!isLine(fields.object.title, D.runTitle) || steps === undefined) return undefined
  return { day: fields.day, weekday: fields.weekday, title: fields.object.title.trim(), steps }
}

function parseSession(value: unknown): WeeklyStrengthSession | undefined {
  const fields = dayFields(value)
  if (fields === undefined) return undefined
  const { object } = fields
  const minutes = nullable(object.minutes, (item) => (isCount(item, D.minutes) ? item : undefined))
  const exercises = list(object.exercises, D.exercises, (item) => (isLine(item, D.exercise) ? item.trim() : undefined))
  if (!isLine(object.title, D.strengthTitle) || !isSource(object.source) || minutes === undefined || exercises === undefined) return undefined
  return { day: fields.day, weekday: fields.weekday, title: object.title.trim(), source: object.source, minutes, exercises }
}

function parseNextV2(value: unknown): WeeklyNextV2 | undefined {
  const next = asObject(value)
  if (next === undefined || !isLabel(next.label)) return undefined
  const totalKm = nullable(next.totalKm, (item) => (isNumber(item, L.km) ? item : undefined))
  const phase = nullable(next.phase, (item) => (isText(item, L.phase) ? item.trim() : undefined))
  const reason = nullable(next.reason, (item) => (isText(item, L.reason) ? item.trim() : undefined))
  const runs = list(next.runs, D.runs, parseRun)
  const restDays = optionalLine(next.restDays, D.restDays)
  const strength = list(next.strength, D.sessions, parseSession)
  if (totalKm === undefined || phase === undefined || reason === undefined || runs === undefined || restDays === undefined || strength === undefined) {
    return undefined
  }
  return { label: next.label.trim(), totalKm, phase, reason, runs, restDays, strength }
}

function parseWatchV2(value: unknown): WeeklyWatchV2 | null | undefined {
  const base = parseWatch(value)
  if (base === null || base === undefined) return base
  const watch = asObject(value)
  return watch !== undefined && isCount(watch.runs, L.watchCount) && isCount(watch.strength, L.watchCount)
    ? { ...base, runs: watch.runs, strength: watch.strength }
    : undefined
}

export function payloadVersion(text: string): unknown {
  try {
    return asObject(JSON.parse(text))?.version
  } catch {
    return undefined
  }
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
  if (body.version !== WEEKLY_EMAIL.version && body.version !== WEEKLY_EMAIL.versionDetailed) return { ok: false, error: 'invalid_version' }
  if (!isDay(body.weekStart) || !isWeekStartDay(body.weekStart)) return { ok: false, error: 'invalid_week_start' }
  if (!isPublishedAt(body.publishedAt)) return { ok: false, error: 'invalid_published_at' }
  if (!WEEKLY_EMAIL.triggers.some((trigger) => trigger === body.trigger)) return { ok: false, error: 'invalid_trigger' }
  const header = { weekStart: body.weekStart, publishedAt: body.publishedAt, trigger: body.trigger as WeeklyTrigger }
  if (body.version === WEEKLY_EMAIL.versionDetailed) {
    const closed = parseClosedV2(body.closed)
    if (closed === undefined) return { ok: false, error: 'invalid_closed' }
    const analysis = parseAnalysisV2(body.analysis)
    if (analysis === undefined) return { ok: false, error: 'invalid_analysis' }
    const next = parseNextV2(body.next)
    if (next === undefined) return { ok: false, error: 'invalid_next' }
    const watch = parseWatchV2(body.watch)
    if (watch === undefined) return { ok: false, error: 'invalid_watch' }
    return { ok: true, value: { version: WEEKLY_EMAIL.versionDetailed, ...header, closed, analysis, next, watch } }
  }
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
      ...header,
      closed,
      analysis: body.analysis.trim(),
      next,
      watch,
    },
  }
}
