// node --test scripts/release_preflight_test.mjs
// Fixtures temporales: ningún valor es una credencial real y el "keystore" es
// un archivo de bytes de relleno que solo prueba rutas y permisos de Git.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { runPreflight } from './release_preflight.mjs';

const script = join(dirname(fileURLToPath(import.meta.url)), 'release_preflight.mjs');
const repoRoot = join(dirname(fileURLToPath(import.meta.url)), '..');
const SECRET_PASSWORD = 'contrasena-de-fixture-NO-REAL-71';
const SERVICE_JWT = [
  Buffer.from('{"alg":"HS256"}').toString('base64url'),
  Buffer.from('{"role":"service_role","ref":"fixture"}').toString('base64url'),
  'firma-fixture',
].join('.');

const goodManifest = () => ({
  schema: 1,
  app_name: 'Portales Gym',
  identity: { android_application_id: 'pe.portalesgym.portales_gym', ios_bundle_id: 'pe.portalesgym.portalesGym', confirmed_by_owner: true },
  versions: { last_play_version_code: 10, last_testflight_build_number: null },
  urls: { privacy_policy: 'https://gym.fixture.pe/privacidad', account_deletion: 'https://gym.fixture.pe/eliminar-cuenta', support: 'https://gym.fixture.pe/soporte' },
  supabase: { non_production_project_refs: ['qvfjbrertdkamahnxugt'] },
  stores: { play_account_type: 'organization', apple_developer_program_active: true, app_store_connect_api_key_in_codemagic: true },
  firebase: { configured: false, required_for_beta: false },
});

const goodConfig = (overrides = {}) => ({
  ENTORNO: 'prod',
  SUPABASE_URL: 'https://abcdefghijklmnopqrst.supabase.co',
  SUPABASE_PUBLISHABLE_KEY: 'sb_publishable_fixture',
  SENTRY_DSN: 'https://sentry.fixture.pe/1',
  PUBLIC_APP_URL: 'https://gym.fixture.pe',
  ...overrides,
});

const GRADLE = `android {\n defaultConfig { applicationId = "pe.portalesgym.portales_gym" }\n}\n// portalesRelease -> GradleException si falta la firma\n`;
const PBX = 'PRODUCT_BUNDLE_IDENTIFIER = pe.portalesgym.portalesGym;\nPRODUCT_BUNDLE_IDENTIFIER = pe.portalesgym.portalesGym.RunnerTests;\n';
const CODEMAGIC = 'workflows:\n  ios-candidato:\n    environment:\n      ios_signing:\n        distribution_type: app_store\n        bundle_identifier: pe.portalesgym.portalesGym\n';

function fixture({ manifest = goodManifest(), config = goodConfig(), keyProps = true, git = true, codemagic = CODEMAGIC } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'preflight-'));
  const write = (rel, content) => {
    mkdirSync(dirname(join(root, rel)), { recursive: true });
    writeFileSync(join(root, rel), typeof content === 'string' ? content : JSON.stringify(content, null, 2));
  };
  write('release/release_manifest.json', manifest);
  write('portales_gym/pubspec.yaml', 'name: portales_gym\nversion: 1.0.0+20\n');
  write('portales_gym/android/app/build.gradle.kts', GRADLE);
  write('portales_gym/ios/Runner.xcodeproj/project.pbxproj', PBX);
  write('portales_gym/assets/a.bin', 'x'.repeat(100));
  if (codemagic) write('codemagic.yaml', codemagic);
  if (config) write('portales_gym/config/prod.json', config);
  if (keyProps) {
    write('portales_gym/android/upload-fixture.bin', 'relleno');
    write('portales_gym/android/key.properties',
      `storeFile=../upload-fixture.bin\nstorePassword=${SECRET_PASSWORD}\nkeyAlias=fixture\nkeyPassword=${SECRET_PASSWORD}\n`);
  }
  if (git) {
    execFileSync('git', ['init', '-q', root]);
    write('.gitignore', 'portales_gym/config/*.json\nportales_gym/android/key.properties\nportales_gym/android/*.bin\n');
  }
  return root;
}

const ids = (report, status = 'blocker') => report.checks.filter((c) => c.status === status).map((c) => c.id);

function cli(args) {
  const r = spawnSync(process.execPath, [script, ...args], { encoding: 'utf8' });
  return { code: r.status, out: r.stdout + r.stderr };
}

test('el repositorio actual NO está listo para beta: falta config, identidad, URLs y firma', () => {
  const { code, out } = cli(['--root', repoRoot, '--track', 'beta', '--json']);
  assert.equal(code, 1);
  const report = JSON.parse(out);
  assert.equal(report.ready, false);
  for (const id of ['CFG_FILE', 'ID_CONFIRMED', 'LEGAL_PRIVACY', 'LEGAL_DELETION', 'AND_KEYSTORE', 'IOS_SIGNING', 'PLAY_ACCOUNT']) {
    assert.ok(ids(report).includes(id), `falta bloqueo ${id}`);
  }
});

test('config/example.json se rechaza por valores de ejemplo y dominio falso', () => {
  const report = runPreflight({ root: repoRoot, track: 'beta', config: 'portales_gym/config/example.json' });
  assert.ok(ids(report).includes('CFG_PLACEHOLDER'));
  assert.ok(ids(report).includes('CFG_PUBLIC_URL'));
  assert.ok(ids(report).includes('CFG_SUPABASE_URL'));
});

test('fixture completo: beta y producción Android sin bloqueos; las manuales siguen pendientes', () => {
  const root = fixture();
  try {
    const beta = runPreflight({ root, track: 'beta', platform: 'android', config: 'portales_gym/config/prod.json' });
    assert.deepEqual(ids(beta), []);
    const prod = runPreflight({ root, track: 'production', platform: 'android' });
    assert.deepEqual(ids(prod), []);
    assert.ok(ids(prod, 'manual').includes('AND_TARGET_SDK'));
    assert.ok(ids(prod, 'manual').includes('SIZE_ASSETS'));
    assert.equal(cli(['--root', root, '--track', 'production', '--platform', 'android']).code, 0);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('producción contra dev o con ENTORNO dev falla cerrado', () => {
  const root = fixture({ config: goodConfig({ ENTORNO: 'dev', SUPABASE_URL: 'https://qvfjbrertdkamahnxugt.supabase.co' }) });
  try {
    const report = runPreflight({ root, track: 'production', platform: 'android' });
    assert.ok(ids(report).includes('CFG_ENTORNO'));
    assert.ok(ids(report).includes('CFG_SUPABASE_URL'));
    const beta = runPreflight({ root, track: 'beta', platform: 'android', config: 'portales_gym/config/prod.json' });
    assert.ok(ids(beta, 'warning').includes('CFG_ENTORNO'));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('una clave de servicio se bloquea y ningún secreto aparece en la salida', () => {
  const root = fixture({ config: goodConfig({ SUPABASE_PUBLISHABLE_KEY: SERVICE_JWT }) });
  try {
    for (const args of [['--json'], []]) {
      const { code, out } = cli(['--root', root, '--track', 'production', ...args]);
      assert.equal(code, 1);
      assert.ok(out.includes('CFG_SECRET_KEY'));
      assert.ok(!out.includes(SERVICE_JWT));
      assert.ok(!out.includes('firma-fixture'));
      assert.ok(!out.includes(SECRET_PASSWORD));
      assert.ok(!out.includes('abcdefghijklmnopqrst'));
    }
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('firma Android: falta, apunta a debug, incompleta o versionada → bloqueo', () => {
  const missing = fixture({ keyProps: false });
  const debug = fixture();
  const tracked = fixture();
  try {
    assert.ok(ids(runPreflight({ root: missing, track: 'production', platform: 'android' })).includes('AND_KEYSTORE'));

    writeFileSync(join(debug, 'portales_gym/android/key.properties'),
      `storeFile=C:/Users/x/.android/debug.keystore\nstorePassword=${SECRET_PASSWORD}\nkeyAlias=androiddebugkey\nkeyPassword=${SECRET_PASSWORD}\n`);
    const d = runPreflight({ root: debug, track: 'production', platform: 'android' });
    assert.match(d.checks.find((c) => c.id === 'AND_KEYSTORE').title, /debug/);

    writeFileSync(join(tracked, '.gitignore'), 'portales_gym/config/*.json\n');
    execFileSync('git', ['-C', tracked, 'add', 'portales_gym/android/key.properties']);
    assert.ok(ids(runPreflight({ root: tracked, track: 'production', platform: 'android' })).includes('AND_KEYSTORE'));
  } finally {
    for (const r of [missing, debug, tracked]) rmSync(r, { recursive: true, force: true });
  }
});

test('config versionada, compilación repetida, identidad sin confirmar y envío automático iOS', () => {
  const manifest = goodManifest();
  manifest.identity.confirmed_by_owner = false;
  manifest.versions.last_play_version_code = 20;
  const root = fixture({ manifest, codemagic: `${CODEMAGIC}    publishing:\n      app_store_connect:\n        submit_to_app_store: true\n` });
  try {
    execFileSync('git', ['-C', root, 'add', '-f', 'portales_gym/config/prod.json']);
    const report = runPreflight({ root, track: 'production' });
    for (const id of ['CFG_GIT', 'VER_BUILD', 'ID_CONFIRMED', 'IOS_CODEMAGIC']) assert.ok(ids(report).includes(id), id);
    assert.ok(!ids(runPreflight({ root, track: 'production', buildNumber: '21' })).includes('VER_BUILD'));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('cuenta personal de Play sin prueba cerrada bloquea producción, no beta', () => {
  const manifest = goodManifest();
  manifest.stores.play_account_type = 'personal';
  manifest.stores.play_account_created_after_2023_11_13 = true;
  const root = fixture({ manifest });
  try {
    assert.ok(ids(runPreflight({ root, track: 'production', platform: 'android' })).includes('PLAY_TESTERS'));
    assert.ok(!ids(runPreflight({ root, track: 'beta', platform: 'android', config: 'portales_gym/config/prod.json' })).includes('PLAY_TESTERS'));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('uso incorrecto devuelve 2 sin informe', () => {
  assert.equal(cli(['--track', 'publicar']).code, 2);
  assert.equal(cli(['--track']).code, 2);
  assert.equal(cli(['--track', 'beta', '--platform', 'web']).code, 2);
  assert.equal(cli(['--help']).code, 0);
});

test('tipo de clave desconocido y alias debug con archivo renombrado se bloquean', () => {
  const root = fixture({ config: goodConfig({ SUPABASE_PUBLISHABLE_KEY: 'valor-desconocido-no-real' }) });
  try {
    writeFileSync(join(root, 'portales_gym/android/key.properties'),
      `storeFile=../upload-fixture.bin\nstorePassword=${SECRET_PASSWORD}\nkeyAlias=androiddebugkey\nkeyPassword=${SECRET_PASSWORD}\n`);
    const report = runPreflight({ root, track: 'production', platform: 'android' });
    assert.ok(ids(report).includes('CFG_SECRET_KEY'));
    assert.ok(ids(report).includes('AND_KEYSTORE'));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('server-only credentials never enter a mobile release config or report', () => {
  const marker = 'PRIVATE-FIXTURE-NEVER-PRINT';
  const root = fixture({ config: goodConfig({ FCM_SERVICE_ACCOUNT_JSON: marker }) });
  try {
    const report = runPreflight({ root, track: 'production', platform: 'android' });
    assert.ok(ids(report).includes('CFG_SERVER_SECRET'));
    assert.ok(!JSON.stringify(report).includes(marker));
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});


test('el punto de entrada acepta la ruta relativa documentada', () => {
  const cli = spawnSync(process.execPath, ['scripts/release_preflight.mjs', '--help'], {
    cwd: repoRoot,
    encoding: 'utf8',
  });
  assert.equal(cli.status, 0);
  assert.match(cli.stdout, /Uso: node scripts\/release_preflight\.mjs/);
});
