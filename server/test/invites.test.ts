import { beforeEach, describe, expect, it } from 'vitest'
import { adminCreateInviteRoute, adminDeleteInviteRoute, adminDeleteUserRoute, adminInviteActionRoute, adminOverviewRoute, invitePreviewRoute } from '../src/adminRoutes.js'
import { inviteByInstallCode } from '../src/invites.js'
import { loginRoute, signupRoute, verifyEmailRoute } from '../src/authRoutes.js'
import type { Sql } from '../src/db.js'
import type { AuthEnv, Mail } from '../src/types.js'
import { tokenHash } from '../src/users.js'
import { confirmEmail, createLegacyAccount, makeRequest, makeToken, migratedSql } from './helpers.js'

const password = 'corrida-longa-42'

let sql: Sql
let sent: Mail[]
let now: Date
let env: AuthEnv
let adminToken: string

function req(method: string, path: string, body?: unknown, token?: string, headers: Record<string, string> = {}): Request {
  const request = makeRequest(method, path, body === undefined ? (token === undefined ? {} : { token }) : token === undefined ? { body: JSON.stringify(body) } : { body: JSON.stringify(body), token })
  for (const [key, value] of Object.entries(headers)) {
    request.headers.set(key, value)
  }
  return request
}

async function invite(body: Record<string, unknown>): Promise<{ link: string; message: string; invite: { id: string; status: string } }> {
  const response = await adminCreateInviteRoute(req('POST', '/api/v1/admin/invites', body, adminToken), sql, env)
  return (await response.json()) as { link: string; message: string; invite: { id: string; status: string } }
}

function tokenFrom(link: string): string {
  return new URL(link).searchParams.get('c') ?? ''
}

async function guestSignup(inviteToken: string, email = 'marina@exemplo.com', headers: Record<string, string> = {}): Promise<Response> {
  return signupRoute(req('POST', '/api/v1/auth/signup', { name: 'Marina', email, password, device: 'Site', inviteToken }, undefined, headers), sql, env)
}

beforeEach(async () => {
  sql = await migratedSql()
  sent = []
  now = new Date('2026-11-14T12:00:00.000Z')
  env = { mailer: { send: async (mail) => void sent.push(mail) }, appUrl: 'https://site.test/app', now: () => now, maxAccounts: 20, adminEmails: ['admin@exemplo.com'] }
  const created = await signupRoute(req('POST', '/api/v1/auth/signup', { name: 'Adriano', email: 'Admin@Exemplo.com', password, device: 'Site' }), sql, env)
  adminToken = ((await created.json()) as { token: string }).token
  await confirmEmail(sql, 'admin@exemplo.com')
  sent = []
})

describe('cadastro só por convite', () => {
  it('sem convite e sem ser administrador, recusa', async () => {
    const response = await signupRoute(req('POST', '/api/v1/auth/signup', { name: 'X', email: 'x@exemplo.com', password, device: 'Site' }), sql, env)

    expect(response.status).toBe(403)
    expect(await response.json()).toEqual({ error: 'invite_required' })
  })

  it('o convite cria uma conta de convidado e não vale de novo', async () => {
    const created = await invite({ name: 'Marina', channel: 'link' })

    const first = await guestSignup(tokenFrom(created.link))
    const again = await guestSignup(tokenFrom(created.link), 'outra@exemplo.com')
    const body = (await first.json()) as { user: { role: string; admin: boolean } }

    expect(first.status).toBe(201)
    expect(body.user.role).toBe('guest')
    expect(body.user.admin).toBe(false)
    expect(again.status).toBe(400)
    expect(await again.json()).toEqual({ error: 'invalid_invite' })
  })

  it('convite vencido depois de 7 dias', async () => {
    const created = await invite({ name: 'Marina', channel: 'link' })
    now = new Date(now.getTime() + 8 * 24 * 60 * 60 * 1000)

    expect((await guestSignup(tokenFrom(created.link))).status).toBe(400)
  })

  it.each(['x-loop-client', 'x-training-client'])('convidado se cadastra e entra pelo app com %s', async (header) => {
    const created = await invite({ name: 'Marina', channel: 'link' })
    const signup = await guestSignup(tokenFrom(created.link), 'marina@exemplo.com', { [header]: 'app' })
    const login = await loginRoute(req('POST', '/api/v1/auth/login', { email: 'marina@exemplo.com', password, device: 'iPhone' }, undefined, { [header]: 'app' }), sql, env)

    expect(signup.status).toBe(201)
    expect(login.status).toBe(200)
  })

  it('a prévia do convite mostra quem convidou', async () => {
    const created = await invite({ name: 'Marina', channel: 'whatsapp' })

    const preview = await invitePreviewRoute(req('GET', `/api/v1/invites/preview?c=${tokenFrom(created.link)}`), sql, env)

    expect(await preview.json()).toMatchObject({ name: 'Marina', inviterName: 'Adriano', email: null })
    expect(created.message).toContain('Adriano te convidou')
    expect(created.message).toContain(created.link)
    expect(created.link.startsWith('https://site.test/app/convite?c=')).toBe(true)
  })
})

describe('e-mail de administrador', () => {
  const second = 'segundo@exemplo.com'

  beforeEach(() => {
    env.adminEmails = ['admin@exemplo.com', second]
  })

  const signup = (email: string, extra: Record<string, unknown> = {}) =>
    signupRoute(req('POST', '/api/v1/auth/signup', { name: 'X', email, password, device: 'Site', ...extra }), sql, env)

  const linkToken = () => /confirmar\?token=([A-Za-z0-9_-]+)/.exec(sent.at(-1)?.text ?? '')?.[1] ?? ''

  it('o primeiro administrador entra sem convite e só administra depois de confirmar o e-mail', async () => {
    await sql('delete from accounts')
    const created = (await (await signup('admin@exemplo.com')).json()) as { token: string; user: { admin: boolean } }
    const overview = () => adminOverviewRoute(req('GET', '/api/v1/admin/overview', undefined, created.token), sql, env)
    const before = await overview()

    await verifyEmailRoute(req('POST', '/api/v1/auth/verify', { token: linkToken() }), sql, env)
    const after = await overview()

    expect(created.user.admin).toBe(false)
    expect([before.status, after.status]).toEqual([403, 200])
  })

  it('com um administrador confirmado, outro e-mail de administrador precisa de convite', async () => {
    const response = await signup(second)

    expect(response.status).toBe(403)
    expect(await response.json()).toEqual({ error: 'invite_required' })
  })

  it('a chave antiga não dispensa o convite do e-mail de administrador', async () => {
    const legacyKey = makeToken(7)
    await createLegacyAccount(sql, legacyKey)

    expect((await signup(second, { legacyKey })).status).toBe(403)
  })

  it('convite de outra pessoa não cadastra um e-mail de administrador', async () => {
    const link = await invite({ name: 'Marina', channel: 'link' })
    const other = await invite({ name: 'Rafael', email: 'rafael@exemplo.com', channel: 'link' })

    const statuses = [await signup(second, { inviteToken: tokenFrom(link.link) }), await signup(second, { inviteToken: tokenFrom(other.link) })].map((response) => response.status)

    expect(statuses).toEqual([400, 400])
    expect((await guestSignup(tokenFrom(link.link))).status).toBe(201)
  })

  it('convite feito para o e-mail de administrador cadastra e é gasto', async () => {
    const created = await invite({ name: 'Segundo', email: 'Segundo@Exemplo.com', channel: 'link' })

    const response = await signup(second, { inviteToken: tokenFrom(created.link) })
    const again = await guestSignup(tokenFrom(created.link))

    expect(response.status).toBe(201)
    expect(await response.json()).toMatchObject({ user: { role: 'member', admin: false } })
    expect(again.status).toBe(400)
  })

  it('conta de administrador criada sem convite não confirma depois que outro administrador confirmou', async () => {
    await sql('update users set email_verified_at = null')
    await signup(second)
    const token = linkToken()
    await confirmEmail(sql, 'admin@exemplo.com')

    const response = await verifyEmailRoute(req('POST', '/api/v1/auth/verify', { token }), sql, env)

    expect(response.status).toBe(400)
    expect(await response.json()).toEqual({ error: 'invalid_token' })
    expect(await sql('select 1 from users where email = $1 and email_verified_at is not null', [second])).toEqual([])
  })

  it('administrador convidado confirma o e-mail e passa a administrar', async () => {
    const created = await invite({ name: 'Segundo', email: second, channel: 'link' })
    const { token } = (await (await signup(second, { inviteToken: tokenFrom(created.link) })).json()) as { token: string }

    const verified = await verifyEmailRoute(req('POST', '/api/v1/auth/verify', { token: linkToken() }), sql, env)
    const overview = await adminOverviewRoute(req('GET', '/api/v1/admin/overview', undefined, token), sql, env)

    expect([verified.status, overview.status]).toEqual([204, 200])
  })

  it('convite cancelado no meio do cadastro mantém a conta antiga', async () => {
    const legacyKey = makeToken(7)
    await createLegacyAccount(sql, legacyKey)
    const created = await invite({ name: 'Segundo', email: second, channel: 'link' })
    const canceling = Object.assign(
      async (text: string, params?: unknown[]) => {
        if (text.includes('insert into users')) {
          await sql('update invites set canceled_at = now()')
        }
        return sql(text, params)
      },
      { transaction: sql.transaction },
    ) as Sql

    const response = await signupRoute(
      req('POST', '/api/v1/auth/signup', { name: 'X', email: second, password, device: 'Site', legacyKey, inviteToken: tokenFrom(created.link) }),
      canceling,
      env,
    )

    expect(response.status).toBe(400)
    expect(await sql('select id from accounts where id = $1', [tokenHash(legacyKey)])).toHaveLength(1)
    expect(await sql('select id from users where email = $1', [second])).toEqual([])
  })

  it('o administrador remove uma conta não confirmada com e-mail de administrador', async () => {
    const created = await invite({ name: 'Segundo', email: second, channel: 'link' })
    await signup(second, { inviteToken: tokenFrom(created.link) })
    const overview = (await (await adminOverviewRoute(req('GET', '/api/v1/admin/overview', undefined, adminToken), sql, env)).json()) as { users: { id: string; email: string; admin: boolean }[] }
    const row = overview.users.find((user) => user.email === second)

    const removed = await adminDeleteUserRoute(req('DELETE', `/api/v1/admin/users?id=${row?.id}`, undefined, adminToken), sql, env)

    expect(row?.admin).toBe(false)
    expect(removed.status).toBe(204)
  })
})

describe('administração', () => {
  it('só o administrador acessa', async () => {
    const created = await invite({ name: 'Marina', channel: 'link' })
    const guest = ((await (await guestSignup(tokenFrom(created.link))).json()) as { token: string }).token

    const forbidden = await adminOverviewRoute(req('GET', '/api/v1/admin/overview', undefined, guest), sql, env)
    const anonymous = await adminOverviewRoute(req('GET', '/api/v1/admin/overview'), sql, env)

    expect([forbidden.status, anonymous.status]).toEqual([403, 401])
  })

  it('convite por e-mail envia a mensagem com o link', async () => {
    const created = await invite({ name: 'Rafael', email: 'rafael@exemplo.com', channel: 'email' })

    expect(sent.map((mail) => mail.to)).toEqual(['rafael@exemplo.com'])
    expect(sent[0]?.text).toContain(created.link)
  })

  it('cancelar invalida o link e renovar gera outro', async () => {
    const created = await invite({ name: 'Bruno', channel: 'link' })

    await adminInviteActionRoute(req('POST', '/api/v1/admin/invites/action', { id: created.invite.id, action: 'cancel' }, adminToken), sql, env)
    const canceled = await guestSignup(tokenFrom(created.link), 'bruno@exemplo.com')
    const renewed = (await (await adminInviteActionRoute(req('POST', '/api/v1/admin/invites/action', { id: created.invite.id, action: 'renew' }, adminToken), sql, env)).json()) as { link: string }
    const accepted = await guestSignup(tokenFrom(renewed.link), 'bruno@exemplo.com')

    expect([canceled.status, accepted.status]).toEqual([400, 201])
  })

  it('exclui convite pendente, cancelado e vencido e o link deixa de funcionar', async () => {
    const pending = await invite({ name: 'Ana', channel: 'link' })
    const canceled = await invite({ name: 'Bia', channel: 'link' })
    await adminInviteActionRoute(req('POST', '/api/v1/admin/invites/action', { id: canceled.invite.id, action: 'cancel' }, adminToken), sql, env)
    const expired = await invite({ name: 'Caio', channel: 'link' })
    await sql('update invites set expires_at = $2 where id = $1', [expired.invite.id, new Date(now.getTime() - 1000).toISOString()])

    const statuses: number[] = []
    for (const created of [pending, canceled, expired]) {
      statuses.push((await adminDeleteInviteRoute(req('DELETE', `/api/v1/admin/invites?id=${created.invite.id}`, undefined, adminToken), sql, env)).status)
    }
    const signup = await guestSignup(tokenFrom(pending.link), 'ana@exemplo.com')
    const overview = (await (await adminOverviewRoute(req('GET', '/api/v1/admin/overview', undefined, adminToken), sql, env)).json()) as { invites: unknown[] }

    expect(statuses).toEqual([204, 204, 204])
    expect(signup.status).toBe(400)
    expect(overview.invites).toEqual([])
  })

  it('recusa excluir convite aceito, inexistente ou sem ser administrador', async () => {
    const created = await invite({ name: 'Marina', channel: 'link' })
    const guest = ((await (await guestSignup(tokenFrom(created.link))).json()) as { token: string }).token
    const other = await invite({ name: 'Ana', channel: 'link' })

    const accepted = await adminDeleteInviteRoute(req('DELETE', `/api/v1/admin/invites?id=${created.invite.id}`, undefined, adminToken), sql, env)
    const missing = await adminDeleteInviteRoute(req('DELETE', '/api/v1/admin/invites?id=nao-existe', undefined, adminToken), sql, env)
    const forbidden = await adminDeleteInviteRoute(req('DELETE', `/api/v1/admin/invites?id=${other.invite.id}`, undefined, guest), sql, env)

    expect([accepted.status, missing.status, forbidden.status]).toEqual([409, 404, 403])
    expect(await accepted.json()).toEqual({ error: 'already_accepted' })
    expect(await sql('select id from invites where id = $1', [other.invite.id])).toHaveLength(1)
  })

  it('o código de instalação de convite excluído deixa de valer', async () => {
    const created = await invite({ name: 'Ana', channel: 'link' })
    const code = ((await (await adminInviteActionRoute(req('POST', '/api/v1/admin/invites/action', { id: created.invite.id, action: 'renew' }, adminToken), sql, env)).json()) as { installCode: string }).installCode

    const before = await inviteByInstallCode(sql, code)
    await adminDeleteInviteRoute(req('DELETE', `/api/v1/admin/invites?id=${created.invite.id}`, undefined, adminToken), sql, env)

    expect(before?.id).toBe(created.invite.id)
    expect(await inviteByInstallCode(sql, code)).toBeUndefined()
  })

  it('o painel traz métricas, contas e convites', async () => {
    const created = await invite({ name: 'Marina', channel: 'link' })
    await guestSignup(tokenFrom(created.link))
    now = new Date(now.getTime() + 60_000)
    await invite({ name: 'Rafael', channel: 'whatsapp' })

    const body = (await (await adminOverviewRoute(req('GET', '/api/v1/admin/overview', undefined, adminToken), sql, env)).json()) as {
      overview: { accounts: number; maxAccounts: number; pendingInvites: number; activeAccounts: number }
      users: { name: string; role: string; admin: boolean }[]
      invites: { name: string; status: string }[]
    }

    expect(body.overview).toMatchObject({ accounts: 2, maxAccounts: 20, pendingInvites: 1, activeAccounts: 2 })
    expect(body.users.map((user) => [user.name, user.role, user.admin])).toEqual([['Adriano', 'member', true], ['Marina', 'guest', false]])
    expect(body.invites.map((row) => [row.name, row.status])).toEqual([['Rafael', 'pending'], ['Marina', 'accepted']])
  })

  it('remove um convidado mas nunca o administrador', async () => {
    const created = await invite({ name: 'Marina', channel: 'link' })
    await guestSignup(tokenFrom(created.link))
    const users = (await (await adminOverviewRoute(req('GET', '/api/v1/admin/overview', undefined, adminToken), sql, env)).json()) as { users: { id: string; admin: boolean }[] }
    const guestId = users.users.find((user) => !user.admin)?.id
    const adminId = users.users.find((user) => user.admin)?.id

    const removed = await adminDeleteUserRoute(req('DELETE', `/api/v1/admin/users?id=${guestId}`, undefined, adminToken), sql, env)
    const self = await adminDeleteUserRoute(req('DELETE', `/api/v1/admin/users?id=${adminId}`, undefined, adminToken), sql, env)

    expect([removed.status, self.status]).toEqual([204, 409])
    expect(await sql('select id from users where id = $1', [guestId])).toEqual([])
  })
})
