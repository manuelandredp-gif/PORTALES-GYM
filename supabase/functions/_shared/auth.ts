import {createClient} from 'npm:@supabase/supabase-js@2.117.3';
import {response} from './http.ts';
export async function clientsFor(req:Request){
 const url=Deno.env.get('SUPABASE_URL'),anon=Deno.env.get('SUPABASE_ANON_KEY'),secret=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
 const token=req.headers.get('Authorization')?.replace(/^Bearer /i,'');
 if(!url||!anon||!secret)return response(503,{error:'Servicio no configurado'});
 if(!token)return response(401,{error:'Sesión necesaria'});
 const options={auth:{persistSession:false,autoRefreshToken:false}};
 const admin=createClient(url,secret,options);
 const {data,error}=await admin.auth.getUser(token);
 if(error||!data.user)return response(401,{error:'Sesión no válida'});
 const user=createClient(url,anon,{...options,global:{headers:{Authorization:`Bearer ${token}`}}});
 return {user,admin,id:data.user.id};
}
