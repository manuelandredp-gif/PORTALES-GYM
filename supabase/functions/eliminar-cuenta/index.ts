import {createClient} from 'npm:@supabase/supabase-js@2.117.3';
import {cors,response} from '../_shared/http.ts';
import {deleteMemberAccount,PortError} from '../_shared/account_deletion.ts';
// Baja del socio: solo el propio usuario autenticado, con confirmación explícita.
// service_role vive únicamente aquí; la app nunca lo recibe.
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
 let body:unknown;
 try{if(Number(req.headers.get('content-length')??0)>1024)return response(413,{error:'Petición demasiado grande'});
   const text=await req.text();if(text.length>1024)return response(413,{error:'Petición demasiado grande'});body=JSON.parse(text);
 }catch{return response(400,{error:'Datos inválidos'});}
 const outcome=await deleteMemberAccount(identity.user.id,body,{
  begin:async(id)=>{
   const {data,error}=await admin.rpc('begin_member_account_deletion',{p_member:id});
   if(error)throw new PortError(error.code);
   return {gymId:String(data.gym_id),profileRemoved:data.profile_removed===true};
  },
  list:async(bucket,folder)=>{
   const {data,error}=await admin.storage.from(bucket).list(folder,{limit:1000});
   if(error)throw new PortError(undefined,error.message);
   // Las entradas sin id son subcarpetas; las fotos viven en el primer nivel.
   return (data??[]).filter((o)=>o.id!==null).map((o)=>`${folder}/${o.name}`);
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
 });
 return response(outcome.status,outcome.body);
});
