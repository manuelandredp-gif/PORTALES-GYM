// Mensaje FCM HTTP v1 mínimo y clasificación de la respuesta. Módulo puro.
// El contenido es genérico: sin nombres, salud ni datos privados; el detalle
// se ve dentro de la app tras validar que `recipient` es la cuenta actual.
import {fcmSendUrl} from './push_config.ts';
import type {FetchLike} from './fcm_oauth.ts';

export type PushKind = 'notice' | 'plan' | 'reminder';

export type PushClaim = {
  deliveryId: string;
  leaseId: string;
  token: string;
  platform: 'android' | 'ios';
  kind: PushKind;
  recipient: string;
  noticeId: string | null;
};

export type SendOutcome =
  | {outcome: 'sent'}
  | {outcome: 'retry'; error: string; retryAfterSeconds?: number; authExpired?: boolean}
  | {outcome: 'invalid_token'; error: 'unregistered'}
  | {outcome: 'failed'; error: string};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export const PUSH_TITLE = 'Portales Gym';
export const PUSH_BODY: Record<PushKind, string> = {
  notice: 'Tienes un nuevo aviso del gimnasio.',
  plan: 'Hay una novedad en tu cuenta.',
  reminder: 'Es un buen momento para revisar tu día en la app.',
};

/** Valida una fila reclamada por notification_claim_deliveries; null si no cumple el contrato. */
export function parseClaim(raw: unknown): PushClaim | null {
  if (typeof raw !== 'object' || raw === null) return null;
  const o = raw as Record<string, unknown>;
  const {delivery_id, lease_id, token, platform, kind, recipient, notice_id} = o;
  if (typeof delivery_id !== 'string' || !UUID.test(delivery_id)) return null;
  if (typeof lease_id !== 'string' || !UUID.test(lease_id)) return null;
  if (typeof recipient !== 'string' || !UUID.test(recipient)) return null;
  if (typeof token !== 'string' || token.length < 20 || token.length > 4096 || /[\s\x00-\x1f\x7f]/.test(token)) return null;
  if (platform !== 'android' && platform !== 'ios') return null;
  if (kind !== 'notice' && kind !== 'plan' && kind !== 'reminder') return null;
  if (kind === 'notice') {
    if (typeof notice_id !== 'string' || !UUID.test(notice_id)) return null;
  } else if (notice_id !== null && notice_id !== undefined) return null;
  return {
    deliveryId: delivery_id, leaseId: lease_id, token, platform, kind, recipient,
    noticeId: kind === 'notice' ? notice_id as string : null,
  };
}

/** Payload v1: data solo con kind, recipient y notice_id; collapse/tag estable por entrega. */
export function buildFcmMessage(c: PushClaim): {message: Record<string, unknown>} {
  const data: Record<string, string> = {kind: c.kind, recipient: c.recipient};
  if (c.kind === 'notice' && c.noticeId) data.notice_id = c.noticeId;
  return {
    message: {
      token: c.token,
      notification: {title: PUSH_TITLE, body: PUSH_BODY[c.kind]},
      data,
      android: {collapse_key: c.deliveryId, notification: {tag: c.deliveryId}},
      apns: {headers: {'apns-collapse-id': c.deliveryId}},
    },
  };
}

/** Retry-After en segundos (entero o fecha HTTP), acotado a [0, 3600]. */
export function parseRetryAfter(value: string | null, nowMs: number = Date.now()): number | undefined {
  if (!value) return undefined;
  const trimmed = value.trim();
  let seconds: number;
  if (/^\d{1,6}$/.test(trimmed)) seconds = Number(trimmed);
  else {
    const at = Date.parse(trimmed);
    if (Number.isNaN(at)) return undefined;
    seconds = Math.ceil((at - nowMs) / 1000);
  }
  return Math.min(3600, Math.max(0, seconds));
}

function fcmErrorCode(body: unknown): string | undefined {
  const details = (body as {error?: {details?: unknown}})?.error?.details;
  if (!Array.isArray(details)) return undefined;
  for (const d of details) {
    const code = (d as {errorCode?: unknown})?.errorCode;
    if (typeof code === 'string') return code;
  }
  return undefined;
}

export type SendOptions = {
  fetch: FetchLike;
  projectId: string;
  accessToken: string;
  message: {message: Record<string, unknown>};
  timeoutMs?: number;
  now?: () => number;
};

export async function sendFcm(options: SendOptions): Promise<SendOutcome> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), options.timeoutMs ?? 10_000);
  let res: Response;
  let body: unknown = null;
  try {
    res = await options.fetch(fcmSendUrl(options.projectId), {
      method: 'POST',
      headers: {'Authorization': `Bearer ${options.accessToken}`, 'Content-Type': 'application/json'},
      body: JSON.stringify(options.message),
      redirect: 'error',
      signal: controller.signal,
    });
    if (!res.ok) {
      try {
        body = JSON.parse((await res.text()).slice(0, 16384));
      } catch {
        body = null;
      }
    }
  } catch {
    return {outcome: 'retry', error: controller.signal.aborted ? 'timeout' : 'network'};
  } finally {
    clearTimeout(timer);
  }
  if (res.ok) return {outcome: 'sent'};
  const code = fcmErrorCode(body);
  const retryAfterSeconds = parseRetryAfter(res.headers.get('Retry-After'), (options.now ?? Date.now)());
  if (code === 'UNREGISTERED') return {outcome: 'invalid_token', error: 'unregistered'};
  if (res.status === 401) return {outcome: 'retry', error: 'auth', authExpired: true};
  if (res.status === 429 || code === 'QUOTA_EXCEEDED') return {outcome: 'retry', error: 'quota', retryAfterSeconds};
  if (res.status === 503 || code === 'UNAVAILABLE') return {outcome: 'retry', error: 'unavailable', retryAfterSeconds};
  if (res.status >= 500) return {outcome: 'retry', error: 'internal', retryAfterSeconds};
  // Permanentes: no se retira el token (un 400/404 puede ser de configuración).
  if (code === 'SENDER_ID_MISMATCH') return {outcome: 'failed', error: 'sender_mismatch'};
  // Otro 403 suele ser configuración (permiso o API desactivada): se reintenta en una hora con un
  // token nuevo para dar tiempo a corregirla, en vez de dar por fallido todo el lote.
  if (res.status === 403) return {outcome: 'retry', error: 'forbidden', retryAfterSeconds: 3600, authExpired: true};
  if (res.status === 400) return {outcome: 'failed', error: 'invalid_argument'};
  if (res.status === 404) return {outcome: 'failed', error: 'not_found'};
  return {outcome: 'failed', error: 'unknown'};
}
