import {
  FACE_LAYOUT_FOOTERS,
  FACE_MAX_BADGE_STREAK,
  FACE_MAX_BADGE_TITLE_LENGTH,
  FACE_LAYOUT_MIDDLES,
  FACE_MAX_EVENT_START,
  FACE_MAX_EVENTS,
  FACE_MAX_NEXT_RUNS,
  FACE_MAX_RACE_SECONDS,
  FACE_MAX_SHAPE_STEPS,
  FACE_MAX_SHAPE_WEIGHT,
  FACE_MAX_TEXT_LENGTH,
  FACE_MAX_VO2_DELTA,
  FACE_MAX_WEEK_KM,
  FACE_MAX_ZONE,
  MAX_ID_LENGTH,
  RUN_BLOCK_FIELDS,
  RUN_MAX_BLOCK_KIND,
  RUN_MAX_BLOCK_NAME,
  RUN_MAX_BLOCKS,
  RUN_MAX_LABEL_LENGTH,
  RUN_MAX_PACE,
  RUN_MAX_STEP_KIND,
  RUN_MAX_STEP_METERS,
  RUN_MAX_STEP_SECONDS,
  RUN_MAX_STEPS,
  RUN_MAX_TERRAIN,
  RUN_MAX_TOTAL_METERS,
  RUN_MAX_ZONE,
  RUN_MIN_PACE,
  RUN_STEP_FIELDS,
  RUN_VERSION,
  MAX_PAYLOAD_CHARS,
  MAX_PUSH_RECORDS,
  READINESS_DAY_PATTERN,
  READINESS_MAX_SCORE,
  READINESS_MAX_VERDICT_LENGTH,
  READINESS_MIN_SCORE,
  RECORD_FORMATS,
  RECORD_KINDS,
  SINCE_PATTERN,
  NARRATIVE_ID_PATTERN,
  PREFERENCE_ID_PATTERN,
  TRAINER_RECORD_ID,
  UPDATED_AT_PATTERN,
  WATCH_TOKEN_HASH_PATTERN,
} from './constants.js'
import { plainPayloadError } from './recordPayload.js'
import type { BodyParseResult, IncomingRecord, ParseResult, Readiness, RecordFormat, RecordKind, WatchEvent, WatchNextRace, WatchNextRun, WatchFace, WatchFaceBadge, WatchFaceLayout, WatchRun } from './types.js'

function isObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
}

function isKind(value: unknown): value is RecordKind {
  return RECORD_KINDS.some((kind) => kind === value)
}

function isUpdatedAt(value: unknown): value is string {
  if (typeof value !== 'string' || !UPDATED_AT_PATTERN.test(value)) {
    return false
  }
  const date = new Date(value)
  return !Number.isNaN(date.getTime()) && date.toISOString() === value
}

function validateRecord(value: unknown): IncomingRecord | string {
  if (!isObject(value)) {
    return 'invalid_record'
  }
  const { kind, id, updatedAt, deleted, payload, format } = value
  if (!isKind(kind)) {
    return 'invalid_kind'
  }
  if (typeof id !== 'string' || id.length === 0 || id.length > MAX_ID_LENGTH) {
    return 'invalid_id'
  }
  if (kind === 'trainer' && id !== TRAINER_RECORD_ID) {
    return 'invalid_id'
  }
  if (kind === 'narrative' && !NARRATIVE_ID_PATTERN.test(id)) {
    return 'invalid_id'
  }
  if ((kind === 'preference' || kind === 'chat') && !PREFERENCE_ID_PATTERN.test(id)) {
    return 'invalid_id'
  }
  if (!isUpdatedAt(updatedAt)) {
    return 'invalid_updated_at'
  }
  if (typeof deleted !== 'boolean') {
    return 'invalid_deleted'
  }
  if (payload !== null && payload !== undefined && typeof payload !== 'string') {
    return 'invalid_payload'
  }
  const storedPayload = payload ?? null
  if (!deleted && (storedPayload === null || storedPayload === '')) {
    return 'missing_payload'
  }
  if (storedPayload !== null && storedPayload.length > MAX_PAYLOAD_CHARS) {
    return 'payload_too_large'
  }
  if (format !== undefined && !RECORD_FORMATS.some((item) => item === format)) {
    return 'invalid_format'
  }
  if (format === 'plain') {
    const error = deleted ? null : plainPayloadError(kind, id, storedPayload ?? '')
    return error ?? { kind, id, updatedAt, deleted, payload: storedPayload, format: 'plain' as RecordFormat }
  }
  return { kind, id, updatedAt, deleted, payload: storedPayload }
}

export function parsePushBody(text: string): ParseResult {
  let body: unknown
  try {
    body = JSON.parse(text)
  } catch {
    return { ok: false, error: 'invalid_json' }
  }
  if (!isObject(body) || !Array.isArray(body.records)) {
    return { ok: false, error: 'invalid_body' }
  }
  if (body.records.length > MAX_PUSH_RECORDS) {
    return { ok: false, error: 'too_many_records' }
  }
  const records: IncomingRecord[] = []
  for (const item of body.records) {
    const result = validateRecord(item)
    if (typeof result === 'string') {
      return { ok: false, error: result }
    }
    records.push(result)
  }
  return { ok: true, records }
}

export function parseSince(value: string | null): number | undefined {
  if (value === null) {
    return 0
  }
  return SINCE_PATTERN.test(value) ? Number(value) : undefined
}

export function parseObject(text: string): BodyParseResult<Record<string, unknown>> {
  let body: unknown
  try {
    body = JSON.parse(text)
  } catch {
    return { ok: false, error: 'invalid_json' }
  }
  return isObject(body) ? { ok: true, value: body } : { ok: false, error: 'invalid_body' }
}

export function parseWatchTokenBody(text: string): BodyParseResult<string> {
  const body = parseObject(text)
  if (!body.ok) {
    return body
  }
  const { tokenHash } = body.value
  if (typeof tokenHash !== 'string' || !WATCH_TOKEN_HASH_PATTERN.test(tokenHash)) {
    return { ok: false, error: 'invalid_token_hash' }
  }
  return { ok: true, value: tokenHash }
}

function isDay(value: unknown): value is string {
  if (typeof value !== 'string' || !READINESS_DAY_PATTERN.test(value)) {
    return false
  }
  const date = new Date(`${value}T00:00:00.000Z`)
  return !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === value
}

export function parseReadinessBody(text: string): BodyParseResult<Readiness> {
  const body = parseObject(text)
  if (!body.ok) {
    return body
  }
  const { day, score, verdict, face } = body.value
  if (!isDay(day)) {
    return { ok: false, error: 'invalid_day' }
  }
  const scored = score !== undefined || verdict !== undefined
  if (scored && (typeof score !== 'number' || !Number.isInteger(score) || score < READINESS_MIN_SCORE || score > READINESS_MAX_SCORE)) {
    return { ok: false, error: 'invalid_score' }
  }
  const verdictLength = typeof verdict === 'string' ? [...verdict].length : 0
  if (scored && (typeof verdict !== 'string' || verdictLength === 0 || verdictLength > READINESS_MAX_VERDICT_LENGTH)) {
    return { ok: false, error: 'invalid_verdict' }
  }
  const note = scored ? { score: score as number, verdict: verdict as string } : {}
  if (face === undefined) {
    return scored ? { ok: true, value: { day, ...note } } : { ok: false, error: 'invalid_score' }
  }
  const parsedFace = parseFace(face)
  if (parsedFace === undefined) {
    return { ok: false, error: 'invalid_face' }
  }
  return { ok: true, value: { day, ...note, face: parsedFace } }
}

function isText(value: unknown): value is string {
  return typeof value === 'string' && [...value].length > 0 && [...value].length <= FACE_MAX_TEXT_LENGTH
}

function isNumberIn(value: unknown, min: number, max: number): value is number {
  return typeof value === 'number' && Number.isFinite(value) && value >= min && value <= max
}

function isIntegerIn(value: unknown, min: number, max: number): value is number {
  return isNumberIn(value, min, max) && Number.isInteger(value)
}

function isShape(value: unknown): value is number[][] {
  return Array.isArray(value)
    && value.length > 0
    && value.length <= FACE_MAX_SHAPE_STEPS
    && value.every((step) => Array.isArray(step)
      && step.length === 2
      && isIntegerIn(step[0], 1, FACE_MAX_SHAPE_WEIGHT)
      && isIntegerIn(step[1], 1, FACE_MAX_ZONE))
}

function isEvents(value: unknown): value is WatchEvent[] {
  return Array.isArray(value)
    && value.length <= FACE_MAX_EVENTS
    && value.every((event) => isObject(event)
      && Object.keys(event).every((key) => key === 'start' || key === 'title')
      && isIntegerIn(event.start, 1, FACE_MAX_EVENT_START)
      && isText(event.title))
}

function isNextRuns(value: unknown): value is WatchNextRun[] {
  return Array.isArray(value)
    && value.length <= FACE_MAX_NEXT_RUNS
    && value.every((run) => isObject(run)
      && Object.keys(run).every((key) => key === 'day' || key === 'title')
      && isDay(run.day)
      && isText(run.title))
}

function isNextRace(value: unknown): value is WatchNextRace {
  return isObject(value)
    && Object.keys(value).every((key) => ['name', 'day', 'prediction'].includes(key))
    && isText(value.name)
    && isDay(value.day)
    && (value.prediction === undefined || isIntegerIn(value.prediction, 1, FACE_MAX_RACE_SECONDS))
}

function isPace(value: unknown): boolean {
  return value === 0 || isIntegerIn(value, RUN_MIN_PACE, RUN_MAX_PACE)
}

function isRows(value: unknown, max: number, fields: number, check: (row: unknown[]) => boolean): value is number[][] {
  return Array.isArray(value)
    && value.length <= max
    && value.every((row) => Array.isArray(row) && row.length === fields && check(row))
}

function isLabel(value: unknown): value is string {
  return isLabelOf(value, RUN_MAX_LABEL_LENGTH)
}

function isLabelOf(value: unknown, max: number): value is string {
  return typeof value === 'string'
    && [...value].length > 0
    && [...value].length <= max
    && !/[\r\n]/.test(value)
}

function isBlocks(value: unknown): value is WatchRun['blocks'] {
  return Array.isArray(value)
    && value.length > 0
    && value.length <= RUN_MAX_BLOCKS
    && value.every((block) => Array.isArray(block)
      && block.length === RUN_BLOCK_FIELDS
      && isIntegerIn(block[0], 0, RUN_MAX_BLOCK_KIND)
      && isIntegerIn(block[1], 0, RUN_MAX_TOTAL_METERS)
      && isPace(block[2])
      && isPace(block[3])
      && isIntegerIn(block[4], 0, RUN_MAX_STEPS)
      && isLabelOf(block[5], RUN_MAX_BLOCK_NAME))
}

function isRun(value: unknown): value is WatchRun {
  if (!isObject(value) || !Object.keys(value).every((key) => ['v', 'day', 'label', 'total', 'steps', 'blocks'].includes(key))) {
    return false
  }
  if (!isBlocks(value.blocks)) {
    return false
  }
  const blockCount = value.blocks.length
  return value.v === RUN_VERSION
    && isDay(value.day)
    && isLabel(value.label)
    && isIntegerIn(value.total, 0, RUN_MAX_TOTAL_METERS)
    && Array.isArray(value.steps)
    && value.steps.length > 0
    && isRows(value.steps, RUN_MAX_STEPS, RUN_STEP_FIELDS, ([kind, meters, seconds, slow, fast, block, terrain, rep, reps, reserved, zone]) =>
      isIntegerIn(kind, 0, RUN_MAX_STEP_KIND)
      && isIntegerIn(meters, 0, RUN_MAX_STEP_METERS)
      && isIntegerIn(seconds, 0, RUN_MAX_STEP_SECONDS)
      && isPace(slow)
      && isPace(fast)
      && isIntegerIn(block, 0, blockCount - 1)
      && isIntegerIn(terrain, 0, RUN_MAX_TERRAIN)
      && isIntegerIn(rep, 0, RUN_MAX_STEPS)
      && isIntegerIn(reps, 0, RUN_MAX_STEPS)
      && reserved === 0
      && isIntegerIn(zone, 0, RUN_MAX_ZONE))
}

function isLayout(value: unknown): value is WatchFaceLayout {
  return isObject(value)
    && typeof value.middle === 'string' && FACE_LAYOUT_MIDDLES.includes(value.middle)
    && typeof value.footer === 'string' && FACE_LAYOUT_FOOTERS.includes(value.footer)
    && typeof value.nextWeek === 'boolean'
    && typeof value.seconds === 'boolean'
    && typeof value.weather === 'boolean'
}

function knownLayout(layout: WatchFaceLayout): WatchFaceLayout {
  const { middle, footer, nextWeek, seconds, weather } = layout
  return { middle, footer, nextWeek, seconds, weather }
}

function parseBadge(value: unknown): WatchFaceBadge | undefined {
  if (!isObject(value) || !isDay(value.day) || !isLabelOf(value.title, FACE_MAX_BADGE_TITLE_LENGTH)) {
    return undefined
  }
  if (value.streak !== undefined && !isIntegerIn(value.streak, 1, FACE_MAX_BADGE_STREAK)) {
    return undefined
  }
  return { title: value.title, day: value.day, ...(value.streak === undefined ? {} : { streak: value.streak }) }
}

function parseFace(value: unknown): WatchFace | undefined {
  if (!isObject(value)) {
    return undefined
  }
  const checks: [keyof WatchFace, (field: unknown) => boolean][] = [
    ['vo2Delta', (field) => isNumberIn(field, -FACE_MAX_VO2_DELTA, FACE_MAX_VO2_DELTA)],
    ['weekPlannedKm', (field) => isNumberIn(field, 0, FACE_MAX_WEEK_KM)],
    ['weekDoneKm', (field) => isNumberIn(field, 0, FACE_MAX_WEEK_KM)],
    ['weekGoalKm', (field) => isNumberIn(field, 0, FACE_MAX_WEEK_KM)],
    ['trainingStatus', isText],
    ['nextWeek', isText],
    ['workout', isText],
    ['workoutShape', isShape],
    ['workoutTip', isText],
    ['raceName', isText],
    ['raceDay', isDay],
    ['raceGoal', (field) => isIntegerIn(field, 1, FACE_MAX_RACE_SECONDS)],
    ['racePrediction', (field) => isIntegerIn(field, 1, FACE_MAX_RACE_SECONDS)],
    ['events', isEvents],
    ['nextRuns', isNextRuns],
    ['nextRace', isNextRace],
    ['layout', isLayout],
  ]
  const face: Record<string, unknown> = {}
  for (const [key, check] of checks) {
    const field = value[key]
    if (field === undefined) {
      continue
    }
    if (!check(field)) {
      return undefined
    }
    face[key] = key === 'layout' && isLayout(field) ? knownLayout(field) : field
  }
  if (isRun(value.run)) {
    face.run = value.run
  }
  const badge = parseBadge(value.badge)
  if (badge !== undefined) {
    face.badge = badge
  }
  return face as WatchFace
}
