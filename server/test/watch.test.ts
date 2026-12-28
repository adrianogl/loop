import { createHash, randomBytes } from 'node:crypto'
import { beforeEach, describe, expect, it } from 'vitest'
import { open, seal } from '../src/cipher.js'
import type { Sql } from '../src/db.js'
import {
  createAccountRoute,
  deleteAccountRoute,
  deleteWatchTokenRoute,
  getWatchReadinessRoute,
  pullChangesRoute,
  putWatchReadinessRoute,
  putWatchTokenRoute,
} from '../src/routes.js'
import type { ReadinessNote } from '../src/types.js'
import { saveReadiness } from '../src/watch.js'
import { makeRequest, makeToken, migratedSql } from './helpers.js'

const accountKey = makeToken(1)
const watchToken = makeToken(101)
const dataKey = randomBytes(32)
const readiness = { day: '2026-11-12', score: 63, verdict: 'Moderado' }
const face = {
  vo2Delta: 1.2,
  weekPlannedKm: 51.8,
  weekDoneKm: 12.4,
  weekGoalKm: 45,
  workout: 'Intervalado 5×1000 m',
  workoutShape: [[30, 2], [9, 4], [5, 1], [20, 2]],
  workoutTip: 'FC até 165 · gel no km 10',
  raceName: 'Meia de exemplo',
  raceDay: '2026-12-28',
  raceGoal: 5880,
  racePrediction: 5970,
  events: [{ start: 1_794_908_700, title: 'Daily MEF' }],
}

const { events: _events, ...faceWithoutEvents } = face

const layout = { middle: 'race', footer: 'workout', nextWeek: false, seconds: false, weather: true }

const badge = { title: 'Longão 20 km', day: '2026-11-12', streak: 7 }

const run = {
  v: 2,
  day: '2026-12-02',
  label: 'VO2',
  total: 8000,
  steps: [
    [0, 3000, 0, 345, 330, 0, 0, 0, 0, 0, 2],
    [2, 1000, 0, 246, 240, 1, 2, 1, 2, 0, 5],
    [3, 0, 150, 0, 0, 1, 0, 0, 0, 0, 0],
    [2, 1000, 0, 246, 240, 1, 1, 2, 2, 0, 5],
  ],
  blocks: [
    [0, 3000, 0, 0, 0, 'Aquec. 3 km'],
    [2, 7000, 255, 245, 5, '5 × 1 km'],
  ],
}

function tokenHash(token: string): string {
  return createHash('sha256').update(Buffer.from(token, 'base64url')).digest('hex')
}

function putToken(body: unknown, key = accountKey): Promise<Response> {
  return putWatchTokenRoute(makeRequest('PUT', '/api/v1/watch/token', { token: key, body: JSON.stringify(body) }), sql)
}

function putReadiness(body: unknown, key = accountKey, storageKey: Buffer | null = dataKey): Promise<Response> {
  return putWatchReadinessRoute(makeRequest('PUT', '/api/v1/watch/readiness', { token: key, body: JSON.stringify(body) }), sql, storageKey ?? undefined)
}

function getReadiness(token?: string, storageKey: Buffer | null = dataKey, path = '/api/v1/watch/readiness'): Promise<Response> {
  return getWatchReadinessRoute(
    makeRequest('GET', path, token === undefined ? {} : { token }),
    sql,
    storageKey ?? undefined,
  )
}

function readinessContext(key = accountKey): string {
  return `readiness:${tokenHash(key)}`
}

async function storedNote(): Promise<ReadinessNote | undefined> {
  const rows = await sql<{ sealed: string }>('select sealed from readiness')
  const text = rows[0] === undefined ? undefined : open(dataKey, rows[0].sealed, readinessContext())
  return text === undefined ? undefined : (JSON.parse(text) as ReadinessNote)
}

let sql: Sql

async function createAccount(key: string, ip: string): Promise<void> {
  const response = await createAccountRoute(makeRequest('POST', '/api/v1/account', { token: key, ip }), sql, new Date())
  expect(response.status).toBe(201)
}

beforeEach(async () => {
  sql = await migratedSql()
  await createAccount(accountKey, '1.1.1.1')
})

describe('PUT /api/v1/watch/token', () => {
  it('grava o hash e responde 204', async () => {
    const response = await putToken({ tokenHash: tokenHash(watchToken) })

    expect(response.status).toBe(204)
    expect(await response.text()).toBe('')
    expect(await sql('select token_hash from watch_tokens')).toEqual([{ token_hash: tokenHash(watchToken) }])
  })

  it('troca o token anterior da conta', async () => {
    const other = makeToken(102)
    await putToken({ tokenHash: tokenHash(watchToken) })
    await putReadiness(readiness)

    const response = await putToken({ tokenHash: tokenHash(other) })

    expect(response.status).toBe(204)
    expect(await sql('select token_hash from watch_tokens')).toEqual([{ token_hash: tokenHash(other) }])
    expect((await getReadiness(watchToken)).status).toBe(401)
    expect((await getReadiness(other)).status).toBe(200)
  })

  it('repetir o mesmo hash mantém um token', async () => {
    await putToken({ tokenHash: tokenHash(watchToken) })

    const response = await putToken({ tokenHash: tokenHash(watchToken) })

    expect(response.status).toBe(204)
    expect(await sql('select token_hash from watch_tokens')).toHaveLength(1)
  })

  it('409 se o hash já é de outra conta, sem mexer no dono', async () => {
    const otherKey = makeToken(2)
    await createAccount(otherKey, '2.2.2.2')
    await putToken({ tokenHash: tokenHash(watchToken) })

    const response = await putToken({ tokenHash: tokenHash(watchToken) }, otherKey)

    expect(response.status).toBe(409)
    expect(await response.json()).toEqual({ error: 'token_conflict' })
    const owners = await sql<{ account_id: string }>('select account_id from watch_tokens')
    expect(owners).toEqual([{ account_id: tokenHash(accountKey) }])
  })

  it.each([
    ['sem tokenHash', {}],
    ['curto', { tokenHash: 'ab' }],
    ['maiúsculo', { tokenHash: 'A'.repeat(64) }],
    ['não hex', { tokenHash: 'g'.repeat(64) }],
    ['número', { tokenHash: 1 }],
  ])('400 invalid_token_hash: %s', async (_name, body) => {
    const response = await putToken(body)

    expect(response.status).toBe(400)
    expect(await response.json()).toEqual({ error: 'invalid_token_hash' })
  })

  it('400 invalid_json', async () => {
    const response = await putWatchTokenRoute(
      makeRequest('PUT', '/api/v1/watch/token', { token: accountKey, body: '{' }),
      sql,
    )

    expect(response.status).toBe(400)
    expect(await response.json()).toEqual({ error: 'invalid_json' })
  })

  it('401 com conta inexistente', async () => {
    const response = await putToken({ tokenHash: tokenHash(watchToken) }, makeToken(9))

    expect(response.status).toBe(401)
    expect(await sql('select * from watch_tokens')).toEqual([])
  })
})

describe('DELETE /api/v1/watch/token', () => {
  it('revoga o token e responde 204', async () => {
    await putToken({ tokenHash: tokenHash(watchToken) })
    await putReadiness(readiness)

    const response = await deleteWatchTokenRoute(makeRequest('DELETE', '/api/v1/watch/token', { token: accountKey }), sql)

    expect(response.status).toBe(204)
    expect(await sql('select * from watch_tokens')).toEqual([])
    expect((await getReadiness(watchToken)).status).toBe(401)
  })

  it('204 sem token cadastrado', async () => {
    const response = await deleteWatchTokenRoute(makeRequest('DELETE', '/api/v1/watch/token', { token: accountKey }), sql)

    expect(response.status).toBe(204)
  })

  it('401 com conta inexistente', async () => {
    const response = await deleteWatchTokenRoute(makeRequest('DELETE', '/api/v1/watch/token', { token: makeToken(9) }), sql)

    expect(response.status).toBe(401)
  })
})

describe('PUT /api/v1/watch/readiness', () => {
  it('faz upsert da nota do dia', async () => {
    const first = await putReadiness(readiness)
    const second = await putReadiness({ day: '2026-11-13', score: 80, verdict: 'Pronto' })

    expect(first.status).toBe(204)
    expect(second.status).toBe(204)
    const rows = await sql("select to_char(day, 'YYYY-MM-DD') as day, score, verdict, face from readiness")
    expect(rows).toEqual([{ day: '2026-11-13', score: null, verdict: null, face: null }])
    expect(await storedNote()).toEqual({ score: 80, verdict: 'Pronto' })
  })

  it('aceita os dados do mostrador sem nota e apaga a nota anterior', async () => {
    await putReadiness(readiness)
    const response = await putReadiness({ day: '2026-11-14', face })

    expect(response.status).toBe(204)
    expect(await sql("select to_char(day, 'YYYY-MM-DD') as day from readiness")).toEqual([{ day: '2026-11-14' }])
    expect(await storedNote()).toEqual({ face })
  })

  it.each([0, 100])('aceita nota %i', async (score) => {
    expect((await putReadiness({ ...readiness, score })).status).toBe(204)
  })

  it('aceita veredito de 24 caracteres com acento', async () => {
    expect((await putReadiness({ ...readiness, verdict: 'é'.repeat(24) })).status).toBe(204)
  })

  it.each([
    ['dia ausente', { score: 63, verdict: 'Moderado' }, 'invalid_day'],
    ['dia com hora', { ...readiness, day: '2026-11-12T00:00:00Z' }, 'invalid_day'],
    ['dia inexistente', { ...readiness, day: '2026-02-30' }, 'invalid_day'],
    ['mês 13', { ...readiness, day: '2026-13-01' }, 'invalid_day'],
    ['nota negativa', { ...readiness, score: -1 }, 'invalid_score'],
    ['nota acima de 100', { ...readiness, score: 101 }, 'invalid_score'],
    ['nota fracionária', { ...readiness, score: 63.5 }, 'invalid_score'],
    ['nota texto', { ...readiness, score: '63' }, 'invalid_score'],
    ['veredito vazio', { ...readiness, verdict: '' }, 'invalid_verdict'],
    ['veredito com 25', { ...readiness, verdict: 'a'.repeat(25) }, 'invalid_verdict'],
    ['veredito número', { ...readiness, verdict: 1 }, 'invalid_verdict'],
    ['nota sem veredito', { day: '2026-11-12', score: 63, face: {} }, 'invalid_verdict'],
    ['veredito sem nota', { day: '2026-11-12', verdict: 'Moderado', face: {} }, 'invalid_score'],
    ['sem nota e sem mostrador', { day: '2026-11-12' }, 'invalid_score'],
    ['corpo array', [], 'invalid_body'],
  ])('400: %s', async (_name, body, error) => {
    const response = await putReadiness(body)

    expect(response.status).toBe(400)
    expect(await response.json()).toEqual({ error })
    expect(await sql('select * from readiness')).toEqual([])
  })

  it('grava os dados do mostrador e troca por null quando não vêm', async () => {
    await putReadiness({ ...readiness, face: { ...face, extra: 'ignorado' } })
    const withFace = await storedNote()
    await putReadiness(readiness)
    const withoutFace = await storedNote()

    expect(withFace?.face).toEqual(face)
    expect(withoutFace?.face).toBeUndefined()
  })

  it('grava as escolhas do mostrador e devolve ao relógio', async () => {
    await putReadiness({ ...readiness, face: { ...face, layout } })
    const stored = await storedNote()

    expect(stored?.face?.layout).toEqual(layout)
  })

  it('ignora chave desconhecida no layout do mostrador', async () => {
    const response = await putReadiness({ ...readiness, face: { ...face, layout: { ...layout, cor: 'lima' } } })
    const stored = await storedNote()

    expect(response.status).toBe(204)
    expect(stored?.face?.layout).toEqual(layout)
  })

  it('grava o selo novo do mostrador', async () => {
    const response = await putReadiness({ ...readiness, face: { ...face, badge } })

    expect(response.status).toBe(204)
    expect((await storedNote())?.face?.badge).toEqual(badge)
  })

  it('aceita selo sem sequência e ignora chave desconhecida', async () => {
    const { streak: _streak, ...withoutStreak } = badge
    await putReadiness({ ...readiness, face: { ...face, badge: { ...withoutStreak, cor: 'lima' } } })

    expect((await storedNote())?.face?.badge).toEqual(withoutStreak)
  })

  it.each([
    ['sem título', { ...badge, title: undefined }],
    ['título vazio', { ...badge, title: '' }],
    ['título com 33', { ...badge, title: 'a'.repeat(33) }],
    ['título com quebra de linha', { ...badge, title: 'Longão\n20 km' }],
    ['dia inválido', { ...badge, day: '2026-02-30' }],
    ['sem dia', { ...badge, day: undefined }],
    ['sequência zero', { ...badge, streak: 0 }],
    ['sequência fracionária', { ...badge, streak: 1.5 }],
    ['sequência acima do limite', { ...badge, streak: 521 }],
    ['selo como texto', 'Longão 20 km'],
    ['selo array', []],
  ])('descarta só o selo inválido: %s', async (_name, invalid) => {
    const response = await putReadiness({ ...readiness, face: { ...face, badge: invalid } })

    expect(response.status).toBe(204)
    expect((await storedNote())?.face).toEqual(face)
  })

  it('grava o status de treino e a próxima semana do mostrador', async () => {
    await putReadiness({ ...readiness, face: { ...face, trainingStatus: 'MAINTAINING', nextWeek: 'Construção · 58 km' } })
    const stored = await storedNote()

    expect(stored?.face).toMatchObject({ trainingStatus: 'MAINTAINING', nextWeek: 'Construção · 58 km' })
  })

  it('grava os próximos treinos e a próxima prova', async () => {
    const next = { nextRuns: [{ day: '2026-12-29', title: 'Rodagem 10 km' }], nextRace: { name: 'Meia', day: '2027-04-04', prediction: 5700 } }
    const response = await putReadiness({ ...readiness, face: { ...face, ...next } })

    expect(response.status).toBe(204)
    expect((await storedNote())?.face).toMatchObject(next)
  })

  it('mantém a agenda anterior quando o aparelho não manda eventos e limpa com lista vazia', async () => {
    await putReadiness({ ...readiness, face })
    await putReadiness({ ...readiness, face: { ...face, events: undefined, vo2Delta: 2.5 } })
    const kept = await storedNote()
    await putReadiness({ ...readiness, face: { ...face, events: [] } })
    const cleared = await storedNote()

    expect(kept?.face?.events).toEqual(face.events)
    expect(kept?.face?.vo2Delta).toBe(2.5)
    expect(cleared?.face?.events).toEqual([])
  })

  it('guarda nota, veredito e mostrador só cifrados', async () => {
    await putReadiness({ ...readiness, face })

    const rows = await sql<{ score: unknown; verdict: unknown; face: unknown; sealed: string }>('select score, verdict, face, sealed from readiness')
    const dump = JSON.stringify(rows)

    expect(rows).toEqual([{ score: null, verdict: null, face: null, sealed: expect.stringMatching(/^v1\./) }])
    expect(dump).not.toContain('Moderado')
    expect(dump).not.toContain('Daily MEF')
    expect(dump).not.toContain('Intervalado')
    expect(open(dataKey, rows[0]?.sealed ?? '', readinessContext(makeToken(2)))).toBeUndefined()
  })

  it('cifra a linha antiga em claro no próximo envio e mantém a agenda dela', async () => {
    await sql(
      "insert into readiness (account_id, day, score, verdict, face) values ($1, '2026-11-12', 63, 'Moderado', $2::jsonb)",
      [tokenHash(accountKey), JSON.stringify(face)],
    )

    const response = await putReadiness({ ...readiness, face: { ...face, events: undefined, vo2Delta: 2.5 } })

    expect(response.status).toBe(204)
    expect(await sql('select score, verdict, face from readiness')).toEqual([{ score: null, verdict: null, face: null }])
    expect(await storedNote()).toEqual({ score: 63, verdict: 'Moderado', face: { ...face, vo2Delta: 2.5 } })
  })

  it('substitui blob que não abre sem levar agenda dele', async () => {
    await sql("insert into readiness (account_id, day, sealed) values ($1, '2026-11-12', 'lixo')", [tokenHash(accountKey)])

    const response = await putReadiness({ ...readiness, face: { ...face, events: undefined } })

    expect(response.status).toBe(204)
    expect((await storedNote())?.face?.events).toBeUndefined()
  })

  it('refaz a leitura quando outra escrita entra no meio e mantém a agenda dela', async () => {
    const accountId = tokenHash(accountKey)
    await putReadiness({ ...readiness, face: { ...face, events: [] } })
    const concurrentEvents = [{ start: 1_794_912_300, title: 'Planning' }]
    let interfered = false
    const racing = Object.assign(
      async <T>(text: string, params?: unknown[]) => {
        const rows = await sql<T>(text, params)
        if (!interfered && text.startsWith('select sealed')) {
          interfered = true
          await saveReadiness(sql, dataKey, accountId, { ...readiness, face: { ...face, events: concurrentEvents } })
        }
        return rows
      },
      { transaction: sql.transaction },
    ) as Sql

    await saveReadiness(racing, dataKey, accountId, { ...readiness, face: { ...faceWithoutEvents, vo2Delta: 2.5 } })

    const stored = await storedNote()
    expect(stored?.face?.events).toEqual(concurrentEvents)
    expect(stored?.face?.vo2Delta).toBe(2.5)
  })

  it('desiste depois de várias escritas concorrentes seguidas', async () => {
    const accountId = tokenHash(accountKey)
    await putReadiness(readiness)
    const racing = Object.assign(
      async <T>(text: string, params?: unknown[]) => {
        const rows = await sql<T>(text, params)
        if (text.startsWith('select sealed')) {
          await sql("update readiness set face = coalesce(face, '{}'::jsonb) || jsonb_build_object('n', random()), updated_at = now()")
        }
        return rows
      },
      { transaction: sql.transaction },
    ) as Sql

    await expect(saveReadiness(racing, dataKey, accountId, { ...readiness, score: 90 })).rejects.toThrow('readiness_conflict')
    expect((await storedNote())?.score).toBe(63)
  })

  it('503 storage_unavailable sem DATA_KEY, sem gravar', async () => {
    const response = await putReadiness({ ...readiness, face }, accountKey, null)

    expect(response.status).toBe(503)
    expect(await response.json()).toEqual({ error: 'storage_unavailable' })
    expect(await sql('select * from readiness')).toEqual([])
  })

  it.each([
    ['face array', []],
    ['vo2Delta texto', { vo2Delta: '1' }],
    ['vo2Delta fora da faixa', { vo2Delta: 25 }],
    ['km negativo', { weekPlannedKm: -1 }],
    ['km feito negativo', { weekDoneKm: -1 }],
    ['km feito acima do limite', { weekDoneKm: 1001 }],
    ['meta acima do limite', { weekGoalKm: 1001 }],
    ['treino vazio', { workout: '' }],
    ['treino com 41', { workout: 'a'.repeat(41) }],
    ['dica com 41', { workoutTip: 'a'.repeat(41) }],
    ['shape vazio', { workoutShape: [] }],
    ['shape com zona 6', { workoutShape: [[10, 6]] }],
    ['shape com peso 0', { workoutShape: [[0, 2]] }],
    ['shape com 25 passos', { workoutShape: Array.from({ length: 25 }, () => [1, 1]) }],
    ['dia da prova inválido', { raceDay: '2026-02-30' }],
    ['meta fracionária', { raceGoal: 5880.5 }],
    ['onze eventos', { events: Array.from({ length: 11 }, () => ({ start: 1_794_908_700, title: 'Daily' })) }],
    ['oito próximos treinos', { nextRuns: Array.from({ length: 8 }, () => ({ day: '2026-12-29', title: 'Rodagem 10 km' })) }],
    ['próximo treino com dia inválido', { nextRuns: [{ day: 'amanhã', title: 'Rodagem 10 km' }] }],
    ['próxima prova sem nome', { nextRace: { day: '2027-04-04', prediction: 5700 } }],
    ['previsão zerada', { nextRace: { name: 'Meia', day: '2027-04-04', prediction: 0 } }],
    ['evento sem título', { events: [{ start: 1_794_908_700 }] }],
    ['título com 41', { events: [{ start: 1_794_908_700, title: 'a'.repeat(41) }] }],
    ['início fracionário', { events: [{ start: 1.5, title: 'Daily' }] }],
    ['campo extra no evento', { events: [{ start: 1_794_908_700, title: 'Daily', local: 'Teams' }] }],
    ['coluna do meio desconhecida', { layout: { ...layout, middle: 'pace' } }],
    ['rodapé desconhecido', { layout: { ...layout, footer: 'clima' } }],
    ['segundos como número', { layout: { ...layout, seconds: 1 } }],
    ['layout sem clima', { layout: { middle: 'race', footer: 'agenda', nextWeek: true, seconds: false } }],
  ])('400 invalid_face: %s', async (_name, invalid) => {
    const response = await putReadiness({ ...readiness, face: invalid })

    expect(response.status).toBe(400)
    expect(await response.json()).toEqual({ error: 'invalid_face' })
  })

  it('aceita label de 14 caracteres com acento', async () => {
    const longLabel = { ...run, label: 'REGENERATIVO É' }
    await putReadiness({ ...readiness, face: { ...face, run: longLabel } })

    expect((await storedNote())?.face?.run).toEqual(longLabel)
  })

  it('grava o plano do treino junto do mostrador, só cifrado', async () => {
    await putReadiness({ ...readiness, face: { ...face, run } })

    expect((await storedNote())?.face?.run).toEqual(run)
    expect(JSON.stringify(await sql('select score, verdict, face, sealed from readiness'))).not.toContain('1796212800')
  })

  it.each([
    ['versão 1', { ...run, v: 1 }],
    ['dia inválido', { ...run, day: '2026-02-30' }],
    ['sem passos', { ...run, steps: [] }],
    ['81 passos', { ...run, steps: Array.from({ length: 81 }, () => [1, 100, 0, 0, 0, 0, 0, 0, 0, 0, 0]) }],
    ['sem blocos', { ...run, blocks: [] }],
    ['21 blocos', { ...run, blocks: Array.from({ length: 21 }, () => [1, 1000, 0, 0, 0, '1 km']) }],
    ['bloco com nome vazio', { ...run, blocks: [[0, 3000, 0, 0, 0, '']] }],
    ['nome com 13 caracteres', { ...run, blocks: [[0, 3000, 0, 0, 0, 'A'.repeat(13)]] }],
    ['nome com quebra de linha', { ...run, blocks: [[0, 3000, 0, 0, 0, '1\nkm']] }],
    ['tipo de bloco 5', { ...run, blocks: [[5, 3000, 0, 0, 0, '3 km']] }],
    ['bloco com pace 119', { ...run, blocks: [[0, 3000, 119, 0, 0, '3 km']] }],
    ['bloco com 5 campos', { ...run, blocks: [[0, 3000, 0, 0, '3 km']] }],
    ['bloco com metros fracionários', { ...run, blocks: [[0, 3000.5, 0, 0, 0, '3 km']] }],
    ['blocos ausentes', { ...run, blocks: undefined }],
    ['com ring', { ...run, ring: [] }],
    ['com heat', { ...run, heat: [] }],
    ['passo com marca de calor', { ...run, steps: [[1, 1000, 0, 300, 290, 0, 0, 0, 0, 1, 0]] }],
    ['passo com 10 campos', { ...run, steps: [[1, 1000, 0, 300, 290, 0, 0, 0, 0, 1]] }],
    ['passo com 50001 m', { ...run, steps: [[1, 50_001, 0, 0, 0, 0, 0, 0, 0, 0, 0]] }],
    ['passo com 7201 s', { ...run, steps: [[1, 0, 7201, 0, 0, 0, 0, 0, 0, 0, 0]] }],
    ['pace abaixo de 120', { ...run, steps: [[1, 1000, 0, 300, 119, 0, 0, 0, 0, 0, 0]] }],
    ['pace acima de 900', { ...run, steps: [[1, 1000, 0, 901, 300, 0, 0, 0, 0, 0, 0]] }],
    ['passo apontando para bloco inexistente', { ...run, steps: [[1, 1000, 0, 300, 290, 2, 0, 0, 0, 0, 0]] }],
    ['passo sem bloco', { ...run, steps: [[1, 1000, 0, 300, 290, -1, 0, 0, 0, 0, 0]] }],
    ['metros fracionários', { ...run, steps: [[1, 1000.5, 0, 300, 290, 0, 0, 0, 0, 0, 0]] }],
    ['zona 6', { ...run, steps: [[1, 1000, 0, 300, 290, 0, 0, 0, 0, 0, 6]] }],
    ['zona negativa', { ...run, steps: [[1, 1000, 0, 300, 290, 0, 0, 0, 0, 0, -1]] }],
    ['sem label', { ...run, label: undefined }],
    ['label vazio', { ...run, label: '' }],
    ['label com 15', { ...run, label: 'A'.repeat(15) }],
    ['label com quebra de linha', { ...run, label: 'LI\nMIAR' }],
    ['label com CR', { ...run, label: 'LIMIAR\r' }],
    ['label número', { ...run, label: 4 }],
    ['campo extra', { ...run, extra: 1 }],
    ['run array', []],
  ])('descarta só o run inválido: %s', async (_name, invalid) => {
    const response = await putReadiness({ ...readiness, face: { ...face, run: invalid } })

    expect(response.status).toBe(204)
    expect((await storedNote())?.face).toEqual(face)
  })

  it('401 com conta inexistente', async () => {
    const response = await putReadiness(readiness, makeToken(9))

    expect(response.status).toBe(401)
  })

  it('token do relógio não autentica as rotas de conta', async () => {
    await putToken({ tokenHash: tokenHash(watchToken) })

    const readinessPut = await putReadiness(readiness, watchToken)
    const tokenPut = await putToken({ tokenHash: tokenHash(makeToken(103)) }, watchToken)
    const tokenDelete = await deleteWatchTokenRoute(makeRequest('DELETE', '/api/v1/watch/token', { token: watchToken }), sql)
    const pull = await pullChangesRoute(makeRequest('GET', '/api/v1/changes', { token: watchToken }), sql)

    expect([readinessPut.status, tokenPut.status, tokenDelete.status, pull.status]).toEqual([401, 401, 401, 401])
    expect(await sql('select token_hash from watch_tokens')).toEqual([{ token_hash: tokenHash(watchToken) }])
  })
})

describe('GET /api/v1/watch/readiness', () => {
  beforeEach(async () => {
    await putToken({ tokenHash: tokenHash(watchToken) })
  })

  it('devolve o selo novo ao relógio', async () => {
    await putReadiness({ ...readiness, face: { ...face, badge } })

    const response = await getReadiness(watchToken)

    expect(response.status).toBe(200)
    expect((await response.json()).badge).toEqual(badge)
  })

  it('200 com a nota e no-store', async () => {
    await putReadiness(readiness)

    const response = await getReadiness(watchToken)

    expect(response.status).toBe(200)
    expect(response.headers.get('cache-control')).toBe('no-store')
    expect(await response.json()).toEqual(readiness)
  })

  it('200 com os dados do mostrador junto da nota', async () => {
    await putReadiness({ ...readiness, face })

    const response = await getReadiness(watchToken)

    expect(await response.json()).toEqual({ ...readiness, ...face })
  })

  it('200 com o plano do treino achatado junto do mostrador quando o campo pede run=1', async () => {
    await putReadiness({ ...readiness, face: { ...face, run } })

    const response = await getReadiness(watchToken, dataKey, '/api/v1/watch/readiness?run=1')

    expect(await response.json()).toEqual({ ...readiness, ...face, run })
  })

  it('200 sem o plano do treino quando o mostrador não pede, para caber no Background.exit', async () => {
    await putReadiness({ ...readiness, face: { ...face, run } })

    const response = await getReadiness(watchToken)

    expect(await response.json()).toEqual({ ...readiness, ...face })
  })

  it('200 só com os dados do mostrador quando não há nota', async () => {
    await putReadiness({ day: '2026-11-14', face })

    const response = await getReadiness(watchToken)

    expect(response.status).toBe(200)
    expect(await response.json()).toEqual({ day: '2026-11-14', ...face })
  })

  it('lê a linha antiga em claro, mesmo sem DATA_KEY', async () => {
    await sql(
      "insert into readiness (account_id, day, score, verdict, face) values ($1, '2026-11-12', 63, 'Moderado', $2::jsonb)",
      [tokenHash(accountKey), JSON.stringify(face)],
    )

    const withKey = await getReadiness(watchToken)
    const withoutKey = await getReadiness(watchToken, null)

    expect(await withKey.json()).toEqual({ ...readiness, ...face })
    expect(await withoutKey.json()).toEqual({ ...readiness, ...face })
  })

  it.each([
    ['blob corrompido', () => 'v1.abc.def.ghi'],
    ['texto que não é blob', () => 'lixo'],
    ['context de outra conta', () => seal(dataKey, JSON.stringify({ ...readiness, face }), readinessContext(makeToken(2)))],
    ['outra chave', () => seal(randomBytes(32), JSON.stringify({ ...readiness, face }), readinessContext())],
    ['JSON que não é objeto', () => seal(dataKey, '[1]', readinessContext())],
  ])('200 só com o dia quando o blob não abre: %s', async (_name, sealed) => {
    await sql("insert into readiness (account_id, day, sealed) values ($1, '2026-11-12', $2)", [tokenHash(accountKey), sealed()])

    const response = await getReadiness(watchToken)

    expect(response.status).toBe(200)
    expect(await response.json()).toEqual({ day: '2026-11-12' })
  })

  it('503 storage_unavailable sem DATA_KEY com linha cifrada', async () => {
    await putReadiness({ ...readiness, face })

    const response = await getReadiness(watchToken, null)

    expect(response.status).toBe(503)
    expect(response.headers.get('cache-control')).toBe('no-store')
    expect(await response.json()).toEqual({ error: 'storage_unavailable' })
    const logged = await sql<{ status: number }>("select status from request_log where method = 'GET' and route = 'watch/readiness'")
    expect(logged).toEqual([{ status: 503 }])
  })

  it('404 no_readiness sem nota', async () => {
    const response = await getReadiness(watchToken)

    expect(response.status).toBe(404)
    expect(response.headers.get('cache-control')).toBe('no-store')
    expect(await response.json()).toEqual({ error: 'no_readiness' })
  })

  it.each([
    ['token desconhecido', makeToken(200)],
    ['token malformado', 'curto'],
    ['chave de conta', accountKey],
  ])('401 com %s', async (_name, token) => {
    await putReadiness(readiness)

    const response = await getReadiness(token)

    expect(response.status).toBe(401)
    expect(response.headers.get('cache-control')).toBe('no-store')
    expect(await response.json()).toEqual({ error: 'unauthorized' })
  })

  it('401 sem Authorization', async () => {
    expect((await getReadiness()).status).toBe(401)
  })

  it('faz uma única query', async () => {
    await putReadiness(readiness)
    let calls = 0
    const counting = Object.assign(
      <T>(text: string, params?: unknown[]) => {
        calls++
        return sql<T>(text, params)
      },
      {
        transaction: (statements: Parameters<Sql['transaction']>[0]) => {
          calls++
          return sql.transaction(statements)
        },
      },
    ) as Sql

    const response = await getWatchReadinessRoute(
      makeRequest('GET', '/api/v1/watch/readiness', { token: watchToken }),
      counting,
      dataKey,
    )

    expect(response.status).toBe(200)
    expect(calls).toBe(1)
  })

  it('grava no request_log só método, rota, status e prefixo da conta', async () => {
    await getReadiness(watchToken)
    await putReadiness(readiness)
    await getReadiness(watchToken)
    await getReadiness(makeToken(200))

    const rows = await sql<{ method: string; route: string; status: number; record_count: number | null; account_prefix: string }>(
      "select method, route, status, record_count, account_prefix from request_log where route = 'watch/readiness' order by id",
    )
    const prefix = tokenHash(accountKey).slice(0, 8)
    expect(rows).toEqual([
      { method: 'GET', route: 'watch/readiness', status: 404, record_count: null, account_prefix: prefix },
      { method: 'PUT', route: 'watch/readiness', status: 204, record_count: null, account_prefix: prefix },
      { method: 'GET', route: 'watch/readiness', status: 200, record_count: null, account_prefix: prefix },
    ])
    const dump = JSON.stringify(await sql('select * from request_log'))
    expect(dump).not.toContain(tokenHash(watchToken).slice(0, 8))
    expect(dump).not.toContain(watchToken)
  })
})

describe('DELETE /api/v1/account com relógio', () => {
  it('apaga token e nota em cascata', async () => {
    await putToken({ tokenHash: tokenHash(watchToken) })
    await putReadiness(readiness)

    const response = await deleteAccountRoute(makeRequest('DELETE', '/api/v1/account', { token: accountKey }), sql)

    expect(response.status).toBe(204)
    expect(await sql('select * from watch_tokens')).toEqual([])
    expect(await sql('select * from readiness')).toEqual([])
    expect((await getReadiness(watchToken)).status).toBe(401)
  })
})
