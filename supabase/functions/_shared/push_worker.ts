// Orquestación de enviar-push con puertos inyectables (pruebas sin red).
// Orden obligatorio: credencial → token OAuth → preparar/reclamar. Sin FCM
// operativo no se toca la cola. Nunca se registran tokens ni cuerpos.
import {buildFcmMessage, parseClaim, type SendOutcome} from './fcm_send.ts';

export const WORKER_BATCH = 50;
// 300 s: 50 envíos de 5 en 5, con 10 s de espera cada uno, caben con margen;
// con 120 s una reserva podía vencer antes de enviar y otra corrida repetirlo.
export const LEASE_SECONDS = 300;
const CONCURRENCY = 5;

export type AckOutcome = 'sent' | 'retry' | 'invalid_token' | 'failed';

export type WorkerPorts = {
  /** false: FCM no configurado (no hay credencial válida). */
  configured: boolean;
  accessToken(): Promise<string>;
  invalidateAccessToken(): void;
  prepare(): Promise<unknown>;
  claim(limit: number, leaseSeconds: number): Promise<unknown>;
  ack(deliveryId: string, leaseId: string, outcome: AckOutcome, error: string | null, retryAfterSeconds: number | null): Promise<string>;
  send(message: {message: Record<string, unknown>}, accessToken: string): Promise<SendOutcome>;
};

export type WorkerSummary = {claimed: number; sent: number; retried: number; failed: number; unregistered: number; stale: number};
export type WorkerResult = {status: 200; body: WorkerSummary & {prepared: unknown}} | {status: 503; body: {error: string}};

const unavailable: WorkerResult = {status: 503, body: {error: 'Notificaciones no disponibles'}};

export async function runPushWorker(ports: WorkerPorts): Promise<WorkerResult> {
  if (!ports.configured) return unavailable;
  // Sin token no hay envío posible: se comprueba antes de reservar entregas.
  try {
    await ports.accessToken();
  } catch {
    return unavailable;
  }
  const prepared = await ports.prepare();
  const raw = await ports.claim(WORKER_BATCH, LEASE_SECONDS);
  const rows = Array.isArray(raw) ? raw.slice(0, WORKER_BATCH) : [];
  const summary: WorkerSummary = {claimed: rows.length, sent: 0, retried: 0, failed: 0, unregistered: 0, stale: 0};
  let index = 0;
  const workers = Array.from({length: Math.min(CONCURRENCY, rows.length)}, async () => {
    while (index < rows.length) {
      const row = rows[index++];
      await deliver(row);
    }
  });

  async function deliver(row: unknown) {
    const claim = parseClaim(row);
    if (!claim) {
      // Fila fuera de contrato: si al menos trae ids válidos se marca fallida; nunca se envía.
      const o = row as {delivery_id?: unknown; lease_id?: unknown} | null;
      if (typeof o?.delivery_id === 'string' && typeof o?.lease_id === 'string') {
        await safeAck(o.delivery_id, o.lease_id, 'failed', 'invalid_claim', null);
      }
      summary.failed++;
      return;
    }
    let result: SendOutcome;
    try {
      // El token se pide en cada envío (viene de caché): uno renovado tras un 401
      // o al vencer a mitad del lote se usa de inmediato.
      result = await ports.send(buildFcmMessage(claim), await ports.accessToken());
    } catch {
      result = {outcome: 'retry', error: 'network'};
    }
    if (result.outcome === 'retry' && result.authExpired) ports.invalidateAccessToken();
    const error = result.outcome === 'sent' ? null : result.error;
    const retryAfter = result.outcome === 'retry' ? result.retryAfterSeconds ?? null : null;
    const ack = await safeAck(claim.deliveryId, claim.leaseId, result.outcome, error, retryAfter);
    if (ack === 'stale') summary.stale++;
    else if (result.outcome === 'sent') summary.sent++;
    else if (result.outcome === 'retry') summary.retried++;
    else if (result.outcome === 'invalid_token') summary.unregistered++;
    else summary.failed++;
  }

  // Un acuse perdido deja el lease vencer: la entrega se reintenta (posible duplicado, mismo collapse/tag).
  async function safeAck(id: string, lease: string, outcome: AckOutcome, error: string | null, retryAfter: number | null) {
    try {
      return await ports.ack(id, lease, outcome, error, retryAfter);
    } catch {
      return 'stale';
    }
  }

  await Promise.all(workers);
  return {status: 200, body: {...summary, prepared}};
}

export type PushRequest = {action: 'status'} | {action: 'worker'};

/** Cuerpo estricto: solo {action:'status'|'worker'}. */
export function parsePushRequest(text: string): PushRequest | null {
  if (text.length > 1024) return null;
  let data: unknown;
  try {
    data = JSON.parse(text);
  } catch {
    return null;
  }
  if (typeof data !== 'object' || data === null || Array.isArray(data)) return null;
  const keys = Object.keys(data);
  if (keys.length !== 1 || keys[0] !== 'action') return null;
  const action = (data as {action: unknown}).action;
  return action === 'status' || action === 'worker' ? {action} : null;
}

/** Compara el bearer con la credencial service_role de la Edge en tiempo constante. */
export function isServiceRoleBearer(token: string | null | undefined, serviceKey: string | null | undefined): boolean {
  if (!token || !serviceKey) return false;
  const a = new TextEncoder().encode(token), b = new TextEncoder().encode(serviceKey);
  let diff = a.length ^ b.length;
  for (let i = 0; i < b.length; i++) diff |= (a[i] ?? 0) ^ b[i];
  return diff === 0;
}
