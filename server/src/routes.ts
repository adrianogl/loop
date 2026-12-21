import { replaceMcpToken, revokeMcpToken } from './mcpTokens.js'
import { createAccount, deleteAccount } from './account.js'
import { accountExists, accountIdFromAuthorization, resolveAccountId } from './auth.js'
import {
  LOG_ACCOUNT_PREFIX_LENGTH,
  MAX_BODY_BYTES,
  UNLOGGED_STATUSES,
  WATCH_READINESS_ROUTE,
  WATCH_RUN_QUERY,
  WATCH_TOKEN_ROUTE,
  MCP_TOKEN_ROUTE,
  PHOTO_CONTENT_TYPE,
  PHOTO_MAX_BYTES,
  PHOTO_ROUTE,
} from './constants.js'
import { dataKeyFromEnv } from './cipher.js'
import { limitsFromEnv } from './limits.js'
import type { Sql } from './db.js'
import { pullChanges, pushRecords } from './merge.js'
import { deletePhoto, isJpeg, loadPhoto, savePhoto } from './photos.js'
import { clientIpHash } from './rateLimit.js'
import { hasPlain, openPlainRecords, sealPlainRecords } from './recordPayload.js'
import { recordRequest } from './requestLog.js'
import type { Limits } from './types.js'
import { parsePushBody, parseReadinessBody, parseSince, parseWatchTokenBody } from './validate.js'
import { readinessForWatchToken, replaceWatchToken, revokeWatchToken, saveReadiness } from './watch.js'

function json(status: number, body: unknown): Response {
  return Response.json(body, { status })
}

function failure(status: number, error: string): Response {
  return json(status, { error })
}

function noContent(): Response {
  return new Response(null, { status: 204 })
}

function uncached(status: number, body: unknown): Response {
  return Response.json(body, { status, headers: { 'cache-control': 'no-store' } })
}

function logFailure(route: string, accountId: string | undefined, error: unknown): void {
  const code = typeof error === 'object' && error !== null && 'code' in error ? String(error.code) : undefined
  console.error(
    JSON.stringify({
      route,
      account: accountId?.slice(0, LOG_ACCOUNT_PREFIX_LENGTH),
      error: error instanceof Error ? error.name : 'unknown',
      code,
    }),
  )
}

interface Outcome {
  response: Response
  recordCount?: number
}

async function handled(
  route: string,
  request: Request,
  sql: Sql,
  handle: (accountId: string) => Promise<Outcome>,
): Promise<Response> {
  let accountId: string | undefined
  let outcome: Outcome
  try {
    accountId = await resolveAccountId(sql, request.headers.get('authorization'), new Date())
  } catch (error) {
    logFailure(`${request.method} ${route}`, undefined, error)
    return failure(500, 'internal_error')
  }
  if (accountId === undefined) {
    outcome = { response: failure(401, 'unauthorized') }
  } else {
    try {
      outcome = await handle(accountId)
    } catch (error) {
      logFailure(`${request.method} ${route}`, accountId, error)
      outcome = { response: failure(500, 'internal_error') }
    }
  }
  if (accountId !== undefined && !UNLOGGED_STATUSES.includes(outcome.response.status)) {
    await recordRequest(sql, {
      method: request.method,
      route,
      status: outcome.response.status,
      recordCount: outcome.recordCount ?? null,
      accountPrefix: accountId.slice(0, LOG_ACCOUNT_PREFIX_LENGTH),
    })
  }
  return outcome.response
}

async function readBody(request: Request): Promise<string | undefined> {
  const declared = Number(request.headers.get('content-length') ?? 0)
  if (declared > MAX_BODY_BYTES) {
    return undefined
  }
  const text = await request.text()
  return Buffer.byteLength(text) > MAX_BODY_BYTES ? undefined : text
}

export function createAccountRoute(
  request: Request,
  sql: Sql,
  now: Date = new Date(),
  limits: Limits = limitsFromEnv(process.env),
): Promise<Response> {
  return handled('account', request, sql, async (accountId) => {
    const outcome = await createAccount(sql, accountId, clientIpHash(request.headers), now, limits.maxAccounts)
    if (outcome === 'rate_limited') {
      return { response: failure(429, 'rate_limited') }
    }
    return { response: outcome === 'created' ? json(201, { created: true }) : json(200, { created: false }) }
  })
}

export function deleteAccountRoute(request: Request, sql: Sql): Promise<Response> {
  return handled('account', request, sql, async (accountId) => ({
    response: (await deleteAccount(sql, accountId)) ? noContent() : failure(401, 'unauthorized'),
  }))
}

export function pullChangesRoute(request: Request, sql: Sql, dataKey: Buffer | undefined = dataKeyFromEnv(process.env)): Promise<Response> {
  return handled('changes', request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    const since = parseSince(new URL(request.url).searchParams.get('since'))
    if (since === undefined) {
      return { response: failure(400, 'invalid_since') }
    }
    const result = await pullChanges(sql, accountId, since)
    if (dataKey === undefined && result.records.some((item) => item.format === 'plain')) {
      return { response: failure(503, 'storage_unavailable') }
    }
    const records = openPlainRecords(result.records, dataKey, accountId)
    return { response: json(200, { ...result, records }), recordCount: records.length }
  })
}

export function pushChangesRoute(
  request: Request,
  sql: Sql,
  limits: Limits = limitsFromEnv(process.env),
  dataKey: Buffer | undefined = dataKeyFromEnv(process.env),
): Promise<Response> {
  return handled('changes', request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    const text = await readBody(request)
    if (text === undefined) {
      return { response: failure(413, 'body_too_large') }
    }
    const parsed = parsePushBody(text)
    if (!parsed.ok) {
      return { response: failure(400, parsed.error) }
    }
    if (dataKey === undefined && hasPlain(parsed.records)) {
      return { response: failure(503, 'storage_unavailable') }
    }
    const records = dataKey === undefined ? parsed.records : sealPlainRecords(parsed.records, dataKey, accountId)
    const outcome = await pushRecords(sql, accountId, records, limits.maxAccountBytes)
    if (outcome.status === 'quota_exceeded') {
      return { response: failure(413, 'quota_exceeded') }
    }
    return { response: json(200, outcome.result), recordCount: parsed.records.length }
  })
}

export function putWatchTokenRoute(request: Request, sql: Sql): Promise<Response> {
  return handled(WATCH_TOKEN_ROUTE, request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    const text = await readBody(request)
    if (text === undefined) {
      return { response: failure(413, 'body_too_large') }
    }
    const parsed = parseWatchTokenBody(text)
    if (!parsed.ok) {
      return { response: failure(400, parsed.error) }
    }
    const owned = await replaceWatchToken(sql, accountId, parsed.value)
    return { response: owned ? noContent() : failure(409, 'token_conflict') }
  })
}

export function putMcpTokenRoute(request: Request, sql: Sql): Promise<Response> {
  return handled(MCP_TOKEN_ROUTE, request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    const text = await readBody(request)
    if (text === undefined) {
      return { response: failure(413, 'body_too_large') }
    }
    const parsed = parseWatchTokenBody(text)
    if (!parsed.ok) {
      return { response: failure(400, parsed.error) }
    }
    const owned = await replaceMcpToken(sql, accountId, parsed.value)
    return { response: owned ? noContent() : failure(409, 'token_conflict') }
  })
}

export function deleteMcpTokenRoute(request: Request, sql: Sql): Promise<Response> {
  return handled(MCP_TOKEN_ROUTE, request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    await revokeMcpToken(sql, accountId)
    return { response: noContent() }
  })
}

export function deleteWatchTokenRoute(request: Request, sql: Sql): Promise<Response> {
  return handled(WATCH_TOKEN_ROUTE, request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    await revokeWatchToken(sql, accountId)
    return { response: noContent() }
  })
}

export function putWatchReadinessRoute(request: Request, sql: Sql, dataKey: Buffer | undefined = dataKeyFromEnv(process.env)): Promise<Response> {
  return handled(WATCH_READINESS_ROUTE, request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    const text = await readBody(request)
    if (text === undefined) {
      return { response: failure(413, 'body_too_large') }
    }
    const parsed = parseReadinessBody(text)
    if (!parsed.ok) {
      return { response: failure(400, parsed.error) }
    }
    if (dataKey === undefined) {
      return { response: failure(503, 'storage_unavailable') }
    }
    await saveReadiness(sql, dataKey, accountId, parsed.value)
    return { response: noContent() }
  })
}

export async function getWatchReadinessRoute(request: Request, sql: Sql, dataKey: Buffer | undefined = dataKeyFromEnv(process.env)): Promise<Response> {
  const tokenHash = accountIdFromAuthorization(request.headers.get('authorization'))
  if (tokenHash === undefined) {
    return uncached(401, { error: 'unauthorized' })
  }
  try {
    const lookup = await readinessForWatchToken(sql, tokenHash, dataKey, new URL(request.url).searchParams.get(WATCH_RUN_QUERY) === '1')
    if (lookup.status === 'unknown_token') {
      return uncached(401, { error: 'unauthorized' })
    }
    if (lookup.status === 'storage_unavailable') {
      return uncached(503, { error: 'storage_unavailable' })
    }
    return lookup.status === 'ok' ? uncached(200, lookup.readiness) : uncached(404, { error: 'no_readiness' })
  } catch (error) {
    logFailure(`GET ${WATCH_READINESS_ROUTE}`, undefined, error)
    return uncached(500, { error: 'internal_error' })
  }
}

async function readPhoto(request: Request): Promise<Uint8Array | undefined> {
  const declared = Number(request.headers.get('content-length') ?? 0)
  if (declared > PHOTO_MAX_BYTES) {
    return undefined
  }
  const bytes = new Uint8Array(await request.arrayBuffer())
  return bytes.byteLength > PHOTO_MAX_BYTES ? undefined : bytes
}

function isPhotoType(request: Request): boolean {
  return request.headers.get('content-type')?.split(';')[0]?.trim().toLowerCase() === PHOTO_CONTENT_TYPE
}

export function putPhotoRoute(request: Request, sql: Sql, dataKey: Buffer | undefined = dataKeyFromEnv(process.env)): Promise<Response> {
  return handled(PHOTO_ROUTE, request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    if (!isPhotoType(request)) {
      return { response: failure(415, 'invalid_photo_type') }
    }
    const bytes = await readPhoto(request)
    if (bytes === undefined) {
      return { response: failure(413, 'photo_too_large') }
    }
    if (!isJpeg(bytes)) {
      return { response: failure(400, 'invalid_photo') }
    }
    if (dataKey === undefined) {
      return { response: failure(503, 'storage_unavailable') }
    }
    await savePhoto(sql, dataKey, accountId, bytes)
    return { response: noContent() }
  })
}

export function getPhotoRoute(request: Request, sql: Sql, dataKey: Buffer | undefined = dataKeyFromEnv(process.env)): Promise<Response> {
  return handled(PHOTO_ROUTE, request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    if (dataKey === undefined) {
      return { response: failure(503, 'storage_unavailable') }
    }
    const photo = await loadPhoto(sql, dataKey, accountId)
    if (photo === undefined) {
      return { response: uncached(404, { error: 'no_photo' }) }
    }
    return {
      response: new Response(new Uint8Array(photo), {
        status: 200,
        headers: { 'content-type': PHOTO_CONTENT_TYPE, 'cache-control': 'private, no-store' },
      }),
    }
  })
}

export function deletePhotoRoute(request: Request, sql: Sql): Promise<Response> {
  return handled(PHOTO_ROUTE, request, sql, async (accountId) => {
    if (!(await accountExists(sql, accountId))) {
      return { response: failure(401, 'unauthorized') }
    }
    await deletePhoto(sql, accountId)
    return { response: noContent() }
  })
}
