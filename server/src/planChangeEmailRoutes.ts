import { accountIdFromAuthorization } from './auth.js'
import type { Sql } from './db.js'
import { PLAN_CHANGE_EMAIL } from './planChangeEmailConstants.js'
import { planChangeEmailMail } from './planChangeEmailMail.js'
import { claimPlanChangeEmail, planChangeEmailEnabled, releasePlanChangeEmail } from './planChangeEmails.js'
import { parsePlanChangeEmail } from './planChangeEmailValidate.js'
import { findSession, userById } from './users.js'
import { weeklyEmailEnvFromProcess } from './weeklyEmailRoutes.js'
import type { WeeklyEmailEnv } from './weeklyEmail.types.js'

function json(status: number, body: unknown): Response {
  return Response.json(body, { status, headers: { 'cache-control': 'no-store' } })
}

function failure(status: number, error: string): Response {
  return json(status, { error })
}

async function readBody(request: Request): Promise<string | undefined> {
  const declared = Number(request.headers.get('content-length') ?? 0)
  if (declared > PLAN_CHANGE_EMAIL.maxBodyBytes) return undefined
  const text = await request.text()
  return Buffer.byteLength(text) > PLAN_CHANGE_EMAIL.maxBodyBytes ? undefined : text
}

export async function planChangeEmailRoute(request: Request, sql: Sql, env: WeeklyEmailEnv = weeklyEmailEnvFromProcess()): Promise<Response> {
  try {
    const hash = accountIdFromAuthorization(request.headers.get('authorization'))
    const session = hash === undefined ? undefined : await findSession(sql, hash, env.now())
    const found = session === undefined ? undefined : await userById(sql, session.userId)
    if (session === undefined || found === undefined) return failure(401, 'unauthorized')
    const text = await readBody(request)
    if (text === undefined) return failure(413, 'body_too_large')
    const parsed = parsePlanChangeEmail(text)
    if (!parsed.ok) return failure(400, parsed.error)
    if (!found.user.emailVerified) return json(200, { sent: false, reason: 'unverified' })
    if (!(await planChangeEmailEnabled(sql, env.dataKey, session.accountId))) return json(200, { sent: false, reason: 'disabled' })
    if (env.mailer === undefined) return failure(503, 'mail_unavailable')
    const { eventId } = parsed.value
    const claim = await claimPlanChangeEmail(sql, found.user.id, eventId, env.now())
    if (claim === 'already_sent') return json(200, { sent: false, reason: 'already_sent' })
    if (claim === 'rate_limited') return failure(429, 'rate_limited')
    try {
      await env.mailer.send({
        to: found.user.email,
        ...planChangeEmailMail(parsed.value, env.siteUrl),
        idempotencyKey: `${PLAN_CHANGE_EMAIL.idempotencyPrefix}-${found.user.id}-${eventId}`,
      })
    } catch (error) {
      await releasePlanChangeEmail(sql, found.user.id, eventId)
      console.error(JSON.stringify({ route: PLAN_CHANGE_EMAIL.route, error: error instanceof Error ? error.message : 'unknown' }))
      return failure(502, 'mail_failed')
    }
    return json(200, { sent: true })
  } catch (error) {
    console.error(JSON.stringify({ route: PLAN_CHANGE_EMAIL.route, error: error instanceof Error ? error.name : 'unknown' }))
    return failure(500, 'internal_error')
  }
}
