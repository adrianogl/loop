export const SEND_LEASE = {
  route: 'send-lease',
  maxBodyBytes: 1024,
  names: ['garmin'],
  holderPattern: /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i,
  defaultTtlSeconds: 120,
  minTtlSeconds: 15,
  maxTtlSeconds: 300,
} as const
