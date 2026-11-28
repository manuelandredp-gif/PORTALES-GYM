import {createClient} from 'npm:@supabase/supabase-js@2.117.3';
import {cors,response} from '../_shared/http.ts';
Deno.serve(async (req: Request)=>{
 if(req.method==='OPTIONS')return new Response(null,{headers:cors});
 if(req.method!=='POST')return response(405,{error:'Método no permitido'});
 const url=Deno.env.get('SUPABASE_URL'),secret=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
 if(!url||!secret)return response(503,{error:'Servicio no configurado'});
 const token=req.headers.get('Authorization')?.replace(/^Bearer /i,'');
 if(!token)return response(401,{error:'Sesión necesaria'});
 const admin=createClient(url,secret,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data:identity,error:authError}=await admin.auth.getUser(token);
 if(authError||!identity.user)return response(401,{error:'Sesión no válida'});
 let body:Record<string,unknown>;
 try{if(Number(req.headers.get('content-length')??0)>4096)return response(413,{error:'Petición demasiado grande'});
   const text=await req.text();if(text.length>4096)return response(413,{error:'Petición demasiado grande'});body=JSON.parse(text);
   if(!body||Array.isArray(body)||typeof body!=='object')return response(400,{error:'Datos inválidos'});
 }catch{return response(400,{error:'Datos inválidos'});}
 const actor=identity.user.id;
 const email=typeof body.email==='string'?body.email.trim().toLowerCase():'';
 const request=body.request_id;
 // PGRL1 identifica un límite alcanzado. Ambas claves se cuentan antes de
 // reservar para proteger también intentos que fallen en Auth.
 const limitError=()=>response(429,{error:'Demasiadas solicitudes. Espera antes de volver a intentar.'});
 const {error:staffLimitError}=await admin.rpc('consume_rate_limit',{
   // 100 por hora: el día de inscripciones la recepción registra muchos socios seguidos.
   p_key:`alta-socio:staff:${actor}`,p_window_seconds:3600,p_limit:100,
 });
 if(staffLimitError)return staffLimitError.code==='PGRL1'?limitError():response(503,{error:'No se pudo comprobar el límite de solicitudes'});
 if(email.length>254)return response(400,{error:'Datos inválidos'});
 const {error:emailLimitError}=await admin.rpc('consume_rate_limit',{
   p_key:`alta-socio:email:${email}`,p_window_seconds:3600,p_limit:3,
 });
 if(emailLimitError)return emailLimitError.code==='PGRL1'?limitError():response(503,{error:'No se pudo comprobar el límite de solicitudes'});
 const {data:reservation,error:reserveError}=await admin.rpc('reserve_member_invitation',{
   p_actor:actor,p_request:request,p_email:email,p_name:body.full_name,p_code:body.member_code});
 // 22023 trae un motivo para el personal (correo o código repetido, límite de socios); el resto, genérico.
 if(reserveError)return response(reserveError.code==='42501'?403:400,{error:reserveError.code==='22023'&&reserveError.message?reserveError.message:'Revisa los datos, permisos y capacidad del gimnasio'});
 if(reservation.status==='ready')return response(200,{member_id:reservation.member_id});
 if(!reservation.created)return response(409,{error:'El alta está en curso. No se envía una segunda invitación.'});
 const redirect=Deno.env.get('PUBLIC_APP_URL');
 if(!redirect||!redirect.startsWith('https://')){
   await admin.rpc('fail_member_invitation',{p_actor:actor,p_request:request});
   return response(503,{error:'Falta configurar el enlace público de invitación'});
 }
 // El correo se envía únicamente al pulsar la acción explícita del administrador.
 const {data:invite,error:inviteError}=await admin.auth.admin.inviteUserByEmail(String(body.email),{
   redirectTo:new URL('/nueva-clave',redirect).toString()});
 if(inviteError||!invite.user){
   await admin.rpc('fail_member_invitation',{p_actor:actor,p_request:request});
   return response(400,{error:'No se pudo enviar la invitación; revisa el correo o su existencia'});
 }
 const {error:finishError}=await admin.rpc('finish_member_invitation',{p_actor:actor,p_request:request,p_user:invite.user.id});
 if(finishError){
   // Auth y Postgres no comparten transacción. Conservar reserva/cuenta permite
   // conciliar un timeout sin borrar una cuenta ni reenviar correos a ciegas.
   return response(500,{error:'Alta pendiente de conciliación administrativa; no repitas la invitación'});
 }
 return response(200,{member_id:invite.user.id});
});
