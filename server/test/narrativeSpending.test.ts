import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { dispatch } from '../src/apiRouter.js'
import type { Sql } from '../src/db.js'
import type { NarrativeEnv } from '../src/narrative.types.js'
import { GEMINI, NARRATIVE } from '../src/narrativeConstants.js'
import { chargeFromUsage, WORST_CASE_CHARGE } from '../src/narrativeCost.js'
import { narrativePrompt } from '../src/narrativePrompt.js'
import { narrativeRoute, narrativeSpendingRoute } from '../src/narrativeRoutes.js'
import { creditExpiry } from '../src/narrativeCredit.js'
import { reservedForNewRuns } from '../src/narratives.js'
import { parseNarrative } from '../src/narrativeValidate.js'
import type { AuthEnv } from '../src/types.js'
import { createSession, createUser } from '../src/users.js'
import { confirmEmail, makeRequest, migratedSql } from './helpers.js'

const GENERATE = '/api/v1/narratives/generate'
const SPENDING = '/api/v1/narratives/spending'
const WORST = 116_736
const LIMIT = 3_200_000
const USAGE = { total_input_tokens: 1000, total_output_tokens: 200, total_thought_tokens: 800, total_tokens: 2000 }
const COST = 9000

function interaction(usage: unknown = USAGE, status = 'completed'): Response {
  const text = JSON.stringify({ summary: 'Resumo.' })
  return Response.json({ status, steps: [{ type: 'model_output', content: [{ type: 'text', text }] }], usage })
}

describe('gasto do Gemini', () => {
  let sql: Sql
  let now: Date
  let env: NarrativeEnv
  let authEnv: AuthEnv
  let admin: string
  let member: string
  let calls: number
  let keys = 0
  let variables: NodeJS.ProcessEnv
  let reply: (init: RequestInit) => Promise<Response>

  async function newAccount(email: string): Promise<string> {
    const created = await createUser(sql, { name: 'Atleta Teste', email, passwordHash: 'x', legacyAccountId: undefined, role: 'member' }, 50)
    if (created.status !== 'created') throw new Error(created.status)
    return createSession(sql, created.user.id, 'iPhone', now)
  }

  function post(extra: object = {}, token = admin): Promise<Response> {
    keys += 1
    const key = keys.toString(16).padStart(64, '0')
    return narrativeRoute(makeRequest('POST', GENERATE, { token, body: JSON.stringify({ kind: 'workout', key, facts: ['Ritmo 5:00/km'], blocks: [], ...extra }) }), sql, env)
  }

  const backfill = () => post({ backfill: true })

  function spending(token?: string): Promise<Response> {
    return narrativeSpendingRoute(makeRequest('GET', SPENDING, token === undefined ? {} : { token }), sql, authEnv, variables)
  }

  async function seed(day: string, costMicros: number, count = 1): Promise<void> {
    await sql(
      `insert into narrative_generations (day, cost_micros, outcome, estimated)
       select $1::date, $2::int, 'succeeded', false from generate_series(1, $3::int)`,
      [day, costMicros, count],
    )
  }

  const rows = () => sql('select outcome, input_tokens, output_tokens, cost_micros, estimated, backfill from narrative_generations order by id')

  async function acceptedInARow(attempts: number): Promise<number> {
    let accepted = 0
    for (let index = 0; index < attempts; index += 1) if ((await backfill()).status !== 429) accepted += 1
    return accepted
  }

  beforeEach(async () => {
    sql = await migratedSql()
    now = new Date('2026-12-10T15:00:00.000Z')
    calls = 0
    variables = {}
    reply = async () => interaction()
    env = {
      apiKey: 'chave-falsa',
      fetcher: async (_url, init) => {
        calls += 1
        return reply(init ?? {})
      },
      now: () => now,
      timeoutMs: 1000,
    }
    authEnv = { mailer: undefined, appUrl: 'https://site.test', now: () => now, maxAccounts: 50, adminEmails: ['admin@exemplo.com'] }
    admin = await newAccount('admin@exemplo.com')
    await confirmEmail(sql, 'admin@exemplo.com')
    member = await newAccount('membro@exemplo.com')
    vi.spyOn(console, 'error').mockImplementation(() => undefined)
  })

  afterEach(() => {
    vi.restoreAllMocks()
  })

  it('grava os tokens e o custo, com o raciocínio cobrado como saída', async () => {
    expect((await post()).status).toBe(200)
    expect(await rows()).toEqual([
      { outcome: 'succeeded', input_tokens: 1000, output_tokens: 1000, cost_micros: COST, estimated: false, backfill: false },
    ])
  })

  it.each<[string, unknown, object]>([
    ['usa o total quando ele é maior que a soma', { ...USAGE, total_tokens: 2100 }, { outputTokens: 1100, costMicros: 9750, estimated: false }],
    ['usa o total quando falta o raciocínio', { total_input_tokens: 1000, total_output_tokens: 200, total_tokens: 2000 }, { outputTokens: 1000, estimated: false }],
    ['arredonda o custo para cima', { total_input_tokens: 1, total_output_tokens: 0, total_thought_tokens: 0 }, { costMicros: 2 }],
    ['sem uso', undefined, WORST_CASE_CHARGE],
    ['sem raciocínio nem total', { total_input_tokens: 1000, total_output_tokens: 200 }, WORST_CASE_CHARGE],
    ['uso inválido', { ...USAGE, total_output_tokens: -1 }, WORST_CASE_CHARGE],
  ])('calcula a cobrança: %s', (_name, usage, expected) => {
    expect(chargeFromUsage(usage)).toMatchObject(expected)
  })

  it.each<[string, () => Promise<Response>, object]>([
    ['incompleta com uso', async () => interaction(USAGE, 'incomplete'), { cost_micros: COST, estimated: false }],
    ['fora do formato com uso', async () => Response.json({ status: 'completed', steps: [], usage: USAGE }), { cost_micros: COST, estimated: false }],
    ['incompleta sem uso', async () => interaction(null, 'incomplete'), { cost_micros: WORST, estimated: true }],
    ['resposta que não é JSON', async () => new Response('<html>'), { cost_micros: WORST, estimated: true }],
    ['queda de conexão', async () => Promise.reject(new TypeError('fetch failed')), { cost_micros: WORST, estimated: true }],
    ['erro HTTP 429', async () => Response.json({}, { status: 429 }), { cost_micros: 0, estimated: false }],
    ['erro HTTP 500', async () => Response.json({}, { status: 500 }), { cost_micros: 0, estimated: false }],
  ])('registra o custo da falha: %s', async (_name, answer, expected) => {
    reply = answer

    expect((await post()).status).toBe(502)
    expect(await rows()).toMatchObject([{ outcome: 'failed', ...expected }])
  })

  it('no timeout mantém o pior caso como estimado', async () => {
    env = { ...env, timeoutMs: 10 }
    reply = (init) => new Promise((_resolve, reject) => init.signal?.addEventListener('abort', () => reject(init.signal?.reason)))

    expect((await post()).status).toBe(502)
    expect(await rows()).toEqual([
      { outcome: 'failed', input_tokens: null, output_tokens: null, cost_micros: WORST, estimated: true, backfill: false },
    ])
  })

  it('entrega o texto e mantém a reserva quando a gravação do custo falha', async () => {
    const original = sql
    sql = Object.assign(((text, params) => (text.startsWith('update narrative') ? Promise.reject(new Error('banco')) : original(text, params))) as Sql, {
      transaction: original.transaction,
    })

    expect((await post()).status).toBe(200)
    expect(await rows()).toMatchObject([{ outcome: 'pending', cost_micros: WORST, estimated: true }])
  })

  it('o pior caso cobre o maior prompt possível', () => {
    const blocks = Array.from({ length: 20 }, (_, id) => ({ id: `${id}`, title: 'á'.repeat(80), facts: ['á'.repeat(100)] }))
    const base = { kind: 'workout', key: 'a'.repeat(64), facts: ['a'], blocks }
    const fill = (count: number) => ({ ...base, facts: Array(count).fill('á'.repeat(150)) })
    const count = Array.from({ length: 80 }, (_, index) => index + 1).findLast((size) => Buffer.byteLength(JSON.stringify(fill(size))) <= NARRATIVE.maxBodyBytes) ?? 0
    const body = JSON.stringify(fill(count))
    const parsed = parseNarrative(body)
    if (!parsed.ok) throw new Error(parsed.error)
    const prompt = narrativePrompt(parsed.value)
    const sent = Buffer.byteLength(prompt.instructions + prompt.input + JSON.stringify(prompt.schema))

    expect(sent - Buffer.byteLength(body) + NARRATIVE.maxBodyBytes).toBeLessThanOrEqual(GEMINI.maxInputTokens)
    expect(WORST_CASE_CHARGE.costMicros).toBe(WORST)
  })

  it('recusa quando o gasto mais o pior caso passa do teto', async () => {
    await seed('2026-12-01', LIMIT - WORST + 1)
    const over = await post()

    expect(over.status).toBe(429)
    expect(await over.json()).toEqual({ error: 'narrative_monthly_limit' })
    expect(calls).toBe(0)
  })

  it('aceita quando o gasto mais o pior caso fica igual ao teto', async () => {
    await seed('2026-12-01', LIMIT - WORST)

    expect((await post()).status).toBe(200)
  })

  it('pedidos simultâneos reservam o pior caso antes da resposta', async () => {
    await seed('2026-12-01', LIMIT - 2 * WORST)
    let release = (): void => undefined
    const gate = new Promise<void>((resolve) => (release = resolve))
    reply = async () => {
      await gate
      return interaction()
    }
    const pending = [post(), post({}, member), post({}, member)]
    const first = await Promise.race(pending)
    release()
    const statuses = (await Promise.all(pending)).map((response) => response.status)

    expect(first.status).toBe(429)
    expect(statuses.sort()).toEqual([200, 200, 429])
    expect(calls).toBe(2)
  })

  it('mostra o mês corrente e o histórico, sem dado de conta', async () => {
    await seed('2026-10-05', 100_000, 2)
    await seed('2026-11-30', 500_000)
    await post()
    reply = async () => new Response('<html>')
    await post()
    const response = await spending(admin)

    expect(response.status).toBe(200)
    expect(response.headers.get('cache-control')).toBe('no-store')
    expect(await response.json()).toEqual({
      month: '2026-12',
      spentUsd: 0.125736,
      limitUsd: 3.2,
      texts: 2,
      textLimit: 40,
      averageUsd: 0.062868,
      failed: 1,
      estimated: 1,
      history: [
        { month: '2026-11', spentUsd: 0.5, texts: 1 },
        { month: '2026-10', spentUsd: 0.2, texts: 2 },
      ],
      credit: null,
    })
  })

  it('mês sem geração vem zerado', async () => {
    expect(await (await spending(admin)).json()).toEqual({
      month: '2026-12', spentUsd: 0, limitUsd: 3.2, texts: 0, textLimit: 40, averageUsd: 0, failed: 0, estimated: 0, history: [], credit: null,
    })
  })

  it('só a conta administradora vê o gasto', async () => {
    const denied = await spending(member)
    const anonymous = await dispatch(makeRequest('GET', SPENDING), sql)

    expect(denied.status).toBe(403)
    expect(await denied.json()).toEqual({ error: 'forbidden' })
    expect(anonymous.status).toBe(401)
  })

  it('vira o mês à meia-noite do Pacífico e libera o teto', async () => {
    await seed('2026-12-01', LIMIT)
    now = new Date('2027-01-01T07:59:59Z')
    expect((await post()).status).toBe(429)
    expect(await (await spending(admin)).json()).toMatchObject({ month: '2026-12', spentUsd: 3.2 })

    now = new Date('2027-01-01T08:00:00Z')
    expect((await post()).status).toBe(200)
    expect(await (await spending(admin)).json()).toMatchObject({ month: '2027-01', spentUsd: 0.009, history: [{ month: '2026-12', spentUsd: 3.2, texts: 1 }] })
  })

  it('guarda os 12 meses anteriores e apaga o que passa disso', async () => {
    await seed('2025-11-30', 1000)
    await seed('2025-12-01', 1000)
    await post()

    expect((await (await spending(admin)).json()).history).toEqual([{ month: '2025-12', spentUsd: 0.001, texts: 1 }])
    expect(await rows()).toHaveLength(2)
  })

  describe('crédito comprado', () => {
    const credit = async () => (await (await spending(admin)).json()).credit
    const buy = (usd: string | undefined, date: string | undefined) => {
      variables = { GEMINI_CREDIT_USD: usd, GEMINI_CREDIT_DATE: date }
    }

    it('desconta só o que foi gasto a partir do dia da compra', async () => {
      buy('20.50', '2026-10-15')
      await seed('2026-10-14', 900_000)
      await seed('2026-10-15', 200_000)
      await seed('2026-12-01', 300_000)

      expect(await credit()).toEqual({ totalUsd: 20.5, remainingUsd: 20, expiresOn: '2027-10-15' })
    })

    it('nunca fica abaixo de zero', async () => {
      buy('1', '2026-10-15')
      await seed('2026-12-01', 1_500_000)

      expect(await credit()).toEqual({ totalUsd: 1, remainingUsd: 0, expiresOn: '2027-10-15' })
    })

    it('no último dia de validade ainda conta a geração do dia da compra', async () => {
      buy('5', '2026-10-15')
      await seed('2026-10-15', 1_000_000)
      now = new Date('2027-10-15T18:00:00Z')
      const [user] = await sql<{ id: string }>('select id from users where email = $1', ['admin@exemplo.com'])
      admin = await createSession(sql, user?.id ?? '', 'iPhone', now)
      await post()

      expect(await credit()).toMatchObject({ remainingUsd: 3.991, expiresOn: '2027-10-15' })
    })

    it('compra em 29 de fevereiro vence em 28', () => {
      expect(creditExpiry('2028-02-29')).toBe('2029-02-28')
      expect(creditExpiry('2027-02-28')).toBe('2028-02-28')
    })

    it.each<[string | undefined, string | undefined]>([[undefined, undefined], ['20', undefined], [undefined, '2026-10-15'], ['', '2026-10-15']])(
      'sem as duas variáveis não há crédito (%s, %s)',
      async (usd, date) => {
        buy(usd, date)
        const log = vi.spyOn(console, 'error').mockImplementation(() => undefined)

        expect(await credit()).toBeNull()
        expect(log).not.toHaveBeenCalled()
      },
    )

    it.each([['abc', '2026-10-15'], ['-5', '2026-10-15'], ['0', '2026-10-15'], ['20,50', '2026-10-15'], ['20', '15/10/2026'], ['20', '2026-02-30'], ['20', '2026-13-01']])(
      'variável inválida não quebra a rota (%s, %s)',
      async (usd, date) => {
        buy(usd, date)
        const log = vi.spyOn(console, 'error').mockImplementation(() => undefined)
        const response = await spending(admin)

        expect(response.status).toBe(200)
        expect((await response.json()).credit).toBeNull()
        expect(log.mock.calls).toEqual([[JSON.stringify({ route: 'narratives/generate', error: 'narrative_credit_invalid' })]])
      },
    )

    it('membro comum recebe 403 com o crédito configurado', async () => {
      buy('20', '2026-10-15')

      expect((await spending(member)).status).toBe(403)
    })

    it('o crédito não muda o teto do mês', async () => {
      buy('1000', '2026-10-15')
      await seed('2026-12-01', LIMIT)

      expect((await post()).status).toBe(429)
    })
  })

  describe('carga inicial', () => {
    it.each([
      ['2026-12-01', 27],
      ['2026-12-27', 5],
      ['2026-12-31', 1],
      ['2027-01-02', 26],
      ['2027-02-28', 1],
    ])('em %s reserva %i textos para corridas novas', (day, expected) => {
      expect(reservedForNewRuns(day)).toBe(expected)
    })

    it('no fim do mês aceita 35 seguidos e deixa 5 para corridas novas', async () => {
      now = new Date('2026-12-27T15:00:00Z')

      expect(await acceptedInARow(37)).toBe(35)
      const over = await backfill()
      expect(over.status).toBe(429)
      expect(await over.json()).toEqual({ error: 'narrative_backfill_limit' })
      expect((await post()).status).toBe(200)
    })

    it('no começo do mês aceita só o que sobra da reserva', async () => {
      now = new Date('2027-01-02T15:00:00Z')

      expect(await acceptedInARow(16)).toBe(14)
      expect((await post()).status).toBe(200)
    })

    it.each([
      ['2026-12-27T15:00:00Z', 22],
      ['2027-01-02T15:00:00Z', 1],
      ['2027-01-01T15:00:00Z', 0],
    ])('sem nenhum custo confirmado, em %s o dinheiro deixa passar %i', async (instant, expected) => {
      now = new Date(instant)
      reply = async () => new Response('<html>')

      expect(await acceptedInARow(expected + 2)).toBe(expected)
      expect((await post()).status).toBe(502)
    })

    it('não gasta nem respeita os limites do dia, mas entra no gasto', async () => {
      now = new Date('2026-12-27T15:00:00Z')
      expect(await acceptedInARow(4)).toBe(4)
      expect((await post()).status).toBe(200)
      expect((await post()).status).toBe(200)
      expect((await post()).status).toBe(429)
      expect((await backfill()).status).toBe(200)

      expect(await (await spending(admin)).json()).toMatchObject({ texts: 7, spentUsd: 0.063 })
    })

    it('backfill false é corrida nova', async () => {
      await post({ backfill: false })

      expect(await rows()).toMatchObject([{ backfill: false }])
    })

    it.each([['texto', 'true'], ['número', 1], ['nulo', null]])('recusa backfill como %s', async (_name, value) => {
      const response = await post({ backfill: value })

      expect(response.status).toBe(400)
      expect(await response.json()).toEqual({ error: 'invalid_backfill' })
      expect(await rows()).toHaveLength(0)
    })

    it('não manda o campo ao Gemini', async () => {
      now = new Date('2026-12-27T15:00:00Z')
      let sent = ''
      reply = async (init) => {
        sent = String(init.body)
        return interaction()
      }
      await backfill()

      expect(sent).not.toContain('backfill')
    })
  })
})
