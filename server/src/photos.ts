import { open, seal } from './cipher.js'
import { PHOTO_CONTEXT_PREFIX, PHOTO_JPEG_MAGIC } from './constants.js'
import type { Sql } from './db.js'

function photoContext(accountId: string): string {
  return `${PHOTO_CONTEXT_PREFIX}:${accountId}`
}

export function isJpeg(bytes: Uint8Array): boolean {
  return PHOTO_JPEG_MAGIC.every((value, index) => bytes[index] === value)
}

export async function savePhoto(sql: Sql, key: Buffer, accountId: string, bytes: Uint8Array): Promise<void> {
  const sealed = seal(key, Buffer.from(bytes).toString('base64'), photoContext(accountId))
  await sql(
    `insert into account_photos (account_id, sealed) values ($1, $2)
     on conflict (account_id) do update set sealed = excluded.sealed, updated_at = now()`,
    [accountId, sealed],
  )
}

export async function loadPhoto(sql: Sql, key: Buffer, accountId: string): Promise<Buffer | undefined> {
  const rows = await sql<{ sealed: string }>('select sealed from account_photos where account_id = $1', [accountId])
  const sealed = rows[0]?.sealed
  if (sealed === undefined) {
    return undefined
  }
  const text = open(key, sealed, photoContext(accountId))
  return text === undefined ? undefined : Buffer.from(text, 'base64')
}

export async function deletePhoto(sql: Sql, accountId: string): Promise<void> {
  await sql('delete from account_photos where account_id = $1', [accountId])
}
