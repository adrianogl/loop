import { randomBytes } from 'node:crypto'
import { beforeEach, describe, expect, it } from 'vitest'
import { dispatch } from '../src/apiRouter.js'
import type { Sql } from '../src/db.js'
import { writeBlob } from '../src/mcp/mcpStore.js'
import { changeDayLabel, planChangeEmailMail } from '../src/planChangeEmailMail.js'
import { planChangeEmailRoute } from '../src/planChangeEmailRoutes.js'
import { parsePlanChangeEmail } from '../src/planChangeEmailValidate.js'
import type { PlanChangeEmailInput } from '../src/planChangeEmail.types.js'
import type { Mail } from '../src/types.js'
import { createSession, createUser, markVerified } from '../src/users.js'
import type { WeeklyEmailEnv } from '../src/weeklyEmail.types.js'
import { makeRequest, migratedSql } from './helpers.js'

const EVENT_ID = '6f1c2b0a-8d4e-4c1a-9b2f-3e5d7a9c1b20'

function payload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    eventId: EVENT_ID,
    occurredAt: '2026-12-01T07:12:00-03:00',
    kind: 'signals',
    reason: 'HRV baixo três dias seguidos',
    planLabel: 'semana 3 de 14',
    changes: [
      {
        day: '2026-12-05',
        before: { title: 'Longão 20 km', summary: '5 × 4 km em blocos', km: 20, pace: '4:28–4:42/km' },
        after: { title: 'Longão 16 km', summary: 'contínuo', km: 16, pace: '4:50–5:04/km' },
      },
      { day: '2026-12-03', before: { title: 'VO2 9 km', summary: '5 × 1 km', km: 9, pace: null }, after: null },
      { day: '2026-12-04', before: null, after: { title: 'Rodagem 6 km', summary: null, km: 6.5, pace: null } },
    ],
    ...overrides,
  }
}

function input(overrides: Record<string, unknown> = {}): PlanChangeEmailInput {
  const parsed = parsePlanChangeEmail(JSON.stringify(payload(overrides)))
  if (!parsed.ok) throw new Error(parsed.error)
  return parsed.value
}

function withChange(change: Record<string, unknown>): Record<string, unknown> {
  return { changes: [{ day: '2026-12-05', before: { title: 'A' }, after: { title: 'B' }, ...change }] }
}

describe('validação do evento de mudança', () => {
  it('aceita o evento e ordena as mudanças por dia', () => {
    const value = input()

    expect(value.changes.map((change) => change.day)).toEqual(['2026-12-03', '2026-12-04', '2026-12-05'])
    expect(value.changes[1]?.after).toEqual({ title: 'Rodagem 6 km', summary: null, km: 6.5, pace: null })
  })

  it('campos opcionais ausentes contam como null', () => {
    const value = input({ planLabel: undefined, ...withChange({ before: { title: 'A' } }) })

    expect(value.planLabel).toBeNull()
    expect(value.changes[0]?.before).toEqual({ title: 'A', summary: null, km: null, pace: null })
  })

  it.each([
    ['não é JSON', '{', 'invalid_json'],
    ['array', '[]', 'invalid_json'],
  ])('recusa %s', (_name, text, error) => {
    expect(parsePlanChangeEmail(text)).toEqual({ ok: false, error })
  })

  it.each<[string, Record<string, unknown>, string]>([
    ['eventId fora de UUID', { eventId: 'abc' }, 'invalid_event_id'],
    ['eventId ausente', { eventId: undefined }, 'invalid_event_id'],
    ['occurredAt sem fuso', { occurredAt: '2026-12-01T07:12:00' }, 'invalid_occurred_at'],
    ['occurredAt impossível', { occurredAt: '2026-13-01T07:12:00Z' }, 'invalid_occurred_at'],
    ['kind desconhecido', { kind: 'outro' }, 'invalid_kind'],
    ['reason vazio', { reason: '  ' }, 'invalid_reason'],
    ['reason com CR', { reason: 'a\rBcc: x@y.z' }, 'invalid_reason'],
    ['reason com LF', { reason: 'a\nb' }, 'invalid_reason'],
    ['reason longo', { reason: 'a'.repeat(201) }, 'invalid_reason'],
    ['planLabel com quebra', { planLabel: 'semana\n3' }, 'invalid_plan_label'],
    ['planLabel longo', { planLabel: 'a'.repeat(61) }, 'invalid_plan_label'],
    ['changes vazio', { changes: [] }, 'invalid_changes'],
    ['changes ausente', { changes: undefined }, 'invalid_changes'],
    ['mais de 30 mudanças', { changes: Array.from({ length: 31 }, () => ({ day: '2026-12-05', before: null, after: { title: 'A' } })) }, 'invalid_changes'],
    ['dia inexistente', withChange({ day: '2026-02-30' }), 'invalid_changes'],
    ['dia fora do formato', withChange({ day: '5/12' }), 'invalid_changes'],
    ['antes e depois null', withChange({ before: null, after: null }), 'invalid_changes'],
    ['título com quebra', withChange({ after: { title: 'A\nB' } }), 'invalid_changes'],
    ['título longo', withChange({ after: { title: 'a'.repeat(81) } }), 'invalid_changes'],
    ['resumo longo', withChange({ after: { title: 'A', summary: 'a'.repeat(161) } }), 'invalid_changes'],
    ['km negativo', withChange({ after: { title: 'A', km: -1 } }), 'invalid_changes'],
    ['km texto', withChange({ after: { title: 'A', km: '10' } }), 'invalid_changes'],
    ['km acima do limite', withChange({ after: { title: 'A', km: 201 } }), 'invalid_changes'],
    ['pace com quebra', withChange({ after: { title: 'A', pace: '4:50\n' } }), 'invalid_changes'],
    ['treino não objeto', withChange({ after: 'Longão' }), 'invalid_changes'],
  ])('recusa %s', (_name, overrides, error) => {
    expect(parsePlanChangeEmail(JSON.stringify(payload(overrides)))).toEqual({ ok: false, error })
  })

  it('recusa km infinito', () => {
    const text = JSON.stringify(payload(withChange({ after: { title: 'A', km: 1 } }))).replace('"km":1', '"km":1e999')

    expect(parsePlanChangeEmail(text)).toEqual({ ok: false, error: 'invalid_changes' })
  })
})

describe('texto do e-mail de mudança', () => {
  it('monta o rótulo do dia', () => {
    expect(changeDayLabel('2026-12-05')).toBe('Sáb 5/12')
    expect(changeDayLabel('2026-11-30')).toBe('Seg 30/11')
  })

  it('assunto com o motivo e cabeçalho com tipo e plano', () => {
    const mail = planChangeEmailMail(input(), 'https://exemplo.dev')

    expect(mail.subject).toBe('Plano atualizado: HRV baixo três dias seguidos')
    expect(mail.html).toContain('Mudou terça, 1/12, às 07:12 · Sinais do corpo · semana 3 de 14')
    expect(mail.html).toContain('src="https://exemplo.dev/email-logo.png"')
    expect(mail.html).toContain('href="https://loop.aglv.dev/app/treinos"')
    expect(mail.html).toContain('Você › Avisos')
  })

  it('mostra antes riscado, depois em destaque, criado e removido', () => {
    const mail = planChangeEmailMail(input(), 'https://exemplo.dev')

    expect(mail.html).toMatch(/text-decoration:line-through">Longão 20 km/)
    expect(mail.html).toMatch(/font-weight:700">Longão 16 km/)
    expect(mail.html).toContain('contínuo · 4:50–5:04/km')
    expect(mail.html).toContain('>criado</span>')
    expect(mail.html).toContain('>removido</span>')
    expect(mail.html.indexOf('Qui 3/12')).toBeLessThan(mail.html.indexOf('Sáb 5/12'))
  })

  it('versão texto tem antes → depois, criado e removido', () => {
    const mail = planChangeEmailMail(input(), 'https://exemplo.dev')

    expect(mail.text).toContain('- Sáb 5/12: Longão 20 km (5 × 4 km em blocos · 4:28–4:42/km) → Longão 16 km (contínuo · 4:50–5:04/km)')
    expect(mail.text).toContain('- Qui 3/12: removido: VO2 9 km (5 × 1 km)')
    expect(mail.text).toContain('- Sex 4/12: criado: Rodagem 6 km (6,5 km)')
    expect(mail.text).toContain('Abrir os treinos no app: https://loop.aglv.dev/app/treinos')
  })

  it('plano novo tem assunto, título e data próprios', () => {
    const reason = 'Plano de 12 semanas para Performance: base, construção e específico. Os treinos de cada semana saem no fechamento da anterior.'
    const mail = planChangeEmailMail(input({ kind: 'newPlan', reason, planLabel: null }), 'https://exemplo.dev')

    expect(mail.subject).toBe('Plano novo: 12 semanas para Performance: base, construção e específico')
    expect(mail.html).toContain('Plano novo.<br>')
    expect(mail.html).toContain(reason)
    expect(mail.html).toContain('>Criado terça, 1/12, às 07:12</div>')
    expect(mail.html).not.toContain('Plano atualizado')
    expect(mail.text).toContain(`Plano novo. ${reason}`)
  })

  it('não repete a distância do título nem o ritmo que já está no resumo', () => {
    const after = { title: 'Rodagem 11 km', summary: '4:50–5:04/km', km: 11, pace: '4:50–5:04/km' }
    const mail = planChangeEmailMail(input(withChange({ before: null, after })), 'https://exemplo.dev')

    expect(mail.text).toContain('criado: Rodagem 11 km (4:50–5:04/km)')
    expect(mail.html).toContain('>4:50–5:04/km</span>')
  })

  it('mantém a distância que difere do título', () => {
    const after = { title: 'Rodagem 1 km', summary: null, km: 11, pace: null }

    expect(planChangeEmailMail(input(withChange({ after })), 'https://exemplo.dev').text).toContain('Rodagem 1 km (11 km)')
  })

  it('plano novo sem treinos anteriores mostra só a primeira semana, com o total', () => {
    const changes = [
      { day: '2026-12-28', before: null, after: { title: 'Rodagem 11 km', summary: '4:50–5:04/km', km: 11, pace: '4:50–5:04/km' } },
      { day: '2026-12-31', before: null, after: { title: 'Subidas 6,2 km', summary: null, km: 6.2, pace: null } },
    ]
    const mail = planChangeEmailMail(input({ kind: 'newPlan', planLabel: null, changes }), 'https://exemplo.dev')

    expect(mail.html).toContain('>Primeira semana</td>')
    expect(mail.html).toContain('>17,2 km</td>')
    for (const text of ['>Antes<', '>Depois<', '>criado<', 'O que mudou']) expect(mail.html).not.toContain(text)
    expect(mail.text).toContain('Primeira semana (17,2 km):\n- Seg 28/12: Rodagem 11 km (4:50–5:04/km)\n- Qui 31/12: Subidas 6,2 km')
  })

  it('plano novo que troca treinos mantém antes e depois', () => {
    const mail = planChangeEmailMail(input({ kind: 'newPlan' }), 'https://exemplo.dev')

    expect(mail.html).toContain('>Antes</td>')
    expect(mail.html).not.toContain('Primeira semana')
  })

  it('primeira semana sem distância em algum treino fica sem total', () => {
    const changes = [{ day: '2026-12-28', before: null, after: { title: 'Rodagem', summary: null, km: null, pace: null } }]
    const mail = planChangeEmailMail(input({ kind: 'newPlan', changes }), 'https://exemplo.dev')

    expect(mail.text).toContain('Primeira semana:\n- Seg 28/12: Rodagem')
  })

  it('escapa HTML dos campos do app', () => {
    const mail = planChangeEmailMail(
      input({ reason: '<b>x</b>', planLabel: '"a" & b', ...withChange({ before: { title: '<script>' }, after: { title: 'B', summary: '<i>y</i>' } }) }),
      'https://exemplo.dev',
    )

    expect(mail.html).not.toContain('<b>x</b>')
    expect(mail.html).not.toContain('<script>')
    expect(mail.html).not.toContain('<i>y</i>')
    expect(mail.html).toContain('&lt;b&gt;x&lt;/b&gt;')
    expect(mail.html).toContain('&lt;script&gt;')
    expect(mail.html).toContain('&amp; b')
  })
})

describe('POST /api/v1/plan-change-email', () => {
  let sql: Sql
  let sent: Mail[]
  let env: WeeklyEmailEnv
  let token: string
  let accountId: string
  let userId: string
  const now = new Date('2026-12-01T10:12:00.000Z')
  const dataKey = randomBytes(32)

  function post(body: unknown): Promise<Response> {
    return planChangeEmailRoute(makeRequest('POST', '/api/v1/plan-change-email', { token, body: typeof body === 'string' ? body : JSON.stringify(body) }), sql, env)
  }

  function eventId(index: number): string {
    return `6f1c2b0a-8d4e-4c1a-9b2f-${String(index).padStart(12, '0')}`
  }

  beforeEach(async () => {
    sql = await migratedSql()
    sent = []
    env = { mailer: { send: async (mail) => void sent.push(mail) }, dataKey, siteUrl: 'https://exemplo.dev', now: () => now }
    const created = await createUser(sql, { name: 'Atleta', email: 'atleta@exemplo.com', passwordHash: 'x', legacyAccountId: undefined, role: 'member' }, 10)
    if (created.status !== 'created') throw new Error(created.status)
    accountId = created.user.accountId
    userId = created.user.id
    await markVerified(sql, userId, [], now)
    token = await createSession(sql, created.user.id, 'iPhone', now)
  })

  it('envia ao e-mail da conta com a chave de idempotência do evento', async () => {
    const response = await post(payload())

    expect(response.status).toBe(200)
    expect(await response.json()).toEqual({ sent: true })
    expect(sent).toHaveLength(1)
    expect(sent[0]?.to).toBe('atleta@exemplo.com')
    expect(sent[0]?.subject).toBe('Plano atualizado: HRV baixo três dias seguidos')
    expect(sent[0]?.idempotencyKey).toBe(`plan-change-${userId}-${EVENT_ID}`)
  })

  it('o roteador atende a rota e exige sessão', async () => {
    const response = await dispatch(makeRequest('POST', '/api/v1/plan-change-email', { body: '{}' }), sql)

    expect(response.status).toBe(401)
  })

  it('não envia para e-mail sem confirmação e não grava o evento', async () => {
    await sql('update users set email_verified_at = null where id = $1', [userId])
    const response = await post(payload())

    expect(await response.json()).toEqual({ sent: false, reason: 'unverified' })
    expect(sent).toHaveLength(0)
    expect(await sql('select 1 from plan_change_emails')).toHaveLength(0)
  })

  it('manda uma vez por evento, mesmo com o UUID em maiúsculas', async () => {
    await post(payload())
    const again = await post(payload({ eventId: EVENT_ID.toUpperCase(), reason: 'outro motivo' }))
    const other = await post(payload({ eventId: eventId(1) }))

    expect(await again.json()).toEqual({ sent: false, reason: 'already_sent' })
    expect(await other.json()).toEqual({ sent: true })
    expect(sent).toHaveLength(2)
  })

  it('pedidos simultâneos do mesmo evento mandam um e-mail só', async () => {
    const bodies = await Promise.all([post(payload()), post(payload())].map(async (response) => (await response).json()))

    expect(bodies).toContainEqual({ sent: true })
    expect(bodies).toContainEqual({ sent: false, reason: 'already_sent' })
    expect(sent).toHaveLength(1)
  })

  it('libera o evento quando o envio falha', async () => {
    env = { ...env, mailer: { send: async () => { throw new Error('mail_failed_500') } } }
    const failed = await post(payload())
    env = { ...env, mailer: { send: async (mail) => void sent.push(mail) } }
    const retried = await post(payload())

    expect(failed.status).toBe(502)
    expect(await failed.json()).toEqual({ error: 'mail_failed' })
    expect(await retried.json()).toEqual({ sent: true })
  })

  it('limita a 12 envios em 24 h', async () => {
    const statuses = []
    for (let index = 0; index < 13; index += 1) statuses.push((await post(payload({ eventId: eventId(index) }))).status)

    expect(statuses.slice(0, 12).every((status) => status === 200)).toBe(true)
    expect(statuses[12]).toBe(429)
    expect(sent).toHaveLength(12)
  })

  it('volta a enviar depois de 24 h', async () => {
    await sql(`insert into plan_change_emails (user_id, event_id, sent_at)
      select $1, gen_random_uuid(), $2::timestamptz - interval '25 hours' from generate_series(1, 12)`, [userId, now.toISOString()])

    expect(await (await post(payload())).json()).toEqual({ sent: true })
  })

  it.each([['false'], ['0']])('respeita planChangeEmail = %s', async (value) => {
    await writeBlob(sql, dataKey, accountId, 'planChangeEmail', value, now)
    const response = await post(payload())

    expect(await response.json()).toEqual({ sent: false, reason: 'disabled' })
    expect(sent).toHaveLength(0)
  })

  it('a preferência do e-mail da semana não desliga este', async () => {
    await writeBlob(sql, dataKey, accountId, 'weeklyEmail', 'false', now)

    expect(await (await post(payload())).json()).toEqual({ sent: true })
  })

  it('sem mailer responde 503', async () => {
    env = { ...env, mailer: undefined }
    const response = await post(payload())

    expect(response.status).toBe(503)
    expect(await response.json()).toEqual({ error: 'mail_unavailable' })
  })

  it('recusa payload inválido com 400 e corpo grande com 413', async () => {
    const invalid = await post(payload({ kind: 'x' }))
    const large = await post(payload({ padding: 'a'.repeat(33 * 1024) }))

    expect(invalid.status).toBe(400)
    expect(await invalid.json()).toEqual({ error: 'invalid_kind' })
    expect(large.status).toBe(413)
    expect(sent).toHaveLength(0)
  })
})
