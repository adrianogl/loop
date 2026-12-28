import { SEND_LEASE } from './sendLeaseConstants.js'
import type { SendLeaseParse, SendLeaseRequest, SendLeaseTarget } from './sendLease.types.js'
import { asObject } from './weeklyEmailValidate.js'

function parseTtl(value: unknown): number | undefined {
  if (value === undefined) return SEND_LEASE.defaultTtlSeconds
  if (typeof value !== 'number' || !Number.isInteger(value) || value < 1) return undefined
  return Math.min(Math.max(value, SEND_LEASE.minTtlSeconds), SEND_LEASE.maxTtlSeconds)
}

export function parseSendLeaseTarget(name: unknown, holder: unknown): SendLeaseParse<SendLeaseTarget> {
  const known = SEND_LEASE.names.find((candidate) => candidate === name)
  if (known === undefined) return { ok: false, error: 'invalid_name' }
  if (typeof holder !== 'string' || !SEND_LEASE.holderPattern.test(holder)) return { ok: false, error: 'invalid_holder' }
  return { ok: true, value: { name: known, holder: holder.toLowerCase() } }
}

export function parseSendLease(text: string): SendLeaseParse<SendLeaseRequest> {
  let raw: unknown
  try {
    raw = JSON.parse(text)
  } catch {
    return { ok: false, error: 'invalid_json' }
  }
  const body = asObject(raw)
  if (body === undefined) return { ok: false, error: 'invalid_json' }
  const target = parseSendLeaseTarget(body.name, body.holder)
  if (!target.ok) return target
  const ttlSeconds = parseTtl(body.ttlSeconds)
  if (ttlSeconds === undefined) return { ok: false, error: 'invalid_ttl' }
  if (body.renew !== undefined && typeof body.renew !== 'boolean') return { ok: false, error: 'invalid_renew' }
  return { ok: true, value: { ...target.value, ttlSeconds, renew: body.renew === true } }
}
