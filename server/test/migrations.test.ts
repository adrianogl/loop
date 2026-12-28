import { PGlite } from '@electric-sql/pglite'
import { describe, expect, it } from 'vitest'
import { applyMigrations } from '../scripts/migrate.js'
import { migrationsDir, pgliteSql } from './helpers.js'

describe('applyMigrations', () => {
  it('cria accounts, records, account_creations, request_log, watch_tokens e readiness', async () => {
    const sql = pgliteSql(new PGlite())

    await applyMigrations(sql, migrationsDir)

    const tables = await sql<{ table_name: string }>(
      "select table_name from information_schema.tables where table_schema = 'public' order by table_name",
    )
    expect(tables.map((t) => t.table_name)).toEqual([
      'account_creations',
      'account_photos',
      'accounts',
      'email_tokens',
      'garmin_connections',
      'garmin_pending_logins',
      'install_attempts',
      'invite_requests',
      'invites',
      'login_attempts',
      'mcp_tokens',
      'narrative_generations',
      'plan_change_emails',
      'readiness',
      'records',
      'request_log',
      'schema_migrations',
      'send_leases',
      'sessions',
      'strava_links',
      'strava_posts',
      'users',
      'watch_tokens',
      'weekly_emails',
    ])
  })

  it('não reaplica migração já registrada', async () => {
    const sql = pgliteSql(new PGlite())

    const first = await applyMigrations(sql, migrationsDir)
    const second = await applyMigrations(sql, migrationsDir)

    expect(first).toEqual(['001_init.sql', '002_request_log.sql', '003_watch.sql', '004_watch_face.sql', '005_readiness_optional_score.sql', '006_users.sql', '007_garmin.sql', '008_invites.sql', '009_garmin_data.sql', '010_sync_version.sql', '011_records_format.sql', '012_activity_laps.sql', '013_activity_fit.sql', '014_invite_requests.sql', '015_records_goal.sql', '016_activity_fit_metrics_version.sql', '017_records_trainer.sql', '018_strava.sql', '019_invite_app_access.sql', '020_records_narrative.sql', '021_records_preference_chat.sql', '022_mcp_tokens.sql', '023_drop_site_data.sql', '024_weekly_emails.sql', '025_plan_change_emails.sql', '026_readiness_sealed.sql', '027_install_codes.sql', '028_account_photos.sql', '029_narrative_generations.sql', '030_send_leases.sql'])
    expect(second).toEqual([])
  })

  it('apagar a conta apaga os registros', async () => {
    const sql = pgliteSql(new PGlite())
    await applyMigrations(sql, migrationsDir)
    await sql("insert into accounts (id) values ('a')")
    await sql(
      "insert into records (account_id, kind, id, updated_at, deleted, payload) values ('a', 'race', 'r1', now(), false, 'x')",
    )

    await sql("delete from accounts where id = 'a'")

    expect(await sql('select * from records')).toEqual([])
  })

  it('apagar a conta apaga token do relógio e nota', async () => {
    const sql = pgliteSql(new PGlite())
    await applyMigrations(sql, migrationsDir)
    await sql("insert into accounts (id) values ('a')")
    await sql("insert into watch_tokens (token_hash, account_id) values ('h', 'a')")
    await sql("insert into readiness (account_id, day, score, verdict) values ('a', '2026-11-12', 63, 'Moderado')")

    await sql("delete from accounts where id = 'a'")

    expect(await sql('select * from watch_tokens')).toEqual([])
    expect(await sql('select * from readiness')).toEqual([])
  })

  it('readiness recusa nota fora de 0–100 e veredito acima de 24 caracteres', async () => {
    const sql = pgliteSql(new PGlite())
    await applyMigrations(sql, migrationsDir)
    await sql("insert into accounts (id) values ('a')")

    await expect(
      sql("insert into readiness (account_id, day, score, verdict) values ('a', '2026-11-12', 101, 'x')"),
    ).rejects.toThrow()
    await expect(
      sql(`insert into readiness (account_id, day, score, verdict) values ('a', '2026-11-12', 50, '${'x'.repeat(25)}')`),
    ).rejects.toThrow()
  })
})
