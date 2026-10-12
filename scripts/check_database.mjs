import { fileURLToPath } from 'node:url';
import { PGlite } from '@electric-sql/pglite';
import { readFile, readdir } from 'node:fs/promises';
const root=fileURLToPath(new URL('../',import.meta.url));
const db=new PGlite();
await db.exec(`create role anon; create role authenticated; create role supabase_auth_admin; create role service_role bypassrls;
create schema auth; create schema storage;
alter default privileges in schema public grant all on tables to anon,authenticated,service_role;
create table auth.users(id uuid primary key,email text,instance_id uuid,aud text,role text);
create function auth.uid() returns uuid language sql stable as $$select coalesce(nullif(current_setting('request.jwt.claim.sub',true),''),nullif(current_setting('request.jwt.claims',true),'')::jsonb->>'sub')::uuid$$;
create function auth.jwt() returns jsonb language sql stable as $$select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb$$;
grant usage on schema auth,public to anon,authenticated;
create table storage.buckets(id text primary key,name text,public boolean,file_size_limit bigint,allowed_mime_types text[]);
create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text,name text);
alter table storage.objects enable row level security;
create function storage.foldername(text) returns text[] language sql immutable as $$select (string_to_array($1,'/'))[1:array_length(string_to_array($1,'/'),1)-1]$$;`);
for(const file of (await readdir(root+'/supabase/migrations')).filter(x=>x.endsWith('.sql')).sort()){
  try{await db.exec(await readFile(root+'/supabase/migrations/'+file,'utf8')); console.log('OK '+file);}
  catch(e){console.error('FAILED '+file,e.message);process.exit(1);}
}
await db.exec(await readFile(root+'/supabase/seed/nutrition/catalog.sql','utf8'));
console.log('CATALOG', (await db.query('select count(*) foods from food_library')).rows,
  (await db.query('select count(*) recipes from recipe_nutrients where nutrients_complete')).rows);
await db.exec(await readFile(root+'/scripts/pg_assertions.sql','utf8'));
for(const file of (await readdir(root+'/supabase/tests')).filter(x=>x.endsWith('.sql')).sort()){
  const sql=(await readFile(root+'/supabase/tests/'+file,'utf8')).replace(/create extension if not exists pgtap;/gi,'');
  try {await db.exec(sql);console.log('PASS '+file);}
  catch(e){console.error('TEST FAILED '+file,e.message,e.code,e.where);await db.close();process.exit(1);}
}
await db.close();
