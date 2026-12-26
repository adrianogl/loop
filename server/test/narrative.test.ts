import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { dispatch } from '../src/apiRouter.js'
import type { Sql } from '../src/db.js'
import type { NarrativeEnv } from '../src/narrative.types.js'
import { narrativeRoute } from '../src/narrativeRoutes.js'
import { quotaDay } from '../src/narratives.js'
import { createSession, createUser } from '../src/users.js'
import { makeRequest, makeToken, migratedSql } from './helpers.js'

const PATH = '/api/v1/narratives/generate'
const now = new Date('2026-12-10T15:00:00.000Z')
const KEY = 'a'.repeat(64)
const FACT = 'Ritmo médio 5:00/km'
const BLOCKS = [
  { id: 'bloco-a', title: 'Série 1', facts: ['Alvo 4:30/km', 'Feito 4:31/km'] },
  { id: 'bloco-b', title: 'Série 2', facts: ['Alvo 4:30/km', 'Feito 4:28/km'] },
]

function interaction(output: unknown, status = 'completed'): Response {
  const text = typeof output === 'string' ? output : JSON.stringify(output)
  return Response.json({
    status,
    steps: [
      { type: 'thought', signature: 'x' },
      { type: 'model_output', content: [{ type: 'text', text }] },
    ],
  })
}

describe('POST /api/v1/narratives/generate', () => {
  let sql: Sql
  let env: NarrativeEnv
  let token: string
  let accountId: string
  let keys = 0
  let calls: { url: string; init: RequestInit }[]
  let reply: (init: RequestInit) => Promise<Response>
  let logged: ReturnType<typeof vi.spyOn>

  async function newAccount(email: string): Promise<{ token: string; accountId: string }> {
    const created = await createUser(sql, { name: 'Atleta Teste', email, passwordHash: 'x', legacyAccountId: undefined, role: 'member' }, 50)
    if (created.status !== 'created') throw new Error(created.status)
    return { token: await createSession(sql, created.user.id, 'iPhone', now), accountId: created.user.accountId }
  }

  function nextKey(): string {
    keys += 1
    return keys.toString(16).padStart(64, '0')
  }

  function post(body: unknown = { kind: 'workout', facts: [FACT], blocks: [] }, as = token): Promise<Response> {
    const text = typeof body === 'string' ? body : JSON.stringify({ key: nextKey(), ...(body as object) })
    return narrativeRoute(makeRequest('POST', PATH, { token: as, body: text }), sql, env)
  }

  async function seed(count: number, account: string | null, day = '2026-12-10'): Promise<void> {
    await sql('insert into narrative_generations (day, account_id, cost_micros) select $1::date, $2::text, 0 from generate_series(1, $3::int)', [day, account, count])
  }

  async function used(): Promise<number> {
    return (await sql('select 1 from narrative_generations')).length
  }

  beforeEach(async () => {
    sql = await migratedSql()
    calls = []
    reply = async () => interaction({ summary: 'Você manteve 5:00/km.' })
    env = {
      apiKey: 'chave-falsa',
      fetcher: async (url, init) => {
        calls.push({ url: String(url), init: init ?? {} })
        return reply(init ?? {})
      },
      now: () => now,
      timeoutMs: 1000,
    }
    ;({ token, accountId } = await newAccount('atleta@exemplo.com'))
    logged = vi.spyOn(console, 'error').mockImplementation(() => undefined)
  })

  afterEach(() => {
    vi.restoreAllMocks()
  })

  it('gera o texto do treino sem blocos', async () => {
    const response = await post()

    expect(response.status).toBe(200)
    expect(response.headers.get('cache-control')).toBe('no-store')
    expect(await response.json()).toEqual({ summary: 'Você manteve 5:00/km.', blocks: [], model: 'gemini-helium' })
    expect(await used()).toBe(1)
  })

  it('devolve cada texto com o id do bloco, mesmo fora de ordem', async () => {
    reply = async () => interaction({ summary: 'Resumo.', blocks: [{ number: 2, text: 'Segundo.' }, { number: 1, text: 'Primeiro.' }] })
    const response = await post({ kind: 'workout', facts: [FACT], blocks: BLOCKS })

    expect(await response.json()).toEqual({
      summary: 'Resumo.',
      blocks: [{ id: 'bloco-a', text: 'Primeiro.' }, { id: 'bloco-b', text: 'Segundo.' }],
      model: 'gemini-helium',
    })
  })

  it('chama o Gemini sem ferramentas, sem armazenar e sem dado da conta', async () => {
    reply = async () => interaction({ summary: 'Resumo.', blocks: [{ number: 1, text: 'Primeiro.' }, { number: 2, text: 'Segundo.' }] })
    await post({ kind: 'workout', key: KEY, facts: [FACT], blocks: BLOCKS })

    const sent = String(calls[0]?.init.body)
    const body = JSON.parse(sent)
    expect(calls[0]?.url).toBe('https://generativelanguage.googleapis.com/v1beta/interactions')
    expect(new Headers(calls[0]?.init.headers).get('x-goog-api-key')).toBe('chave-falsa')
    expect(Object.keys(body).sort()).toEqual(['generation_config', 'input', 'model', 'response_format', 'store', 'system_instruction'])
    expect(body).toMatchObject({ model: 'gemini-helium', store: false, generation_config: { thinking_level: 'medium', max_output_tokens: 8192 } })
    expect(body.response_format).toMatchObject({ type: 'text', mime_type: 'application/json' })
    expect(body.system_instruction).not.toContain(FACT)
    expect(body.system_instruction).toContain('Escreva toda quantidade em algarismos')
    expect(body.system_instruction).toContain('Só atribua um ritmo ou uma FC à repetição ou ao km')
    expect(body.system_instruction).toContain('não prescreva ritmo, distância ou treino novo')
    expect(body.system_instruction).toContain('"summary": até 100 palavras')
    expect(body.system_instruction).toContain('Cada "text" tem até 70 palavras')
    expect(JSON.parse(body.input).facts).toEqual([FACT])
    for (const secret of [accountId, token, 'atleta@exemplo.com', 'Atleta Teste', 'bloco-a', 'chave-falsa', KEY]) expect(sent).not.toContain(secret)
  })

  it('sem blocos pede o resumo maior, com o ajuste de execução', async () => {
    await post()
    const { system_instruction: instructions } = JSON.parse(String(calls[0]?.init.body))

    expect(instructions).toContain('"summary": até 130 palavras')
    expect(instructions).toContain('um ajuste de execução para a próxima vez que fizer um treino assim')
    expect(instructions).not.toContain('"blocks"')
  })

  it('exige sessão de usuário', async () => {
    const missing = await dispatch(makeRequest('POST', PATH, { body: '{}' }), sql)
    const unknown = await post(undefined, makeToken(9))

    expect(missing.status).toBe(401)
    expect(unknown.status).toBe(401)
    expect(await unknown.json()).toEqual({ error: 'unauthorized' })
    expect(calls).toHaveLength(0)
  })

  it('sem chave responde 503 e não conta', async () => {
    env = { ...env, apiKey: undefined }
    const response = await post()

    expect(response.status).toBe(503)
    expect(await response.json()).toEqual({ error: 'narrative_unavailable' })
    expect(calls).toHaveLength(0)
    expect(await used()).toBe(0)
  })

  it('para no limite do dia somando todas as contas', async () => {
    await seed(2, null)
    const last = await post()
    const over = await post()

    expect(last.status).toBe(200)
    expect(over.status).toBe(429)
    expect(await over.json()).toEqual({ error: 'narrative_daily_limit' })
    expect(calls).toHaveLength(1)
  })

  it('limita cada conta sem travar as outras', async () => {
    await seed(2, accountId)
    const other = await newAccount('outra@exemplo.com')
    const over = await post()

    expect(over.status).toBe(429)
    expect(await over.json()).toEqual({ error: 'narrative_account_limit' })
    expect((await post(undefined, other.token)).status).toBe(200)
  })

  it('pedidos simultâneos não passam do limite', async () => {
    await seed(1, null)
    const statuses = (await Promise.all([post(), post(), post(), post()])).map((response) => response.status)

    expect(statuses.filter((status) => status === 200)).toHaveLength(2)
    expect(statuses.filter((status) => status === 429)).toHaveLength(2)
    expect(calls).toHaveLength(2)
  })

  it('apagar a conta não devolve gerações ao limite do dia', async () => {
    await seed(3, accountId)
    await sql('delete from accounts where id = $1', [accountId])

    expect(await used()).toBe(3)
  })

  it('para no limite do mês mesmo com o dia livre', async () => {
    await seed(39, null, '2026-12-01')
    const last = await post()
    const over = await post()

    expect(last.status).toBe(200)
    expect(over.status).toBe(429)
    expect(await over.json()).toEqual({ error: 'narrative_monthly_limit' })
    expect(calls).toHaveLength(1)
  })

  it('zera o mês na virada e guarda o mês anterior', async () => {
    await seed(40, null, '2026-11-30')

    expect((await post()).status).toBe(200)
    expect(await used()).toBe(41)
  })

  it('zera o dia à meia-noite do Pacífico', async () => {
    await seed(3, null, '2026-12-09')

    expect(quotaDay(new Date('2026-12-10T07:59:59Z'))).toBe('2026-12-09')
    expect(quotaDay(new Date('2026-12-10T08:00:00Z'))).toBe('2026-12-10')
    expect(quotaDay(new Date('2026-07-10T07:00:00Z'))).toBe('2026-07-10')
    expect((await post()).status).toBe(200)
    expect(await used()).toBe(4)
  })

  it.each<[string, () => Response]>([
    ['erro do provedor', () => Response.json({ error: { message: FACT } }, { status: 500 })],
    ['limite do provedor', () => Response.json({}, { status: 429 })],
    ['corpo que não é JSON', () => new Response('<html>')],
    ['geração incompleta', () => interaction({ summary: 'Resumo.' }, 'incomplete')],
    ['texto que não é JSON', () => interaction(`Resumo: ${FACT}`)],
    ['sem summary', () => interaction({ blocks: [] })],
    ['summary vazio', () => interaction({ summary: ' ', blocks: [] })],
    ['summary longo demais', () => interaction({ summary: 'a'.repeat(1501), blocks: [] })],
    ['bloco faltando', () => interaction({ summary: 'Resumo.', blocks: [{ number: 1, text: 'Primeiro.' }] })],
    ['bloco repetido', () => interaction({ summary: 'Resumo.', blocks: [{ number: 1, text: 'A.' }, { number: 1, text: 'B.' }] })],
  ])('responde 502 com %s, conta a tentativa e não loga o conteúdo', async (_name, response) => {
    reply = async () => response()
    const failed = await post({ kind: 'workout', facts: [FACT], blocks: BLOCKS })

    expect(failed.status).toBe(502)
    expect(await failed.json()).toEqual({ error: 'narrative_failed' })
    expect(await used()).toBe(1)
    expect(logged).toHaveBeenCalledTimes(1)
    expect(JSON.stringify(logged.mock.calls)).not.toContain('5:00')
  })

  it('loga o status e os tokens da geração incompleta', async () => {
    reply = async () => interaction({ summary: 'Resumo.' }, 'incomplete')
    await post()

    expect(String(logged.mock.calls[0]?.[0])).toMatch(/gemini_incomplete output_tokens=(\d+|desconhecido)/)
  })

  it('responde 502 quando o Gemini passa do tempo', async () => {
    env = { ...env, timeoutMs: 10 }
    reply = (init) => new Promise((_resolve, reject) => init.signal?.addEventListener('abort', () => reject(init.signal?.reason)))
    const response = await post()

    expect(response.status).toBe(502)
    expect(await used()).toBe(1)
    expect(String(logged.mock.calls[0]?.[0])).toContain('TimeoutError')
  })

  it.each<[string, unknown, string]>([
    ['JSON quebrado', '{', 'invalid_json'],
    ['kind desconhecido', { kind: 'week', facts: [FACT], blocks: [] }, 'invalid_kind'],
    ['key ausente', { kind: 'workout', key: undefined, facts: [FACT], blocks: [] }, 'invalid_key'],
    ['key curta', { kind: 'workout', key: 'a'.repeat(63), facts: [FACT], blocks: [] }, 'invalid_key'],
    ['key em maiúsculas', { kind: 'workout', key: 'A'.repeat(64), facts: [FACT], blocks: [] }, 'invalid_key'],
    ['key com quebra de linha', { kind: 'workout', key: `${KEY}\n`, facts: [FACT], blocks: [] }, 'invalid_key'],
    ['sem fatos', { kind: 'workout', facts: [], blocks: [] }, 'invalid_facts'],
    ['fatos demais', { kind: 'workout', facts: Array(81).fill('a'), blocks: [] }, 'invalid_facts'],
    ['fato longo', { kind: 'workout', facts: ['a'.repeat(241)], blocks: [] }, 'invalid_facts'],
    ['fato com quebra de linha', { kind: 'workout', facts: ['a\nb'], blocks: [] }, 'invalid_facts'],
    ['blocks ausente', { kind: 'workout', facts: [FACT] }, 'invalid_blocks'],
    ['blocos demais', { kind: 'workout', facts: [FACT], blocks: Array.from({ length: 21 }, (_, id) => ({ id: `${id}`, title: 'A', facts: ['a'] })) }, 'invalid_blocks'],
    ['id repetido', { kind: 'workout', facts: [FACT], blocks: [BLOCKS[0], BLOCKS[0]] }, 'invalid_blocks'],
    ['bloco sem fatos', { kind: 'workout', facts: [FACT], blocks: [{ id: 'a', title: 'A', facts: [] }] }, 'invalid_blocks'],
    ['fatos demais no bloco', { kind: 'workout', facts: [FACT], blocks: [{ id: 'a', title: 'A', facts: Array(21).fill('a') }] }, 'invalid_blocks'],
  ])('recusa %s', async (_name, body, error) => {
    const response = await post(body)

    expect(response.status).toBe(400)
    expect(await response.json()).toEqual({ error })
    expect(calls).toHaveLength(0)
    expect(await used()).toBe(0)
  })

  const sameRun = { kind: 'workout', key: KEY, facts: [FACT], blocks: [] }

  function minutesLater(minutes: number): void {
    env = { ...env, now: () => new Date(now.getTime() + minutes * 60_000) }
  }

  it('recusa a mesma corrida enquanto a primeira geração está pendente', async () => {
    let release = (): void => undefined
    let started = (): void => undefined
    const running = new Promise<void>((resolve) => (started = resolve))
    reply = async () => {
      started()
      await new Promise<void>((resolve) => (release = resolve))
      return interaction({ summary: 'Resumo.' })
    }
    const first = post(sameRun)
    await running
    const second = await post(sameRun)
    release()

    expect(second.status).toBe(409)
    expect(await second.json()).toEqual({ error: 'narrative_in_progress' })
    expect((await first).status).toBe(200)
    expect(calls).toHaveLength(1)
    expect(await used()).toBe(1)
  })

  it('segura a mesma corrida por 10 minutos e para na segunda geração, mesmo em outro mês', async () => {
    expect((await post(sameRun)).status).toBe(200)
    minutesLater(9)
    expect(await (await post(sameRun)).json()).toEqual({ error: 'narrative_in_progress' })
    minutesLater(11)
    expect((await post(sameRun)).status).toBe(200)
    minutesLater(60 * 24 * 40)
    const third = await post(sameRun)

    expect(third.status).toBe(409)
    expect(await third.json()).toEqual({ error: 'narrative_already_generated' })
    expect(calls).toHaveLength(2)
    expect(await used()).toBe(2)
  })

  it('geração que falhou libera a segunda na hora, e não há terceira', async () => {
    reply = async () => Response.json({}, { status: 500 })

    expect((await post(sameRun)).status).toBe(502)
    expect((await post(sameRun)).status).toBe(502)
    expect(await (await post(sameRun)).json()).toEqual({ error: 'narrative_already_generated' })
    expect(await used()).toBe(2)
  })

  it('a mesma chave em outra conta não é afetada', async () => {
    const other = await newAccount('outra@exemplo.com')

    expect((await post(sameRun)).status).toBe(200)
    expect((await post(sameRun, other.token)).status).toBe(200)
  })

  it('a recusa da corrida vem antes dos limites e vale para corrida antiga', async () => {
    await post(sameRun)
    await seed(40, null)

    expect(await (await post(sameRun)).json()).toEqual({ error: 'narrative_in_progress' })
    expect(await (await post({ ...sameRun, backfill: true })).json()).toEqual({ error: 'narrative_in_progress' })
    expect(await (await post()).json()).toEqual({ error: 'narrative_monthly_limit' })
  })

  it('recusa corpo acima de 32 KB', async () => {
    const response = await post({ kind: 'workout', facts: [FACT], blocks: [], padding: 'a'.repeat(33 * 1024) })

    expect(response.status).toBe(413)
    expect(await response.json()).toEqual({ error: 'body_too_large' })
    expect(calls).toHaveLength(0)
  })
})
