import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';
import { PGlite } from '@electric-sql/pglite';

test('PGlite has_column asserts schema, table and column and counts only a success', async () => {
  const db = new PGlite();
  try {
    await db.exec(await readFile(new URL('./pg_assertions.sql', import.meta.url), 'utf8'));
    await db.exec('create table public.probe(rpe text)');
    await db.exec(`begin; select plan(1);
      select has_column('public','probe','rpe','present'); select finish(); rollback;`);
    for (const [schema, table, column] of [
      ['public', 'probe', 'missing'],
      ['other_schema', 'probe', 'rpe'],
      ['public', 'other_table', 'rpe'],
    ]) {
      await assert.rejects(db.exec(`begin; select plan(1);
        select has_column('${schema}','${table}','${column}','must fail');`), /falta columna/);
      await db.exec('rollback');
    }
    // A failed assertion must not satisfy the test's assertion-count contract.
    await assert.rejects(db.exec(`begin; select plan(1); select finish();`), /Número de aserciones incorrecto/);
    await db.exec('rollback');
  } finally {
    await db.close();
  }
});
