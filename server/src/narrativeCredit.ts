import type { Sql } from './db.js'
import { CREDIT, MICROS_PER_USD } from './narrativeConstants.js'
import type { NarrativeCredit, NarrativePurchase, NarrativePurchaseParse } from './narrative.types.js'

function isDay(value: string): boolean {
  const date = new Date(`${value}T00:00:00Z`)
  return CREDIT.datePattern.test(value) && !Number.isNaN(date.getTime()) && date.toISOString().startsWith(value)
}

export function purchaseFromEnv(env: NodeJS.ProcessEnv): NarrativePurchaseParse {
  const amount = env.GEMINI_CREDIT_USD?.trim() ?? ''
  const day = env.GEMINI_CREDIT_DATE?.trim() ?? ''
  if (amount === '' || day === '') return { ok: true, value: null }
  const totalMicros = CREDIT.amountPattern.test(amount) ? Math.round(Number(amount) * MICROS_PER_USD) : 0
  if (totalMicros <= 0 || !isDay(day)) return { ok: false, error: 'narrative_credit_invalid' }
  return { ok: true, value: { totalMicros, day } }
}

export function creditExpiry(day: string): string {
  const next = `${String(Number(day.slice(0, 4)) + 1).padStart(4, '0')}${day.slice(4)}`
  return isDay(next) ? next : next.replace(/-29$/, '-28')
}

export async function narrativeCredit(sql: Sql, purchase: NarrativePurchase): Promise<NarrativeCredit> {
  const [row] = await sql<{ spent: number }>(
    'select coalesce(sum(cost_micros), 0)::float8 as spent from narrative_generations where day >= $1::date',
    [purchase.day],
  )
  return {
    totalUsd: purchase.totalMicros / MICROS_PER_USD,
    remainingUsd: Math.max(purchase.totalMicros - (row?.spent ?? 0), 0) / MICROS_PER_USD,
    expiresOn: creditExpiry(purchase.day),
  }
}
