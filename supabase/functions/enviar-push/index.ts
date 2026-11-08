import {createClient} from 'npm:@supabase/supabase-js@2.117.3';
import {cors, response} from '../_shared/http.ts';
import {isPushConfigured, parseServiceAccount} from '../_shared/push_config.ts';
import {createTokenProvider} from '../_shared/fcm_oauth.ts';
import {sendFcm} from '../_shared/fcm_send.ts';
import {isServiceRoleBearer, parsePushRequest, runPushWorker} from '../_shared/push_worker.ts';
// Notificaciones push (Fase VIII). verify_jwt=true.
// - {action:'status'} con JWT de socio: {available} sin detalles ni secretos.
// - {action:'worker'} solo con la credencial service_role de la Edge; sin
//   FCM_SERVICE_ACCOUNT_JSON válida responde 503 antes de reclamar la cola.
// No hay cron configurado: la activación futura se documenta en
// ENTREGA_NOTIFICACIONES_SERVIDOR.md.

const credential = Deno.env.get('FCM_SERVICE_ACCOUNT_JSON');
const account = parseServiceAccount(credential);
// Caché del token OAuth por instancia; single-flight entre entregas concurrentes.
const tokens = account ? createTokenProvider({account, fetch}) : null;

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') return new Response(null, {headers: cors});
  if (req.method !== 'POST') return response(405, {error: 'Método no permitido'});
  const url = Deno.env.get('SUPABASE_URL'), secret = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!url || !secret) return response(503, {error: 'Servicio no configurado'});
  const token = req.headers.get('Authorization')?.replace(/^Bearer /i, '');
  if (!token) return response(401, {error: 'Sesión necesaria'});
  let text: string;
  try {
    if (Number(req.headers.get('content-length') ?? 0) > 1024) return response(413, {error: 'Petición demasiado grande'});
    text = await req.text();
  } catch {
    return response(400, {error: 'Datos inválidos'});
  }
  const request = parsePushRequest(text);
  if (!request) return response(400, {error: 'Datos inválidos'});
  const admin = createClient(url, secret, {auth: {persistSession: false, autoRefreshToken: false}});

  if (request.action === 'status') {
    const {data, error} = await admin.auth.getUser(token);
    if (error || !data.user) return response(401, {error: 'Sesión no válida'});
    return response(200, {available: await isPushConfigured(credential)});
  }

  // Ni un JWT de socio ni un admin de sede: solo la credencial predefinida de la Edge.
  if (!isServiceRoleBearer(token, secret)) {
    // Hosted Edge may inject a rotated service credential while scheduled jobs
    // still use the project's legacy service-role JWT. Ask PostgREST to verify
    // the bearer through a pure function granted ONLY to service_role. Never
    // trust decoded JWT claims or consume deliveries as an authentication probe.
    const caller = createClient(url, Deno.env.get('SUPABASE_ANON_KEY') ?? secret, {
      global: {headers: {Authorization: `Bearer ${token}`}},
      auth: {persistSession: false, autoRefreshToken: false},
    });
    const {data: authorized, error: denied} = await caller.rpc('notification_days_valid', {d: [1]});
    if (denied || authorized !== true) return response(403, {error: 'No autorizado'});
  }
  const outcome = await runPushWorker({
    configured: account !== null && tokens !== null && await isPushConfigured(credential),
    accessToken: () => tokens!.get(),
    invalidateAccessToken: () => tokens?.invalidate(),
    prepare: async () => {
      const {data, error} = await admin.rpc('notification_worker_prepare');
      if (error) throw new Error('prepare');
      return data;
    },
    claim: async (limit, leaseSeconds) => {
      const {data, error} = await admin.rpc('notification_claim_deliveries', {p_limit: limit, p_lease_seconds: leaseSeconds});
      if (error) throw new Error('claim');
      return data;
    },
    ack: async (deliveryId, leaseId, outcome, code, retryAfter) => {
      const {data, error} = await admin.rpc('notification_ack_delivery', {
        p_delivery: deliveryId, p_lease: leaseId, p_outcome: outcome, p_error: code, p_retry_after_seconds: retryAfter,
      });
      if (error) throw new Error('ack');
      return String(data);
    },
    send: (message, accessToken) => sendFcm({fetch, projectId: account!.projectId, accessToken, message}),
  }).catch(() => ({status: 500 as const, body: {error: 'Ciclo interrumpido'}}));
  return response(outcome.status, outcome.body);
});
