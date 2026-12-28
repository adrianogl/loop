import { accountIdFromAuthorization } from './auth.js'
import type { Sql } from './db.js'
import { SEND_LEASE } from './sendLeaseConstants.js'
import type { SendLeaseEnv } from './sendLease.types.js'
import { acquireSendLease, releaseSendLease, renewSendLease } from './sendLeases.js'
import { parseSendLease, parseSendLeaseTarget } from './sendLeaseValidate.js'
import { findSession } from './users.js'

function json(status: number, body: unknown): Response {
  return Response.json(body, { status, headers: { 'cache-control': 'no-store' } })
}

function failure(status: number, error: string): Response {
  return json(status, { error })
}

async function readBody(request: Request): Promise<string | undefined> {
  const declared = Number(request.headers.get('content-length') ?? 0)
  if (declared > SEND_LEASE.maxBodyBytes) return undefined
  const text = await request.text()
  return Buffer.byteLength(text) > SEND_LEASE.maxBodyBytes ? undefined : text
}

async function acquire(request: Request, sql: Sql, userId: string, now: Date): Promise<Response> {
  const text = await readBody(request)
  if (text === undefined) return failure(413, 'body_too_large')
  const parsed = parseSendLease(text)
  if (!parsed.ok) return failure(400, parsed.error)
  const reserve = parsed.value.renew ? renewSendLease : acquireSendLease
  return json(200, await reserve(sql, userId, parsed.value, now))
}

async function release(request: Request, sql: Sql, userId: string): Promise<Response> {
  const query = new URL(request.url).searchParams
  const parsed = parseSendLeaseTarget(query.get('name'), query.get('holder'))
  if (!parsed.ok) return failure(400, parsed.error)
  return json(200, { released: await releaseSendLease(sql, userId, parsed.value) })
}

export async function sendLeaseRoute(request: Request, sql: Sql, env: SendLeaseEnv = { now: () => new Date() }): Promise<Response> {
  try {
    const now = env.now()
    const hash = accountIdFromAuthorization(request.headers.get('authorization'))
    const session = hash === undefined ? undefined : await findSession(sql, hash, now)
    if (session === undefined) return failure(401, 'unauthorized')
    return request.method === 'DELETE' ? await release(request, sql, session.userId) : await acquire(request, sql, session.userId, now)
  } catch (error) {
    console.error(JSON.stringify({ route: SEND_LEASE.route, error: error instanceof Error ? error.name : 'unknown' }))
    return failure(500, 'internal_error')
  }
}
