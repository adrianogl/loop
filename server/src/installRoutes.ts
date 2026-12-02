import { authEnvFromProcess } from './authRoutes.js'
import { INSTALL, MAX_BODY_BYTES } from './constants.js'
import type { Sql } from './db.js'
import { inviteByInstallCode, recordDownload } from './invites.js'
import { blobIpaStore } from './ipaStore.js'
import { clientIpHash } from './rateLimit.js'
import type { AuthEnv, IpaStore } from './types.js'
import { parseObject } from './validate.js'

function json(status: number, body: unknown): Response {
  return Response.json(body, { status, headers: { 'cache-control': 'no-store' } })
}

async function recentFailures(sql: Sql, ipHash: string, now: Date): Promise<number> {
  const rows = await sql<{ total: string | number }>('select count(*) as total from install_attempts where ip_hash = $1 and created_at > $2', [
    ipHash,
    new Date(now.getTime() - 3_600_000).toISOString(),
  ])
  return Number(rows[0]?.total ?? 0)
}

export async function installRoute(request: Request, sql: Sql, env: AuthEnv = authEnvFromProcess(), store: IpaStore = blobIpaStore()): Promise<Response> {
  try {
    const text = await request.text()
    const parsed = Buffer.byteLength(text) > MAX_BODY_BYTES ? undefined : parseObject(text)
    const value = parsed?.ok ? parsed.value : undefined
    const code = typeof value?.code === 'string' ? value.code : ''
    const now = env.now()
    const ipHash = clientIpHash(request.headers)
    if ((await recentFailures(sql, ipHash, now)) >= INSTALL.maxFailuresPerHour) return json(429, { error: 'rate_limited' })
    const invite = await inviteByInstallCode(sql, code)
    if (invite === undefined) {
      await sql('insert into install_attempts (ip_hash, created_at) values ($1, $2)', [ipHash, now.toISOString()])
      return json(404, { error: 'invalid_code' })
    }
    const file = await store.latest()
    if (file === undefined) return json(503, { error: 'ipa_unavailable' })
    const name = invite.name.split(/\s+/)[0] ?? invite.name
    if (value?.download !== true) return json(200, { name, version: file.version, bytes: file.bytes })
    const url = await store.signedUrl(file.pathname, now.getTime() + INSTALL.urlMinutes * 60_000)
    await recordDownload(sql, invite.id, now)
    return json(200, { name, version: file.version, bytes: file.bytes, url })
  } catch (error) {
    console.error(JSON.stringify({ route: 'install', error: error instanceof Error ? error.name : 'unknown' }))
    return json(500, { error: 'internal_error' })
  }
}
