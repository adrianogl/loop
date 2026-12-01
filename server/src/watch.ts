import { open, seal } from './cipher.js'
import {
  LOG_ACCOUNT_PREFIX_LENGTH,
  READINESS_CONTEXT_PREFIX,
  READINESS_SAVE_ATTEMPTS,
  REQUEST_LOG_RETENTION_DAYS,
  WATCH_READINESS_ROUTE,
} from './constants.js'
import type { Sql, SqlStatement } from './db.js'
import type { Readiness, ReadinessNote, StoredReadinessRow, WatchFace, WatchReadinessLookup, WatchReadinessRow } from './types.js'

export function replaceWatchTokenStatements(accountId: string, tokenHash: string): SqlStatement[] {
  return [
    {
      text: 'select 1 as locked from pg_advisory_xact_lock(hashtext($1))',
      params: [`watch_token:${accountId}`],
    },
    {
      text: `delete from watch_tokens
             where account_id = $1::text
               and not exists (select 1 from watch_tokens where token_hash = $2::text and account_id <> $1::text)`,
      params: [accountId, tokenHash],
    },
    {
      text: `insert into watch_tokens (token_hash, account_id)
             values ($2::text, $1::text)
             on conflict (token_hash) do update set account_id = watch_tokens.account_id
             returning account_id = $1::text as owned`,
      params: [accountId, tokenHash],
    },
  ]
}

export async function replaceWatchToken(sql: Sql, accountId: string, tokenHash: string): Promise<boolean> {
  const results = await sql.transaction(replaceWatchTokenStatements(accountId, tokenHash))
  return (results.at(-1)?.[0] as { owned: boolean } | undefined)?.owned === true
}

export async function revokeWatchToken(sql: Sql, accountId: string): Promise<void> {
  await sql('delete from watch_tokens where account_id = $1', [accountId])
}

function readinessContext(accountId: string): string {
  return `${READINESS_CONTEXT_PREFIX}:${accountId}`
}

function sealNote(key: Buffer, accountId: string, note: ReadinessNote): string {
  return seal(key, JSON.stringify(note), readinessContext(accountId))
}

function openNote(key: Buffer, accountId: string, sealed: string): ReadinessNote | undefined {
  const text = open(key, sealed, readinessContext(accountId))
  if (text === undefined) {
    return undefined
  }
  try {
    const value: unknown = JSON.parse(text)
    return typeof value === 'object' && value !== null && !Array.isArray(value) ? (value as ReadinessNote) : undefined
  } catch {
    return undefined
  }
}

function previousEvents(key: Buffer, accountId: string, row: StoredReadinessRow): WatchFace['events'] {
  const face = row.sealed === null ? row.face : openNote(key, accountId, row.sealed)?.face
  return face?.events
}

function mergedFace(face: WatchFace | undefined, events: WatchFace['events']): WatchFace | undefined {
  if (face === undefined || face.events !== undefined || events === undefined) {
    return face
  }
  return { ...face, events }
}

export async function saveReadiness(sql: Sql, key: Buffer, accountId: string, readiness: Readiness): Promise<void> {
  for (let attempt = 0; attempt < READINESS_SAVE_ATTEMPTS; attempt++) {
    const rows = await sql<StoredReadinessRow>(
      'select sealed, face from readiness where account_id = $1',
      [accountId],
    )
    const previous = rows[0]
    const face = mergedFace(readiness.face, previous === undefined ? undefined : previousEvents(key, accountId, previous))
    const sealed = sealNote(key, accountId, { score: readiness.score, verdict: readiness.verdict, face })
    const saved =
      previous === undefined
        ? await sql(
            `insert into readiness (account_id, day, sealed) values ($1, $2::date, $3)
             on conflict (account_id) do nothing
             returning 1 as saved`,
            [accountId, readiness.day, sealed],
          )
        : await sql(
            `update readiness
             set day = $2::date, sealed = $3, score = null, verdict = null, face = null, updated_at = now()
             where account_id = $1 and sealed is not distinct from $4 and face is not distinct from $5::jsonb
             returning 1 as saved`,
            [accountId, readiness.day, sealed, previous.sealed, previous.face === null ? null : JSON.stringify(previous.face)],
          )
    if (saved.length > 0) {
      return
    }
  }
  throw new Error('readiness_conflict')
}

function storedNote(key: Buffer | undefined, row: WatchReadinessRow): ReadinessNote {
  if (row.sealed === null) {
    return { score: row.score ?? undefined, verdict: row.verdict ?? undefined, face: row.face ?? undefined }
  }
  return key === undefined ? {} : (openNote(key, row.account_id, row.sealed) ?? {})
}

export async function readinessForWatchToken(sql: Sql, tokenHash: string, key: Buffer | undefined, includeRun = false): Promise<WatchReadinessLookup> {
  const rows = await sql<WatchReadinessRow>(
    `with hit as (
       select w.account_id, r.day, r.score, r.verdict, r.face, r.sealed
       from watch_tokens w
       left join readiness r on r.account_id = w.account_id
       where w.token_hash = $1
     ),
     expired as (
       delete from request_log
       where exists (select 1 from hit) and created_at < now() - make_interval(days => $3::int)
     ),
     logged as (
       insert into request_log (method, route, status, account_prefix)
       select 'GET', $4,
              case when day is null then 404 when sealed is not null and not $5::boolean then 503 else 200 end,
              left(account_id, $2::int)
       from hit
     )
     select account_id, to_char(day, 'YYYY-MM-DD') as day, score, verdict, face, sealed from hit`,
    [tokenHash, LOG_ACCOUNT_PREFIX_LENGTH, REQUEST_LOG_RETENTION_DAYS, WATCH_READINESS_ROUTE, key !== undefined],
  )
  const row = rows[0]
  if (row === undefined) {
    return { status: 'unknown_token' }
  }
  if (row.day === null) {
    return { status: 'no_readiness' }
  }
  if (row.sealed !== null && key === undefined) {
    return { status: 'storage_unavailable' }
  }
  const { score, verdict, face } = storedNote(key, row)
  const note = score === undefined || verdict === undefined ? {} : { score, verdict }
  const { run, ...rest } = face ?? {}
  return { status: 'ok', readiness: { day: row.day, ...note, ...rest, ...(includeRun && run !== undefined ? { run } : {}) } }
}
