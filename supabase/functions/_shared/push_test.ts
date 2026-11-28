// Pruebas sin red de enviar-push: OAuth y FCM simulados con dobles.
// Node 24: node --experimental-strip-types --test supabase/functions/_shared/push_test.ts
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {fcmSendUrl, isPushConfigured, OAUTH_TOKEN_URL, parseServiceAccount, FCM_SCOPE} from './push_config.ts';
import {createTokenProvider, PushAuthError, type FetchLike} from './fcm_oauth.ts';
import {buildFcmMessage, parseClaim, parseRetryAfter, PUSH_BODY, sendFcm} from './fcm_send.ts';
import {isServiceRoleBearer, parsePushRequest, runPushWorker, type WorkerPorts} from './push_worker.ts';

const MEMBER = '7d000000-0000-0000-0000-000000000001';
const NOTICE = '7e000000-0000-0000-0000-0000000000aa';
const DELIVERY = '7f000000-0000-0000-0000-000000000001';
const LEASE = '7f000000-0000-0000-0000-0000000000ff';
const DEVICE_TOKEN = 'fcm-device-token-secret-0123456789abcdef';

async function testAccount(extra: Record<string, unknown> = {}) {
  const pair = await crypto.subtle.generateKey(
    {name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256'},
    true, ['sign', 'verify']) as CryptoKeyPair;
  const der = new Uint8Array(await crypto.subtle.exportKey('pkcs8', pair.privateKey));
  const b64 = Buffer.from(der).toString('base64').match(/.{1,64}/g)!.join('\n');
  const json = JSON.stringify({
    type: 'service_account', project_id: 'portales-test', private_key_id: 'x',
    private_key: `-----BEGIN PRIVATE KEY-----\n${b64}\n-----END PRIVATE KEY-----\n`,
    client_email: 'push-worker@portales-test.iam.gserviceaccount.com', ...extra,
  });
  return {json, publicKey: pair.publicKey};
}

const fromB64Url = (s: string) => Buffer.from(s.replace(/-/g, '+').replace(/_/g, '/'), 'base64');

function claimRow(over: Record<string, unknown> = {}) {
  return {delivery_id: DELIVERY, lease_id: LEASE, token: DEVICE_TOKEN, platform: 'android', kind: 'notice',
    recipient: MEMBER, notice_id: NOTICE, ...over};
}

test('credencial: forma estricta, token_uri ignorado, sin credencial no disponible', async () => {
  const {json} = await testAccount({token_uri: 'https://attacker.test/token'});
  const account = parseServiceAccount(json)!;
  assert.deepEqual(Object.keys(account).sort(), ['clientEmail', 'privateKeyPem', 'projectId']);
  assert.equal(account.projectId, 'portales-test');
  assert.equal(await isPushConfigured(json), true);
  for (const bad of [undefined, null, '', '{', '[]', JSON.stringify({type: 'authorized_user'}),
    json.replace('portales-test', 'Bad_Project'), json.replace('iam.gserviceaccount.com', 'evil.test'), 'x'.repeat(20000)]) {
    assert.equal(parseServiceAccount(bad), null);
    assert.equal(await isPushConfigured(bad), false);
  }
  const broken = JSON.parse(json);
  broken.private_key = '-----BEGIN PRIVATE KEY-----\nAAAA\n-----END PRIVATE KEY-----\n';
  assert.equal(await isPushConfigured(JSON.stringify(broken)), false);
  assert.equal(fcmSendUrl('portales-test'), 'https://fcm.googleapis.com/v1/projects/portales-test/messages:send');
  assert.throws(() => fcmSendUrl('../x'));
});

test('OAuth: RS256 a URL fija, verificación de firma, caché y single-flight', async () => {
  const {json, publicKey} = await testAccount({token_uri: 'https://attacker.test/token'});
  const account = parseServiceAccount(json)!;
  let clock = 1_800_000_000_000;
  const calls: string[] = [];
  let release!: () => void;
  const gate = new Promise<void>((r) => (release = r));
  const fakeFetch: FetchLike = async (url, init) => {
    calls.push(url);
    assert.equal(init.redirect, 'error');
    const params = new URLSearchParams(String(init.body));
    assert.equal(params.get('grant_type'), 'urn:ietf:params:oauth:grant-type:jwt-bearer');
    const [h, c, s] = params.get('assertion')!.split('.');
    assert.deepEqual(JSON.parse(fromB64Url(h).toString()), {alg: 'RS256', typ: 'JWT'});
    const claims = JSON.parse(fromB64Url(c).toString());
    assert.equal(claims.aud, OAUTH_TOKEN_URL);
    assert.equal(claims.scope, FCM_SCOPE);
    assert.equal(claims.iss, account.clientEmail);
    assert.equal(claims.exp - claims.iat, 3600);
    assert.ok(await crypto.subtle.verify('RSASSA-PKCS1-v1_5', publicKey, fromB64Url(s), new TextEncoder().encode(`${h}.${c}`)));
    await gate;
    return new Response(JSON.stringify({access_token: `ya29.token-${calls.length}`, expires_in: 3599}), {status: 200});
  };
  const provider = createTokenProvider({account, fetch: fakeFetch, now: () => clock});
  const concurrent = Promise.all([provider.get(), provider.get(), provider.get()]);
  release();
  assert.deepEqual(await concurrent, ['ya29.token-1', 'ya29.token-1', 'ya29.token-1']);
  assert.deepEqual(calls, [OAUTH_TOKEN_URL]);
  clock += 3000_000;
  assert.equal(await provider.get(), 'ya29.token-1');
  clock += 540_000; // a menos de 60 s de vencer: se renueva
  assert.equal(await provider.get(), 'ya29.token-2');
  provider.invalidate();
  assert.equal(await provider.get(), 'ya29.token-3');
  assert.ok(calls.every((u) => u === OAUTH_TOKEN_URL));
});

test('OAuth: rechazo y tiempo de espera sin filtrar el cuerpo', async () => {
  const account = parseServiceAccount((await testAccount()).json)!;
  const denied = createTokenProvider({account, fetch: async () =>
    new Response('{"error":"invalid_grant","error_description":"secreto interno"}', {status: 400})});
  await assert.rejects(denied.get(), (e: unknown) => e instanceof PushAuthError && e.code === 'oauth_failed' && !e.message.includes('secreto'));
  const malformed = createTokenProvider({account, fetch: async () => new Response('{"token_type":"Bearer"}', {status: 200})});
  await assert.rejects(malformed.get(), (e: unknown) => e instanceof PushAuthError && e.code === 'oauth_failed');
  const hanging: FetchLike = (_url, init) => new Promise((_, reject) =>
    init.signal!.addEventListener('abort', () => reject(new DOMException('aborted', 'AbortError'))));
  const slow = createTokenProvider({account, fetch: hanging, timeoutMs: 20});
  await assert.rejects(slow.get(), (e: unknown) => e instanceof PushAuthError && e.code === 'oauth_timeout');
});

test('mensaje mínimo: genérico, sin PII ni rutas, collapse/tag por entrega', () => {
  const claim = parseClaim(claimRow({route: 'https://evil.test', full_name: 'Diego', title: 'Resultado clínico'}))!;
  const msg = buildFcmMessage(claim);
  const m = msg.message as Record<string, any>;
  assert.equal(m.token, DEVICE_TOKEN);
  assert.deepEqual(m.notification, {title: 'Portales Gym', body: PUSH_BODY.notice});
  assert.deepEqual(m.data, {kind: 'notice', recipient: MEMBER, notice_id: NOTICE});
  assert.equal(m.android.collapse_key, DELIVERY);
  assert.equal(m.android.notification.tag, DELIVERY);
  assert.equal(m.apns.headers['apns-collapse-id'], DELIVERY);
  const text = JSON.stringify(msg);
  for (const leak of ['evil', 'Diego', 'clínico', 'http', 'route', LEASE]) assert.ok(!text.includes(leak), leak);
  for (const kind of ['plan', 'reminder'] as const) {
    const other = buildFcmMessage(parseClaim(claimRow({kind, notice_id: null}))!).message as Record<string, any>;
    assert.deepEqual(Object.keys(other.data).sort(), ['kind', 'recipient']);
    assert.equal(other.notification.body, PUSH_BODY[kind]);
  }
  for (const body of Object.values(PUSH_BODY)) assert.ok(!/salud|peso|dieta|grasa|lesi/i.test(body));
});

test('reclamo fuera de contrato se rechaza', () => {
  assert.ok(parseClaim(claimRow()));
  for (const bad of [null, 'x', claimRow({delivery_id: 'no-uuid'}), claimRow({lease_id: undefined}), claimRow({recipient: 'otro'}),
    claimRow({platform: 'web'}), claimRow({kind: 'promo'}), claimRow({notice_id: null}), claimRow({kind: 'plan'}),
    claimRow({token: 'con espacios en el token xxxxxxxx'}), claimRow({token: 'corto'})]) {
    assert.equal(parseClaim(bad), null);
  }
});

async function classify(status: number, body: unknown, headers: Record<string, string> = {}) {
  let seen: {url: string; init: RequestInit} | null = null;
  const outcome = await sendFcm({
    fetch: async (url, init) => {
      seen = {url, init};
      return new Response(body === null ? null : JSON.stringify(body), {status, headers});
    },
    projectId: 'portales-test', accessToken: 'ya29.x', message: buildFcmMessage(parseClaim(claimRow())!), now: () => 0,
  });
  return {outcome, seen: seen!};
}
const fcmError = (status: string, errorCode?: string) => ({error: {status, details: errorCode ?
  [{'@type': 'type.googleapis.com/google.firebase.fcm.v1.FcmError', errorCode}] : []}});

test('FCM: endpoint fijo y clasificación de UNREGISTERED, 429, 5xx, 401 y permanentes', async () => {
  const ok = await classify(200, {name: 'projects/portales-test/messages/1'});
  assert.deepEqual(ok.outcome, {outcome: 'sent'});
  assert.equal(ok.seen.url, 'https://fcm.googleapis.com/v1/projects/portales-test/messages:send');
  assert.equal((ok.seen.init.headers as Record<string, string>).Authorization, 'Bearer ya29.x');
  assert.equal(ok.seen.init.redirect, 'error');
  assert.deepEqual((await classify(404, fcmError('NOT_FOUND', 'UNREGISTERED'))).outcome, {outcome: 'invalid_token', error: 'unregistered'});
  assert.deepEqual((await classify(429, fcmError('RESOURCE_EXHAUSTED', 'QUOTA_EXCEEDED'), {'Retry-After': '30'})).outcome,
    {outcome: 'retry', error: 'quota', retryAfterSeconds: 30});
  assert.deepEqual((await classify(503, fcmError('UNAVAILABLE', 'UNAVAILABLE'))).outcome,
    {outcome: 'retry', error: 'unavailable', retryAfterSeconds: undefined});
  assert.deepEqual((await classify(500, null)).outcome, {outcome: 'retry', error: 'internal', retryAfterSeconds: undefined});
  assert.deepEqual((await classify(401, fcmError('UNAUTHENTICATED'))).outcome, {outcome: 'retry', error: 'auth', authExpired: true});
  assert.deepEqual((await classify(400, fcmError('INVALID_ARGUMENT', 'INVALID_ARGUMENT'))).outcome, {outcome: 'failed', error: 'invalid_argument'});
  assert.deepEqual((await classify(403, fcmError('PERMISSION_DENIED', 'SENDER_ID_MISMATCH'))).outcome, {outcome: 'failed', error: 'sender_mismatch'});
  // 403 de configuración: reintento espaciado con token nuevo, no fallo permanente.
  assert.deepEqual((await classify(403, fcmError('PERMISSION_DENIED'))).outcome,
    {outcome: 'retry', error: 'forbidden', retryAfterSeconds: 3600, authExpired: true});
  // 404 sin UNREGISTERED (p. ej. proyecto mal configurado) no retira tokens.
  assert.deepEqual((await classify(404, fcmError('NOT_FOUND'))).outcome, {outcome: 'failed', error: 'not_found'});
  assert.equal(parseRetryAfter('99999'), 3600);
  assert.equal(parseRetryAfter(new Date(10_000).toUTCString(), 0), 10);
  assert.equal(parseRetryAfter('mañana'), undefined);
  const net = await sendFcm({fetch: async () => { throw new TypeError('dns'); }, projectId: 'portales-test', accessToken: 'a',
    message: buildFcmMessage(parseClaim(claimRow())!)});
  assert.deepEqual(net, {outcome: 'retry', error: 'network'});
  const slow = await sendFcm({fetch: (_u, init) => new Promise((_, reject) =>
    init.signal!.addEventListener('abort', () => reject(new DOMException('aborted', 'AbortError')))),
  projectId: 'portales-test', accessToken: 'a', message: buildFcmMessage(parseClaim(claimRow())!), timeoutMs: 20});
  assert.deepEqual(slow, {outcome: 'retry', error: 'timeout'});
});

function fakePorts(over: Partial<WorkerPorts> = {}, rows: unknown[] = []) {
  const log: string[] = [];
  const acks: unknown[][] = [];
  const ports: WorkerPorts = {
    configured: true,
    accessToken: async () => { log.push('token'); return 'ya29.x'; },
    invalidateAccessToken: () => log.push('invalidate'),
    prepare: async () => { log.push('prepare'); return {events: 0}; },
    claim: async (limit, lease) => { log.push(`claim:${limit}:${lease}`); return rows; },
    ack: async (...args) => { acks.push(args); return 'ok'; },
    send: async () => ({outcome: 'sent'}),
    ...over,
  };
  return {ports, log, acks};
}

test('worker: sin credencial o sin token OAuth responde 503 sin preparar ni reclamar', async () => {
  const off = fakePorts({configured: false});
  assert.deepEqual(await runPushWorker(off.ports), {status: 503, body: {error: 'Notificaciones no disponibles'}});
  assert.deepEqual(off.log, []);
  const denied = fakePorts({accessToken: async () => { throw new PushAuthError('oauth_failed'); }});
  assert.equal((await runPushWorker(denied.ports)).status, 503);
  assert.ok(!denied.log.some((x) => x === 'prepare' || x.startsWith('claim')));
});

test('worker: envía, reintenta, retira UNREGISTERED, ignora acuses viejos y no registra tokens', async () => {
  const rows = [
    claimRow({delivery_id: '7f000000-0000-0000-0000-000000000001', token: 'token-sent-xxxxxxxxxxxxxxxxxxxxxx'}),
    claimRow({delivery_id: '7f000000-0000-0000-0000-000000000002', token: 'token-429-xxxxxxxxxxxxxxxxxxxxxxx'}),
    claimRow({delivery_id: '7f000000-0000-0000-0000-000000000003', token: 'token-gone-xxxxxxxxxxxxxxxxxxxxxx', kind: 'plan', notice_id: null}),
    claimRow({delivery_id: '7f000000-0000-0000-0000-000000000004', token: 'token-401-xxxxxxxxxxxxxxxxxxxxxxx'}),
    claimRow({delivery_id: '7f000000-0000-0000-0000-000000000005', token: 'token-stale-xxxxxxxxxxxxxxxxxxxxx'}),
    claimRow({delivery_id: '7f000000-0000-0000-0000-000000000006', kind: 'reminder'}),
  ];
  const outcomes: Record<string, any> = {
    'token-429': {outcome: 'retry', error: 'quota', retryAfterSeconds: 30},
    'token-gone': {outcome: 'invalid_token', error: 'unregistered'},
    'token-401': {outcome: 'retry', error: 'auth', authExpired: true},
  };
  const printed: string[] = [];
  const original = {log: console.log, error: console.error, warn: console.warn, info: console.info};
  for (const k of Object.keys(original) as (keyof typeof original)[]) console[k] = (...a: unknown[]) => printed.push(a.join(' '));
  const sent: string[] = [];
  const {ports, log, acks} = fakePorts({
    send: async (message) => {
      const token = (message.message as {token: string}).token;
      sent.push(token);
      return outcomes[token.split('-x')[0]] ?? {outcome: 'sent'};
    },
    ack: async (id, ...rest) => { acks.push([id, ...rest]); return id.endsWith('5') ? 'stale' : 'ok'; },
  }, rows);
  let result;
  try {
    result = await runPushWorker(ports);
  } finally {
    Object.assign(console, original);
  }
  assert.equal(result.status, 200);
  assert.deepEqual({...result.body, prepared: undefined},
    {claimed: 6, sent: 1, retried: 2, failed: 1, unregistered: 1, stale: 1, prepared: undefined});
  assert.deepEqual(log.slice(0, 3), ['token', 'prepare', 'claim:50:300']);
  assert.ok(log.includes('invalidate'));
  assert.equal(sent.length, 5);
  const byId = Object.fromEntries(acks.map((a) => [a[0], a.slice(1)]));
  assert.deepEqual(byId['7f000000-0000-0000-0000-000000000002'], [LEASE, 'retry', 'quota', 30]);
  assert.deepEqual(byId['7f000000-0000-0000-0000-000000000003'], [LEASE, 'invalid_token', 'unregistered', null]);
  assert.deepEqual(byId['7f000000-0000-0000-0000-000000000001'], [LEASE, 'sent', null, null]);
  // El recordatorio trae notice_id: fuera de contrato, se marca fallido sin enviarse.
  assert.deepEqual(byId['7f000000-0000-0000-0000-000000000006'], [LEASE, 'failed', 'invalid_claim', null]);
  const output = JSON.stringify(result.body) + printed.join('\n');
  assert.ok(!/token-|fcm-device/.test(output));
});

test('petición estricta y credencial service_role en tiempo constante', () => {
  assert.deepEqual(parsePushRequest('{"action":"status"}'), {action: 'status'});
  assert.deepEqual(parsePushRequest('{"action":"worker"}'), {action: 'worker'});
  for (const bad of ['', '{', '[]', '{"action":"send"}', '{"action":"worker","limit":1000}', '{"action":"status","token_uri":"x"}',
    JSON.stringify({action: 'status', pad: 'x'.repeat(2000)})]) assert.equal(parsePushRequest(bad), null);
  assert.equal(isServiceRoleBearer('service-key', 'service-key'), true);
  assert.equal(isServiceRoleBearer('service-kez', 'service-key'), false);
  assert.equal(isServiceRoleBearer('service-key-extra', 'service-key'), false);
  assert.equal(isServiceRoleBearer('', 'service-key'), false);
  assert.equal(isServiceRoleBearer('eyJhbGciOiJIUzI1NiJ9.member.jwt', 'service-key'), false);
  assert.equal(isServiceRoleBearer('x', undefined), false);
});
