import 'dotenv/config'
import pg from 'pg'
import { defineConfig } from 'prisma/config'

// Prisma needs auth in its schema list to model the FK to auth.users.
// Ask Postgres which other tables and enums Supabase Auth currently owns.
async function authObjects() {
  const client = new pg.Client({ connectionString: process.env.DIRECT_URL })
  await client.connect()
  try {
    const { rows } = await client.query(`
      select 'table' as kind, c.relname as name from pg_catalog.pg_class c
      join pg_catalog.pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'auth' and c.relkind in ('r', 'p', 'v', 'm', 'f')
      union all
      select 'enum', t.typname from pg_catalog.pg_type t
      join pg_catalog.pg_namespace n on n.oid = t.typnamespace
      where n.nspname = 'auth' and t.typtype = 'e'
    `)
    const names = kind => rows.filter(row => row.kind === kind).map(row => 'auth.' + row.name)
    return { tables: [...new Set(['auth.users', ...names('table')])], enums: names('enum') }
  } finally {
    await client.end()
  }
}

// Only schema comparison needs a live list. Generate and validate work offline,
// and production deploy replays the committed migration SQL.
const comparesSchema = process.argv.includes('diff') || process.argv.includes('dev') || process.argv.includes('pull')
const external = comparesSchema && process.env.DIRECT_URL
  ? await authObjects()
  : { tables: ['auth.users'], enums: [] }

export default defineConfig({
  schema: 'prisma/schema.prisma',
  experimental: { externalTables: true },
  tables: { external: external.tables },
  enums: { external: external.enums },
  datasource: {
    url: process.env.DIRECT_URL,
    shadowDatabaseUrl: process.env.SHADOW_DATABASE_URL,
  },
  migrations: {
    path: 'prisma/migrations',
    seed: 'prisma db execute --file prisma/seed.sql',
    initShadowDb: `
      CREATE SCHEMA IF NOT EXISTS auth;
      CREATE TABLE IF NOT EXISTS auth.users (id uuid PRIMARY KEY);
      CREATE OR REPLACE FUNCTION auth.uid() RETURNS uuid
        LANGUAGE sql STABLE AS 'SELECT NULL::uuid';
    `,
  },
})
