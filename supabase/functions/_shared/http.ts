// shortcut: un solo origen permitido; sin ALLOWED_ORIGIN queda "*" (como antes). Definirlo con el dominio del panel antes de publicar.
const allowedOrigin = (globalThis as {Deno?:{env:{get(k:string):string|undefined}}}).Deno?.env.get('ALLOWED_ORIGIN')?.trim() || '*';
export const cors = {"Access-Control-Allow-Origin":allowedOrigin,"Vary":"Origin","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS"};
export function response(status: number, body: unknown) {
 return new Response(JSON.stringify(body), {status,headers:{...cors,"Content-Type":"application/json"}});
}
