import { randomBytes } from 'node:crypto'
import { beforeEach, describe, expect, it } from 'vitest'
import { signupRoute } from '../src/authRoutes.js'
import { dispatch } from '../src/apiRouter.js'
import { PHOTO_MAX_BYTES } from '../src/constants.js'
import type { Sql } from '../src/db.js'
import { createAccountRoute, deleteAccountRoute, deletePhotoRoute, getPhotoRoute, putPhotoRoute } from '../src/routes.js'
import type { AuthEnv } from '../src/types.js'
import { makeRequest, makeToken, migratedSql } from './helpers.js'

const accountKey = makeToken(1)
const otherKey = makeToken(2)
const dataKey = randomBytes(32)
const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4, 5, 0xff, 0xd9])

let sql: Sql

function photoRequest(method: string, token: string | undefined, body?: Uint8Array, type = 'image/jpeg'): Request {
  const headers = new Headers()
  if (token !== undefined) headers.set('authorization', `Bearer ${token}`)
  const init: RequestInit = { method, headers }
  if (body !== undefined) {
    headers.set('content-type', type)
    init.body = new Blob([new Uint8Array(body)])
  }
  return new Request('https://sync.test/api/v1/account/photo', init)
}

function put(body: Uint8Array, token = accountKey, type = 'image/jpeg', key: Buffer | null = dataKey): Promise<Response> {
  return putPhotoRoute(photoRequest('PUT', token, body, type), sql, key ?? undefined)
}

function get(token: string | undefined = accountKey, key: Buffer | undefined = dataKey): Promise<Response> {
  return getPhotoRoute(photoRequest('GET', token), sql, key)
}

async function createAccount(key: string, ip: string): Promise<void> {
  const response = await createAccountRoute(makeRequest('POST', '/api/v1/account', { token: key, ip }), sql, new Date())
  expect(response.status).toBe(201)
}

beforeEach(async () => {
  sql = await migratedSql()
  await createAccount(accountKey, '1.1.1.1')
})

describe('PUT /api/v1/account/photo', () => {
  it('grava a foto cifrada e o GET devolve os mesmos bytes', async () => {
    const saved = await put(jpeg)
    const response = await get()

    expect(saved.status).toBe(204)
    expect(response.status).toBe(200)
    expect(response.headers.get('content-type')).toBe('image/jpeg')
    expect(response.headers.get('cache-control')).toBe('private, no-store')
    expect(new Uint8Array(await response.arrayBuffer())).toEqual(jpeg)
    const rows = await sql<{ sealed: string }>('select sealed from account_photos')
    expect(rows).toHaveLength(1)
    expect(rows[0]?.sealed).not.toContain(Buffer.from(jpeg).toString('base64'))
  })

  it('troca a foto anterior', async () => {
    const next = new Uint8Array([0xff, 0xd8, 0xff, 0xdb, 9, 9])
    await put(jpeg)

    await put(next)

    expect(new Uint8Array(await (await get()).arrayBuffer())).toEqual(next)
    expect(await sql('select account_id from account_photos')).toHaveLength(1)
  })

  it('recusa tipo diferente de image/jpeg', async () => {
    const response = await put(jpeg, accountKey, 'image/png')

    expect(response.status).toBe(415)
    expect(await response.json()).toEqual({ error: 'invalid_photo_type' })
  })

  it('recusa corpo que não é JPEG', async () => {
    const response = await put(new Uint8Array([0x89, 0x50, 0x4e, 0x47]))

    expect(response.status).toBe(400)
    expect(await response.json()).toEqual({ error: 'invalid_photo' })
  })

  it('recusa foto acima do limite', async () => {
    const big = new Uint8Array(PHOTO_MAX_BYTES + 1)
    big.set([0xff, 0xd8, 0xff])

    const response = await put(big)

    expect(response.status).toBe(413)
    expect(await response.json()).toEqual({ error: 'photo_too_large' })
    expect(await sql('select account_id from account_photos')).toEqual([])
  })

  it('aceita foto no limite', async () => {
    const edge = new Uint8Array(PHOTO_MAX_BYTES)
    edge.set([0xff, 0xd8, 0xff])

    expect((await put(edge)).status).toBe(204)
  })

  it('503 sem DATA_KEY', async () => {
    const response = await put(jpeg, accountKey, 'image/jpeg', null)

    expect(response.status).toBe(503)
    expect(await response.json()).toEqual({ error: 'storage_unavailable' })
  })

  it('401 sem token ou com conta inexistente', async () => {
    expect((await putPhotoRoute(photoRequest('PUT', undefined, jpeg), sql, dataKey)).status).toBe(401)
    expect((await put(jpeg, makeToken(9))).status).toBe(401)
  })
})

describe('GET /api/v1/account/photo', () => {
  it('404 sem foto', async () => {
    const response = await get()

    expect(response.status).toBe(404)
    expect(await response.json()).toEqual({ error: 'no_photo' })
  })

  it('a foto de uma conta nunca volta para outra', async () => {
    await createAccount(otherKey, '2.2.2.2')
    await put(jpeg)

    const response = await get(otherKey)

    expect(response.status).toBe(404)
  })

  it('não abre a foto com o contexto de outra conta', async () => {
    await createAccount(otherKey, '2.2.2.2')
    await put(jpeg)
    await sql("update account_photos set account_id = (select id from accounts where id <> account_id limit 1)")

    const response = await get(otherKey)

    expect(response.status).toBe(404)
  })

  it('401 sem token', async () => {
    expect((await getPhotoRoute(photoRequest('GET', undefined), sql, dataKey)).status).toBe(401)
  })
})

describe('DELETE /api/v1/account/photo', () => {
  it('apaga a foto e responde 204 mesmo sem foto', async () => {
    await put(jpeg)

    const first = await deletePhotoRoute(photoRequest('DELETE', accountKey), sql)
    const second = await deletePhotoRoute(photoRequest('DELETE', accountKey), sql)

    expect(first.status).toBe(204)
    expect(second.status).toBe(204)
    expect((await get()).status).toBe(404)
  })

  it('apaga só a foto da própria conta', async () => {
    await createAccount(otherKey, '2.2.2.2')
    await put(jpeg)
    await put(jpeg, otherKey)

    await deletePhotoRoute(photoRequest('DELETE', otherKey), sql)

    expect((await get()).status).toBe(200)
    expect((await get(otherKey)).status).toBe(404)
  })
})

describe('conta e roteador', () => {
  it('apagar a conta apaga a foto', async () => {
    await put(jpeg)

    const deleted = await deleteAccountRoute(makeRequest('DELETE', '/api/v1/account', { token: accountKey }), sql)

    expect(deleted.status).toBe(204)
    expect(await sql('select account_id from account_photos')).toEqual([])
  })

  it('a sessão do usuário envia e lê a foto', async () => {
    const env: AuthEnv = { mailer: { send: async () => undefined }, appUrl: 'https://site.test', now: () => new Date(), maxAccounts: 3, adminEmails: [] }
    const signup = await signupRoute(
      makeRequest('POST', '/api/v1/auth/signup', { body: JSON.stringify({ name: 'Atleta', email: 'atleta@exemplo.com', password: 'corrida-longa-42', device: 'iPhone' }), ip: '3.3.3.3' }),
      sql,
      env,
    )
    const { token } = (await signup.json()) as { token: string }

    expect((await put(jpeg, token)).status).toBe(204)
    expect(new Uint8Array(await (await get(token)).arrayBuffer())).toEqual(jpeg)
  })

  it('o roteador atende GET, PUT e DELETE em account/photo', async () => {
    const response = await dispatch(photoRequest('PATCH', accountKey), sql)

    expect(response.status).toBe(405)
    expect(response.headers.get('allow')).toBe('GET, PUT, DELETE')
  })
})
