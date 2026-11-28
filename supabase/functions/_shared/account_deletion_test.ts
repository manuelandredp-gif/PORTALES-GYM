// Pruebas con dobles (no tocan Supabase). Node 24: node --test supabase/functions/_shared/account_deletion_test.ts
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {
  deleteMemberAccount,
  listTree,
  PortError,
  resumePendingDeletions,
  StorageLimitError,
  type DeletionPorts,
  type SweepLimits,
} from './account_deletion.ts';

const member = '7a000000-0000-0000-0000-000000000001';
const other = '7a000000-0000-0000-0000-000000000002';
const gym = '7b000000-0000-0000-0000-00000000000a';
const small: SweepLimits = {pageSize: 2, maxPages: 50, maxObjects: 100, maxDepth: 4, maxSweeps: 3};

/**
 * Storage en memoria que imita list(): contenido directo de la carpeta,
 * subcarpetas como entradas, orden por nombre y paginación offset/limit.
 * Ignora `search` a propósito (peor caso: el servidor no filtra).
 */
function fakeStorage(initial: Record<string, string[]>) {
  const files: Record<string, string[]> = Object.fromEntries(
    Object.entries(initial).map(([bucket, paths]) => [bucket, [...paths]]),
  );
  const calls: string[] = [];
  const list: DeletionPorts['list'] = async (bucket, folder, page) => {
    const names = new Map<string, boolean>();
    for (const path of files[bucket] ?? []) {
      if (!path.startsWith(`${folder}/`)) continue;
      const rest = path.slice(folder.length + 1).split('/');
      names.set(rest[0], rest.length > 1 || names.get(rest[0]) === true);
    }
    return [...names.entries()]
      .sort(([a], [b]) => a.localeCompare(b))
      .slice(page.offset, page.offset + page.limit)
      .map(([name, folder]) => ({name, folder}));
  };
  const remove: DeletionPorts['remove'] = async (bucket, paths) => {
    calls.push(`remove:${bucket}:${paths.length}`);
    files[bucket] = (files[bucket] ?? []).filter((p) => !paths.includes(p));
  };
  return {files, calls, list, remove};
}

function ports(storage: ReturnType<typeof fakeStorage>, overrides: Partial<DeletionPorts> = {}) {
  const calls = storage.calls;
  const p: DeletionPorts = {
    begin: async () => { calls.push('begin'); return {gymId: gym, profileRemoved: false}; },
    list: storage.list,
    remove: storage.remove,
    deleteUser: async () => { calls.push('deleteUser'); },
    finish: async (_id, removed) => { calls.push(`finish:${removed}`); },
    ...overrides,
  };
  return p;
}

const ok = {confirmation: 'ELIMINAR'};

test('exige la confirmación exacta y no toca nada si falta', async () => {
  for (const body of [null, {}, {confirmation: 'eliminar'}, {confirmation: 'ELIMINAR', extra: 1}, ['ELIMINAR']]) {
    const storage = fakeStorage({});
    const outcome = await deleteMemberAccount(member, body, ports(storage));
    assert.equal(outcome.status, 400);
    assert.deepEqual(storage.calls, []);
  }
});

test('recorre subcarpetas y varias páginas; no toca la carpeta de otro socio', async () => {
  const mine = [
    ...Array.from({length: 5}, (_, i) => `${gym}/${member}/f${i}.png`),
    `${gym}/${member}/2026/11/a.png`,
    `${gym}/${member}/2026/11/b.png`,
    `${gym}/${member}/2026/c.webp`,
  ];
  const theirs = [`${gym}/${other}/x.png`, `${gym}/${member}x/y.png`];
  const storage = fakeStorage({'progress-photos': [...mine, ...theirs], avatars: []});
  const outcome = await deleteMemberAccount(member, ok, ports(storage), small);
  assert.equal(outcome.status, 200);
  assert.deepEqual(outcome.body, {deleted: true, photos_removed: mine.length});
  assert.deepEqual(storage.files['progress-photos'], theirs);
  assert.ok(storage.calls.includes('deleteUser'));
});

test('encuentra el avatar exacto en una página posterior y respeta los parecidos', async () => {
  const avatars = [
    ...Array.from({length: 7}, (_, i) => `${gym}/0000000${i}-socio.jpg`),
    `${gym}/${member}.webp`,
    `${gym}/${member}-copia.jpg`,
    `${gym}/${member}.jpg.bak`,
    `${gym}/${other}.jpg`,
  ];
  const storage = fakeStorage({'progress-photos': [], avatars});
  const outcome = await deleteMemberAccount(member, ok, ports(storage), small);
  assert.equal(outcome.status, 200);
  assert.ok(!storage.files.avatars.includes(`${gym}/${member}.webp`));
  assert.equal(storage.files.avatars.length, avatars.length - 1);
});

test('agotar un límite es un fallo recuperable: no borra el usuario ni da éxito', async () => {
  const many = Array.from({length: 30}, (_, i) => `${gym}/${member}/p${String(i).padStart(2, '0')}.png`);
  for (const limits of [
    {...small, maxPages: 3},
    {...small, maxObjects: 10},
  ]) {
    const storage = fakeStorage({'progress-photos': many, avatars: []});
    const outcome = await deleteMemberAccount(member, ok, ports(storage), limits);
    assert.equal(outcome.status, 502);
    assert.equal(outcome.body.retry, true);
    assert.notEqual(outcome.body.deleted, true);
    assert.ok(!storage.calls.includes('deleteUser'));
  }
  const deep = fakeStorage({'progress-photos': [`${gym}/${member}/a/b/c/d/e/f.png`], avatars: []});
  const outcome = await deleteMemberAccount(member, ok, ports(deep), small);
  assert.equal(outcome.status, 502);
  assert.ok(!deep.calls.includes('deleteUser'));
});

test('si un objeto reaparece tras cada barrido no declara éxito', async () => {
  const storage = fakeStorage({'progress-photos': [`${gym}/${member}/a.png`], avatars: []});
  const sticky = ports(storage, {remove: async (bucket) => { storage.calls.push(`remove:${bucket}`); }});
  const outcome = await deleteMemberAccount(member, ok, sticky, small);
  assert.equal(outcome.status, 502);
  assert.ok(!storage.calls.includes('deleteUser'));
});

test('listTree pagina hasta la última página corta', async () => {
  const storage = fakeStorage({b: Array.from({length: 4}, (_, i) => `r/${i}.png`)});
  assert.equal((await listTree(ports(storage), 'b', 'r', small)).length, 4);
  await assert.rejects(listTree(ports(storage), 'b', 'r', {...small, maxPages: 2}), StorageLimitError);
});

test('el personal no puede darse de baja desde la app', async () => {
  const storage = fakeStorage({});
  const outcome = await deleteMemberAccount(member, ok, ports(storage, {begin: async () => { throw new PortError('42501'); }}));
  assert.equal(outcome.status, 403);
  assert.deepEqual(storage.calls, []);
});

test('si falla Storage no elimina el usuario y permite reintentar', async () => {
  const storage = fakeStorage({'progress-photos': [`${gym}/${member}/a.png`], avatars: []});
  const outcome = await deleteMemberAccount(member, ok, ports(storage, {remove: async () => { throw new Error('caído'); }}));
  assert.equal(outcome.status, 502);
  assert.ok(!storage.calls.includes('deleteUser'));
});

test('si falla Auth responde error y no cierra el registro', async () => {
  const storage = fakeStorage({'progress-photos': [], avatars: []});
  const outcome = await deleteMemberAccount(member, ok, ports(storage, {deleteUser: async () => { throw new Error('auth'); }}));
  assert.equal(outcome.status, 502);
  assert.ok(!storage.calls.some((c) => c.startsWith('finish')));
});

test('un reintento con el perfil ya eliminado no vuelve a borrar el usuario', async () => {
  const storage = fakeStorage({'progress-photos': [], avatars: []});
  const outcome = await deleteMemberAccount(member, ok, ports(storage, {begin: async () => ({gymId: gym, profileRemoved: true})}));
  assert.equal(outcome.status, 200);
  assert.ok(!storage.calls.includes('deleteUser'));
});

test('reanuda bajas interrumpidas: solo las viejas y un fallo no detiene las demás', async () => {
  const storage = fakeStorage({'progress-photos': [`${gym}/${member}/a.png`, `${gym}/${other}/b.png`]});
  let cutoff: Date | undefined;
  const finished: string[] = [];
  const base = ports(storage, {
    deleteUser: async (id) => { if (id === member) throw new Error('auth caído'); },
    finish: async (id) => { finished.push(id); },
  });
  const now = new Date('2026-11-28T12:00:00Z');
  const summary = await resumePendingDeletions({
    ...base,
    pending: async (olderThan, limit) => { cutoff = olderThan; assert.equal(limit, 20); return [member, other]; },
  }, now, small);
  assert.equal(cutoff?.toISOString(), '2026-11-28T11:45:00.000Z');
  assert.deepEqual(summary, {pending: 2, completed: 1, failed: 1});
  assert.deepEqual(finished, [other]);
  // Las fotos de ambos se borraron aunque a uno le falló Auth: el reintento solo repite lo que falta.
  assert.deepEqual(storage.files['progress-photos'], []);
});
