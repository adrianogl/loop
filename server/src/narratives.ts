import { createHash } from 'node:crypto'
import type { Sql } from './db.js'
import { createInteraction, interactionJson } from './gemini.js'
import { DAYS_PER_WEEK, NARRATIVE } from './narrativeConstants.js'
import { chargeFromUsage, NOT_BILLED_CHARGE, WORST_CASE_CHARGE } from './narrativeCost.js'
import { NarrativeError } from './narrativeError.js'
import { narrativePrompt } from './narrativePrompt.js'
import type { NarrativeCharge, NarrativeClaim, NarrativeClaimRow, NarrativeEnv, NarrativeInput, NarrativeOutput, NarrativeResult } from './narrative.types.js'
import { asObject } from './weeklyEmailValidate.js'

const L = NARRATIVE.limits

export function quotaDay(now: Date): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: NARRATIVE.quotaTimeZone, year: 'numeric', month: '2-digit', day: '2-digit' }).format(now)
}

export function reservedForNewRuns(day: string): number {
  const [year = 0, month = 0, date = 0] = day.split('-').map(Number)
  const daysLeft = new Date(Date.UTC(year, month, 0)).getUTCDate() - date + 1
  return Math.ceil((daysLeft * NARRATIVE.reservedRunsPerWeek) / DAYS_PER_WEEK)
}

export function storedWorkoutKey(accountId: string, key: string): string {
  return createHash('sha256').update(`${accountId}:${key}`).digest('hex')
}

export async function claimNarrative(sql: Sql, accountId: string, now: Date, backfill: boolean, key: string): Promise<NarrativeClaim> {
  const day = quotaDay(now)
  const results = await sql.transaction([
    { text: 'select 1 as locked from pg_advisory_xact_lock(hashtext($1))', params: [NARRATIVE.lockKey] },
    {
      text: `delete from narrative_generations where day < date_trunc('month', $1::date) - make_interval(months => $2::int)`,
      params: [day, NARRATIVE.historyMonths],
    },
    {
      text: `with used as (
               select count(*)::int as month,
                      coalesce(sum(cost_micros), 0) as spent,
                      coalesce(avg(cost_micros) filter (where outcome = 'succeeded' and not estimated), $6::int) as average,
                      (count(*) filter (where day = $1::date and not backfill))::int as total,
                      (count(*) filter (where day = $1::date and not backfill and account_id = $2::text))::int as own
               from narrative_generations where day >= date_trunc('month', $1::date)::date
             ),
             workout as (
               select count(*)::int as generations,
                      coalesce(bool_or(outcome <> 'failed' and created_at > $11::timestamptz - make_interval(mins => $12::int)), false) as in_progress
               from narrative_generations where account_id = $2::text and workout_key = $10::text
             ),
             checked as (
               select *, spent + $6::int > $7::int as over_budget from used cross join workout
             ),
             claimed as (
               insert into narrative_generations (day, account_id, cost_micros, backfill, workout_key, created_at)
               select $1::date, $2::text, $6::int, $8::boolean, $10::text, $11::timestamptz from checked
               where not in_progress and generations < $13::int
                 and month < $5::int and not over_budget
                 and case when $8::boolean
                   then month + 1 + $9::int <= $5::int and spent + $6::int + $9::int * average <= $7::int
                   else total < $3::int and own < $4::int
                 end
               returning id
             )
             select (select id::text from claimed) as id, total, month, over_budget, in_progress, generations from checked`,
      params: [
        day,
        accountId,
        NARRATIVE.maxPerDay,
        NARRATIVE.maxPerAccountPerDay,
        NARRATIVE.maxPerMonth,
        WORST_CASE_CHARGE.costMicros,
        NARRATIVE.maxMicrosPerMonth,
        backfill,
        reservedForNewRuns(day),
        storedWorkoutKey(accountId, key),
        now.toISOString(),
        NARRATIVE.inProgressMinutes,
        NARRATIVE.maxPerWorkout,
      ],
    },
  ])
  const row = results.at(-1)?.[0] as NarrativeClaimRow | undefined
  if (row === undefined) throw new Error('narrative_claim_missing')
  if (row.id !== null) return { ok: true, id: row.id }
  if (row.in_progress) return { ok: false, status: 409, reason: 'in_progress' }
  if (row.generations >= NARRATIVE.maxPerWorkout) return { ok: false, status: 409, reason: 'already_generated' }
  if (backfill) return { ok: false, status: 429, reason: 'backfill_limit' }
  if (row.month >= NARRATIVE.maxPerMonth || row.over_budget) return { ok: false, status: 429, reason: 'monthly_limit' }
  return { ok: false, status: 429, reason: row.total < NARRATIVE.maxPerDay ? 'account_limit' : 'daily_limit' }
}

export async function settleNarrative(sql: Sql, id: string, result: NarrativeResult): Promise<void> {
  const { inputTokens, outputTokens, costMicros, estimated } = result.charge
  await sql(
    `update narrative_generations
     set outcome = $2, input_tokens = $3, output_tokens = $4, cost_micros = $5, estimated = $6
     where id = $1::bigint`,
    [id, result.ok ? 'succeeded' : 'failed', inputTokens, outputTokens, costMicros, estimated],
  )
}

function outputLine(value: unknown, max: number): string {
  const text = typeof value === 'string' ? value.trim() : ''
  if (text === '' || text.length > max) throw new NarrativeError('gemini_invalid_output')
  return text
}

function readOutput(input: NarrativeInput, raw: unknown): NarrativeOutput {
  const output = asObject(raw)
  const summary = outputLine(output?.summary, L.summaryOutput)
  if (input.blocks.length === 0) return { summary, blocks: [] }
  const received = Array.isArray(output?.blocks) ? output.blocks.map(asObject) : []
  if (received.length !== input.blocks.length) throw new NarrativeError('gemini_invalid_output')
  const blocks = input.blocks.map((block, index) => ({
    id: block.id,
    text: outputLine(received.find((item) => item?.number === index + 1)?.text, L.blockOutput),
  }))
  return { summary, blocks }
}

function failureReason(error: unknown): string {
  if (error instanceof NarrativeError) return error.message
  return error instanceof Error ? error.name : 'unknown'
}

function withTokens(reason: string, charge: NarrativeCharge): string {
  return reason === 'gemini_incomplete' ? `${reason} output_tokens=${charge.outputTokens ?? 'desconhecido'}` : reason
}

export async function generateNarrative(env: NarrativeEnv, apiKey: string, input: NarrativeInput): Promise<NarrativeResult> {
  let charge = WORST_CASE_CHARGE
  try {
    const response = await createInteraction(env, apiKey, narrativePrompt(input))
    if (!response.ok) {
      if (response.status >= 400) charge = NOT_BILLED_CHARGE
      throw new NarrativeError(`gemini_status_${response.status}`)
    }
    const interaction = asObject(await response.json())
    charge = chargeFromUsage(interaction?.usage)
    return { ok: true, charge, output: readOutput(input, interactionJson(interaction)) }
  } catch (error) {
    return { ok: false, charge, reason: withTokens(failureReason(error), charge) }
  }
}
