import {clientsFor} from '../_shared/auth.ts';
import {cors,response} from '../_shared/http.ts';
// Rutinas solo por fórmulas y plantillas de la base; sin proveedor de IA externo.
Deno.serve(async(req:Request)=>{
 if(req.method==='OPTIONS')return new Response(null,{headers:cors});
 if(req.method!=='POST')return response(405,{error:'Método no permitido'});
 const ctx=await clientsFor(req);if(ctx instanceof Response)return ctx;
 const {data:personalized,error:personalizedError}=await ctx.user.rpc('generate_personalized_routine',{p_member:ctx.id});
 if(!personalizedError)return response(200,{routine_id:personalized,source:'plantilla',policy:'equipment-personalized-v1'});
 if(!['PGRST202','42883'].includes(personalizedError.code))return response(personalizedError.code==='42501'?403:400,{error:personalizedError.message});
 const {data:fallback,error:baseError}=await ctx.user.rpc('generate_basic_routine',{p_member:ctx.id});
 if(baseError)return response(baseError.code==='42501'?403:400,{error:'No se pudo preparar la rutina; revisa cuestionario y acceso'});
 const {data:current,error:currentError}=await ctx.user.from('routines').select('source').eq('id',fallback).single();
 if(currentError||!current||current.source==='coach')return response(200,{routine_id:fallback,source:current?.source??'plantilla',message:'Se conservó la rutina vigente'});
 return response(200,{routine_id:fallback,source:'plantilla'});
});
