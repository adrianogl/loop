import { randomBytes } from 'node:crypto'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { dispatch } from '../src/apiRouter.js'
import type { Sql } from '../src/db.js'
import { writeBlob } from '../src/mcp/mcpStore.js'
import type { Mail } from '../src/types.js'
import { createSession, createUser, markVerified } from '../src/users.js'
import { resendMailer } from '../src/mailer.js'
import { formatKm, weeklyEmailMail, weeklyEmailSubject } from '../src/weeklyEmailMail.js'
import { weeklyEmailRoute } from '../src/weeklyEmailRoutes.js'
import { parseWeeklyEmail } from '../src/weeklyEmailValidate.js'
import type { WeeklyEmailEnv, WeeklyEmailInput } from '../src/weeklyEmail.types.js'
import { makeRequest, makeToken, migratedSql } from './helpers.js'

function payload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    version: 1,
    weekStart: '2026-11-23',
    publishedAt: '2026-11-28T18:42:00-03:00',
    trigger: 'long',
    closed: {
      label: 'Semana 2 · 23 a 29/11',
      doneKm: 66.6,
      plannedKm: 68.0,
      percent: 97,
      runs: 6,
      plannedRuns: 6,
      quality: { done: 1, planned: 2 },
      long: { doneKm: 15.8, plannedKm: 20 },
      bestScore: 81,
      strength: 1,
    },
    analysis: 'Semana quase completa: faltaram 1,4 km do plano.',
    next: {
      label: 'Semana 3 · 30/11 a 5/12',
      totalKm: 70.0,
      phase: 'construção',
      reason: 'o longão repete a etapa 1 porque o de sábado não fechou.',
      days: [
        { day: '2026-11-30', weekday: 'Seg 30', run: 'Rodagem 8 km · 4:50–5:04/km', strength: ['MFIT'] },
        { day: '2026-12-03', weekday: 'Qui 3', run: null, strength: ['Core'] },
        { day: '2026-12-05', weekday: 'Sáb 5', run: 'Longão 20 km em blocos · 4:28–4:42/km', strength: [] },
      ],
    },
    watch: { count: 9, from: '2026-11-30', to: '2026-12-05' },
    appUrl: 'training://treinos',
    ...overrides,
  }
}

function input(overrides: Record<string, unknown> = {}): WeeklyEmailInput {
  const parsed = parseWeeklyEmail(JSON.stringify(payload(overrides)))
  if (!parsed.ok) throw new Error(parsed.error)
  return parsed.value
}

describe('validação do payload', () => {
  it('ignora appUrl e usa o link fixo do app', () => {
    const mail = weeklyEmailMail(input({ appUrl: 'javascript:alert(1)' }))
    const { appUrl: _appUrl, ...rest } = payload()

    expect(mail.html).toContain('href="training://treinos"')
    expect(mail.html).not.toContain('javascript:')
    expect(parseWeeklyEmail(JSON.stringify(rest)).ok).toBe(true)
  })

  it('aceita o contrato e trata campo ausente como null', () => {
    const { watch: _watch, ...rest } = payload()
    const parsed = parseWeeklyEmail(JSON.stringify({ ...rest, closed: { label: 'Semana 2', doneKm: 10, runs: 2, strength: 0 } }))

    expect(parsed.ok).toBe(true)
    if (parsed.ok) {
      expect(parsed.value.watch).toBeNull()
      expect(parsed.value.closed.plannedKm).toBeNull()
    }
  })

  it.each([
    ['json quebrado', '{', 'invalid_json'],
    ['versão', JSON.stringify(payload({ version: 2 })), 'invalid_version'],
    ['weekStart fora de segunda', JSON.stringify(payload({ weekStart: '2026-11-24' })), 'invalid_week_start'],
    ['weekStart inexistente', JSON.stringify(payload({ weekStart: '2026-02-30' })), 'invalid_week_start'],
    ['publishedAt sem fuso', JSON.stringify(payload({ publishedAt: '2026-11-28T18:42:00' })), 'invalid_published_at'],
    ['trigger', JSON.stringify(payload({ trigger: 'manual' })), 'invalid_trigger'],
    ['label longo', JSON.stringify(payload({ closed: { ...(payload().closed as object), label: 'x'.repeat(61) } })), 'invalid_closed'],
    ['km negativo', JSON.stringify(payload({ closed: { ...(payload().closed as object), doneKm: -1 } })), 'invalid_closed'],
    ['nota acima de 100', JSON.stringify(payload({ closed: { ...(payload().closed as object), bestScore: 101 } })), 'invalid_closed'],
    ['análise vazia', JSON.stringify(payload({ analysis: '  ' })), 'invalid_analysis'],
    ['análise longa', JSON.stringify(payload({ analysis: 'a'.repeat(4001) })), 'invalid_analysis'],
    ['mais de 8 dias', JSON.stringify(payload({ next: { ...(payload().next as object), days: Array(9).fill({ day: '2026-11-30', weekday: 'Seg', run: null, strength: [] }) } })), 'invalid_next'],
    ['força que não é texto', JSON.stringify(payload({ next: { ...(payload().next as object), days: [{ day: '2026-11-30', weekday: 'Seg', run: null, strength: [1] }] } })), 'invalid_next'],
    ['watch invertido', JSON.stringify(payload({ watch: { count: 1, from: '2026-12-05', to: '2026-11-30' } })), 'invalid_watch'],
    ['quebra de linha no label da semana fechada', JSON.stringify(payload({ closed: { ...(payload().closed as object), label: 'Semana 2\nBcc: x' } })), 'invalid_closed'],
    ['quebra de linha no label da próxima semana', JSON.stringify(payload({ next: { ...(payload().next as object), label: 'Semana 3\r' } })), 'invalid_next'],
  ])('recusa %s', (_name, body, error) => {
    expect(parseWeeklyEmail(body)).toEqual({ ok: false, error })
  })
})

describe('texto do e-mail', () => {
  it('formata km em pt-BR', () => {
    expect(formatKm(66.6)).toBe('66,6')
    expect(formatKm(68)).toBe('68')
    expect(formatKm(70.04)).toBe('70')
    expect(formatKm(1234.5)).toBe('1.234,5')
  })

  it('monta o assunto com planejado e relógio', () => {
    expect(weeklyEmailSubject(input())).toBe('Semana 2 fechada: 66,6 de 68 km · semana 3 no relógio')
  })

  it('monta o assunto sem planejado e sem relógio', () => {
    const closed = { ...(payload().closed as object), plannedKm: null, percent: null }
    expect(weeklyEmailSubject(input({ closed, watch: null }))).toBe('Semana 2 fechada: 66,6 km · semana 3 publicada')
  })

  it('html e texto trazem as mesmas partes do mock', () => {
    const mail = weeklyEmailMail(input())

    for (const part of ['Semana 2 fechada. A semana 3 já está no relógio.', 'Publicado sábado, 28/11, às 18:42, depois que o longão sincronizou.', '97% do planejado', 'Análise', 'Descanso', 'Por que mudou:', 'No relógio: 9 treinos de seg a sáb', 'Abrir a semana no app', 'Para desligar: Treinos › Plano › Relógio no app.']) {
      expect(mail.text).toContain(part)
      expect(mail.html).toContain(part)
    }
    expect(mail.html).toContain('href="training://treinos"')
    expect(mail.html).toContain('#9CC421')
    expect(mail.html).toContain('width="97%"')
    expect(mail.text).toContain('- 1 de 2 treinos fortes no alvo')
    expect(mail.text).toContain('- Seg 30: Rodagem 8 km · 4:50–5:04/km [MFIT]')
  })

  it('publicado pelo horário e sem relógio', () => {
    const mail = weeklyEmailMail(input({ trigger: 'time', publishedAt: '2026-11-28T20:00:00-03:00', watch: null }))

    expect(mail.text).toContain('Publicado sábado, 28/11, às 20:00, no horário de fechamento da semana.')
    expect(mail.text).toContain('A semana 3 foi publicada.')
    expect(mail.html).not.toContain('No relógio:')
  })

  it('escapa todo texto vindo do app', () => {
    const xss = '<script>x</script>'
    const next = { ...(payload().next as object), label: xss, phase: xss, reason: xss, days: [{ day: '2026-11-30', weekday: xss.slice(0, 12), run: xss, strength: [xss] }] }
    const mail = weeklyEmailMail(input({ analysis: xss, closed: { ...(payload().closed as object), label: xss }, next }))

    expect(mail.html).not.toContain('<script>')
    expect(mail.html).toContain('&lt;script&gt;')
  })
})

describe('resendMailer com idempotência', () => {
  it('manda Idempotency-Key só quando o e-mail tem chave', async () => {
    const fetcher = vi.fn(async () => new Response('{}', { status: 200 }))
    const mailer = resendMailer('key', 'a@b.c', fetcher as unknown as typeof fetch)
    await mailer.send({ to: 'x@y.z', subject: 's', text: 't', idempotencyKey: 'weekly-u-2026-11-23' })
    await mailer.send({ to: 'x@y.z', subject: 's', text: 't' })
    const calls = fetcher.mock.calls as unknown as [string, { headers: Record<string, string>; body: string }][]

    expect(calls[0]?.[1].headers['idempotency-key']).toBe('weekly-u-2026-11-23')
    expect(JSON.parse(calls[0]?.[1].body ?? '{}')).not.toHaveProperty('idempotencyKey')
    expect(calls[1]?.[1].headers).not.toHaveProperty('idempotency-key')
  })
})

describe('POST /api/v1/weekly-email', () => {
  let sql: Sql
  let sent: Mail[]
  let env: WeeklyEmailEnv
  let token: string
  let accountId: string
  let userId: string
  const now = new Date('2026-11-28T21:42:00.000Z')
  const dataKey = randomBytes(32)

  function post(body: unknown, bearer: string | null = token): Promise<Response> {
    const options = bearer === null ? { body: typeof body === 'string' ? body : JSON.stringify(body) } : { token: bearer, body: typeof body === 'string' ? body : JSON.stringify(body) }
    return weeklyEmailRoute(makeRequest('POST', '/api/v1/weekly-email', options), sql, env)
  }

  beforeEach(async () => {
    sql = await migratedSql()
    sent = []
    env = { mailer: { send: async (mail) => void sent.push(mail) }, dataKey, now: () => now }
    const created = await createUser(sql, { name: 'Atleta', email: 'atleta@exemplo.com', passwordHash: 'x', legacyAccountId: undefined, role: 'member' }, 10)
    if (created.status !== 'created') throw new Error(created.status)
    accountId = created.user.accountId
    userId = created.user.id
    await markVerified(sql, userId, now)
    token = await createSession(sql, created.user.id, 'iPhone', now)
  })

  it('envia ao e-mail da conta e responde sent', async () => {
    const response = await post(payload())

    expect(response.status).toBe(200)
    expect(await response.json()).toEqual({ sent: true })
    expect(sent).toHaveLength(1)
    expect(sent[0]?.to).toBe('atleta@exemplo.com')
    expect(sent[0]?.subject).toBe('Semana 2 fechada: 66,6 de 68 km · semana 3 no relógio')
  })

  it('não envia para e-mail sem confirmação e não grava a semana', async () => {
    await sql('update users set email_verified_at = null where id = $1', [userId])
    const response = await post(payload())
    const rows = await sql('select 1 from weekly_emails')

    expect(await response.json()).toEqual({ sent: false, reason: 'unverified' })
    expect(sent).toHaveLength(0)
    expect(rows).toHaveLength(0)
  })

  it('manda a chave de idempotência da semana', async () => {
    await post(payload())

    expect(sent[0]?.idempotencyKey).toBe(`weekly-${userId}-2026-11-23`)
  })

  it('o roteador atende a rota', async () => {
    const response = await dispatch(makeRequest('POST', '/api/v1/weekly-email', { body: '{}' }), sql)

    expect(response.status).toBe(401)
  })

  it('manda uma vez por semana fechada', async () => {
    await post(payload())
    const again = await post(payload({ analysis: 'outra análise' }))
    const otherWeek = await post(payload({ weekStart: '2026-11-30' }))

    expect(await again.json()).toEqual({ sent: false, reason: 'already_sent' })
    expect(await otherWeek.json()).toEqual({ sent: true })
    expect(sent).toHaveLength(2)
  })

  it('pedidos simultâneos da mesma semana mandam um e-mail só', async () => {
    const responses = await Promise.all([post(payload()), post(payload())])
    const bodies = await Promise.all(responses.map((response) => response.json()))

    expect(bodies).toContainEqual({ sent: true })
    expect(bodies).toContainEqual({ sent: false, reason: 'already_sent' })
    expect(sent).toHaveLength(1)
  })

  it('libera a semana quando o envio falha', async () => {
    env = { ...env, mailer: { send: async () => { throw new Error('mail_failed_500') } } }
    const failed = await post(payload())
    env = { ...env, mailer: { send: async (mail) => void sent.push(mail) } }
    const retried = await post(payload())

    expect(failed.status).toBe(502)
    expect(await failed.json()).toEqual({ error: 'mail_failed' })
    expect(await retried.json()).toEqual({ sent: true })
  })

  it('limita a 3 envios por dia', async () => {
    const weeks = ['2026-11-02', '2026-11-09', '2026-11-16', '2026-11-23']
    const statuses = []
    for (const weekStart of weeks) statuses.push((await post(payload({ weekStart }))).status)

    expect(statuses).toEqual([200, 200, 200, 429])
  })

  it.each([['false'], ['0']])('respeita weeklyEmail = %s', async (value) => {
    await writeBlob(sql, dataKey, accountId, 'weeklyEmail', value, now)
    const response = await post(payload())

    expect(await response.json()).toEqual({ sent: false, reason: 'disabled' })
    expect(sent).toHaveLength(0)
  })

  it('weeklyEmail = true envia', async () => {
    await writeBlob(sql, dataKey, accountId, 'weeklyEmail', 'true', now)

    expect(await (await post(payload())).json()).toEqual({ sent: true })
  })

  it('sem mailer responde 503', async () => {
    env = { ...env, mailer: undefined }
    const response = await post(payload())

    expect(response.status).toBe(503)
    expect(await response.json()).toEqual({ error: 'mail_unavailable' })
  })

  it('recusa payload inválido com 400 e corpo grande com 413', async () => {
    const invalid = await post(payload({ trigger: 'x' }))
    const large = await post(payload({ analysis: 'a'.repeat(40 * 1024) }))

    expect(invalid.status).toBe(400)
    expect(await invalid.json()).toEqual({ error: 'invalid_trigger' })
    expect(large.status).toBe(413)
    expect(sent).toHaveLength(0)
  })

  it('exige sessão de usuário', async () => {
    const anonymous = await post(payload(), null)
    const legacyKey = await post(payload(), makeToken(9))

    expect(anonymous.status).toBe(401)
    expect(legacyKey.status).toBe(401)
  })
})
