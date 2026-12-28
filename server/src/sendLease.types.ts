export interface SendLeaseTarget {
  name: string
  holder: string
}

export interface SendLeaseRequest extends SendLeaseTarget {
  ttlSeconds: number
  renew: boolean
}

export interface SendLeaseGrant {
  granted: boolean
  takenOver: boolean
  expiresAt: string | null
}

export type SendLeaseParse<Value> = { ok: true; value: Value } | { ok: false; error: string }

export interface SendLeaseEnv {
  now: () => Date
}
