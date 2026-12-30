import { beforeEach, describe, expect, it } from 'vitest'
import { DEFAULT_MAX_ACCOUNT_BYTES, DEFAULT_MAX_ACCOUNTS } from '../src/constants.js'
import type { Sql } from '../src/db.js'
import { limitsFromEnv } from '../src/limits.js'
import { deleteAccountRoute, pullChangesRoute, pushChangesRoute } from '../src/routes.js'
import { createLegacyAccount, makeRequest, makeToken, migratedSql, record } from './helpers.js'

describe('DELETE /api/v1/account', () => {
  let sql: Sql

  beforeEach(async () => {
    sql = await migratedSql()
  })

  it('apaga conta e registros com 204', async () => {
    const token = makeToken(1)
    await createLegacyAccount(sql, token)
    await pushChangesRoute(makeRequest('POST', '/api/v1/changes', { token, body: JSON.stringify({ records: [record()] }) }), sql)

    const response = await deleteAccountRoute(makeRequest('DELETE', '/api/v1/account', { token }), sql)

    expect(response.status).toBe(204)
    expect(await response.text()).toBe('')
    expect(await sql('select * from records')).toEqual([])
    expect((await pullChangesRoute(makeRequest('GET', '/api/v1/changes', { token }), sql)).status).toBe(401)
  })

  it('401 para conta inexistente', async () => {
    const response = await deleteAccountRoute(makeRequest('DELETE', '/api/v1/account', { token: makeToken(9) }), sql)

    expect(response.status).toBe(401)
  })
})

describe('limitsFromEnv', () => {
  it('usa os padrões sem env', () => {
    expect(limitsFromEnv({})).toEqual({ maxAccounts: DEFAULT_MAX_ACCOUNTS, maxAccountBytes: DEFAULT_MAX_ACCOUNT_BYTES })
  })

  it('lê MAX_ACCOUNTS e MAX_ACCOUNT_BYTES', () => {
    expect(limitsFromEnv({ MAX_ACCOUNTS: '5', MAX_ACCOUNT_BYTES: '1000' })).toEqual({ maxAccounts: 5, maxAccountBytes: 1000 })
  })

  it.each(['', '0', '-1', 'abc', '1.5'])('valor inválido %j cai no padrão', (value) => {
    expect(limitsFromEnv({ MAX_ACCOUNTS: value, MAX_ACCOUNT_BYTES: value })).toEqual({
      maxAccounts: DEFAULT_MAX_ACCOUNTS,
      maxAccountBytes: DEFAULT_MAX_ACCOUNT_BYTES,
    })
  })
})
