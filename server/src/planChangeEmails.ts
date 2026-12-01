import type { Sql } from './db.js'
import { readBlob } from './mcp/mcpStore.js'
import { PLAN_CHANGE_EMAIL } from './planChangeEmailConstants.js'
import type { PlanChangeEmailClaim } from './planChangeEmail.types.js'

async function alreadySent(sql: Sql, userId: string, eventId: string): Promise<boolean> {
  const rows = await sql('select 1 from plan_change_emails where user_id = $1 and event_id = $2', [userId, eventId])
  return rows.length > 0
}

export async function claimPlanChangeEmail(sql: Sql, userId: string, eventId: string, now: Date): Promise<PlanChangeEmailClaim> {
  if (await alreadySent(sql, userId, eventId)) return 'already_sent'
  const rows = await sql(
    `insert into plan_change_emails (user_id, event_id, sent_at)
     select $1, $2, $3
     where (select count(*) from plan_change_emails where user_id = $1 and sent_at > $3::timestamptz - interval '1 day') < $4
     on conflict (user_id, event_id) do nothing
     returning 1`,
    [userId, eventId, now.toISOString(), PLAN_CHANGE_EMAIL.maxPerDay],
  )
  if (rows.length > 0) return 'claimed'
  return (await alreadySent(sql, userId, eventId)) ? 'already_sent' : 'rate_limited'
}

export async function releasePlanChangeEmail(sql: Sql, userId: string, eventId: string): Promise<void> {
  await sql('delete from plan_change_emails where user_id = $1 and event_id = $2', [userId, eventId])
}

export async function planChangeEmailEnabled(sql: Sql, dataKey: Buffer | undefined, accountId: string): Promise<boolean> {
  if (dataKey === undefined) return true
  const preference = await readBlob(sql, dataKey, accountId, PLAN_CHANGE_EMAIL.preferenceId)
  return preference === null || !PLAN_CHANGE_EMAIL.disabledValues.some((value) => value === preference.text.trim().toLowerCase())
}
