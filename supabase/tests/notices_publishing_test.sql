-- Fase VII · publicación y lectura de avisos con audiencia. Datos desechables; se revierte.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) select ('77000000-0000-0000-0000-0000000000'||lpad(i::text,2,'0'))::uuid from generate_series(1,8) i;
insert into gyms(id,name,slug) values
 ('78000000-0000-0000-0000-00000000000a','Avisos A','avisos-a'),
 ('78000000-0000-0000-0000-00000000000b','Avisos B','avisos-b');
insert into profiles(id,gym_id,full_name,role) values
 ('77000000-0000-0000-0000-000000000001','78000000-0000-0000-0000-00000000000a','N1 constante','socio'),
 ('77000000-0000-0000-0000-000000000002','78000000-0000-0000-0000-00000000000a','N2 en riesgo','socio'),
 ('77000000-0000-0000-0000-000000000003','78000000-0000-0000-0000-00000000000a','N3 vencido','socio'),
 ('77000000-0000-0000-0000-000000000004','78000000-0000-0000-0000-00000000000a','Admin A','admin'),
 ('77000000-0000-0000-0000-000000000005','78000000-0000-0000-0000-00000000000a','Coach A','coach'),
 ('77000000-0000-0000-0000-000000000006','78000000-0000-0000-0000-00000000000b','NB otro gimnasio','socio'),
 ('77000000-0000-0000-0000-000000000007','78000000-0000-0000-0000-00000000000b','Admin B','admin'),
 ('77000000-0000-0000-0000-000000000008','78000000-0000-0000-0000-00000000000a','Owner A','owner');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('79000000-0000-0000-0000-00000000000a','78000000-0000-0000-0000-00000000000a','Mensual',30),
 ('79000000-0000-0000-0000-00000000000b','78000000-0000-0000-0000-00000000000b','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('78000000-0000-0000-0000-00000000000a','77000000-0000-0000-0000-000000000001','79000000-0000-0000-0000-00000000000a',current_date-20,current_date+10),
 ('78000000-0000-0000-0000-00000000000a','77000000-0000-0000-0000-000000000002','79000000-0000-0000-0000-00000000000a',current_date-20,current_date+10),
 ('78000000-0000-0000-0000-00000000000a','77000000-0000-0000-0000-000000000003','79000000-0000-0000-0000-00000000000a',current_date-90,current_date-60),
 ('78000000-0000-0000-0000-00000000000b','77000000-0000-0000-0000-000000000006','79000000-0000-0000-0000-00000000000b',current_date-20,current_date+10);
insert into check_ins(gym_id,member_id,checked_in_at) values
 ('78000000-0000-0000-0000-00000000000a','77000000-0000-0000-0000-000000000001',now()-interval '1 hour');
create table public.test_notice_ids(name text primary key,id uuid);
grant all on public.test_notice_ids to authenticated,service_role;

set local role authenticated;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000004',true);
do $$
begin
 insert into test_notice_ids values
  ('todos',admin_save_notice(null,'{"type":"aviso","title":"Horario feriado","body":"Abrimos de 8 a 14.","segment":"todos"}')),
  ('activos',admin_save_notice(null,jsonb_build_object('type','clase','title','Clase de movilidad','segment','activos',
    'starts_at',now()+interval '1 day','ends_at',now()+interval '1 day 1 hour'))),
  ('riesgo',admin_save_notice(null,'{"type":"aviso","title":"Te extrañamos","segment":"en_riesgo"}')),
  ('programado',admin_save_notice(null,jsonb_build_object('type','evento','title','Torneo interno','segment','todos',
    'publish_at',now()+interval '2 days','starts_at',now()+interval '9 days'))),
  ('borrador',admin_save_notice(null,'{"type":"aviso","title":"Borrador interno","segment":"todos","is_draft":true}'));
 begin perform admin_save_notice(null,'{"type":"promo","title":"Tipo raro"}');raise exception 'Tipo libre';exception when invalid_parameter_value then null;end;
 begin perform admin_save_notice(null,'{"type":"aviso","title":"Ok"}');raise exception 'Título corto';exception when invalid_parameter_value then null;end;
 begin perform admin_save_notice(null,'{"type":"aviso","title":"Imagen","image_url":"http://x.test/a.png"}');raise exception 'Imagen http';exception when invalid_parameter_value then null;end;
 begin perform admin_save_notice(null,'{"type":"evento","title":"Sin inicio"}');raise exception 'Evento sin inicio';exception when invalid_parameter_value then null;end;
 begin perform admin_save_notice(null,jsonb_build_object('type','clase','title','Fin antes','starts_at',now()+interval '2 hours','ends_at',now()+interval '1 hour'));
  raise exception 'Fin antes de inicio';exception when invalid_parameter_value then null;end;
 begin perform admin_save_notice(null,'{"type":"aviso","title":"Campo extra","gym_id":"78000000-0000-0000-0000-00000000000b"}');raise exception 'Campo extra';exception when invalid_parameter_value then null;end;
 begin perform admin_save_notice(null,'{"type":"aviso","title":"Audiencia","segment":"vip"}');raise exception 'Audiencia libre';exception when invalid_parameter_value then null;end;
 begin perform admin_save_notice(null,jsonb_build_object('type','aviso','title','Muy lejos','publish_at',now()+interval '400 days'));raise exception 'Programado lejano';exception when invalid_parameter_value then null;end;
 begin perform admin_save_notice(null,'{"type":"aviso","title":"Fecha rota","publish_at":"mañana"}');raise exception 'Fecha libre';exception when invalid_parameter_value then null;end;
 begin insert into notices(gym_id,title) values(auth_gym_id(),'Directo');raise exception 'Escritura directa de avisos';exception when insufficient_privilege then null;end;
end $$;

select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
do $$declare l jsonb;at timestamptz;begin
 l:=list_my_notices(auth.uid());
 if jsonb_array_length(l)<>2 or exists(select 1 from jsonb_array_elements(l) x where x->>'title' in ('Te extrañamos','Torneo interno','Borrador interno'))
  then raise exception 'N1 ve: %',l;end if;
 if (select count(*) from notices)<>2 then raise exception 'RLS directa expone avisos no dirigidos';end if;
 at:=mark_notice_read(auth.uid(),(select id from test_notice_ids where name='todos'));
 if at is null or mark_notice_read(auth.uid(),(select id from test_notice_ids where name='todos'))<>at then raise exception 'Lectura no idempotente';end if;
 if (select x->>'read_at' from jsonb_array_elements(list_my_notices(auth.uid())) x where x->>'title'='Horario feriado') is null then raise exception 'No muestra leído';end if;
 begin perform mark_notice_read(auth.uid(),(select id from test_notice_ids where name='programado'));raise exception 'Leyó programado';exception when invalid_parameter_value then null;end;
 begin perform mark_notice_read(auth.uid(),(select id from test_notice_ids where name='riesgo'));raise exception 'Leyó aviso de otra audiencia';exception when invalid_parameter_value then null;end;
 begin perform list_my_notices('77000000-0000-0000-0000-000000000002');raise exception 'Listó avisos de otro socio';exception when insufficient_privilege then null;end;
 begin perform notice_visible_to((select id from test_notice_ids where name='riesgo'),'77000000-0000-0000-0000-000000000002');
  raise exception 'Sondeó audiencia ajena';exception when insufficient_privilege then null;end;
 begin insert into notice_reads(gym_id,notice_id,member_id) values(auth_gym_id(),(select id from test_notice_ids where name='riesgo'),auth.uid());
  raise exception 'Escritura directa de lectura';exception when insufficient_privilege then null;end;
 begin perform admin_save_notice(null,'{"type":"aviso","title":"Socio publica"}');raise exception 'Socio publicó';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000002',true);
do $$declare l jsonb;begin
 l:=list_my_notices(auth.uid());
 if jsonb_array_length(l)<>3 or not exists(select 1 from jsonb_array_elements(l) x where x->>'title'='Te extrañamos') then raise exception 'N2 ve: %',l;end if;
 perform mark_notice_read(auth.uid(),(select id from test_notice_ids where name='todos'));
end $$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000003',true);
do $$declare l jsonb;begin
 l:=list_my_notices(auth.uid());
 if jsonb_array_length(l)<>1 or l->0->>'title'<>'Horario feriado' then raise exception 'Vencido ve: %',l;end if;
end $$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000006',true);
do $$begin
 if jsonb_array_length(list_my_notices(auth.uid()))<>0 or (select count(*) from notices)<>0 then raise exception 'Otro gimnasio ve avisos';end if;
 begin perform mark_notice_read(auth.uid(),(select id from test_notice_ids where name='todos'));raise exception 'Marcó aviso de otro gimnasio';exception when invalid_parameter_value then null;end;
end $$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000007',true);
do $$begin
 begin perform admin_save_notice((select id from test_notice_ids where name='todos'),'{"type":"aviso","title":"Secuestro"}');
  raise exception 'Editó aviso de otro gimnasio';exception when invalid_parameter_value then null;end;
 begin perform admin_archive_notice((select id from test_notice_ids where name='todos'));raise exception 'Archivó aviso ajeno';exception when invalid_parameter_value then null;end;
 if jsonb_array_length(admin_list_notices()->'notices')<>0 then raise exception 'Admin B lista avisos de A';end if;
end $$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000005',true);
do $$begin
 if (select count(*) from notices)<>5 then raise exception 'Coach no lee avisos de su gimnasio';end if;
 begin perform admin_save_notice(null,'{"type":"aviso","title":"Coach publica"}');raise exception 'Coach publicó';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000004',true);
do $$declare l jsonb;todos jsonb;begin
 l:=admin_list_notices();
 select x into todos from jsonb_array_elements(l->'notices') x where x->>'title'='Horario feriado';
 if (todos->>'reads')::int<>2 or (todos->>'reach')::int<>3 or todos->>'status'<>'publicado' then raise exception 'Lecturas/alcance: %',todos;end if;
 if (l->'audience_counts'->>'activos')::int<>2 or (l->'audience_counts'->>'en_riesgo')::int<>1 then raise exception 'Conteos: %',l->'audience_counts';end if;
 if (select x->>'status' from jsonb_array_elements(l->'notices') x where x->>'title'='Torneo interno')<>'programado'
  or (select x->>'status' from jsonb_array_elements(l->'notices') x where x->>'title'='Borrador interno')<>'borrador' then raise exception 'Estados';end if;
 perform admin_save_notice((select id from test_notice_ids where name='borrador'),'{"type":"aviso","title":"Borrador publicado","segment":"todos"}');
 perform admin_archive_notice((select id from test_notice_ids where name='todos'));
end $$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
do $$declare l jsonb;begin
 l:=list_my_notices(auth.uid());
 if exists(select 1 from jsonb_array_elements(l) x where x->>'title'='Horario feriado')
  or not exists(select 1 from jsonb_array_elements(l) x where x->>'title'='Borrador publicado') then raise exception 'Archivar/publicar: %',l;end if;
 begin perform mark_notice_read(auth.uid(),(select id from test_notice_ids where name='todos'));raise exception 'Leyó archivado';exception when invalid_parameter_value then null;end;
end $$;
reset role;
set local role service_role;
select set_config('request.jwt.claim.sub','',true);
do $$begin
 if (select array_agg(x order by x) from notice_audience_members((select id from test_notice_ids where name='riesgo')) x)
   is distinct from array['77000000-0000-0000-0000-000000000002'::uuid] then raise exception 'Audiencia push en riesgo';end if;
end $$;
select pass('Publicación, programación, audiencia, leído, archivo y aislamiento entre gimnasios y roles');
select * from finish();
rollback;
