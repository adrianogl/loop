import { randomBytes } from 'node:crypto'
import { beforeEach, describe, expect, it } from 'vitest'
import { open } from '../src/cipher.js'
import type { Sql } from '../src/db.js'
import { signState } from '../src/strava.js'
import { stravaCallbackRoute, stravaConnectRoute, stravaDescribeRoute, stravaRouteGpxRoute, stravaRunsRoute, stravaRunStreamsRoute, stravaStatusRoute } from '../src/stravaRoutes.js'
import { createAccountRoute } from '../src/routes.js'
import { accountIdFromAuthorization } from '../src/auth.js'
import type { StravaEnv } from '../src/types.js'
import { makeRequest, makeToken, migratedSql } from './helpers.js'

const token = makeToken(7)
const key = randomBytes(32)
const accountId = accountIdFromAuthorization(`Bearer ${token}`) ?? ''
const startTime = '2026-11-14T09:00:00.000Z'
const blockOne = 'VO2 máx | 5 × 1 km @ 3:48/km · nota 88\nvia https://training.aglv.dev'
const blockTwo = 'VO2 máx | 5 × 1 km @ 3:45/km · nota 90\nvia https://training.aglv.dev'
const legacyBlock = 'VO2 máx | 5 × 1 km @ 3:48/km · nota 88\nvia training.aglv.dev'

interface Fake {
  calls: { url: string; method: string; body: string }[]
  description: string | null
  runs: ({ id: number; distance: number; type: string; start_date: string } & Record<string, unknown>)[]
  tokenExpiresAt: number
  status: Record<string, number>
}

function stravaFake(): { fake: Fake; fetcher: typeof fetch } {
  const fake: Fake = {
    calls: [],
    description: null,
    runs: [{ id: 99, distance: 10050, type: 'Run', start_date: startTime }],
    tokenExpiresAt: 1_900_000_000,
    status: {},
  }
  const fetcher = (async (input: string | URL | Request, init: RequestInit = {}) => {
    const url = String(input)
    const method = init.method ?? 'GET'
    fake.calls.push({ url, method, body: String(init.body ?? '') })
    const forced = fake.status[`${method} ${new URL(url).pathname}`]
    if (forced !== undefined) {
      return new Response('{}', { status: forced })
    }
    if (url.endsWith('/oauth/token')) {
      const form = new URLSearchParams(String(init.body))
      const refreshed = form.get('grant_type') === 'refresh_token'
      return Response.json({
        access_token: refreshed ? 'acesso-novo' : 'acesso-1',
        refresh_token: refreshed ? 'renovar-novo' : 'renovar-1',
        expires_at: fake.tokenExpiresAt,
        athlete: { id: 4242, firstname: 'Adriano', lastname: 'G' },
      })
    }
    if (url.includes('/export_gpx')) {
      return new Response('<gpx><rte><name>Rota</name></rte></gpx>', { status: 200 })
    }
    if (url.startsWith('https://strava.app.link/redirect')) {
      return new Response(null, { status: 302, headers: { location: 'https://strava.app.link/second' } })
    }
    if (url.startsWith('https://strava.app.link/second')) {
      return new Response(null, { status: 302, headers: { location: 'https://www.strava.com/routes/3564996948083718362?share=1' } })
    }
    if (url.startsWith('https://strava.app.link/page')) {
      return new Response('<meta content="strava://routes/3564996948083718362">', { status: 200 })
    }
    if (url.endsWith('/oauth/deauthorize')) {
      return Response.json({})
    }
    if (url.includes('/streams')) {
      return Response.json({ time: { data: [0, 5] }, distance: { data: [0, 15] }, latlng: { data: [[-22.9, -46.9], [-22.9001, -46.9]] }, heartrate: { data: [120, 130] } })
    }
    if (url.includes('/athlete/activities')) {
      return Response.json(fake.runs.map((run) => ({ ...run, sport_type: run.type })))
    }
    if (method === 'PUT') {
      fake.description = (JSON.parse(String(init.body)) as { description: string }).description
      return Response.json({})
    }
    return Response.json({ id: 99, description: fake.description })
  }) as typeof fetch
  return { fake, fetcher }
}

let sql: Sql
let now: Date

function env(fetcher: typeof fetch, overrides: Partial<StravaEnv> = {}): StravaEnv {
  return { dataKey: key, fetcher, now: () => now, clientId: 'cid', clientSecret: 'csecret', ...overrides }
}

function callback(state: string, extra = 'code=abc&scope=read,activity:read_all,activity:write'): Request {
  return makeRequest('GET', `/api/v1/strava/callback?state=${encodeURIComponent(state)}&${extra}`)
}

async function connect(fetcher: typeof fetch): Promise<void> {
  await stravaCallbackRoute(callback(signState(key, accountId, now)), sql, env(fetcher))
}

function describe_(fetcher: typeof fetch, text = blockOne, extra: Record<string, unknown> = {}): Promise<Response> {
  const body = { activityId: 'a1', startTime, elapsedSeconds: 2700, distanceMeters: 10000, text, ...extra }
  return stravaDescribeRoute(makeRequest('POST', '/api/v1/strava/describe', { token, body: JSON.stringify(body) }), sql, env(fetcher))
}

beforeEach(async () => {
  sql = await migratedSql()
  now = new Date('2026-11-14T12:00:00.000Z')
  await createAccountRoute(makeRequest('POST', '/api/v1/account', { token }), sql)
})

describe('conectar ao Strava', () => {
  it('sem env responde 503', async () => {
    const { fetcher } = stravaFake()

    const response = await stravaConnectRoute(makeRequest('GET', '/api/v1/strava/connect', { token }), sql, env(fetcher, { clientId: undefined }))

    expect(response.status).toBe(503)
    expect(await response.json()).toEqual({ error: 'strava_not_configured' })
  })

  it('connect devolve a URL de autorização com escopos, redirect e state assinado', async () => {
    const { fetcher } = stravaFake()

    const response = await stravaConnectRoute(makeRequest('GET', '/api/v1/strava/connect', { token }), sql, env(fetcher))
    const url = new URL(((await response.json()) as { url: string }).url)

    expect(url.origin + url.pathname).toBe('https://www.strava.com/oauth/authorize')
    expect(url.searchParams.get('scope')).toBe('activity:read_all,activity:write')
    expect(url.searchParams.get('redirect_uri')).toBe('https://loop.aglv.dev/api/v1/strava/callback')
    expect(url.searchParams.get('approval_prompt')).toBe('auto')
    expect(url.searchParams.get('state')).toContain('.')
  })

  it('connect sem sessão responde 401', async () => {
    const { fetcher } = stravaFake()

    const response = await stravaConnectRoute(makeRequest('GET', '/api/v1/strava/connect'), sql, env(fetcher))

    expect(response.status).toBe(401)
  })

  it('callback com state válido troca o code, cifra os tokens e volta ao app', async () => {
    const { fake, fetcher } = stravaFake()

    const response = await stravaCallbackRoute(callback(signState(key, accountId, now)), sql, env(fetcher))
    const rows = await sql<{ access_token_enc: string; refresh_token_enc: string; athlete_name: string }>('select * from strava_links')

    expect(response.headers.get('location')).toBe('loop://strava?connected=1')
    expect(fake.calls[0]?.body).toContain('code=abc')
    expect(rows[0]?.athlete_name).toBe('Adriano G')
    expect(rows[0]?.access_token_enc).not.toContain('acesso-1')
    expect(rows[0]?.refresh_token_enc).not.toContain('renovar-1')
    expect(open(key, rows[0]?.access_token_enc ?? '', `strava-access:${accountId}`)).toBe('acesso-1')
    expect(open(key, rows[0]?.refresh_token_enc ?? '', `strava-refresh:${accountId}`)).toBe('renovar-1')
  })

  it('callback com state expirado, adulterado ou escopo faltando volta com erro e não grava', async () => {
    const { fetcher } = stravaFake()
    const state = signState(key, accountId, now)
    const later = new Date(now.getTime() + 11 * 60 * 1000)

    const expired = await stravaCallbackRoute(callback(state), sql, { ...env(fetcher), now: () => later })
    const forged = await stravaCallbackRoute(callback(`${state}x`), sql, env(fetcher))
    const scope = await stravaCallbackRoute(callback(state, 'code=abc&scope=read'), sql, env(fetcher))
    const denied = await stravaCallbackRoute(callback(state, 'error=access_denied'), sql, env(fetcher))

    expect(expired.headers.get('location')).toBe('loop://strava?error=invalid_state')
    expect(forged.headers.get('location')).toBe('loop://strava?error=invalid_state')
    expect(scope.headers.get('location')).toBe('loop://strava?error=scope')
    expect(denied.headers.get('location')).toBe('loop://strava?error=access_denied')
    expect(await sql('select 1 from strava_links')).toEqual([])
  })
})

describe('status, liga/desliga e desconectar', () => {
  it('lê o status, desliga e desconecta apagando tudo', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)

    const status = await stravaStatusRoute(makeRequest('GET', '/api/v1/strava', { token }), sql, env(fetcher))
    const off = await stravaStatusRoute(makeRequest('PATCH', '/api/v1/strava', { token, body: JSON.stringify({ enabled: false }) }), sql, env(fetcher))
    const removed = await stravaStatusRoute(makeRequest('DELETE', '/api/v1/strava', { token }), sql, env(fetcher))
    const after = await stravaStatusRoute(makeRequest('GET', '/api/v1/strava', { token }), sql, env(fetcher))

    expect(await status.json()).toMatchObject({ connected: true, athleteName: 'Adriano G', format: 'B', enabled: true })
    expect(await off.json()).toMatchObject({ enabled: false })
    expect(removed.status).toBe(204)
    expect(fake.calls.some((call) => call.url.endsWith('/oauth/deauthorize'))).toBe(true)
    expect(await sql('select 1 from strava_links')).toEqual([])
    expect(((await after.json()) as { connected: boolean }).connected).toBe(false)
  })
})

describe('renovar o token', () => {
  it('renova antes de expirar e guarda os tokens novos cifrados', async () => {
    const { fake, fetcher } = stravaFake()
    fake.tokenExpiresAt = Math.floor(now.getTime() / 1000) + 60
    await connect(fetcher)

    await describe_(fetcher)
    const refresh = fake.calls.find((call) => call.body.includes('grant_type=refresh_token'))
    const rows = await sql<{ access_token_enc: string }>('select access_token_enc from strava_links')

    expect(refresh?.body).toContain('refresh_token=renovar-1')
    expect(open(key, rows[0]?.access_token_enc ?? '', `strava-access:${accountId}`)).toBe('acesso-novo')
  })

  it('não renova com o token longe de expirar', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)

    await describe_(fetcher)

    expect(fake.calls.some((call) => call.body.includes('grant_type=refresh_token'))).toBe(false)
  })
})

describe('escrever o resumo', () => {
  it('anexa o bloco ao fim da descrição existente com linha em branco', async () => {
    const { fake, fetcher } = stravaFake()
    fake.description = 'Treino leve com a turma'
    await connect(fetcher)

    const response = await describe_(fetcher)

    expect(await response.json()).toEqual({ status: 'posted', stravaActivityId: 99 })
    expect(fake.description).toBe(`Treino leve com a turma\n\n${blockOne}`)
    expect(await sql('select * from strava_posts')).toHaveLength(1)
  })

  it('escreve direto quando a descrição está vazia', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)

    await describe_(fetcher)

    expect(fake.description).toBe(blockOne)
  })

  it('substitui só o bloco do loop quando ninguém editou', async () => {
    const { fake, fetcher } = stravaFake()
    fake.description = 'Treino leve'
    await connect(fetcher)
    await describe_(fetcher)
    fake.description = `${fake.description}\n\nobrigado, pessoal`

    const response = await describe_(fetcher, blockTwo)

    expect(await response.json()).toEqual({ status: 'updated', stravaActivityId: 99 })
    expect(fake.description).toBe(`Treino leve\n\n${blockTwo}\n\nobrigado, pessoal`)
  })

  it('troca o bloco antigo, sem link, pelo novo com link', async () => {
    const { fake, fetcher } = stravaFake()
    fake.description = 'Treino leve'
    await connect(fetcher)
    await describe_(fetcher, legacyBlock)
    fake.description = `${fake.description}\n\nobrigado, pessoal`

    const response = await describe_(fetcher, blockTwo)

    expect(await response.json()).toEqual({ status: 'updated', stravaActivityId: 99 })
    expect(fake.description).toBe(`Treino leve\n\n${blockTwo}\n\nobrigado, pessoal`)
  })

  it('não mexe quando o usuário editou o bloco', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)
    await describe_(fetcher)
    const edited = blockOne.replace('88', '99')
    fake.description = edited

    const response = await describe_(fetcher, blockTwo)

    expect(await response.json()).toEqual({ status: 'edited_by_user', stravaActivityId: 99 })
    expect(fake.description).toBe(edited)
  })

  it('reenviar o mesmo texto não escreve de novo', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)
    await describe_(fetcher)
    const before = fake.calls.filter((call) => call.method === 'PUT').length

    const response = await describe_(fetcher)

    expect(((await response.json()) as { status: string }).status).toBe('updated')
    expect(fake.calls.filter((call) => call.method === 'PUT')).toHaveLength(before)
  })

  it('responde not_found quando a atividade não chegou ou não bate com a distância e o tipo', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)
    fake.runs = [
      { id: 1, distance: 5000, type: 'Run', start_date: startTime },
      { id: 2, distance: 10000, type: 'Ride', start_date: startTime },
    ]

    const far = await describe_(fetcher)
    fake.runs = []
    const empty = await describe_(fetcher)

    expect(await far.json()).toEqual({ status: 'not_found' })
    expect(await empty.json()).toEqual({ status: 'not_found' })
  })

  it('consulta a janela de 15 minutos em volta do início', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)

    await describe_(fetcher)
    const list = new URL(fake.calls.find((call) => call.url.includes('/athlete/activities'))?.url ?? '')
    const start = Date.parse(startTime) / 1000

    expect(Number(list.searchParams.get('after'))).toBe(start - 900)
    expect(Number(list.searchParams.get('before'))).toBe(start + 900)
  })

  it('429 vira retry_later, desligado vira disabled e body inválido 400', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)
    fake.status['GET /api/v3/athlete/activities'] = 429

    const limited = await describe_(fetcher)
    const invalid = await describe_(fetcher, 'sem assinatura')
    await stravaStatusRoute(makeRequest('PATCH', '/api/v1/strava', { token, body: JSON.stringify({ enabled: false }) }), sql, env(fetcher))
    const disabled = await describe_(fetcher)

    expect(await limited.json()).toEqual({ status: 'retry_later' })
    expect(invalid.status).toBe(400)
    expect(await disabled.json()).toEqual({ status: 'disabled' })
  })
})

describe('corridas sem o relógio', () => {
  function runs(fetcher: typeof fetch, query = ''): Promise<Response> {
    return stravaRunsRoute(makeRequest('GET', `/api/v1/strava/runs${query}`, { token }), sql, env(fetcher))
  }

  it('lista só corrida que não veio do Garmin, com os dados do Strava', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)
    fake.runs = [
      { id: 1, distance: 18200, type: 'Run', start_date: '2026-09-12T10:05:00Z', start_date_local: '2026-09-12T07:05:00Z', name: 'Longão', moving_time: 5700, elapsed_time: 5900, total_elevation_gain: 120, average_heartrate: 148, max_heartrate: 165, has_heartrate: true, device_name: 'Strava iPhone App', start_latlng: [-22.9, -46.9] },
      { id: 2, distance: 10000, type: 'Run', start_date: '2026-09-14T23:53:00Z', device_name: 'Garmin Forerunner 965', external_id: 'garmin_ping_1' },
      { id: 3, distance: 8000, type: 'Run', start_date: '2026-07-07T22:00:00Z', external_id: 'garmin_push_9' },
      { id: 4, distance: 30000, type: 'Ride', start_date: '2026-08-01T10:00:00Z', device_name: 'Strava iPhone App' },
      { id: 5, distance: 6000, type: 'Run', start_date: '2026-06-01T10:00:00Z', has_heartrate: false, average_heartrate: 0, trainer: true },
    ]

    const response = await runs(fetcher)
    const listed = (await response.json()) as { runs: { id: number; hasGps: boolean; averageHeartRate: number | null; startDateLocal: string }[] }

    expect(response.status).toBe(200)
    expect(listed.runs.map((run) => run.id)).toEqual([5, 1])
    expect(listed.runs[1]).toMatchObject({ id: 1, hasGps: true, averageHeartRate: 148, startDateLocal: '2026-09-12T07:05:00Z' })
    expect(listed.runs[0]).toMatchObject({ id: 5, hasGps: false, averageHeartRate: null })
  })

  it('busca os últimos 12 meses por padrão e pagina até a página não vir cheia', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)
    fake.runs = []

    await runs(fetcher)
    const list = new URL(fake.calls.filter((call) => call.url.includes('/athlete/activities')).at(-1)?.url ?? '')

    expect(Number(list.searchParams.get('before'))).toBe(Math.floor(now.getTime() / 1000))
    expect(Number(list.searchParams.get('after'))).toBe(Math.floor(now.getTime() / 1000) - 365 * 86_400)
    expect(list.searchParams.get('page')).toBe('1')
  })

  it('recusa período inválido, sem conexão e limite do Strava', async () => {
    const { fake, fetcher } = stravaFake()
    const notConnected = await runs(fetcher)
    await connect(fetcher)
    const inverted = await runs(fetcher, '?after=2026-11-10T00:00:00Z&before=2026-11-01T00:00:00Z')
    const tooLong = await runs(fetcher, '?after=2024-01-01T00:00:00Z&before=2026-11-01T00:00:00Z')
    fake.status['GET /api/v3/athlete/activities'] = 429
    const limited = await runs(fetcher)

    expect(notConnected.status).toBe(409)
    expect(inverted.status).toBe(400)
    expect(tooLong.status).toBe(400)
    expect(await limited.json()).toEqual({ status: 'retry_later' })
  })
})

describe('séries da corrida do Strava', () => {
  function streams(fetcher: typeof fetch, query: string): Promise<Response> {
    return stravaRunStreamsRoute(makeRequest('GET', `/api/v1/strava/run-streams${query}`, { token }), sql, env(fetcher))
  }

  it('devolve as séries por tipo, com vazio no que o Strava não tem', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)

    const response = await streams(fetcher, '?id=11')
    const body = (await response.json()) as { streams: Record<string, unknown[]> }
    const call = fake.calls.find((item) => item.url.includes('/streams'))

    expect(response.status).toBe(200)
    expect(call?.url).toContain('/activities/11/streams?keys=time,distance,latlng,altitude,heartrate,cadence,velocity_smooth')
    expect(body.streams.time).toEqual([0, 5])
    expect(body.streams.heartrate).toEqual([120, 130])
    expect(body.streams.cadence).toEqual([])
  })

  it('recusa id inválido', async () => {
    const { fetcher } = stravaFake()
    await connect(fetcher)

    expect((await streams(fetcher, '?id=abc')).status).toBe(400)
  })
})

describe('GPX de rota do Strava', () => {
  const routeId = '3564996948083718362'
  const webLink = `https://www.strava.com/routes/${routeId}?utm_medium=web_embed&utm_source=route_embed&strava_deeplink_url=strava%3A%2F%2Froutes%2F${routeId}&_branch_match_id=1`

  function routeGpx(fetcher: typeof fetch, link: string): Promise<Response> {
    return stravaRouteGpxRoute(makeRequest('GET', `/api/v1/strava/route-gpx?link=${encodeURIComponent(link)}`, { token }), sql, env(fetcher))
  }

  it('baixa o GPX pelo link do site, sem perder precisão no id', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)

    const response = await routeGpx(fetcher, webLink)
    const call = fake.calls.find((item) => item.url.includes('/export_gpx'))

    expect(response.status).toBe(200)
    expect(response.headers.get('content-type')).toBe('application/gpx+xml')
    expect(await response.text()).toContain('<name>Rota</name>')
    expect(call?.url).toBe(`https://www.strava.com/api/v3/routes/${routeId}/export_gpx`)
  })

  it('aceita id puro, link do app e link sem esquema', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)

    for (const link of [routeId, `strava://routes/${routeId}`, `strava.com/routes/${routeId}`]) {
      expect((await routeGpx(fetcher, link)).status).toBe(200)
    }
    expect(fake.calls.filter((item) => item.url.includes('/export_gpx')).every((item) => item.url.includes(`/routes/${routeId}/`))).toBe(true)
  })

  it('segue o link curto pelos redirects e pela página', async () => {
    const { fetcher } = stravaFake()
    await connect(fetcher)

    expect((await routeGpx(fetcher, 'https://strava.app.link/redirect')).status).toBe(200)
    expect((await routeGpx(fetcher, 'https://strava.app.link/page')).status).toBe(200)
  })

  it('recusa link que não é de rota e não busca fora do Strava', async () => {
    const { fake, fetcher } = stravaFake()
    await connect(fetcher)
    const before = fake.calls.length

    for (const link of ['https://www.strava.com/activities/123', 'https://exemplo.com/routes/123', 'texto qualquer', '']) {
      const response = await routeGpx(fetcher, link)
      expect(response.status).toBe(400)
      expect(await response.json()).toEqual({ error: 'invalid_route_link' })
    }
    expect(fake.calls.length).toBe(before)
  })

  it('separa rota privada, sessão expirada e conta sem Strava', async () => {
    const { fake, fetcher } = stravaFake()
    const notConnected = await routeGpx(fetcher, routeId)
    await connect(fetcher)
    fake.status[`GET /api/v3/routes/${routeId}/export_gpx`] = 404
    const missing = await routeGpx(fetcher, routeId)
    fake.status[`GET /api/v3/routes/${routeId}/export_gpx`] = 403
    const privateRoute = await routeGpx(fetcher, routeId)
    fake.status[`GET /api/v3/routes/${routeId}/export_gpx`] = 401
    const expired = await routeGpx(fetcher, routeId)

    expect(notConnected.status).toBe(409)
    expect(await missing.json()).toEqual({ error: 'strava_route_unavailable' })
    expect(privateRoute.status).toBe(404)
    expect(await expired.json()).toEqual({ error: 'strava_session_expired' })
  })
})
