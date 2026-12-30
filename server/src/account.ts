import type { Sql } from './db.js'

export async function deleteAccount(sql: Sql, accountId: string): Promise<boolean> {
  const deleted = await sql('delete from accounts where id = $1 returning id', [accountId])
  return deleted.length > 0
}
