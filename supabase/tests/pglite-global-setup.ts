import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

import { PGlite } from '@electric-sql/pglite';

const root = resolve(import.meta.dirname, '..');

/**
 * Boots PGlite and runs the Supabase shim + all migrations once per Vitest run,
 * then snapshots the data directory to a temp file so every test worker loads
 * an already-migrated database instead of running initdb + DDL in parallel.
 */
export async function setup() {
  const db = new PGlite();
  await db.exec(readFileSync(resolve(root, 'tests/supabase-shim.sql'), 'utf-8'));
  for (const file of readdirSync(resolve(root, 'migrations')).sort()) {
    await db.exec(readFileSync(resolve(root, 'migrations', file), 'utf-8'));
  }
  const dump = await db.dumpDataDir('none');
  const bytes = Buffer.from(await dump.arrayBuffer());
  await db.close();

  const dir = mkdtempSync(join(tmpdir(), 'harmonia-pglite-'));
  const file = join(dir, 'snapshot.tar');
  writeFileSync(file, bytes);
  process.env['HARMONIA_PGLITE_SNAPSHOT'] = file;

  return () => {
    delete process.env['HARMONIA_PGLITE_SNAPSHOT'];
    rmSync(dir, { recursive: true, force: true });
  };
}
