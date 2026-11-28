import {createClient} from 'npm:@supabase/supabase-js@2.117.3';
import {cors,response} from '../_shared/http.ts';
import {deleteMemberAccount,PortError,resumePendingDeletions,type ResumePorts} from '../_shared/account_deletion.ts';
import {isServiceRoleBearer} from '../_shared/push_worker.ts';
// Baja del socio: solo el propio usuario autenticado, con confirmación explícita.
// {action:'resume'} solo con la credencial service_role: termina bajas que
// quedaron a medias (tarea programada, ver docs/PRODUCCION.md).
// service_role vive únicamente aquí; la app nunca lo recibe.
Deno.serve(async (req: Request)=>{
 if(req.method==='OPTIONS')return new Response(null,{headers:cors});
 if(req.method!=='POST')return response(405,{error:'Método no permitido'});
 const url=Deno.env.get('SUPABASE_URL'),secret=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
 if(!url||!secret)return response(503,{error:'Servicio no configurado'});
 const token=req.headers.get('Authorization')?.replace(/^Bearer /i,'');
 if(!token)return response(401,{error:'Sesión necesaria'});
 let body:unknown;
 try{if(Number(req.headers.get('content-length')??0)>1024)return response(413,{error:'Petición demasiado grande'});
   const text=await req.text();if(text.length>1024)return response(413,{error:'Petición demasiado grande'});body=JSON.parse(text);
 }catch{return response(400,{error:'Datos inválidos'});}
 const admin=createClient(url,secret,{auth:{persistSession:false,autoRefreshToken:false}});
 const ports:ResumePorts={
  begin:async(id)=>{
   const {data,error}=await admin.rpc('begin_member_account_deletion',{p_member:id});
   if(error)throw new PortError(error.code);
   return {gymId:String(data.gym_id),profileRemoved:data.profile_removed===true};
  },
  list:async(bucket,folder,page)=>{
   const {data,error}=await admin.storage.from(bucket).list(folder,{
    limit:page.limit,offset:page.offset,search:page.search,sortBy:{column:'name',order:'asc'}});
   if(error)throw new PortError(undefined,error.message);
   // supabase-js marca las subcarpetas con id null; se recorren, no se descartan.
   return (data??[]).map((o)=>({name:o.name,folder:o.id===null}));
  },
  remove:async(bucket,paths)=>{
   const {error}=await admin.storage.from(bucket).remove(paths);
   if(error)throw new PortError(undefined,error.message);
  },
  deleteUser:async(id)=>{
   const {error}=await admin.auth.admin.deleteUser(id);
   if(error)throw new PortError(undefined,error.message);
  },
  finish:async(id,removed)=>{
   const {error}=await admin.rpc('finish_member_account_deletion',{p_member:id,p_photos_removed:removed});
   if(error)throw new PortError(error.code);
  },
  pending:async(olderThan,limit)=>{
   const {data,error}=await admin.from('account_deletions').select('member_id')
    .eq('status','en_proceso').lt('requested_at',olderThan.toISOString()).order('requested_at').limit(limit);
   if(error)throw new PortError(error.code);
   return (data??[]).map((r)=>String(r.member_id));
  },
 };
 if(isServiceRoleBearer(token,secret)){
  const isResume=body!==null&&typeof body==='object'&&!Array.isArray(body)&&
   Object.keys(body).length===1&&(body as Record<string,unknown>).action==='resume';
  if(!isResume)return response(400,{error:'Datos inválidos'});
  try{return response(200,await resumePendingDeletions(ports));}
  catch{return response(500,{error:'No se pudieron leer las bajas pendientes'});}
 }
 const {data:identity,error:authError}=await admin.auth.getUser(token);
 if(authError||!identity.user)return response(401,{error:'Sesión no válida'});
 const outcome=await deleteMemberAccount(identity.user.id,body,ports);
 return response(outcome.status,outcome.body);
});
