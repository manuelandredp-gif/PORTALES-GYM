// Credencial FCM (cuenta de servicio de Google) y constantes fijas del envío.
// Módulo puro: no lee entorno ni red; la Edge le pasa FCM_SERVICE_ACCOUNT_JSON.
// token_uri del JSON se ignora: el token OAuth siempre se pide a la URL fija.

export const OAUTH_TOKEN_URL = 'https://oauth2.googleapis.com/token';
export const FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

export type ServiceAccount = {projectId: string; clientEmail: string; privateKeyPem: string};

const PROJECT_ID = /^[a-z][a-z0-9-]{4,28}[a-z0-9]$/;
const CLIENT_EMAIL = /^[a-z0-9][a-z0-9-]{0,62}@[a-z][a-z0-9-]{4,28}[a-z0-9]\.iam\.gserviceaccount\.com$/;
const PEM = /^-----BEGIN PRIVATE KEY-----\s+[A-Za-z0-9+/=\s]+-----END PRIVATE KEY-----\s*$/;

export function fcmSendUrl(projectId: string): string {
  if (!PROJECT_ID.test(projectId)) throw new Error('project_id inválido');
  return `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;
}

/** Valida la forma de la credencial; null si falta o no es utilizable. Nunca devuelve detalles. */
export function parseServiceAccount(raw: string | undefined | null): ServiceAccount | null {
  if (typeof raw !== 'string' || raw.length === 0 || raw.length > 16384) return null;
  let data: unknown;
  try {
    data = JSON.parse(raw);
  } catch {
    return null;
  }
  if (typeof data !== 'object' || data === null || Array.isArray(data)) return null;
  const o = data as Record<string, unknown>;
  if (o.type !== 'service_account') return null;
  const projectId = o.project_id, clientEmail = o.client_email, key = o.private_key;
  if (typeof projectId !== 'string' || !PROJECT_ID.test(projectId)) return null;
  if (typeof clientEmail !== 'string' || !CLIENT_EMAIL.test(clientEmail)) return null;
  if (typeof key !== 'string' || key.length > 8192 || !PEM.test(key)) return null;
  return {projectId, clientEmail, privateKeyPem: key};
}

/** Importa la llave PKCS#8 para RS256. Lanza si la llave no es RSA válida. */
export async function importPrivateKey(pem: string, subtle: SubtleCrypto = crypto.subtle): Promise<CryptoKey> {
  const body = pem.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, '').replace(/\s+/g, '');
  const der = Uint8Array.from(atob(body), (c) => c.charCodeAt(0));
  return await subtle.importKey('pkcs8', der, {name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256'}, false, ['sign']);
}

/** true solo si la credencial existe, tiene forma válida y su llave se importa. Sin red. */
export async function isPushConfigured(raw: string | undefined | null, subtle: SubtleCrypto = crypto.subtle): Promise<boolean> {
  const account = parseServiceAccount(raw);
  if (!account) return false;
  try {
    await importPrivateKey(account.privateKeyPem, subtle);
    return true;
  } catch {
    return false;
  }
}
