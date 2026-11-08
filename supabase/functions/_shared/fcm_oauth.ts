// Token OAuth2 de la cuenta de servicio (JWT RS256 → oauth2.googleapis.com).
// Caché hasta 60 s antes de vencer y single-flight: varias entregas
// concurrentes comparten una sola petición. Errores sin cuerpo ni secretos.
import {FCM_SCOPE, importPrivateKey, OAUTH_TOKEN_URL, type ServiceAccount} from './push_config.ts';

export type FetchLike = (url: string, init: RequestInit) => Promise<Response>;

export class PushAuthError extends Error {
  readonly code: 'oauth_failed' | 'oauth_timeout' | 'oauth_key';
  constructor(code: 'oauth_failed' | 'oauth_timeout' | 'oauth_key') {
    super(code);
    this.code = code;
  }
}

export type TokenProvider = {get(): Promise<string>; invalidate(): void};

export type TokenProviderOptions = {
  account: ServiceAccount;
  fetch: FetchLike;
  now?: () => number;
  timeoutMs?: number;
  subtle?: SubtleCrypto;
};

function base64Url(bytes: Uint8Array): string {
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

const encoder = new TextEncoder();

/** Construye la aserción firmada; aud y scope son fijos. */
export async function signAssertion(account: ServiceAccount, nowSeconds: number, subtle: SubtleCrypto = crypto.subtle): Promise<string> {
  let key: CryptoKey;
  try {
    key = await importPrivateKey(account.privateKeyPem, subtle);
  } catch {
    throw new PushAuthError('oauth_key');
  }
  const header = base64Url(encoder.encode(JSON.stringify({alg: 'RS256', typ: 'JWT'})));
  const claims = base64Url(encoder.encode(JSON.stringify({
    iss: account.clientEmail,
    scope: FCM_SCOPE,
    aud: OAUTH_TOKEN_URL,
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  })));
  const input = `${header}.${claims}`;
  const signature = new Uint8Array(await subtle.sign('RSASSA-PKCS1-v1_5', key, encoder.encode(input)));
  return `${input}.${base64Url(signature)}`;
}

export function createTokenProvider(options: TokenProviderOptions): TokenProvider {
  const now = options.now ?? Date.now;
  const timeoutMs = options.timeoutMs ?? 10_000;
  const subtle = options.subtle ?? crypto.subtle;
  let cached: {token: string; expiresAt: number} | null = null;
  let inflight: Promise<string> | null = null;

  async function fetchToken(): Promise<string> {
    const assertion = await signAssertion(options.account, Math.floor(now() / 1000), subtle);
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    let res: Response;
    try {
      res = await options.fetch(OAUTH_TOKEN_URL, {
        method: 'POST',
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: new URLSearchParams({grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion}).toString(),
        redirect: 'error',
        signal: controller.signal,
      });
      if (!res.ok) throw new PushAuthError('oauth_failed');
      const data = await res.json() as Record<string, unknown>;
      const token = data.access_token, expiresIn = data.expires_in;
      if (typeof token !== 'string' || token.length === 0 || token.length > 4096) throw new PushAuthError('oauth_failed');
      const seconds = typeof expiresIn === 'number' && expiresIn > 0 ? Math.min(expiresIn, 3600) : 300;
      cached = {token, expiresAt: now() + seconds * 1000};
      return token;
    } catch (e) {
      if (e instanceof PushAuthError) throw e;
      throw new PushAuthError(controller.signal.aborted ? 'oauth_timeout' : 'oauth_failed');
    } finally {
      clearTimeout(timer);
    }
  }

  return {
    get() {
      if (cached && now() < cached.expiresAt - 60_000) return Promise.resolve(cached.token);
      inflight ??= fetchToken().finally(() => {
        inflight = null;
      });
      return inflight;
    },
    invalidate() {
      cached = null;
    },
  };
}
