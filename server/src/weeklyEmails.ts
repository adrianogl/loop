import type { Sql } from './db.js'
import { readBlob } from './mcp/mcpStore.js'
import { WEEKLY_EMAIL } from './weeklyEmailConstants.js'
import type { WeeklyEmailClaim } from './weeklyEmail.types.js'

async function alreadySent(sql: Sql, userId: string, weekStart: string): Promise<boolean> {
  const rows = await sql('select 1 from weekly_emails where user_id = $1 and week_start = $2', [userId, weekStart])
  return rows.length > 0
}

export async function claimWeeklyEmail(sql: Sql, userId: string, weekStart: string, now: Date): Promise<WeeklyEmailClaim> {
  if (await alreadySent(sql, userId, weekStart)) return 'already_sent'
  const rows = await sql(
    `insert into weekly_emails (user_id, week_start, sent_at)
     select $1, $2, $3
     where (select count(*) from weekly_emails where user_id = $1 and sent_at > $3::timestamptz - interval '1 day') < $4
     on conflict (user_id, week_start) do nothing
     returning 1`,
    [userId, weekStart, now.toISOString(), WEEKLY_EMAIL.maxPerDay],
  )
  if (rows.length > 0) return 'claimed'
  return (await alreadySent(sql, userId, weekStart)) ? 'already_sent' : 'rate_limited'
}

export async function releaseWeeklyEmail(sql: Sql, userId: string, weekStart: string): Promise<void> {
  await sql('delete from weekly_emails where user_id = $1 and week_start = $2', [userId, weekStart])
}

export async function weeklyEmailEnabled(sql: Sql, dataKey: Buffer | undefined, accountId: string): Promise<boolean> {
  if (dataKey === undefined) return true
  const preference = await readBlob(sql, dataKey, accountId, WEEKLY_EMAIL.preferenceId)
  return preference === null || !WEEKLY_EMAIL.disabledValues.some((value) => value === preference.text.trim().toLowerCase())
}
