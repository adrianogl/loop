import type { Sql } from './db.js'
import type { SendLeaseGrant, SendLeaseRequest, SendLeaseTarget } from './sendLease.types.js'

interface LeaseRow extends Record<string, unknown> {
  taken_over: boolean
}

function expiry(request: SendLeaseRequest, now: Date): string {
  return new Date(now.getTime() + request.ttlSeconds * 1000).toISOString()
}

function grant(rows: LeaseRow[], expiresAt: string): SendLeaseGrant {
  const row = rows[0]
  return row === undefined ? { granted: false, takenOver: false, expiresAt: null } : { granted: true, takenOver: row.taken_over, expiresAt }
}

export async function acquireSendLease(sql: Sql, userId: string, request: SendLeaseRequest, now: Date): Promise<SendLeaseGrant> {
  const expiresAt = expiry(request, now)
  const rows = await sql<LeaseRow>(
    `insert into send_leases (user_id, name, holder, expires_at)
     values ($1, $2, $3::uuid, $4::timestamptz)
     on conflict (user_id, name) do update set
       taken_over = send_leases.taken_over or send_leases.holder <> excluded.holder,
       holder = excluded.holder,
       expires_at = excluded.expires_at
     where send_leases.holder = excluded.holder or send_leases.expires_at <= $5::timestamptz
     returning taken_over`,
    [userId, request.name, request.holder, expiresAt, now.toISOString()],
  )
  return grant(rows, expiresAt)
}

export async function renewSendLease(sql: Sql, userId: string, request: SendLeaseRequest, now: Date): Promise<SendLeaseGrant> {
  const expiresAt = expiry(request, now)
  const rows = await sql<LeaseRow>(
    `update send_leases set expires_at = $4::timestamptz
     where user_id = $1 and name = $2 and holder = $3::uuid
     returning taken_over`,
    [userId, request.name, request.holder, expiresAt],
  )
  return grant(rows, expiresAt)
}

export async function releaseSendLease(sql: Sql, userId: string, target: SendLeaseTarget): Promise<boolean> {
  const rows = await sql('delete from send_leases where user_id = $1 and name = $2 and holder = $3::uuid returning 1', [
    userId,
    target.name,
    target.holder,
  ])
  return rows.length > 0
}
