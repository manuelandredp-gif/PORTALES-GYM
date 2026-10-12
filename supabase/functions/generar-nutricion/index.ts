import {clientsFor} from '../_shared/auth.ts';
import {cors,response} from '../_shared/http.ts';
Deno.serve(async(req:Request)=>{
 if(req.method==='OPTIONS')return new Response(null,{headers:cors});
 if(req.method!=='POST')return response(405,{error:'Método no permitido'});
 const ctx=await clientsFor(req);if(ctx instanceof Response)return ctx;
 // Calorías, alérgenos, porciones y preparación provienen del catálogo verificable.
 const {data,error}=await ctx.user.rpc('generate_recipe_plan',{p_member:ctx.id});
 if(error)return response(error.code==='42501'?403:400,{error:'No se pudo generar el plan; revisa tus datos o consulta a un profesional'});
 return response(200,{plan_id:data,source:'plantilla',method:'catalogo-ins-y-politica-versionada'});
});
