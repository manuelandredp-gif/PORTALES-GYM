export const cors = {"Access-Control-Allow-Origin":"*","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS"};
export function response(status: number, body: unknown) {
 return new Response(JSON.stringify(body), {status,headers:{...cors,"Content-Type":"application/json"}});
}
