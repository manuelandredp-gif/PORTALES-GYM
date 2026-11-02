// Pruebas con dobles (no tocan Supabase). Node 24: node --test supabase/functions/_shared/account_deletion_test.ts
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {deleteMemberAccount,PortError,type DeletionPorts} from './account_deletion.ts';

const member = '7a000000-0000-0000-0000-000000000001';
const gym = '7b000000-0000-0000-0000-00000000000a';

function fakePorts(overrides: Partial<DeletionPorts> = {}) {
  const files: Record<string, string[]> = {
    'progress-photos': [`${gym}/${member}/a.png`, `${gym}/${member}/b.webp`],
    avatars: [`${gym}/${member}.jpg`, `${gym}/otro-socio.jpg`],
  };
  const calls: string[] = [];
  const ports: DeletionPorts = {
    begin: async () => { calls.push('begin'); return {gymId: gym, profileRemoved: false}; },
    list: async (bucket, folder) => files[bucket].filter((p) => p.startsWith(`${folder}/`)),
    remove: async (bucket, paths) => {
      calls.push(`remove:${bucket}:${paths.length}`);
      files[bucket] = files[bucket].filter((p) => !paths.includes(p));
    },
    deleteUser: async () => { calls.push('deleteUser'); },
    finish: async (_id, removed) => { calls.push(`finish:${removed}`); },
    ...overrides,
  };
  return {ports, files, calls};
}

test('exige la confirmación exacta y no toca nada si falta', async () => {
  for (const body of [null, {}, {confirmation: 'eliminar'}, {confirmation: 'ELIMINAR', extra: 1}, ['ELIMINAR']]) {
    const {ports, calls} = fakePorts();
    const outcome = await deleteMemberAccount(member, body, ports);
    assert.equal(outcome.status, 400);
    assert.deepEqual(calls, []);
  }
});

test('borra fotos y solo el avatar propio antes de eliminar el usuario', async () => {
  const {ports, files, calls} = fakePorts();
  const outcome = await deleteMemberAccount(member, {confirmation: 'ELIMINAR'}, ports);
  assert.equal(outcome.status, 200);
  assert.deepEqual(outcome.body, {deleted: true, photos_removed: 2});
  assert.deepEqual(files['progress-photos'], []);
  assert.deepEqual(files.avatars, [`${gym}/otro-socio.jpg`]);
  assert.deepEqual(calls, ['begin', 'remove:progress-photos:2', 'remove:avatars:1', 'deleteUser', 'finish:2']);
});

test('el personal no puede darse de baja desde la app', async () => {
  const {ports, calls} = fakePorts({begin: async () => { throw new PortError('42501'); }});
  const outcome = await deleteMemberAccount(member, {confirmation: 'ELIMINAR'}, ports);
  assert.equal(outcome.status, 403);
  assert.deepEqual(calls, []);
});

test('si falla Storage no elimina el usuario y permite reintentar', async () => {
  const {ports, calls} = fakePorts({remove: async () => { throw new Error('storage caído'); }});
  const outcome = await deleteMemberAccount(member, {confirmation: 'ELIMINAR'}, ports);
  assert.equal(outcome.status, 502);
  assert.equal(outcome.body.retry, true);
  assert.ok(!calls.includes('deleteUser'));
});

test('rechaza rutas fuera de la carpeta del socio', async () => {
  const {ports, calls} = fakePorts({list: async (bucket) => bucket === 'progress-photos' ? [`${gym}/otro/x.png`] : []});
  const outcome = await deleteMemberAccount(member, {confirmation: 'ELIMINAR'}, ports);
  assert.equal(outcome.status, 502);
  assert.ok(!calls.some((c) => c.startsWith('remove')));
});

test('si falla Auth responde error y no cierra el registro', async () => {
  const {ports, calls} = fakePorts({deleteUser: async () => { throw new Error('auth'); }});
  const outcome = await deleteMemberAccount(member, {confirmation: 'ELIMINAR'}, ports);
  assert.equal(outcome.status, 502);
  assert.ok(!calls.some((c) => c.startsWith('finish')));
});

test('un reintento con el perfil ya eliminado no vuelve a borrar el usuario', async () => {
  const {ports, calls} = fakePorts({begin: async () => ({gymId: gym, profileRemoved: true})});
  const outcome = await deleteMemberAccount(member, {confirmation: 'ELIMINAR'}, ports);
  assert.equal(outcome.status, 200);
  assert.ok(!calls.includes('deleteUser'));
});
