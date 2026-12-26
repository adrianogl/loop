import type { Sql } from './db.js'
import { MICROS_PER_USD, NARRATIVE } from './narrativeConstants.js'
import { narrativeCredit } from './narrativeCredit.js'
import { quotaDay } from './narratives.js'
import type { NarrativeMonthRow, NarrativePurchase, NarrativeSpending } from './narrative.types.js'

function usd(micros: number): number {
  return Math.round(micros) / MICROS_PER_USD
}

export async function narrativeSpending(sql: Sql, now: Date, purchase: NarrativePurchase | null): Promise<NarrativeSpending> {
  const day = quotaDay(now)
  const rows = await sql<NarrativeMonthRow>(
    `select to_char(day, 'YYYY-MM') as month,
            count(*)::int as texts,
            sum(cost_micros)::int as spent,
            (count(*) filter (where outcome = 'failed'))::int as failed,
            (count(*) filter (where estimated))::int as estimated
     from narrative_generations
     where day >= date_trunc('month', $1::date) - make_interval(months => $2::int)
     group by 1 order by 1 desc`,
    [day, NARRATIVE.historyMonths],
  )
  const month = day.slice(0, 7)
  const current = rows.find((row) => row.month === month) ?? { month, texts: 0, spent: 0, failed: 0, estimated: 0 }
  return {
    month,
    spentUsd: usd(current.spent),
    limitUsd: usd(NARRATIVE.maxMicrosPerMonth),
    texts: current.texts,
    textLimit: NARRATIVE.maxPerMonth,
    averageUsd: current.texts === 0 ? 0 : usd(current.spent / current.texts),
    failed: current.failed,
    estimated: current.estimated,
    history: rows.filter((row) => row.month < month).map((row) => ({ month: row.month, spentUsd: usd(row.spent), texts: row.texts })),
    credit: purchase === null ? null : await narrativeCredit(sql, purchase),
  }
}
