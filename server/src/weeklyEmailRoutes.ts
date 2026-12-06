import { accountIdFromAuthorization } from './auth.js'
import { dataKeyFromEnv } from './cipher.js'
import type { Sql } from './db.js'
import { mailerFromEnv } from './mailer.js'
import { findSession, userById } from './users.js'
import { WEEKLY_EMAIL, WEEKLY_EMAIL_SITE_URL } from './weeklyEmailConstants.js'
import { weeklyEmailMail } from './weeklyEmailMail.js'
import { parseWeeklyEmail, payloadVersion, planWeekStart } from './weeklyEmailValidate.js'
import { claimWeeklyEmail, releaseWeeklyEmail, weeklyEmailEnabled } from './weeklyEmails.js'
import type { WeeklyEmailEnv } from './weeklyEmail.types.js'

function json(status: number, body: unknown): Response {
  return Response.json(body, { status, headers: { 'cache-control': 'no-store' } })
}

function failure(status: number, error: string): Response {
  return json(status, { error })
}

export function siteOrigin(appUrl: string | undefined): string {
  if (appUrl === undefined || appUrl === '') return WEEKLY_EMAIL_SITE_URL
  return URL.canParse(appUrl) ? new URL(appUrl).origin : WEEKLY_EMAIL_SITE_URL
}

export function weeklyEmailEnvFromProcess(): WeeklyEmailEnv {
  return { mailer: mailerFromEnv(process.env), dataKey: dataKeyFromEnv(process.env), siteUrl: siteOrigin(process.env.APP_URL), now: () => new Date() }
}

async function readBody(request: Request): Promise<string | undefined> {
  const declared = Number(request.headers.get('content-length') ?? 0)
  if (declared > WEEKLY_EMAIL.maxBodyBytesDetailed) return undefined
  const text = await request.text()
  const bytes = Buffer.byteLength(text)
  if (bytes > WEEKLY_EMAIL.maxBodyBytesDetailed) return undefined
  return bytes > WEEKLY_EMAIL.maxBodyBytes && payloadVersion(text) !== WEEKLY_EMAIL.versionDetailed ? undefined : text
}

export async function weeklyEmailRoute(request: Request, sql: Sql, env: WeeklyEmailEnv = weeklyEmailEnvFromProcess()): Promise<Response> {
  try {
    const hash = accountIdFromAuthorization(request.headers.get('authorization'))
    const session = hash === undefined ? undefined : await findSession(sql, hash, env.now())
    const found = session === undefined ? undefined : await userById(sql, session.userId)
    if (session === undefined || found === undefined) return failure(401, 'unauthorized')
    const text = await readBody(request)
    if (text === undefined) return failure(413, 'body_too_large')
    const parsed = parseWeeklyEmail(text)
    if (!parsed.ok) return failure(400, parsed.error)
    if (!found.user.emailVerified) return json(200, { sent: false, reason: 'unverified' })
    if (!(await weeklyEmailEnabled(sql, env.dataKey, session.accountId))) return json(200, { sent: false, reason: 'disabled' })
    if (env.mailer === undefined) return failure(503, 'mail_unavailable')
    const week = planWeekStart(parsed.value.weekStart)
    const claim = await claimWeeklyEmail(sql, found.user.id, week, env.now())
    if (claim === 'already_sent') return json(200, { sent: false, reason: 'already_sent' })
    if (claim === 'rate_limited') return failure(429, 'rate_limited')
    try {
      await env.mailer.send({
        to: found.user.email,
        ...weeklyEmailMail(parsed.value, env.siteUrl),
        idempotencyKey: `${WEEKLY_EMAIL.idempotencyPrefix}-${found.user.id}-${week}`,
      })
    } catch (error) {
      await releaseWeeklyEmail(sql, found.user.id, week)
      console.error(JSON.stringify({ route: WEEKLY_EMAIL.route, error: error instanceof Error ? error.message : 'unknown' }))
      return failure(502, 'mail_failed')
    }
    return json(200, { sent: true })
  } catch (error) {
    console.error(JSON.stringify({ route: WEEKLY_EMAIL.route, error: error instanceof Error ? error.name : 'unknown' }))
    return failure(500, 'internal_error')
  }
}
