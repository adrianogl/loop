import { withAdmin } from './adminRoutes.js'
import { accountIdFromAuthorization } from './auth.js'
import { authEnvFromProcess } from './authRoutes.js'
import type { Sql } from './db.js'
import { GEMINI, NARRATIVE } from './narrativeConstants.js'
import { purchaseFromEnv } from './narrativeCredit.js'
import { claimNarrative, generateNarrative, settleNarrative } from './narratives.js'
import { narrativeSpending } from './narrativeSpending.js'
import { parseNarrative } from './narrativeValidate.js'
import type { NarrativeEnv, NarrativeResult } from './narrative.types.js'
import type { AuthEnv } from './types.js'
import { findSession } from './users.js'

function json(status: number, body: unknown): Response {
  return Response.json(body, { status, headers: { 'cache-control': 'no-store' } })
}

function failure(status: number, error: string): Response {
  return json(status, { error })
}

function narrativeEnvFromProcess(): NarrativeEnv {
  return { apiKey: process.env.GEMINI_API_KEY || undefined, fetcher: fetch, now: () => new Date(), timeoutMs: GEMINI.timeoutMs }
}

async function readBody(request: Request): Promise<string | undefined> {
  const declared = Number(request.headers.get('content-length') ?? 0)
  if (declared > NARRATIVE.maxBodyBytes) return undefined
  const text = await request.text()
  return Buffer.byteLength(text) > NARRATIVE.maxBodyBytes ? undefined : text
}

function logFailure(error: string): void {
  console.error(JSON.stringify({ route: NARRATIVE.route, error }))
}

async function settleOrKeepReserve(sql: Sql, id: string, result: NarrativeResult): Promise<void> {
  try {
    await settleNarrative(sql, id, result)
  } catch {
    logFailure('narrative_settle_failed')
  }
}

export async function narrativeRoute(request: Request, sql: Sql, env: NarrativeEnv = narrativeEnvFromProcess()): Promise<Response> {
  try {
    const hash = accountIdFromAuthorization(request.headers.get('authorization'))
    const session = hash === undefined ? undefined : await findSession(sql, hash, env.now())
    if (session === undefined) return failure(401, 'unauthorized')
    const text = await readBody(request)
    if (text === undefined) return failure(413, 'body_too_large')
    const parsed = parseNarrative(text)
    if (!parsed.ok) return failure(400, parsed.error)
    if (env.apiKey === undefined) return failure(503, 'narrative_unavailable')
    const claim = await claimNarrative(sql, session.accountId, env.now(), parsed.value.backfill, parsed.value.key)
    if (!claim.ok) return failure(claim.status, `narrative_${claim.reason}`)
    const result = await generateNarrative(env, env.apiKey, parsed.value)
    await settleOrKeepReserve(sql, claim.id, result)
    if (result.ok) return json(200, { ...result.output, model: GEMINI.model })
    logFailure(result.reason)
    return failure(502, 'narrative_failed')
  } catch (error) {
    logFailure(error instanceof Error ? error.name : 'unknown')
    return failure(500, 'internal_error')
  }
}

export function narrativeSpendingRoute(
  request: Request,
  sql: Sql,
  env: AuthEnv = authEnvFromProcess(),
  variables: NodeJS.ProcessEnv = process.env,
): Promise<Response> {
  return withAdmin(request, sql, env, async () => {
    const purchase = purchaseFromEnv(variables)
    if (!purchase.ok) logFailure(purchase.error)
    return json(200, await narrativeSpending(sql, env.now(), purchase.ok ? purchase.value : null))
  })
}
