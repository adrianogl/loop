import { randomUUID } from 'node:crypto'
import { INVITE_DAYS } from './constants.js'
import type { Sql } from './db.js'
import type { InviteChannel, InviteInput, InviteRow, InviteStatus } from './types.js'
import { installCodeHash, newInstallCode } from './installCodes.js'
import { newToken, tokenHash } from './users.js'

interface InviteRecord {
  id: string
  name: string
  email: string | null
  channel: InviteChannel
  created_at: string | Date
  expires_at: string | Date
  accepted_at: string | Date | null
  canceled_at: string | Date | null
  downloads: number
  last_download_at: string | Date | null
}

const COLUMNS = 'id, name, email, channel, created_at, expires_at, accepted_at, canceled_at, downloads, last_download_at'

function iso(value: string | Date): string {
  return new Date(value).toISOString()
}

function status(record: InviteRecord, now: Date): InviteStatus {
  if (record.accepted_at !== null) {
    return 'accepted'
  }
  if (record.canceled_at !== null) {
    return 'canceled'
  }
  return new Date(record.expires_at).getTime() <= now.getTime() ? 'expired' : 'pending'
}

function toRow(record: InviteRecord, now: Date): InviteRow {
  return {
    id: record.id,
    name: record.name,
    email: record.email,
    channel: record.channel,
    status: status(record, now),
    createdAt: iso(record.created_at),
    expiresAt: iso(record.expires_at),
    acceptedAt: record.accepted_at === null ? null : iso(record.accepted_at),
    downloads: record.downloads,
    lastDownloadAt: record.last_download_at === null ? null : iso(record.last_download_at),
  }
}

function expiry(now: Date): string {
  return new Date(now.getTime() + INVITE_DAYS * 24 * 60 * 60 * 1000).toISOString()
}

export interface IssuedInvite {
  token: string
  installCode: string
  invite: InviteRow
}

function codeHash(code: string): string {
  return installCodeHash(code) ?? ''
}

export async function createInvite(sql: Sql, input: InviteInput, createdBy: string, now: Date): Promise<IssuedInvite> {
  const token = newToken()
  const installCode = newInstallCode()
  const rows = await sql<InviteRecord>(
    `insert into invites (id, token_hash, name, email, channel, created_by, created_at, expires_at, install_code_hash)
     values ($1, $2, $3, $4, $5, $6, $7, $8, $9) returning ${COLUMNS}`,
    [randomUUID(), tokenHash(token), input.name, input.email ?? null, input.channel, createdBy, now.toISOString(), expiry(now), codeHash(installCode)],
  )
  return { token, installCode, invite: toRow(rows[0] as InviteRecord, now) }
}

export async function pendingInvite(
  sql: Sql,
  token: string,
  now: Date,
): Promise<{ id: string; name: string; email: string | null; inviterName: string | null; expiresAt: string } | undefined> {
  const rows = await sql<{ id: string; name: string; email: string | null; inviter: string | null; expires_at: string | Date }>(
    `select i.id, i.name, i.email, u.name as inviter, i.expires_at
     from invites i left join users u on u.id = i.created_by
     where i.token_hash = $1 and i.accepted_at is null and i.canceled_at is null and i.expires_at > $2`,
    [tokenHash(token), now.toISOString()],
  )
  const row = rows[0]
  return row === undefined ? undefined : { id: row.id, name: row.name, email: row.email, inviterName: row.inviter, expiresAt: iso(row.expires_at) }
}

export async function acceptInvite(sql: Sql, inviteId: string, userId: string, now: Date): Promise<boolean> {
  const rows = await sql(
    `update invites set accepted_user_id = $2, accepted_at = $3
     where id = $1 and accepted_at is null and canceled_at is null and expires_at > $3 returning id`,
    [inviteId, userId, now.toISOString()],
  )
  return rows.length > 0
}



export async function listInvites(sql: Sql, now: Date): Promise<InviteRow[]> {
  const rows = await sql<InviteRecord>(`select ${COLUMNS} from invites order by created_at desc limit 100`)
  return rows.map((row) => toRow(row, now))
}

export async function inviteById(sql: Sql, id: string, now: Date): Promise<InviteRow | undefined> {
  const rows = await sql<InviteRecord>(`select ${COLUMNS} from invites where id = $1`, [id])
  const row = rows[0]
  return row === undefined ? undefined : toRow(row, now)
}

export async function cancelInvite(sql: Sql, id: string, now: Date): Promise<void> {
  await sql('update invites set canceled_at = $2 where id = $1 and accepted_at is null and canceled_at is null', [id, now.toISOString()])
}

export async function deleteInvite(sql: Sql, id: string): Promise<boolean> {
  const rows = await sql('delete from invites where id = $1 and accepted_at is null returning id', [id])
  return rows.length > 0
}

export async function renewInvite(sql: Sql, id: string, now: Date): Promise<IssuedInvite | undefined> {
  const token = newToken()
  const installCode = newInstallCode()
  const rows = await sql<InviteRecord>(
    `update invites set token_hash = $2, expires_at = $3, canceled_at = null, created_at = $4, install_code_hash = $5
     where id = $1 and accepted_at is null returning ${COLUMNS}`,
    [id, tokenHash(token), expiry(now), now.toISOString(), codeHash(installCode)],
  )
  const row = rows[0]
  return row === undefined ? undefined : { token, installCode, invite: toRow(row, now) }
}

export async function reissueInstallCode(sql: Sql, id: string, now: Date): Promise<{ installCode: string; invite: InviteRow } | undefined> {
  const installCode = newInstallCode()
  const rows = await sql<InviteRecord>(
    `update invites set install_code_hash = $2
     where id = $1 and canceled_at is null and accepted_at is not null and accepted_user_id is not null returning ${COLUMNS}`,
    [id, codeHash(installCode)],
  )
  const row = rows[0]
  return row === undefined ? undefined : { installCode, invite: toRow(row, now) }
}

export async function inviteByInstallCode(sql: Sql, code: string): Promise<{ id: string; name: string } | undefined> {
  const hash = installCodeHash(code)
  if (hash === undefined) return undefined
  const rows = await sql<{ id: string; name: string }>(
    `select id, name from invites
     where install_code_hash = $1 and canceled_at is null and (accepted_at is null or accepted_user_id is not null)`,
    [hash],
  )
  return rows[0]
}

export async function recordDownload(sql: Sql, id: string, now: Date): Promise<void> {
  await sql('update invites set downloads = downloads + 1, last_download_at = $2 where id = $1', [id, now.toISOString()])
}
