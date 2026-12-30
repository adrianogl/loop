import { createHash } from 'node:crypto'
import { beforeEach, describe, expect, it } from 'vitest'
import { adminCreateInviteRoute, adminDeleteUserRoute, adminInviteActionRoute, adminOverviewRoute } from '../src/adminRoutes.js'
import { signupRoute } from '../src/authRoutes.js'
import type { Sql } from '../src/db.js'
import { installCodeHash, newInstallCode, normalizeInstallCode } from '../src/installCodes.js'
import { installRoute } from '../src/installRoutes.js'
import { newestIpa } from '../src/ipaStore.js'
import type { AuthEnv, IpaStore, Mail } from '../src/types.js'
import { confirmEmail, makeRequest, migratedSql } from './helpers.js'

const password = 'corrida-longa-42'

let sql: Sql
let sent: Mail[]
let now: Date
let env: AuthEnv
let adminToken: string
let signed: { pathname: string; validUntil: number }[]
let store: IpaStore

interface Delivery {
  link: string
  installCode: string
  installLink: string
  message: string
  mailed: boolean
  invite: { id: string; downloads: number; lastDownloadAt: string | null }
}

function post(path: string, body: unknown, token?: string, ip = '203.0.113.7'): Request {
  return makeRequest('POST', path, token === undefined ? { body: JSON.stringify(body), ip } : { body: JSON.stringify(body), token, ip })
}

async function invite(body: Record<string, unknown>): Promise<Delivery> {
  return (await (await adminCreateInviteRoute(post('/api/v1/admin/invites', body, adminToken), sql, env)).json()) as Delivery
}

async function install(code: string, download = false, ip?: string): Promise<Response> {
  return installRoute(post('/api/v1/install', { code, download }, undefined, ip), sql, env, store)
}

async function action(id: string, name: string): Promise<Response> {
  return adminInviteActionRoute(post('/api/v1/admin/invites/action', { id, action: name }, adminToken), sql, env)
}

beforeEach(async () => {
  sql = await migratedSql()
  sent = []
  signed = []
  now = new Date('2026-12-02T12:00:00.000Z')
  env = { mailer: { send: async (mail) => void sent.push(mail) }, appUrl: 'https://site.test/app', now: () => now, maxAccounts: 20, adminEmails: ['admin@exemplo.com'] }
  store = {
    latest: async () => ({ pathname: 'ipa/trAIning-1.74.0.ipa', version: '1.74.0', bytes: 64_000_000 }),
    signedUrl: async (pathname, validUntil) => {
      signed.push({ pathname, validUntil })
      return `https://blob.test/${pathname}?sig=x`
    },
  }
  const created = await signupRoute(post('/api/v1/auth/signup', { name: 'Adriano', email: 'admin@exemplo.com', password, device: 'Site' }), sql, env)
  adminToken = ((await created.json()) as { token: string }).token
  await confirmEmail(sql, 'admin@exemplo.com')
  sent = []
})

describe('código de instalação', () => {
  it('tem o formato LOOP-XXXX-XX e aceita minúscula e sem hífen', () => {
    const code = newInstallCode()
    expect(code).toMatch(/^LOOP-[2-9A-HJ-NP-Z]{4}-[2-9A-HJ-NP-Z]{2}$/)
    expect(normalizeInstallCode(code.toLowerCase().replace(/-/g, ''))).toBe(normalizeInstallCode(code))
    expect(normalizeInstallCode(code.slice(5).replace('-', ''))).toBe(normalizeInstallCode(code))
    expect(installCodeHash('LOOP-0OIL-11')).toBeUndefined()
  })

  it('códigos TRN já enviados continuam valendo com o mesmo hash', () => {
    const stored = createHash('sha256').update('TRN:4K7QM2').digest('hex')
    expect(installCodeHash('TRN-4K7Q-M2')).toBe(stored)
    expect(installCodeHash('LOOP-4K7Q-M2')).toBe(stored)
    expect(normalizeInstallCode('TRN2A3')).toBe('TRN2A3')
  })

  it('o convite por e-mail leva o código e o link da página de instalação', async () => {
    const created = await invite({ name: 'Ana Lima', email: 'ana@exemplo.com', channel: 'email' })

    expect(created.installLink).toBe(`https://site.test/instalar?codigo=${created.installCode}`)
    expect(sent[0]?.html).toContain(created.installCode)
    expect(sent[0]?.text).toContain(created.installLink)
    expect(created.message).toContain(created.installCode)
    expect(created.message).toContain('só para iPhone')
    expect(sent[0]?.html).toContain('só para iPhone')
  })
})

describe('download do app', () => {
  it('código válido mostra a versão sem gerar link nem contar download', async () => {
    const created = await invite({ name: 'Ana Lima', channel: 'link' })

    const response = await install(created.installCode)

    expect(response.status).toBe(200)
    expect(await response.json()).toEqual({ name: 'Ana', version: '1.74.0', bytes: 64_000_000 })
    expect(signed).toEqual([])
  })

  it('download gera link de 5 minutos e fica registrado no convite', async () => {
    const created = await invite({ name: 'Ana', channel: 'link' })

    const response = await install(created.installCode.toLowerCase(), true)
    const overview = (await (await adminOverviewRoute(makeRequest('GET', '/api/v1/admin/overview', { token: adminToken }), sql, env)).json()) as { invites: Delivery['invite'][] }

    expect(await response.json()).toMatchObject({ url: 'https://blob.test/ipa/trAIning-1.74.0.ipa?sig=x' })
    expect(signed).toEqual([{ pathname: 'ipa/trAIning-1.74.0.ipa', validUntil: now.getTime() + 5 * 60_000 }])
    expect(overview.invites[0]).toMatchObject({ downloads: 1, lastDownloadAt: now.toISOString() })
  })

  it('continua valendo depois do prazo do convite e depois da conta criada', async () => {
    const created = await invite({ name: 'Ana', channel: 'link' })
    now = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000)

    expect((await install(created.installCode)).status).toBe(200)
  })

  it('convite cancelado ou conta apagada deixam de liberar', async () => {
    const canceled = await invite({ name: 'Bruno', channel: 'link' })
    await action(canceled.invite.id, 'cancel')

    const accepted = await invite({ name: 'Carla', channel: 'link' })
    const signup = await signupRoute(post('/api/v1/auth/signup', { name: 'Carla', email: 'carla@exemplo.com', password, device: 'Site', inviteToken: new URL(accepted.link).searchParams.get('c') }), sql, env)
    expect(signup.status).toBe(201)
    const userId = (await sql<{ id: string }>("select id from users where email = 'carla@exemplo.com'"))[0]?.id ?? ''
    expect((await install(accepted.installCode)).status).toBe(200)
    await adminDeleteUserRoute(makeRequest('DELETE', `/api/v1/admin/users?id=${userId}`, { token: adminToken }), sql, env)

    expect((await install(canceled.installCode)).status).toBe(404)
    expect((await install(accepted.installCode)).status).toBe(404)
  })

  it('renovar o convite troca o código', async () => {
    const created = await invite({ name: 'Ana', channel: 'link' })
    const renewed = (await (await action(created.invite.id, 'renew')).json()) as Delivery

    expect(renewed.installCode).not.toBe(created.installCode)
    expect((await install(created.installCode)).status).toBe(404)
    expect((await install(renewed.installCode)).status).toBe(200)
  })

  it('código errado responde 404 e bloqueia o IP depois de 10 erros na hora', async () => {
    const created = await invite({ name: 'Ana', channel: 'link' })
    for (let attempt = 0; attempt < 10; attempt += 1) {
      expect((await install('TRN-2222-22')).status).toBe(404)
    }

    expect((await install(created.installCode)).status).toBe(429)
    expect((await install(created.installCode, false, '198.51.100.9')).status).toBe(200)
    now = new Date(now.getTime() + 61 * 60_000)
    expect((await install(created.installCode)).status).toBe(200)
  })

  it('sem arquivo publicado responde 503', async () => {
    const created = await invite({ name: 'Ana', channel: 'link' })
    store = { ...store, latest: async () => undefined }

    expect(await (await install(created.installCode)).json()).toEqual({ error: 'ipa_unavailable' })
  })
})

describe('reenvio do código para quem já tem conta', () => {
  it('gera código novo e manda o e-mail de instalação', async () => {
    const created = await invite({ name: 'Rafael', email: 'rafael@exemplo.com', channel: 'email' })
    await signupRoute(post('/api/v1/auth/signup', { name: 'Rafael', email: 'rafael@exemplo.com', password, device: 'Site', inviteToken: new URL(created.link).searchParams.get('c') }), sql, env)
    sent = []

    const response = await action(created.invite.id, 'install')
    const body = (await response.json()) as Delivery

    expect(body.mailed).toBe(true)
    expect(sent[0]?.subject).toBe('Seu código de instalação do loop')
    expect(sent[0]?.text).toContain(body.installCode)
    expect((await install(created.installCode)).status).toBe(404)
    expect((await install(body.installCode)).status).toBe(200)
  })

  it('convite ainda pendente usa renovar, não o reenvio', async () => {
    const created = await invite({ name: 'Rafael', channel: 'link' })

    expect((await action(created.invite.id, 'install')).status).toBe(409)
  })
})

describe('arquivo mais novo no Blob', () => {
  it('escolhe a maior versão e ignora outros arquivos', () => {
    const file = newestIpa([
      { pathname: 'ipa/trAIning-1.9.0.ipa', size: 1 },
      { pathname: 'ipa/trAIning-1.10.0.ipa', size: 2 },
      { pathname: 'ipa/leia-me.txt', size: 3 },
    ])
    expect(file).toEqual({ pathname: 'ipa/trAIning-1.10.0.ipa', version: '1.10.0', bytes: 2 })
  })
})
