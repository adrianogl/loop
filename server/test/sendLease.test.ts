import { beforeEach, describe, expect, it } from 'vitest'
import { dispatch } from '../src/apiRouter.js'
import type { Sql } from '../src/db.js'
import type { SendLeaseGrant } from '../src/sendLease.types.js'
import { SEND_LEASE } from '../src/sendLeaseConstants.js'
import { sendLeaseRoute } from '../src/sendLeaseRoutes.js'
import { createSession, createUser } from '../src/users.js'
import { makeRequest, makeToken, migratedSql } from './helpers.js'

const PHONE = '11111111-1111-4111-8111-111111111111'
const PAD = '22222222-2222-4222-8222-222222222222'
const PATH = '/api/v1/send-lease'
const START = new Date('2026-12-26T12:00:00Z')

let sql: Sql
let token: string
let now: Date

function advance(seconds: number): void {
  now = new Date(now.getTime() + seconds * 1000)
}

async function member(email: string): Promise<string> {
  const created = await createUser(sql, { name: 'Teste', email, passwordHash: 'x', legacyAccountId: undefined, role: 'member' }, 10)
  if (created.status !== 'created') throw new Error(created.status)
  return createSession(sql, created.user.id, 'iPhone', START)
}

function post(body: unknown, bearer: string = token): Promise<Response> {
  return sendLeaseRoute(makeRequest('POST', PATH, { token: bearer, body: JSON.stringify(body) }), sql, { now: () => now })
}

async function acquire(holder: string, extra: Record<string, unknown> = {}, bearer: string = token): Promise<SendLeaseGrant> {
  const response = await post({ name: 'garmin', holder, ttlSeconds: 60, ...extra }, bearer)
  expect(response.status).toBe(200)
  return (await response.json()) as SendLeaseGrant
}

async function release(holder: string, name = 'garmin'): Promise<Response> {
  return sendLeaseRoute(makeRequest('DELETE', `${PATH}?name=${name}&holder=${holder}`, { token }), sql, { now: () => now })
}

beforeEach(async () => {
  sql = await migratedSql()
  now = START
  token = await member('a@example.com')
})

describe('reserva de envio', () => {
  it('concede quando está livre e nega ao outro aparelho', async () => {
    expect(await acquire(PHONE)).toEqual({ granted: true, takenOver: false, expiresAt: '2026-12-26T12:01:00.000Z' })
    expect(await acquire(PAD)).toEqual({ granted: false, takenOver: false, expiresAt: null })
  })

  it('pedidos simultâneos têm um só vencedor', async () => {
    const grants = await Promise.all([PHONE, PAD, PHONE.replace('1', '3'), PAD.replace('2', '4')].map((holder) => acquire(holder)))

    expect(grants.filter((grant) => grant.granted)).toHaveLength(1)
  })

  it('disputa por reserva vencida tem um só vencedor', async () => {
    await acquire(PHONE)
    advance(61)

    const grants = await Promise.all([PAD, PAD.replace('2', '4'), PAD.replace('2', '5')].map((holder) => acquire(holder)))

    expect(grants.filter((grant) => grant.granted)).toEqual([expect.objectContaining({ takenOver: true })])
  })

  it('o mesmo aparelho renova e estende a validade', async () => {
    await acquire(PHONE)
    advance(50)

    expect(await acquire(PHONE, { renew: true })).toEqual({ granted: true, takenOver: false, expiresAt: '2026-12-26T12:01:50.000Z' })
    advance(50)
    expect((await acquire(PAD)).granted).toBe(false)
  })

  it('o dono retoma a própria reserva vencida sem contar como assumida', async () => {
    await acquire(PHONE)
    advance(61)

    expect(await acquire(PHONE)).toMatchObject({ granted: true, takenOver: false })
  })

  it('reserva assumida continua marcada até ser liberada', async () => {
    await acquire(PHONE)
    advance(61)

    expect(await acquire(PAD)).toMatchObject({ granted: true, takenOver: true })
    expect(await acquire(PAD, { renew: true })).toMatchObject({ granted: true, takenOver: true })
    await release(PAD)
    expect(await acquire(PHONE)).toMatchObject({ granted: true, takenOver: false })
  })

  it('renovação falha depois que outro aparelho assumiu, mesmo que já tenha liberado', async () => {
    await acquire(PHONE)
    advance(61)
    await acquire(PAD)

    expect((await acquire(PHONE, { renew: true })).granted).toBe(false)
    await release(PAD)
    expect((await acquire(PHONE, { renew: true })).granted).toBe(false)
    expect((await acquire(PHONE)).granted).toBe(true)
  })

  it('só o dono libera', async () => {
    await acquire(PHONE)

    expect(await (await release(PAD)).json()).toEqual({ released: false })
    expect((await acquire(PAD)).granted).toBe(false)
    expect(await (await release(PHONE)).json()).toEqual({ released: true })
    expect(await acquire(PAD)).toMatchObject({ granted: true, takenOver: false })
  })

  it('contas diferentes não disputam', async () => {
    const other = await member('b@example.com')
    await acquire(PHONE)

    expect((await acquire(PAD, {}, other)).granted).toBe(true)
  })

  it.each([
    [1, SEND_LEASE.minTtlSeconds],
    [86_400, SEND_LEASE.maxTtlSeconds],
    [undefined, SEND_LEASE.defaultTtlSeconds],
  ])('ttl %s vira %s segundos', async (ttlSeconds, expected) => {
    const grant = await acquire(PHONE, { ttlSeconds })

    expect(grant.expiresAt).toBe(new Date(START.getTime() + expected * 1000).toISOString())
  })

  it('não distingue maiúsculas no holder', async () => {
    const holder = 'abcdefab-1111-4111-8111-111111111111'
    await acquire(holder.toUpperCase())

    expect((await acquire(holder, { renew: true })).granted).toBe(true)
  })
})

describe('validação da reserva', () => {
  it.each<[string, unknown, string]>([
    ['array', [], 'invalid_json'],
    ['nome ausente', { holder: PHONE }, 'invalid_name'],
    ['nome desconhecido', { name: 'outro', holder: PHONE }, 'invalid_name'],
    ['holder fora de UUID', { name: 'garmin', holder: 'iphone' }, 'invalid_holder'],
    ['ttl texto', { name: 'garmin', holder: PHONE, ttlSeconds: '60' }, 'invalid_ttl'],
    ['ttl fracionado', { name: 'garmin', holder: PHONE, ttlSeconds: 1.5 }, 'invalid_ttl'],
    ['ttl zero', { name: 'garmin', holder: PHONE, ttlSeconds: 0 }, 'invalid_ttl'],
    ['renew texto', { name: 'garmin', holder: PHONE, renew: 'sim' }, 'invalid_renew'],
  ])('recusa %s', async (_name, body, error) => {
    const response = await post(body)

    expect(response.status).toBe(400)
    expect(await response.json()).toEqual({ error })
  })

  it('recusa corpo que não é JSON e corpo grande', async () => {
    const send = (body: string) =>
      sendLeaseRoute(new Request(`https://loop.test${PATH}`, { method: 'POST', headers: { authorization: `Bearer ${token}` }, body }), sql, { now: () => now })

    expect(await (await send('{')).json()).toEqual({ error: 'invalid_json' })
    expect((await send(JSON.stringify({ name: 'x'.repeat(2000) }))).status).toBe(413)
  })

  it('liberar também valida nome e holder', async () => {
    expect(await (await release(PHONE, 'outro')).json()).toEqual({ error: 'invalid_name' })
    expect(await (await release('x')).json()).toEqual({ error: 'invalid_holder' })
  })

  it('exige sessão', async () => {
    const anonymous = await sendLeaseRoute(makeRequest('POST', PATH, { body: JSON.stringify({ name: 'garmin', holder: PHONE }) }), sql, { now: () => now })

    expect(anonymous.status).toBe(401)
    expect((await post({ name: 'garmin', holder: PHONE }, makeToken(9))).status).toBe(401)
  })

  it('passa pelo roteador e recusa outros métodos', async () => {
    const live = await createSessionNow()
    const granted = await dispatch(makeRequest('POST', PATH, { token: live, body: JSON.stringify({ name: 'garmin', holder: PHONE }) }), sql)

    expect(await granted.json()).toMatchObject({ granted: true })
    expect((await dispatch(makeRequest('GET', PATH, { token: live }), sql)).status).toBe(405)
  })

  it('apagar o usuário apaga a reserva', async () => {
    await acquire(PHONE)
    await sql('delete from users')

    expect(await sql('select * from send_leases')).toEqual([])
  })
})

async function createSessionNow(): Promise<string> {
  const rows = await sql<{ id: string }>('select id from users limit 1')
  return createSession(sql, rows[0]?.id ?? '', 'iPhone', new Date())
}
