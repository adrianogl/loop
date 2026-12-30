import { randomBytes } from 'node:crypto'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { dispatch } from '../src/apiRouter.js'
import type { Sql } from '../src/db.js'
import { writeBlob } from '../src/mcp/mcpStore.js'
import type { Mail } from '../src/types.js'
import { escapeHtml } from '../src/mailTemplates.js'
import { createSession, createUser, markVerified } from '../src/users.js'
import { resendMailer } from '../src/mailer.js'
import { formatKm, weeklyEmailMail, weeklyEmailSubject } from '../src/weeklyEmailMail.js'
import { siteOrigin, weeklyEmailRoute } from '../src/weeklyEmailRoutes.js'
import { parseWeeklyEmail, planWeekStart } from '../src/weeklyEmailValidate.js'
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
    appUrl: 'https://loop.aglv.dev/app/treinos',
    ...overrides,
  }
}

function input(overrides: Record<string, unknown> = {}): WeeklyEmailInput {
  const parsed = parseWeeklyEmail(JSON.stringify(payload(overrides)))
  if (!parsed.ok) throw new Error(parsed.error)
  return parsed.value
}

function payloadV2(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  const { days: _days, ...nextV1 } = payload().next as Record<string, unknown>
  return {
    ...payload(),
    version: 2,
    publishedAt: '2026-11-30T15:32:00-03:00',
    trigger: 'time',
    closed: {
      ...(payload().closed as object),
      label: 'Semana 2 de 14 · 23 a 29/11',
      percent: 98,
      quality: { done: 2, planned: 2 },
      days: [
        { day: '2026-11-23', weekday: 'Seg 23', planned: { title: 'Rodagem 12 km', detail: '4:50–5:04' }, done: { title: '12,3 km · 5:08', detail: 'FC 155' }, score: 95, status: 'done' },
        { day: '2026-11-24', weekday: 'Ter 24', planned: { title: 'Tempo 9 km', detail: 'bloco 4:16–4:22' }, done: { title: '9,0 km · 4:33', detail: 'FC 158' }, score: 88, status: 'done' },
        { day: '2026-11-25', weekday: 'Qua 25', planned: { title: 'Rodagem 10 km', detail: '4:50–5:04' }, done: { title: '10,0 km · 5:01', detail: 'FC 148' }, score: 90, status: 'done' },
        { day: '2026-11-26', weekday: 'Qui 26', planned: { title: 'VO2 9 km', detail: '5 × 1 km 3:50–3:56' }, done: { title: '9,4 km · tiros 3:53', detail: 'FC máx 186' }, score: 86, status: 'done' },
        { day: '2026-11-27', weekday: 'Sex 27', planned: { title: 'Rodagem 10 km', detail: '4:50–5:04' }, done: { title: '10,1 km · 4:58', detail: 'FC 152' }, score: 89, status: 'done' },
        { day: '2026-11-28', weekday: 'Sáb 28', planned: { title: 'Longão 20 km', detail: '5 × 4 km 4:28–4:42' }, done: { title: '15,8 km · 5:01', detail: 'parou no km 15,8 · 25 °C' }, score: 81, status: 'partial' },
        { day: '2026-11-29', weekday: 'Dom 29', planned: null, done: null, score: null, status: 'off' },
      ],
      strengthDays: [
        { day: '2026-11-23', weekday: 'Seg 23', source: 'MFIT', title: 'Superiores', done: '49 min · FC 95' },
        { day: '2026-11-24', weekday: 'Ter 24', source: 'Treinador', title: 'Mobilidade 20 min', done: null },
        { day: '2026-11-25', weekday: 'Qua 25', source: 'MFIT', title: 'MMII', done: null },
        { day: '2026-11-26', weekday: 'Qui 26', source: 'Treinador', title: 'Mobilidade 20 min', done: null },
        { day: '2026-11-27', weekday: 'Sex 27', source: 'MFIT', title: 'Full Body', done: null },
      ],
      strengthSummary: '1 de 5 sessões de força.',
    },
    analysis: [
      { title: 'O que foi bem', text: 'Corrida quase completa: 66,6 de 68 km e as 6 corridas feitas. O tempo de terça e o VO2 de quinta ficaram no alvo. A rodagem de segunda teve a melhor nota da semana (95), com FC estável.' },
      { title: 'O que não fechou', text: 'O longão em blocos parou no km 15,8, com 12 pausas e queda de pace no 4º bloco. O calor (25 °C, orvalho 21 °C) custou cerca de 7 s/km. Na força, só a sessão de segunda foi feita; as duas de pernas e as duas de mobilidade ficaram de fora.' },
      { title: 'Carga e recuperação', text: 'Prontidão média 72, HRV dentro da faixa e sono de 6h50 em média. A carga aguda subiu 6% sobre a semana anterior, dentro do limite.' },
      { title: 'O que muda na semana 3', text: 'O longão repete a etapa 1 (5 × 4 km), porque o de sábado não fechou. Volume sobe para 70 km. O limiar passa a 8 × 1 km com 1 min parado.' },
    ],
    next: {
      ...nextV1,
      label: 'Semana 3 de 14 · 30/11 a 5/12',
      phase: 'base',
      reason: null,
      runs: [
        { day: '2026-11-30', weekday: 'Seg 30', title: 'Rodagem 9 km', steps: [{ text: '9 km contínuo · 4:50–5:04/km', zone: 'Z2 · 147–155' }] },
        { day: '2026-12-01', weekday: 'Ter 1', title: 'Limiar 11 km', steps: [{ text: 'Aquecimento 3 km · 4:50–5:04/km', zone: 'Z2 · 147–155' }, { text: '8 × 1 km · 4:00–4:06/km', zone: 'Z4 · 164–175' }, { text: 'entre os tiros: 1:00 parado', zone: null }] },
        { day: '2026-12-02', weekday: 'Qua 2', title: 'Rodagem 9 km', steps: [{ text: '9 km contínuo · 4:50–5:04/km', zone: 'Z2 · 147–155' }] },
        { day: '2026-12-03', weekday: 'Qui 3', title: 'Pace-alvo 12 km', steps: [{ text: 'Aquecimento 3 km · 4:50–5:04/km', zone: 'Z2' }, { text: '8 km no pace da meia · 4:10–4:16/km', zone: 'Z3–Z4' }, { text: 'Desaquecimento 1 km · livre', zone: 'Z1' }] },
        { day: '2026-12-04', weekday: 'Sex 4', title: 'Rodagem 9 km', steps: [{ text: '9 km contínuo · 4:50–5:04/km', zone: 'Z2 · 147–155' }] },
        { day: '2026-12-05', weekday: 'Sáb 5', title: 'Longão 20 km', steps: [{ text: '5 × 4 km · 4:43–4:57/km', zone: 'Z2 alta' }, { text: 'entre os blocos: 1:00 parado · água e gel', zone: null }] },
      ],
      restDays: 'Domingo 6: folga.',
      strength: [
        { day: '2026-11-30', weekday: 'Seg 30', title: 'Superiores', source: 'MFIT', minutes: null, exercises: ['Supino reto 4 × 10', 'Remada curvada 4 × 10', 'Desenvolvimento 3 × 12', 'Rosca direta 3 × 12'] },
        { day: '2026-12-01', weekday: 'Ter 1', title: 'Mobilidade', source: 'Treinador', minutes: 20, exercises: ['Quadril 90/90', 'Tornozelo na parede', 'Ponte de glúteo', 'Prancha lateral'] },
        { day: '2026-12-02', weekday: 'Qua 2', title: 'MMII', source: 'MFIT', minutes: null, exercises: ['Agachamento 4 × 8', 'Leg press 3 × 12', 'Stiff 3 × 10', 'Panturrilha 4 × 15'] },
        { day: '2026-12-03', weekday: 'Qui 3', title: 'Mobilidade', source: 'Treinador', minutes: 20, exercises: ['Torácica no rolo', 'Isquiotibiais', 'Dead bug', 'Clamshell'] },
        { day: '2026-12-04', weekday: 'Sex 4', title: 'Full Body', source: 'MFIT', minutes: null, exercises: ['Levantamento terra 3 × 8', 'Puxada 3 × 10', 'Afundo 3 × 10', 'Prancha 3 × 40 s'] },
      ],
    },
    watch: { count: 11, runs: 6, strength: 5, from: '2026-11-30', to: '2026-12-05' },
    ...overrides,
  }
}

function inputV2(overrides: Record<string, unknown> = {}): WeeklyEmailInput {
  const parsed = parseWeeklyEmail(JSON.stringify(payloadV2(overrides)))
  if (!parsed.ok) throw new Error(parsed.error)
  return parsed.value
}

function withClosed(fields: Record<string, unknown>): Record<string, unknown> {
  return { closed: { ...(payloadV2().closed as object), ...fields } }
}

function withNext(fields: Record<string, unknown>): Record<string, unknown> {
  return { next: { ...(payloadV2().next as object), ...fields } }
}

function closedDay(fields: Record<string, unknown>): Record<string, unknown> {
  return { day: '2026-11-23', weekday: 'Seg 23', planned: { title: 'Rodagem 12 km', detail: null }, done: null, score: null, status: 'missed', ...fields }
}

function run(fields: Record<string, unknown>): Record<string, unknown> {
  return { day: '2026-11-30', weekday: 'Seg 30', title: 'Rodagem 9 km', steps: [], ...fields }
}

function session(fields: Record<string, unknown>): Record<string, unknown> {
  return { day: '2026-11-30', weekday: 'Seg 30', title: 'Superiores', source: 'MFIT', minutes: null, exercises: [], ...fields }
}

describe('validação do payload', () => {
  it('ignora appUrl e usa o link fixo do app', () => {
    const mail = weeklyEmailMail(input({ appUrl: 'javascript:alert(1)' }))
    const { appUrl: _appUrl, ...rest } = payload()

    expect(mail.html).toContain('href="https://loop.aglv.dev/app/treinos"')
    expect(mail.html).not.toContain('javascript:')
    expect(parseWeeklyEmail(JSON.stringify(rest)).ok).toBe(true)
  })

  it('aceita semana começando na segunda ou no domingo', () => {
    expect(parseWeeklyEmail(JSON.stringify(payload({ weekStart: '2026-11-23' }))).ok).toBe(true)
    expect(parseWeeklyEmail(JSON.stringify(payload({ weekStart: '2026-11-22' }))).ok).toBe(true)
  })

  it('domingo conta como a semana do plano que começa na segunda seguinte', () => {
    expect(planWeekStart('2026-11-22')).toBe('2026-11-23')
    expect(planWeekStart('2026-11-23')).toBe('2026-11-23')
    expect(planWeekStart('2026-12-27')).toBe('2026-12-28')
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
    ['versão', JSON.stringify(payload({ version: 3 })), 'invalid_version'],
    ['weekStart fora de segunda e domingo', JSON.stringify(payload({ weekStart: '2026-11-24' })), 'invalid_week_start'],
    ['weekStart inexistente', JSON.stringify(payload({ weekStart: '2026-02-30' })), 'invalid_week_start'],
    ['publishedAt sem fuso', JSON.stringify(payload({ publishedAt: '2026-11-28T18:42:00' })), 'invalid_published_at'],
    ['trigger', JSON.stringify(payload({ trigger: 'other' })), 'invalid_trigger'],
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

    for (const part of ['Semana 2 fechada. A semana 3 já está no relógio.', 'Publicado sábado, 28/11, às 18:42, depois que o longão sincronizou.', '97% do planejado', 'Análise', 'Descanso', 'Por que mudou:', 'No relógio: 9 treinos de seg a sáb', 'Abrir a semana no app', 'Para desligar: Você › Avisos no app.']) {
      expect(mail.text).toContain(part)
      expect(mail.html).toContain(part)
    }
    expect(mail.html).toContain('href="https://loop.aglv.dev/app/treinos"')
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

  it('publicado depois do último treino da semana', () => {
    const mail = weeklyEmailMail(input({ trigger: 'run', publishedAt: '2026-11-29T09:15:00-03:00' }))

    expect(mail.text).toContain('Publicado domingo, 29/11, às 09:15, depois que o último treino da semana sincronizou.')
  })

  it('escapa todo texto vindo do app', () => {
    const xss = '<script>x</script>'
    const next = { ...(payload().next as object), label: xss, phase: xss, reason: xss, days: [{ day: '2026-11-30', weekday: xss.slice(0, 12), run: xss, strength: [xss] }] }
    const mail = weeklyEmailMail(input({ analysis: xss, closed: { ...(payload().closed as object), label: xss }, next }))

    expect(mail.html).not.toContain('<script>')
    expect(mail.html).toContain('&lt;script&gt;')
  })
})

describe('validação da versão 2', () => {
  it('aceita o payload do mock e trata ausentes como null ou lista vazia', () => {
    const { days: _d, strengthDays: _s, strengthSummary: _ss, ...closed } = payloadV2().closed as Record<string, unknown>
    const { runs: _r, restDays: _rd, strength: _st, ...next } = payloadV2().next as Record<string, unknown>
    const { watch: _w, ...rest } = payloadV2()
    const minimal = parseWeeklyEmail(JSON.stringify({ ...rest, closed, next }))

    expect(parseWeeklyEmail(JSON.stringify(payloadV2())).ok).toBe(true)
    expect(minimal.ok).toBe(true)
    if (minimal.ok && minimal.value.version === 2) {
      expect(minimal.value.closed.days).toEqual([])
      expect(minimal.value.closed.strengthSummary).toBeNull()
      expect(minimal.value.next.runs).toEqual([])
      expect(minimal.value.next.restDays).toBeNull()
      expect(minimal.value.watch).toBeNull()
    }
  })

  it.each([
    ['análise em texto', { analysis: 'texto' }, 'invalid_analysis'],
    ['análise sem seções', { analysis: [] }, 'invalid_analysis'],
    ['mais de 4 seções', { analysis: Array(5).fill({ title: 'a', text: 'b' }) }, 'invalid_analysis'],
    ['título de seção longo', { analysis: [{ title: 'x'.repeat(41), text: 'b' }] }, 'invalid_analysis'],
    ['título de seção com quebra', { analysis: [{ title: 'a\nb', text: 'b' }] }, 'invalid_analysis'],
    ['texto de seção longo', { analysis: [{ title: 'a', text: 'b'.repeat(1201) }] }, 'invalid_analysis'],
    ['mais de 8 dias fechados', withClosed({ days: Array(9).fill(closedDay({})) }), 'invalid_closed'],
    ['status desconhecido', withClosed({ days: [closedDay({ status: 'skipped' })] }), 'invalid_closed'],
    ['nota acima de 100 no dia', withClosed({ days: [closedDay({ score: 101 })] }), 'invalid_closed'],
    ['planejado sem título', withClosed({ days: [closedDay({ planned: { detail: 'x' } })] }), 'invalid_closed'],
    ['título do feito com quebra', withClosed({ days: [closedDay({ done: { title: 'a\rb', detail: null } })] }), 'invalid_closed'],
    ['dia inexistente', withClosed({ days: [closedDay({ day: '2026-02-30' })] }), 'invalid_closed'],
    ['fonte de força desconhecida', withClosed({ strengthDays: [{ day: '2026-11-23', weekday: 'Seg 23', source: 'Outro', title: 'A', done: null }] }), 'invalid_closed'],
    ['mais de 14 dias de força', withClosed({ strengthDays: Array(15).fill({ day: '2026-11-23', weekday: 'Seg 23', source: 'MFIT', title: 'A', done: null }) }), 'invalid_closed'],
    ['mais de 7 corridas', withNext({ runs: Array(8).fill(run({})) }), 'invalid_next'],
    ['mais de 16 passos', withNext({ runs: [run({ steps: Array(17).fill({ text: 'a', zone: null }) })] }), 'invalid_next'],
    ['passo longo', withNext({ runs: [run({ steps: [{ text: 'a'.repeat(121), zone: null }] })] }), 'invalid_next'],
    ['zona longa', withNext({ runs: [run({ steps: [{ text: 'a', zone: 'z'.repeat(31) }] })] }), 'invalid_next'],
    ['título da corrida com quebra', withNext({ runs: [run({ title: 'Rodagem\n9 km' })] }), 'invalid_next'],
    ['mais de 14 sessões', withNext({ strength: Array(15).fill(session({})) }), 'invalid_next'],
    ['mais de 15 exercícios', withNext({ strength: [session({ exercises: Array(16).fill('a') })] }), 'invalid_next'],
    ['exercício longo', withNext({ strength: [session({ exercises: ['a'.repeat(81)] })] }), 'invalid_next'],
    ['minutos negativos', withNext({ strength: [session({ minutes: -1 })] }), 'invalid_next'],
    ['upcoming que não é booleano', withClosed({ strengthDays: [{ day: '2026-11-23', weekday: 'Seg 23', source: 'MFIT', title: 'A', done: null, upcoming: 'sim' }] }), 'invalid_closed'],
    ['watch sem contagem por tipo', { watch: { count: 11, from: '2026-11-30', to: '2026-12-05' } }, 'invalid_watch'],
  ])('recusa %s', (_name, overrides, error) => {
    expect(parseWeeklyEmail(JSON.stringify(payloadV2(overrides)))).toEqual({ ok: false, error })
  })
})

const weekScore = {
  score: 84,
  headline: 'Boa semana, longão encurtado',
  aboveExpected: true,
  execution: 92,
  volume: 93,
  strength: { done: 1, planned: 5 },
  sleepMinutes: 405,
  history: [55, 70, 96, 62, 84],
}

describe('nota da semana no e-mail versão 2', () => {
  it('aceita a nota opcional e trata ausente como null', () => {
    const parsed = parseWeeklyEmail(JSON.stringify(payloadV2(withClosed({ weekScore }))))
    const absent = parseWeeklyEmail(JSON.stringify(payloadV2()))

    expect(parsed.ok && parsed.value.version === 2 && parsed.value.closed.weekScore).toEqual(weekScore)
    expect(absent.ok && absent.value.version === 2 && absent.value.closed.weekScore).toBeNull()
  })

  it.each([
    ['nota acima de 100', { ...weekScore, score: 101 }],
    ['título com quebra', { ...weekScore, headline: 'Boa\nsemana' }],
    ['título longo', { ...weekScore, headline: 'a'.repeat(81) }],
    ['acima do esperado sem booleano', { ...weekScore, aboveExpected: 'sim' }],
    ['mais de 5 semanas', { ...weekScore, history: [1, 2, 3, 4, 5, 6] }],
    ['sono acima de um dia', { ...weekScore, sleepMinutes: 1441 }],
    ['força sem planejado', { ...weekScore, strength: { done: 1 } }],
  ])('recusa %s', (_name, value) => {
    expect(parseWeeklyEmail(JSON.stringify(payloadV2(withClosed({ weekScore: value }))))).toEqual({ ok: false, error: 'invalid_closed' })
  })

  it('mostra a nota no topo do placar, em azul quando acima do esperado', () => {
    const mail = weeklyEmailMail(inputV2(withClosed({ weekScore })))
    const plain = weeklyEmailMail(inputV2())

    for (const part of ['Nota da semana', 'Boa semana, longão encurtado', 'acima do esperado', 'execução 92 · volume 93% · força 1/5 · sono médio 6h45', 'últimas semanas: 55 · 70 · 96 · 62 · 84']) {
      expect(mail.text).toContain(part)
      expect(mail.html).toContain(escapeHtml(part))
    }
    expect(mail.html).toContain('color:#2069C5">84')
    expect(mail.html.indexOf('Nota da semana')).toBeLessThan(mail.html.indexOf('Placar · Semana 2 de 14'))
    expect(plain.text).not.toContain('Nota da semana')
  })
})

describe('texto do e-mail versão 2', () => {
  it('html e texto trazem as partes do mock', () => {
    const mail = weeklyEmailMail(inputV2())

    expect(mail.subject).toBe('Semana 2 de 14 fechada: 66,6 de 68 km · semana 3 de 14 no relógio')
    expect(mail.text).toContain('Semana 2 de 14 fechada. Semana 3 de 14 no relógio.')
    expect(mail.html).toContain('Semana 2 de 14 fechada.<br><span style="color:#6F9400">Semana 3 de 14 no relógio.</span>')
    expect(mail.html).toContain('<img src="https://loop.aglv.dev/email-logo.png" width="56" height="56" alt="loop"')
    expect(mail.html).toContain('l<span style="color:#6F9400">o</span>op')
    expect(mail.html).toContain('Treina. Analisa. Ajusta.')
    expect(mail.html).not.toContain('prefers-color-scheme')
    for (const part of [
      'Publicado segunda, 30/11, às 15:32, no horário de fechamento da semana.',
      'A semana que fechou',
      'Placar · Semana 2 de 14',
      '23 a 29/11',
      '98% do planejado',
      '6/6',
      'fortes no alvo',
      'Corrida · planejado × feito',
      'Rodagem 12 km',
      '12,3 km · 5:08',
      'FC 155',
      'Folga',
      '1 de 5 sessões de força.',
      'O que foi bem',
      'Carga e recuperação',
      'A semana que começa',
      'Corrida · Semana 3 de 14',
      '70 km · base',
      'Ter 1 · Limiar 11 km',
      '8 × 1 km · 4:00–4:06/km',
      'Z4 · 164–175',
      'Domingo 6: folga.',
      'Força · Semana 3 de 14',
      '5 sessões',
      'Ter 1 · Mobilidade · 20 min',
      'Supino reto 4 × 10 · Remada curvada 4 × 10',
      'No relógio: 11 treinos',
      '6 corridas e 5 de força, seg 30/11 a sáb 5/12. A semana anterior saiu da Garmin.',
      'Abrir a semana no app',
      'Para desligar: Você › Avisos no app.',
    ]) {
      expect(mail.text).toContain(part)
      expect(mail.html).toContain(escapeHtml(part))
    }
    expect(mail.html).toContain('#9CC421')
    expect(mail.html).toContain('width="98%"')
    expect(mail.html).toContain('href="https://loop.aglv.dev/app/treinos"')
    expect(mail.text).toContain('- Seg 23: Rodagem 12 km (4:50–5:04) | Feito: 12,3 km · 5:08 (FC 155) | Nota 95')
    expect(mail.text).toContain('- Ter 24: Mobilidade 20 min [Treinador] | Feito: não feito')
    expect(mail.html).toContain('background:#E1EAFB;color:#2D5BB8">MFIT')
    expect(mail.html).toContain('background:#EEF4DA;color:#3C5214">Treinador')
    expect(mail.html).toContain('background:#FAE3D6;color:#A3451A">Z4 · 164–175')
    expect(mail.html).toContain('background:#D9F1EC;color:#0A6B60">Z2 · 147–155')
    expect(mail.html).toContain('background:#DAE6F6;color:#295FA3">Z1')
    expect(mail.html).toContain('border-radius:26px')
    expect(mail.html).toContain('✦')
    expect(mail.text).toContain('  - 8 × 1 km · 4:00–4:06/km (Z4 · 164–175)')
    expect(mail.text).toContain('Seg 30 · Superiores [MFIT]')
  })

  it('pinta de laranja o feito parcial e o não feito', () => {
    const days = [
      closedDay({ weekday: 'Seg 23', status: 'partial', done: { title: 'PARCIAL', detail: null } }),
      closedDay({ weekday: 'Ter 24', status: 'missed', done: null }),
      closedDay({ weekday: 'Qua 25', status: 'done', done: { title: 'COMPLETO', detail: null } }),
    ]
    const mail = weeklyEmailMail(inputV2(withClosed({ days, strengthDays: [{ day: '2026-11-23', weekday: 'Seg 23', source: 'MFIT', title: 'Superiores', done: null }] })))
    const cells = mail.html.match(/<td[^>]*>[^<]*(?:PARCIAL|COMPLETO|não feito)[^<]*/g) ?? []

    expect(cells.filter((cell) => cell.includes('#B4540F'))).toHaveLength(3)
    expect(cells.find((cell) => cell.includes('COMPLETO'))).not.toContain('#B4540F')
    expect(mail.text).toContain('- Ter 24: Rodagem 12 km | Feito: não feito')
  })

  it('mostra a fazer em cinza para dia e força que ainda não chegaram', () => {
    const days = [closedDay({ weekday: 'Dom 29', status: 'upcoming', done: null })]
    const strengthDays = [{ day: '2026-11-29', weekday: 'Dom 29', source: 'MFIT', title: 'Superiores', done: null, upcoming: true }]
    const mail = weeklyEmailMail(inputV2(withClosed({ days, strengthDays })))
    const cells = mail.html.match(/<td[^>]*>a fazer/g) ?? []

    expect(cells).toHaveLength(2)
    expect(cells.every((cell) => cell.includes('color:#5C636C') && !cell.includes('#B4540F'))).toBe(true)
    expect(mail.html).not.toContain('não feito')
    expect(mail.text).toContain('- Dom 29: Rodagem 12 km | Feito: a fazer')
    expect(mail.text).toContain('- Dom 29: Superiores [MFIT] | Feito: a fazer')
  })

  it('nota abaixo de 85 ou em dia parcial sai em âmbar', () => {
    const days = [
      closedDay({ weekday: 'Seg 23', status: 'done', done: { title: 'a', detail: null }, score: 95 }),
      closedDay({ weekday: 'Ter 24', status: 'done', done: { title: 'b', detail: null }, score: 84 }),
      closedDay({ weekday: 'Qua 25', status: 'partial', done: { title: 'c', detail: null }, score: 90 }),
    ]
    const html = weeklyEmailMail(inputV2(withClosed({ days }))).html

    expect(html).toContain('background:#9CC421;color:#14181C">95')
    expect(html).toContain('background:#FBE7C6;color:#8A4A08">84')
    expect(html).toContain('background:#FBE7C6;color:#8A4A08">90')
  })

  it('zona sem Z conhecido usa chip neutro', () => {
    const html = weeklyEmailMail(inputV2(withNext({ runs: [run({ steps: [{ text: 'a', zone: 'livre' }] })] }))).html

    expect(html).toContain('background:#EAEBE6;color:#5C636C">livre')
  })

  it('sem relógio, sem força e sem análise extra', () => {
    const mail = weeklyEmailMail(inputV2({ watch: null, ...withNext({ strength: [] }) }))

    expect(mail.text).toContain('Semana 2 de 14 fechada. Semana 3 de 14 publicada.')
    expect(mail.subject).toBe('Semana 2 de 14 fechada: 66,6 de 68 km · semana 3 de 14 publicada')
    expect(mail.html).not.toContain('No relógio:')
    expect(mail.html).not.toContain('Força · Semana 3')
  })

  it('escapa todo texto vindo do app', () => {
    const xss = '<b>x</b>'
    const mail = weeklyEmailMail(
      inputV2({
        analysis: [{ title: xss, text: xss }],
        closed: {
          ...(payloadV2().closed as object),
          days: [closedDay({ weekday: xss, planned: { title: xss, detail: xss }, done: { title: xss, detail: xss } })],
          strengthDays: [{ day: '2026-11-23', weekday: xss, source: 'MFIT', title: xss, done: xss }],
          strengthSummary: xss,
        },
        next: { ...(payloadV2().next as object), runs: [run({ weekday: xss, title: xss, steps: [{ text: xss, zone: xss }] })], restDays: xss, strength: [session({ title: xss, exercises: [xss] })] },
      }),
    )

    expect(mail.html).not.toContain('<b>')
    expect(mail.html).toContain('&lt;b&gt;x&lt;/b&gt;')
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
    env = { mailer: { send: async (mail) => void sent.push(mail) }, dataKey, siteUrl: 'https://exemplo.dev', now: () => now }
    const created = await createUser(sql, { name: 'Atleta', email: 'atleta@exemplo.com', passwordHash: 'x', legacyAccountId: undefined, role: 'member' }, 10)
    if (created.status !== 'created') throw new Error(created.status)
    accountId = created.user.accountId
    userId = created.user.id
    await markVerified(sql, userId, [], now)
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

  it('a mesma semana do plano começando no domingo ou na segunda manda um e-mail só', async () => {
    const sunday = await post(payload({ weekStart: '2026-11-22' }))
    const monday = await post(payload({ weekStart: '2026-11-23' }))

    expect(await sunday.json()).toEqual({ sent: true })
    expect(await monday.json()).toEqual({ sent: false, reason: 'already_sent' })
    expect(sent).toHaveLength(1)
    expect(sent[0]?.idempotencyKey).toMatch(/-2026-11-23$/)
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

  it('envia a versão 2 e continua aceitando a versão 1', async () => {
    const v2 = await post(payloadV2())
    const v1 = await post(payload({ weekStart: '2026-11-30' }))

    expect(await v2.json()).toEqual({ sent: true })
    expect(await v1.json()).toEqual({ sent: true })
    expect(sent[0]?.html).toContain('A semana que fechou')
    expect(sent[1]?.html).not.toContain('A semana que fechou')
    expect(sent[0]?.html).toContain('src="https://exemplo.dev/email-logo.png"')
    expect(sent[1]?.html).toContain('src="https://exemplo.dev/email-logo.png"')
    expect(sent[0]?.idempotencyKey).toBe(`weekly-${userId}-2026-11-23`)
  })

  it('aceita até 48 KB só na versão 2', async () => {
    const filler = {
      runs: Array(7).fill(run({ title: 'r'.repeat(80), steps: Array(16).fill({ text: 's'.repeat(120), zone: 'z'.repeat(30) }) })),
      strength: Array(14).fill(session({ title: 't'.repeat(60), exercises: Array(15).fill('e'.repeat(80)) })),
    }
    const largest = payloadV2({ ...withNext(filler), analysis: Array(4).fill({ title: 'a'.repeat(40), text: 'b'.repeat(1200) }) })
    const v2 = await post(largest)
    const v2TooLarge = await post({ ...payloadV2(), padding: 'p'.repeat(49 * 1024) })
    const v1Large = await post({ ...payload(), padding: 'p'.repeat(33 * 1024) })

    expect(Buffer.byteLength(JSON.stringify(largest))).toBeGreaterThan(32 * 1024)
    expect(v2.status).toBe(200)
    expect(v2TooLarge.status).toBe(413)
    expect(v1Large.status).toBe(413)
  })

  it('versão 2 respeita opt-out e e-mail sem confirmação', async () => {
    await sql('update users set email_verified_at = null where id = $1', [userId])
    const unverified = await post(payloadV2())
    await markVerified(sql, userId, [], now)
    await writeBlob(sql, dataKey, accountId, 'weeklyEmail', 'false', now)
    const disabled = await post(payloadV2())

    expect(await unverified.json()).toEqual({ sent: false, reason: 'unverified' })
    expect(await disabled.json()).toEqual({ sent: false, reason: 'disabled' })
    expect(sent).toHaveLength(0)
  })

  it('exige sessão de usuário', async () => {
    const anonymous = await post(payload(), null)
    const legacyKey = await post(payload(), makeToken(9))

    expect(anonymous.status).toBe(401)
    expect(legacyKey.status).toBe(401)
  })
})

describe('endereço do site no e-mail', () => {
  it('usa só a origem do APP_URL, para a logo não cair em /app', () => {
    expect(siteOrigin('https://loop.aglv.dev/app')).toBe('https://loop.aglv.dev')
    expect(siteOrigin('https://site.test/app/')).toBe('https://site.test')
  })

  it('volta para o site padrão sem APP_URL válido', () => {
    expect(siteOrigin(undefined)).toBe('https://loop.aglv.dev')
    expect(siteOrigin('')).toBe('https://loop.aglv.dev')
    expect(siteOrigin('não é url')).toBe('https://loop.aglv.dev')
  })

  it('a logo do e-mail aponta para a raiz do site', () => {
    const mail = weeklyEmailMail(inputV2(), siteOrigin('https://loop.aglv.dev/app'))
    expect(mail.html).toContain('<img src="https://loop.aglv.dev/email-logo.png"')
    expect(mail.html).not.toContain('/app/email-logo.png')
  })
})
