// Preflight de publicación de Portales Gym (solo Node, sin dependencias).
//
//   node scripts/release_preflight.mjs --track beta|production [--platform android|ios|all]
//        [--config portales_gym/config/prod.json] [--build-number N] [--json] [--root DIR]
//
// Código de salida: 0 sin bloqueos · 1 hay bloqueos · 2 uso incorrecto o error interno.
// Nunca imprime valores de configuración, contraseñas, claves ni tokens: solo
// nombres de campos y si están presentes o son válidos.
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { basename, dirname, isAbsolute, join, relative, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

export const TRACKS = ['beta', 'production'];
export const PLATFORMS = ['android', 'ios', 'all'];
const PLACEHOLDERS = [/TU-PROYECTO/i, /TU-DOMINIO/i, /PEGA-AQUI/i, /example\.(com|org|test)/i, /localhost/i, /127\.0\.0\.1/, /CAMBIAR/i, /<[^>]+>/];
const SOURCES = {
  playTesting: 'https://support.google.com/googleplay/android-developer/answer/14151465 (consultado 2026-11-02)',
  targetSdk: 'https://developer.android.com/google/play/requirements/target-sdk (consultado 2026-11-02)',
  playDeletion: 'https://support.google.com/googleplay/android-developer/answer/13327111 (consultado 2026-11-02)',
  appleXcode: 'https://developer.apple.com/news/upcoming-requirements/ (consultado 2026-11-02)',
  appleDeletion: 'https://developer.apple.com/support/offering-account-deletion-in-your-app/ (consultado 2026-11-02)',
};

function parseArgs(argv) {
  const opts = { track: null, platform: 'all', config: null, buildNumber: null, json: false, root: null };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    const next = () => {
      if (i + 1 >= argv.length) throw new UsageError(`Falta el valor de ${a}`);
      return argv[++i];
    };
    if (a === '--track') opts.track = next();
    else if (a === '--platform') opts.platform = next();
    else if (a === '--config') opts.config = next();
    else if (a === '--build-number') opts.buildNumber = next();
    else if (a === '--root') opts.root = next();
    else if (a === '--json') opts.json = true;
    else if (a === '--help' || a === '-h') opts.help = true;
    else throw new UsageError(`Argumento desconocido: ${a}`);
  }
  return opts;
}

export class UsageError extends Error {}

/** Ejecuta todas las comprobaciones y devuelve el informe (sin efectos). */
export function runPreflight(input) {
  const root = resolve(input.root ?? join(dirname(fileURLToPath(import.meta.url)), '..'));
  const track = input.track;
  const platform = input.platform ?? 'all';
  if (!TRACKS.includes(track)) throw new UsageError(`--track debe ser ${TRACKS.join(' o ')}`);
  if (!PLATFORMS.includes(platform)) throw new UsageError(`--platform debe ser ${PLATFORMS.join(', ')}`);
  const app = join(root, 'portales_gym');
  const configPath = resolve(root, input.config ?? (track === 'production' ? 'portales_gym/config/prod.json' : 'portales_gym/config/beta.json'));
  const android = platform !== 'ios';
  const ios = platform !== 'android';
  const prod = track === 'production';
  const checks = [];
  const add = (id, status, title, detail = '', fix = '') => checks.push({ id, status, title, detail, fix });
  // status: ok | warning | blocker | manual

  const manifestPath = join(root, 'release', 'release_manifest.json');
  let manifest = null;
  try {
    manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
    add('MANIFEST', 'ok', 'Manifiesto de publicación legible', rel(root, manifestPath));
  } catch {
    add('MANIFEST', 'blocker', 'Manifiesto de publicación ausente o inválido', rel(root, manifestPath),
      'Restaura release/release_manifest.json desde Git.');
  }
  const m = manifest ?? {};

  checkConfig(root, configPath, prod, m, add);
  checkIdentity(app, m, android, ios, add);
  checkVersion(app, m, input.buildNumber, android, ios, add);
  if (android) checkAndroidSigning(root, app, add);
  if (ios) checkIos(root, m, add);
  checkLegal(m, add);
  checkStores(m, prod, android, ios, add);
  checkSizeAndMisc(app, m, prod, android, add);

  const count = (s) => checks.filter((c) => c.status === s).length;
  return {
    schema: 1,
    track,
    platform,
    generated_at: new Date().toISOString(),
    config: rel(root, configPath),
    ready: count('blocker') === 0,
    summary: { blockers: count('blocker'), warnings: count('warning'), manual: count('manual'), ok: count('ok') },
    checks,
  };
}

function rel(root, p) {
  const r = relative(root, p).replaceAll('\\', '/');
  return r.startsWith('..') || isAbsolute(r) ? basename(p) : r;
}

/** `true` si Git rastrea el archivo; `null` si no se puede saber. */
function trackedByGit(root, file) {
  try {
    execFileSync('git', ['-C', root, 'rev-parse', '--is-inside-work-tree'], { stdio: 'pipe' });
  } catch {
    return null;
  }
  try {
    execFileSync('git', ['-C', root, 'ls-files', '--error-unmatch', '--', relative(root, file)], { stdio: 'pipe' });
    return true;
  } catch {
    return false;
  }
}

function hasPlaceholder(value) {
  return PLACEHOLDERS.some((re) => re.test(value));
}

function decodeJwtRole(token) {
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  try {
    return JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8')).role ?? null;
  } catch {
    return null;
  }
}

function checkConfig(root, configPath, prod, m, add) {
  const name = rel(root, configPath);
  if (!existsSync(configPath)) {
    add('CFG_FILE', 'blocker', `Falta el archivo de configuración ${name}`, 'No se compila un candidato sin configuración propia.',
      `Crea ${name} a partir de portales_gym/config/example.json con los valores del proyecto ${prod ? 'de producción' : 'de beta'} (no va a Git).`);
    return;
  }
  let cfg;
  try {
    cfg = JSON.parse(readFileSync(configPath, 'utf8'));
    if (!cfg || typeof cfg !== 'object' || Array.isArray(cfg)) throw new Error();
    add('CFG_FILE', 'ok', `Configuración ${name} legible`);
  } catch {
    add('CFG_FILE', 'blocker', `${name} no es un objeto JSON válido`, '', 'Corrige el JSON (sin imprimirlo en reportes).');
    return;
  }
  const tracked = trackedByGit(root, configPath);
  const privateFields = Object.keys(cfg).filter((key) =>
    /(?:SERVICE_ROLE|SERVICE_ACCOUNT|PRIVATE_KEY|AUTH_TOKEN|KEYSTORE_PASSWORD)/i.test(key));
  if (privateFields.length) {
    add('CFG_SERVER_SECRET', 'blocker', 'La configuración móvil contiene campos exclusivos del servidor',
      `Campos: ${privateFields.join(', ')}`, 'Retira las credenciales privadas del JSON móvil; deben permanecer en los secretos del servidor o CI.');
  }
  if (tracked === true) {
    add('CFG_GIT', 'blocker', `${name} está versionado en Git`, 'Las claves no deben estar en el repositorio.',
      'Quítalo del índice (git rm --cached) y revisa el historial; rota la clave si llegó a un remoto.');
  } else if (tracked === false) {
    add('CFG_GIT', 'ok', `${name} no está versionado`);
  } else {
    add('CFG_GIT', 'warning', 'No se pudo comprobar con Git si la configuración está versionada');
  }
  const required = ['ENTORNO', 'SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY', 'PUBLIC_APP_URL'];
  const missing = required.filter((k) => typeof cfg[k] !== 'string' || cfg[k].trim() === '');
  if (missing.length) {
    add('CFG_KEYS', 'blocker', 'Faltan campos obligatorios en la configuración', `Campos: ${missing.join(', ')}`,
      'Completa los campos en el archivo local de configuración.');
  } else {
    add('CFG_KEYS', 'ok', 'Campos obligatorios presentes');
  }
  const withPlaceholders = Object.entries(cfg)
    .filter(([, v]) => typeof v === 'string' && hasPlaceholder(v))
    .map(([k]) => k);
  if (withPlaceholders.length) {
    add('CFG_PLACEHOLDER', 'blocker', 'La configuración contiene valores de ejemplo', `Campos: ${withPlaceholders.join(', ')}`,
      'Sustituye los marcadores de config/example.json por valores reales.');
  } else {
    add('CFG_PLACEHOLDER', 'ok', 'Sin valores de ejemplo');
  }
  const entorno = String(cfg.ENTORNO ?? '').toLowerCase();
  if (prod && entorno !== 'prod') {
    add('CFG_ENTORNO', 'blocker', 'Un candidato de producción requiere ENTORNO=prod', `Valor actual: ${entorno || '(vacío)'}`,
      'Usa config/prod.json con ENTORNO "prod".');
  } else if (!prod && entorno !== 'prod') {
    add('CFG_ENTORNO', 'warning', `Beta contra entorno "${entorno || 'dev'}"`, 'Los testers verán datos de ese proyecto.',
      'Confirma que el proyecto de beta no contiene datos reales sin consentimiento.');
  } else {
    add('CFG_ENTORNO', 'ok', `ENTORNO=${entorno}`);
  }
  const url = typeof cfg.SUPABASE_URL === 'string' ? cfg.SUPABASE_URL : '';
  const ref = /^https:\/\/([a-z0-9]{20})\.supabase\.co\/?$/.exec(url)?.[1];
  if (!ref) {
    add('CFG_SUPABASE_URL', 'blocker', 'SUPABASE_URL no tiene la forma https://<ref>.supabase.co', '',
      'Copia la URL del proyecto desde el panel de Supabase.');
  } else if (prod && (m.supabase?.non_production_project_refs ?? []).includes(ref)) {
    add('CFG_SUPABASE_URL', 'blocker', 'Producción apunta a un proyecto marcado como no productivo', 'El proyecto está en supabase.non_production_project_refs.',
      'Crea/usa el proyecto portales-prod y su configuración.');
  } else {
    add('CFG_SUPABASE_URL', 'ok', 'SUPABASE_URL con formato válido');
  }
  const key = typeof cfg.SUPABASE_PUBLISHABLE_KEY === 'string' ? cfg.SUPABASE_PUBLISHABLE_KEY : '';
  const role = decodeJwtRole(key);
  if (key.startsWith('sb_secret_') || role === 'service_role') {
    add('CFG_SECRET_KEY', 'blocker', 'La clave de la app es una clave de servicio', 'Nunca debe ir dentro de la app.',
      'Usa la clave publishable/anon y rota la clave de servicio si se expuso.');
  } else if (key && !key.startsWith('sb_publishable_') && role !== 'anon') {
    add('CFG_SECRET_KEY', 'blocker', 'No se reconoce el tipo de SUPABASE_PUBLISHABLE_KEY', 'Se esperaba sb_publishable_… o un JWT con role anon.');
  } else if (key) {
    add('CFG_SECRET_KEY', 'ok', 'La clave de la app es pública (publishable/anon)');
  }
  const publicUrl = typeof cfg.PUBLIC_APP_URL === 'string' ? cfg.PUBLIC_APP_URL : '';
  if (!/^https:\/\/[^\s/]+\.[^\s/]+/.test(publicUrl) || hasPlaceholder(publicUrl)) {
    add('CFG_PUBLIC_URL', 'blocker', 'PUBLIC_APP_URL no es un dominio https real', 'Se usa en recuperación de clave e invitaciones.',
      'Publica el dominio y configura PUBLIC_APP_URL.');
  } else {
    add('CFG_PUBLIC_URL', 'ok', 'PUBLIC_APP_URL https configurada');
  }
  if (prod && !(typeof cfg.SENTRY_DSN === 'string' && cfg.SENTRY_DSN.startsWith('https://'))) {
    add('CFG_SENTRY', 'warning', 'Sin SENTRY_DSN en producción', 'Los errores en teléfonos reales no se reportarán (Fase VIII).');
  }
}

function readText(path) {
  return existsSync(path) ? readFileSync(path, 'utf8') : null;
}

function checkIdentity(app, m, android, ios, add) {
  const id = m.identity ?? {};
  if (android) {
    const gradle = readText(join(app, 'android', 'app', 'build.gradle.kts')) ?? '';
    const appId = /applicationId\s*=\s*"([^"]+)"/.exec(gradle)?.[1];
    if (!appId || appId !== id.android_application_id) {
      add('ID_ANDROID', 'blocker', 'applicationId de Gradle no coincide con el manifiesto', `Gradle: ${appId ?? '(no encontrado)'}`,
        'Alinea android/app/build.gradle.kts y release/release_manifest.json.');
    } else {
      add('ID_ANDROID', 'ok', `applicationId ${appId}`);
    }
  }
  if (ios) {
    const pbx = readText(join(app, 'ios', 'Runner.xcodeproj', 'project.pbxproj')) ?? '';
    const ids = new Set([...pbx.matchAll(/PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);/g)].map((x) => x[1].trim()).filter((x) => !x.endsWith('.RunnerTests')));
    if (ids.size !== 1 || !ids.has(id.ios_bundle_id)) {
      add('ID_IOS', 'blocker', 'Bundle ID de Xcode no coincide con el manifiesto', `Xcode: ${[...ids].join(', ') || '(no encontrado)'}`,
        'Alinea project.pbxproj y release/release_manifest.json.');
    } else {
      add('ID_IOS', 'ok', `Bundle ID ${id.ios_bundle_id}`);
    }
  }
  if (id.confirmed_by_owner === true) {
    add('ID_CONFIRMED', 'ok', 'Identidad de la app confirmada por el dueño');
  } else {
    add('ID_CONFIRMED', 'blocker', 'La identidad de la app no está confirmada por el dueño',
      'Google Play fija el ID de paquete con la primera subida, incluso en prueba interna.',
      'Decide el ID definitivo, alinéalo en Gradle/Xcode y marca identity.confirmed_by_owner=true.');
  }
}

function checkVersion(app, m, buildArg, android, ios, add) {
  const pubspec = readText(join(app, 'pubspec.yaml')) ?? '';
  const match = /^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$/m.exec(pubspec);
  if (!match) {
    add('VER_FORMAT', 'blocker', 'pubspec.yaml no tiene version x.y.z+n', '', 'Corrige el campo version.');
    return;
  }
  add('VER_FORMAT', 'ok', `Versión ${match[1]}`);
  const raw = buildArg ?? match[2];
  const build = Number(raw);
  if (!Number.isInteger(build) || build < 1 || build > 2100000000) {
    add('VER_BUILD', 'blocker', 'Número de compilación inválido', 'Debe ser entero entre 1 y 2100000000.', 'Pasa --build-number válido.');
    return;
  }
  const v = m.versions ?? {};
  const previous = [android ? v.last_play_version_code : null, ios ? v.last_testflight_build_number : null].filter((x) => Number.isInteger(x));
  if (previous.some((p) => build <= p)) {
    add('VER_BUILD', 'blocker', 'El número de compilación no supera la última subida registrada', `Último registrado: ${Math.max(...previous)}`,
      'Usa un --build-number mayor y registra la subida en release_manifest.json.');
  } else {
    add('VER_BUILD', 'ok', `Número de compilación ${build}${previous.length ? '' : ' (sin subidas registradas)'}`);
  }
}

function parseProperties(text) {
  const out = {};
  for (const line of text.split(/\r?\n/)) {
    const t = line.trim();
    if (!t || t.startsWith('#') || t.startsWith('!')) continue;
    const i = t.search(/[=:]/);
    if (i > 0) out[t.slice(0, i).trim()] = t.slice(i + 1).trim();
  }
  return out;
}

function checkAndroidSigning(root, app, add) {
  const gradle = readText(join(app, 'android', 'app', 'build.gradle.kts')) ?? '';
  if (/portalesRelease/.test(gradle) && /GradleException/.test(gradle)) {
    add('AND_GRADLE_GUARD', 'ok', 'Gradle bloquea candidatos de tienda sin firma de subida');
  } else {
    add('AND_GRADLE_GUARD', 'blocker', 'Gradle no tiene el bloqueo de firma de tienda', 'Un release podría firmarse con la clave debug.',
      'Restaura la configuración portalesRelease en android/app/build.gradle.kts.');
  }
  const propsPath = join(app, 'android', 'key.properties');
  if (!existsSync(propsPath)) {
    add('AND_KEYSTORE', 'blocker', 'Falta android/key.properties (clave de subida)',
      'Sin ella el candidato de tienda falla en Gradle; la compilación local de desarrollo sigue con firma debug.',
      'El dueño crea la clave de subida (una sola vez, respaldada) y la referencia en key.properties o en Codemagic. Este encargo no la genera.');
    return;
  }
  const props = parseProperties(readFileSync(propsPath, 'utf8'));
  const missing = ['storeFile', 'storePassword', 'keyAlias', 'keyPassword'].filter((k) => !props[k]);
  if (missing.length) {
    add('AND_KEYSTORE', 'blocker', 'key.properties incompleto', `Campos ausentes: ${missing.join(', ')}`, 'Completa key.properties (no va a Git).');
    return;
  }
  const store = resolve(join(app, 'android', 'app'), props.storeFile);
  if (/debug\.keystore$/i.test(props.storeFile) || props.keyAlias.toLowerCase() === 'androiddebugkey') {
    add('AND_KEYSTORE', 'blocker', 'key.properties apunta al keystore debug', '', 'Usa la clave de subida del dueño.');
  } else if (!existsSync(store) || statSync(store).size === 0) {
    add('AND_KEYSTORE', 'blocker', 'El keystore referenciado no existe o está vacío', 'Ruta relativa a android/app.', 'Corrige storeFile.');
  } else if (trackedByGit(root, propsPath) || trackedByGit(root, store)) {
    add('AND_KEYSTORE', 'blocker', 'La clave de subida o key.properties están versionados', '', 'Quítalos de Git y rota la clave.');
  } else {
    add('AND_KEYSTORE', 'ok', 'key.properties completo y keystore presente (valores no mostrados)');
  }
}

function checkIos(root, m, add) {
  const yaml = readText(join(root, 'codemagic.yaml'));
  if (!yaml) {
    add('IOS_CODEMAGIC', 'blocker', 'Falta codemagic.yaml', '', 'Restaura codemagic.yaml desde Git.');
  } else if (!yaml.includes(`bundle_identifier: ${m.identity?.ios_bundle_id}`)) {
    add('IOS_CODEMAGIC', 'blocker', 'codemagic.yaml no firma el Bundle ID del manifiesto', '', 'Alinea ios_signing.bundle_identifier.');
  } else if (/submit_to_app_store:\s*true/.test(yaml) || /submit_to_testflight:\s*true/.test(yaml)) {
    add('IOS_CODEMAGIC', 'blocker', 'codemagic.yaml envía automáticamente a revisión', 'La publicación debe ser una decisión manual.', 'Quita submit_to_*: true.');
  } else {
    add('IOS_CODEMAGIC', 'ok', 'codemagic.yaml con flujo iOS sin envío automático');
  }
  const s = m.stores ?? {};
  if (s.apple_developer_program_active !== true || s.app_store_connect_api_key_in_codemagic !== true) {
    add('IOS_SIGNING', 'blocker', 'Firma iOS no disponible', 'Requiere Apple Developer Program activo y clave API de App Store Connect en Codemagic; no se puede comprobar desde Windows.',
      'Cuando existan, márcalos en release_manifest.json y ejecuta el flujo ios-candidato en Codemagic.');
  } else {
    add('IOS_SIGNING', 'manual', 'Firma iOS declarada; se comprueba solo al compilar en Codemagic', `Xcode 26 o superior exigido por Apple: ${SOURCES.appleXcode}`);
  }
}

function isHttps(value) {
  return typeof value === 'string' && /^https:\/\/[^\s/]+\.[^\s/]+/.test(value) && !hasPlaceholder(value);
}

function checkLegal(m, add) {
  const u = m.urls ?? {};
  const items = [
    ['LEGAL_PRIVACY', 'privacy_policy', 'Política de privacidad publicada'],
    ['LEGAL_DELETION', 'account_deletion', 'Página web para solicitar la eliminación de cuenta'],
  ];
  for (const [id, key, title] of items) {
    if (isHttps(u[key])) add(id, 'ok', title);
    else add(id, 'blocker', `${title}: falta URL https`, key === 'account_deletion' ? `Google exige un enlace web además de la opción en la app: ${SOURCES.playDeletion}` : 'La app trata datos de salud y fotos.',
      `Publica la página y registra urls.${key} en release_manifest.json.`);
  }
  if (!isHttps(u.support)) add('LEGAL_SUPPORT', 'warning', 'Sin URL de soporte', 'App Store Connect pide una URL de soporte.');
}

function checkStores(m, prod, android, ios, add) {
  const s = m.stores ?? {};
  if (android) {
    if (s.play_account_type !== 'organization' && s.play_account_type !== 'personal') {
      add('PLAY_ACCOUNT', 'blocker', 'No se ha definido la cuenta de Google Play', 'Personal u organización cambia los requisitos de prueba.',
        'El dueño decide la cuenta y registra stores.play_account_type.');
    } else {
      add('PLAY_ACCOUNT', 'ok', `Cuenta de Google Play: ${s.play_account_type}`);
      if (prod && s.play_account_type === 'personal' && s.play_account_created_after_2023_11_13 !== false && s.play_closed_test_requirement_met !== true) {
        add('PLAY_TESTERS', 'blocker', 'Cuenta personal: falta la prueba cerrada previa a producción',
          `Vigente al consultar: 12 testers con opt-in continuo 14 días para cuentas personales creadas después del 13/11/2023. ${SOURCES.playTesting}`,
          'Completa la prueba cerrada y marca stores.play_closed_test_requirement_met=true.');
      }
    }
    if (prod) add('AND_TARGET_SDK', 'manual', 'Verificar targetSdk del AAB con apkanalyzer',
      `Desde el 31/08/2026 nuevas apps y actualizaciones deben apuntar a API 36 o superior. ${SOURCES.targetSdk}`);
  }
  if (ios && s.apple_developer_program_active !== true) {
    add('APPLE_ACCOUNT', 'blocker', 'Apple Developer Program no activo', '', 'El dueño se inscribe (pago anual) y crea la app en App Store Connect.');
  }
}

function dirSize(path) {
  if (!existsSync(path)) return 0;
  let total = 0;
  for (const entry of readdirSync(path, { withFileTypes: true })) {
    const p = join(path, entry.name);
    total += entry.isDirectory() ? dirSize(p) : statSync(p).size;
  }
  return total;
}

function checkSizeAndMisc(app, m, prod, android, add) {
  const bytes = dirSize(join(app, 'assets'));
  add('SIZE_ASSETS', prod ? 'manual' : 'warning', `Assets fuente: ${bytes} bytes`,
    'La meta de descarga <25 MB solo se valida con el tamaño que informa Play Console del AAB; no se declara cumplida aquí.');
  if (android && m.firebase?.configured !== true) {
    add('FIREBASE', m.firebase?.required_for_beta === true || prod ? 'warning' : 'ok',
      'Firebase sin configurar', 'Las notificaciones push (Fase VIII) no funcionarán hasta configurarlo; no bloquea una beta sin push.');
  }
}

export function formatText(report) {
  const icon = { ok: 'OK ', warning: 'AVISO', blocker: 'BLOQUEO', manual: 'MANUAL' };
  const lines = [
    `Preflight de publicación · pista ${report.track} · plataforma ${report.platform}`,
    `Configuración: ${report.config}`,
    '',
  ];
  for (const c of report.checks) {
    lines.push(`[${icon[c.status]}] ${c.id}: ${c.title}`);
    if (c.detail) lines.push(`        ${c.detail}`);
    if (c.status !== 'ok' && c.fix) lines.push(`        → ${c.fix}`);
  }
  const s = report.summary;
  lines.push('', `Resumen: ${s.blockers} bloqueos, ${s.warnings} avisos, ${s.manual} manuales, ${s.ok} correctos.`);
  lines.push(report.ready
    ? 'Sin bloqueos locales. Las comprobaciones MANUAL siguen pendientes; esto no publica nada.'
    : 'NO LISTO: resuelve los bloqueos antes de compilar un candidato de tienda.');
  return lines.join('\n');
}

export function main(argv) {
  let opts;
  try {
    opts = parseArgs(argv);
    if (opts.help) {
      console.log('Uso: node scripts/release_preflight.mjs --track beta|production [--platform android|ios|all] [--config RUTA] [--build-number N] [--json]');
      return 0;
    }
    const report = runPreflight(opts);
    console.log(opts.json ? JSON.stringify(report, null, 2) : formatText(report));
    return report.ready ? 0 : 1;
  } catch (error) {
    console.error(error instanceof UsageError ? `Uso incorrecto: ${error.message}` : 'Error interno del preflight.');
    return 2;
  }
}

if (import.meta.main ?? (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href)) {
  process.exitCode = main(process.argv.slice(2));
}
