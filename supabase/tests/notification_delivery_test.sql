-- Fase VIII · preferencias, dispositivos y cola push con fixtures desechables.
-- No toca cuentas reales ni FCM; todo se revierte.
begin;
create extension if not exists pgtap;
select plan(12);
insert into auth.users(id) select ('7d000000-0000-0000-0000-0000000000'||lpad(i::text,2,'0'))::uuid from generate_series(1,7) i;
insert into gyms(id,name,slug,timezone) values
 ('7e000000-0000-0000-0000-00000000000a','Push A','push-a','America/Lima'),
 ('7e000000-0000-0000-0000-00000000000b','Push B','push-b','Asia/Tokyo');
insert into profiles(id,gym_id,full_name,role) values
 ('7d000000-0000-0000-0000-000000000001','7e000000-0000-0000-0000-00000000000a','A1 vigente','socio'),
 ('7d000000-0000-0000-0000-000000000002','7e000000-0000-0000-0000-00000000000a','A2 vigente','socio'),
 ('7d000000-0000-0000-0000-000000000003','7e000000-0000-0000-0000-00000000000a','A3 vencido','socio'),
 ('7d000000-0000-0000-0000-000000000004','7e000000-0000-0000-0000-00000000000a','Admin A','admin'),
 ('7d000000-0000-0000-0000-000000000005','7e000000-0000-0000-0000-00000000000b','B1 vigente','socio'),
 ('7d000000-0000-0000-0000-000000000006','7e000000-0000-0000-0000-00000000000b','Admin B','admin'),
 ('7d000000-0000-0000-0000-000000000007','7e000000-0000-0000-0000-00000000000a','A4 se bloquea','socio');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('7f000000-0000-0000-0000-00000000000a','7e000000-0000-0000-0000-00000000000a','Mensual',30),
 ('7f000000-0000-0000-0000-00000000000b','7e000000-0000-0000-0000-00000000000b','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000001','7f000000-0000-0000-0000-00000000000a',current_date-20,current_date+10),
 ('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000002','7f000000-0000-0000-0000-00000000000a',current_date-20,current_date+10),
 ('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000003','7f000000-0000-0000-0000-00000000000a',current_date-90,current_date-60),
 ('7e000000-0000-0000-0000-00000000000b','7d000000-0000-0000-0000-000000000005','7f000000-0000-0000-0000-00000000000b',current_date-20,current_date+10),
 ('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000007','7f000000-0000-0000-0000-00000000000a',current_date-20,current_date+10);
create table public.test_push_ids(name text primary key,id uuid);
grant all on public.test_push_ids to authenticated,service_role;

-- 1. Acceso: anónimo, otro socio, personal y escritura directa.
set local role anon;
do $$begin
 begin perform get_my_notification_preferences('7d000000-0000-0000-0000-000000000001');raise exception 'Anónimo leyó';
 exception when insufficient_privilege then null;end;
 begin perform count(*) from push_tokens;raise exception 'Anónimo lee tokens';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000001',true);
do $$begin
 begin perform get_my_notification_preferences('7d000000-0000-0000-0000-000000000002');raise exception 'Leyó otra cuenta';
 exception when insufficient_privilege then null;end;
 begin perform save_my_notification_preferences('7d000000-0000-0000-0000-000000000002','{"enabled":true}');raise exception 'Escribió otra cuenta';
 exception when insufficient_privilege then null;end;
 begin insert into notification_preferences(gym_id,member_id) values(auth_gym_id(),auth.uid());raise exception 'Escritura directa de preferencias';
 exception when insufficient_privilege then null;end;
 begin perform count(*) from push_tokens;raise exception 'Lee tokens';exception when insufficient_privilege then null;end;
 begin perform count(*) from notification_deliveries;raise exception 'Lee entregas';exception when insufficient_privilege then null;end;
 begin perform count(*) from notification_events;raise exception 'Lee eventos';exception when insufficient_privilege then null;end;
 begin perform notification_claim_deliveries(10,60);raise exception 'Socio reclamó';exception when insufficient_privilege then null;end;
 begin perform notification_worker_prepare();raise exception 'Socio preparó';exception when insufficient_privilege then null;end;
 begin perform notification_ack_delivery(gen_random_uuid(),gen_random_uuid(),'sent',null,null);raise exception 'Socio confirmó';
 exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000004',true);
do $$begin
 begin perform get_my_notification_preferences(auth.uid());raise exception 'Personal usa RPC de socio';exception when insufficient_privilege then null;end;
 begin perform notification_claim_deliveries(10,60);raise exception 'Admin reclamó';exception when insufficient_privilege then null;end;
end $$;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000006',true);
do $$begin
 begin perform notification_expand_events(10);raise exception 'Admin de otra sede expandió';exception when insufficient_privilege then null;end;
end $$;
select pass('RLS y permisos: anónimo, otra cuenta, personal y worker');

-- 2. Valores por defecto sin escritura y validaciones.
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000001',true);
do $$declare r jsonb;begin
 r:=get_my_notification_preferences(auth.uid());
 if r is distinct from jsonb_build_object('gym_id','7e000000-0000-0000-0000-00000000000a','enabled',false,'avisos',true,
   'recordatorios',false,'plan_listo',true,'quiet_from','22:00','quiet_to','07:00','reminder_at','18:00','reminder_days',jsonb_build_array(1,3,5))
  then raise exception 'Defaults: %',r;end if;
 if (select count(*) from notification_preferences where member_id=auth.uid())<>0 then raise exception 'Cargar escribió';end if;
 begin perform save_my_notification_preferences(auth.uid(),'{"gym_id":"7e000000-0000-0000-0000-00000000000b"}');raise exception 'Campo extra';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"enabled":"true"}');raise exception 'Tipo libre';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"quiet_from":"25:00"}');raise exception 'Hora imposible';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"quiet_from":"7:00"}');raise exception 'Hora sin formato';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"quiet_from":null}');raise exception 'Horario a medias';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"quiet_from":"07:00"}');raise exception 'Horario vacío';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"reminder_at":null}');raise exception 'Recordatorio sin hora';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"reminder_days":[0]}');raise exception 'Día 0';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"reminder_days":[1,1]}');raise exception 'Día repetido';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"reminder_days":[1.5]}');raise exception 'Día decimal';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"reminder_days":["1"]}');raise exception 'Día texto';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'{"recordatorios":true,"reminder_days":[]}');raise exception 'Sin días';
 exception when invalid_parameter_value then null;end;
 begin perform save_my_notification_preferences(auth.uid(),'[]');raise exception 'No objeto';
 exception when invalid_parameter_value then null;end;
 if (select count(*) from notification_preferences where member_id=auth.uid())<>0 then raise exception 'Un rechazo escribió';end if;
 r:=save_my_notification_preferences(auth.uid(),'{"enabled":true,"recordatorios":true,"reminder_days":[7,1],"quiet_from":null,"quiet_to":null}');
 if r->'reminder_days'<>'[1,7]' or r->'quiet_from'<>'null' or r->'quiet_to'<>'null' or not (r->>'enabled')::boolean
  or r->>'reminder_at'<>'18:00' or not (r->>'avisos')::boolean then raise exception 'Guardado: %',r;end if;
 r:=save_my_notification_preferences(auth.uid(),'{"recordatorios":false,"reminder_days":[]}');
 if r->'reminder_days'<>'[]' or (r->>'enabled')::boolean is not true or r->'quiet_from'<>'null' then raise exception 'Parcial: %',r;end if;
 if get_my_notification_preferences(auth.uid())<>r then raise exception 'Lectura distinta del guardado';end if;
 begin update notification_preferences set enabled=false where member_id=auth.uid();raise exception 'Update directo';
 exception when insufficient_privilege then null;end;
end $$;
select pass('Defaults sin escritura, allowlist, tipos, horas y días');

-- 3. Dispositivos: requisitos, cambio de cuenta A→B y retiro idempotente.
do $$declare reg uuid;begin
 begin perform register_my_push_token(auth.uid(),'tokenA1-xxxxxxxxxxxxxxxxxxxxxxxx','web','a1000000-0000-0000-0000-000000000001');
  raise exception 'Plataforma libre';exception when invalid_parameter_value then null;end;
 begin perform register_my_push_token(auth.uid(),'token con espacios xxxxxxxxxxxxx','android','a1000000-0000-0000-0000-000000000001');
  raise exception 'Token con espacios';exception when invalid_parameter_value then null;end;
 begin perform register_my_push_token(auth.uid(),'corto','android','a1000000-0000-0000-0000-000000000001');
  raise exception 'Token corto';exception when invalid_parameter_value then null;end;
 begin perform register_my_push_token(auth.uid(),'tokenA1-xxxxxxxxxxxxxxxxxxxxxxxx','android',null);
  raise exception 'Sin instalación';exception when invalid_parameter_value then null;end;
 perform register_my_push_token(auth.uid(),'tokenA1-xxxxxxxxxxxxxxxxxxxxxxxx','android','a1000000-0000-0000-0000-000000000001');
end $$;
reset role;
do $$begin
 if (select count(*) from push_tokens where member_id='7d000000-0000-0000-0000-000000000001')<>1 then raise exception 'No registró';end if;
 insert into test_push_ids values('reg1',(select registration from push_tokens where installation_id='a1000000-0000-0000-0000-000000000001'));
end $$;
set local role authenticated;
do $$begin
 -- Renovar el mismo dispositivo y cuenta conserva la versión.
 perform register_my_push_token(auth.uid(),'tokenA1-xxxxxxxxxxxxxxxxxxxxxxxx','android','a1000000-0000-0000-0000-000000000001');
end $$;
reset role;
do $$begin
 if (select registration from push_tokens where installation_id='a1000000-0000-0000-0000-000000000001')
  <>(select id from test_push_ids where name='reg1') then raise exception 'Renovar cambió la versión';end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000002',true);
do $$begin
 begin perform register_my_push_token(auth.uid(),'tokenA2-xxxxxxxxxxxxxxxxxxxxxxxx','ios','a2000000-0000-0000-0000-000000000002');
  raise exception 'Registró sin consentimiento';exception when object_not_in_prerequisite_state then null;end;
 perform save_my_notification_preferences(auth.uid(),'{"enabled":true,"quiet_from":null,"quiet_to":null}');
 -- Mismo teléfono: A cierra sesión sin retirar y B inicia sesión.
 perform register_my_push_token(auth.uid(),'tokenA1-xxxxxxxxxxxxxxxxxxxxxxxx','android','a1000000-0000-0000-0000-000000000001');
end $$;
reset role;
do $$declare reg1 uuid:=(select id from test_push_ids where name='reg1');begin
 if (select count(*) from push_tokens where token='tokenA1-xxxxxxxxxxxxxxxxxxxxxxxx')<>1
  or (select member_id from push_tokens where installation_id='a1000000-0000-0000-0000-000000000001') is distinct from '7d000000-0000-0000-0000-000000000002'
  or exists(select 1 from push_tokens where member_id='7d000000-0000-0000-0000-000000000001') then raise exception 'Token en A y B';end if;
 if (select registration from push_tokens where installation_id='a1000000-0000-0000-0000-000000000001') is not distinct from reg1 then
  raise exception 'El traslado no cambió la versión';end if;
end $$;
set local role authenticated;
do $$begin
 -- El token rota a otra instalación (reinstalación): nunca queda duplicado.
 perform register_my_push_token(auth.uid(),'tokenA1-xxxxxxxxxxxxxxxxxxxxxxxx','android','a2000000-0000-0000-0000-000000000002');
end $$;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000001',true);
do $$begin
 perform unregister_my_push_token(auth.uid(),'a2000000-0000-0000-0000-000000000002');
end $$;
reset role;
do $$begin
 if (select count(*) from push_tokens where token='tokenA1-xxxxxxxxxxxxxxxxxxxxxxxx')<>1
  or exists(select 1 from push_tokens where installation_id='a1000000-0000-0000-0000-000000000001')
  or (select member_id from push_tokens where installation_id='a2000000-0000-0000-0000-000000000002') is distinct from '7d000000-0000-0000-0000-000000000002'
  then raise exception 'Rotación o retiro ajeno';end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000002',true);
do $$begin
 perform unregister_my_push_token(auth.uid(),'a2000000-0000-0000-0000-000000000002');
 perform unregister_my_push_token(auth.uid(),'a2000000-0000-0000-0000-000000000002');
end $$;
reset role;
do $$begin
 if exists(select 1 from push_tokens where member_id='7d000000-0000-0000-0000-000000000002') then
  raise exception 'Retiro propio';end if;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000004',true);
do $$begin
 begin perform register_my_push_token(auth.uid(),'tokenAdmin-xxxxxxxxxxxxxxxxxxxxx','android','a4000000-0000-0000-0000-000000000004');
  raise exception 'Personal registró token';exception when insufficient_privilege then null;end;
end $$;
select pass('Registro validado, traslado A→B sin duplicar token/instalación y retiro idempotente');

-- Estado para la cola: A1 avisos sin horario; A2 sin avisos; A3 vencido; B1 otro gimnasio; A4 se bloqueará.
do $$declare m text;begin
 foreach m in array array['1','2','3','5','7'] loop
  perform set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-00000000000'||m,true);
  perform save_my_notification_preferences(auth.uid(),
   case m when '2' then '{"enabled":true,"avisos":false,"quiet_from":null,"quiet_to":null}'::jsonb
    else '{"enabled":true,"quiet_from":null,"quiet_to":null}'::jsonb end);
  perform register_my_push_token(auth.uid(),'token-'||m||'-xxxxxxxxxxxxxxxxxxxxxxxx','android',('a0000000-0000-0000-0000-00000000000'||m)::uuid);
 end loop;
end $$;

-- 4. Horario silencioso puro: zonas, cruce de medianoche y bordes.
reset role;
do $$begin
 if notification_next_allowed_at('America/Lima','22:00','07:00','2026-11-02 04:00Z')<>'2026-11-02 12:00Z' then raise exception 'Noche antes de medianoche';end if;
 if notification_next_allowed_at('America/Lima','22:00','07:00','2026-11-02 08:00Z')<>'2026-11-02 12:00Z' then raise exception 'Madrugada';end if;
 if notification_next_allowed_at('America/Lima','22:00','07:00','2026-11-03 03:00Z')<>'2026-11-03 12:00Z' then raise exception 'Inicio exacto';end if;
 if notification_next_allowed_at('America/Lima','22:00','07:00','2026-11-02 12:00Z')<>'2026-11-02 12:00Z' then raise exception 'Fin exacto';end if;
 if notification_next_allowed_at('America/Lima','22:00','07:00','2026-11-02 15:00Z')<>'2026-11-02 15:00Z' then raise exception 'Día';end if;
 if notification_next_allowed_at('Asia/Tokyo','13:00','15:00','2026-11-02 05:00Z')<>'2026-11-02 06:00Z' then raise exception 'Ventana diurna Tokio';end if;
 if notification_next_allowed_at('Asia/Tokyo','22:00','07:00','2026-11-02 04:00Z')<>'2026-11-02 04:00Z' then raise exception 'Zona ignorada';end if;
 if notification_next_allowed_at('Asia/Tokyo','22:00','07:00','2026-11-02 14:00Z')<>'2026-11-02 22:00Z' then raise exception 'Noche Tokio';end if;
 if notification_next_allowed_at('America/Lima',null,null,'2026-11-02 04:00Z')<>'2026-11-02 04:00Z' then raise exception 'Sin horario';end if;
end $$;
select pass('Horario silencioso normal, cruce de medianoche y zonas IANA');

-- 5. Avisos: publicado, programado, borrador, archivado, audiencia y duplicados.
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000004',true);
do $$declare a uuid;begin
 insert into test_push_ids values
  ('todos',admin_save_notice(null,'{"type":"aviso","title":"Horario feriado","segment":"todos"}')),
  ('activos',admin_save_notice(null,'{"type":"aviso","title":"Solo vigentes","segment":"activos"}')),
  ('programado',admin_save_notice(null,jsonb_build_object('type','aviso','title','Más adelante','segment','todos',
    'publish_at',now()+interval '2 days'))),
  ('borrador',admin_save_notice(null,'{"type":"aviso","title":"Borrador","segment":"todos","is_draft":true}'));
 a:=admin_save_notice(null,'{"type":"aviso","title":"Se archiva","segment":"todos"}');
 perform admin_archive_notice(a);insert into test_push_ids values('archivado',a);
end $$;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000006',true);
do $$begin
 insert into test_push_ids values('otro_gym',admin_save_notice(null,'{"type":"aviso","title":"Sede B","segment":"todos"}'));
end $$;
reset role;
set local role service_role;
select set_config('request.jwt.claim.sub','',true);
do $$declare x jsonb;n int;begin
 if exists(select 1 from notification_events where notice_id=(select id from test_push_ids where name='borrador')) then
  raise exception 'Borrador encolado';end if;
 if (select due_at from notification_events where notice_id=(select id from test_push_ids where name='programado'))<=now()+interval '1 day'
  then raise exception 'Programado sin fecha futura';end if;
 x:=notification_expand_events(100);
 -- todos: A1 y A3 (A2 sin avisos; A4 y A1 activos); activos: A1 y A4; archivado descartado; programado pendiente.
 if exists(select 1 from notification_deliveries d join notification_events e on e.id=d.event_id
   where e.notice_id in (select id from test_push_ids where name in ('archivado','programado','borrador'))) then
  raise exception 'Entregó aviso no publicado';end if;
 if (select status from notification_events where notice_id=(select id from test_push_ids where name='archivado')) is distinct from 'descartado'
  or (select status from notification_events where notice_id=(select id from test_push_ids where name='programado')) is distinct from 'pendiente'
  then raise exception 'Estados de eventos';end if;
 if (select array_agg(d.member_id order by d.member_id) from notification_deliveries d join notification_events e on e.id=d.event_id
   where e.notice_id=(select id from test_push_ids where name='todos'))
  is distinct from array['7d000000-0000-0000-0000-000000000001','7d000000-0000-0000-0000-000000000003','7d000000-0000-0000-0000-000000000007']::uuid[]
  then raise exception 'Audiencia todos';end if;
 if (select array_agg(d.member_id order by d.member_id) from notification_deliveries d join notification_events e on e.id=d.event_id
   where e.notice_id=(select id from test_push_ids where name='activos'))
  is distinct from array['7d000000-0000-0000-0000-000000000001','7d000000-0000-0000-0000-000000000007']::uuid[]
  then raise exception 'Audiencia activos';end if;
 if (select array_agg(d.member_id) from notification_deliveries d join notification_events e on e.id=d.event_id
   where e.notice_id=(select id from test_push_ids where name='otro_gym'))
  is distinct from array['7d000000-0000-0000-0000-000000000005']::uuid[] then raise exception 'Fuga entre gimnasios';end if;
 select count(*) into n from notification_deliveries;
 update notification_events set status='pendiente' where kind='notice' and status='expandido';
 perform notification_expand_events(100);
 if (select count(*) from notification_deliveries)<>n then raise exception 'Expansión duplicada';end if;
end $$;
select pass('Avisos publicados/programados/borradores/archivados, audiencia y sin duplicados');

-- 6. Cuenta bloqueada: deja la cola y no vuelve a ser destinataria.
reset role;
update profiles set deleted_at=now() where id='7d000000-0000-0000-0000-000000000007';
set local role service_role;
do $$begin
 if exists(select 1 from notification_deliveries where member_id='7d000000-0000-0000-0000-000000000007') then
  raise exception 'Bloqueada conserva entregas';end if;
 update notification_events set status='pendiente' where kind='notice' and status='expandido';
 perform notification_expand_events(100);
 if exists(select 1 from notification_deliveries where member_id='7d000000-0000-0000-0000-000000000007') then
  raise exception 'Bloqueada vuelve a recibir';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000007',true);
do $$begin
 begin perform save_my_notification_preferences(auth.uid(),'{"enabled":true}');raise exception 'Bloqueada guardó';
 exception when insufficient_privilege then null;end;
end $$;
select pass('Cuenta bloqueada fuera de la cola y sin RPC');

-- 7. Claim/ack: lote, dos workers, lease antiguo, reintento con backoff y lease vencido.
reset role;
set local role service_role;
select set_config('request.jwt.claim.sub','',true);
do $$declare c jsonb;c2 jsonb;cl jsonb;d1 uuid;l1 uuid;l2 uuid;l3 uuid;begin
 -- A3 en horario silencioso alrededor de ahora (hora de Lima): se pospone sin perderse.
 update notification_preferences set quiet_from=((now() at time zone 'America/Lima')-interval '1 hour')::time,
  quiet_to=((now() at time zone 'America/Lima')+interval '1 hour')::time where member_id='7d000000-0000-0000-0000-000000000003';
 c:=notification_claim_deliveries(100,60);
 if exists(select 1 from jsonb_array_elements(c) x where x->>'recipient'='7d000000-0000-0000-0000-000000000003') then
  raise exception 'Envió en horario silencioso';end if;
 if (select status from notification_deliveries where member_id='7d000000-0000-0000-0000-000000000003') is distinct from 'pendiente'
  or (select next_attempt_at from notification_deliveries where member_id='7d000000-0000-0000-0000-000000000003')
   is distinct from now()+interval '1 hour'
  then raise exception 'No pospuso a la próxima ventana';end if;
 if jsonb_array_length(c)<>3 then raise exception 'Lote: %',jsonb_array_length(c);end if;
 select y into cl from jsonb_array_elements(c) y where y->>'recipient'='7d000000-0000-0000-0000-000000000001'
  and y->>'notice_id'=(select id::text from test_push_ids where name='todos');
 if cl->>'token'<>'token-1-xxxxxxxxxxxxxxxxxxxxxxxx' or cl->>'kind'<>'notice' or cl->>'platform'<>'android'
  or (select array_agg(k order by k) from jsonb_object_keys(cl) k)
   <>array['delivery_id','kind','lease_id','notice_id','platform','recipient','token'] then raise exception 'Reclamo: %',cl-'token';end if;
 d1:=(cl->>'delivery_id')::uuid;l1:=(cl->>'lease_id')::uuid;
 if jsonb_array_length(notification_claim_deliveries(100,60))<>0 then raise exception 'Segundo worker recibió lo mismo';end if;
 if notification_ack_delivery(d1,gen_random_uuid(),'sent',null,null)<>'stale' then raise exception 'Acuse con lease ajeno';end if;
 -- 429: vuelve a la cola con Retry-After (mayor que el backoff de 60 s).
 if notification_ack_delivery(d1,l1,'retry','quota',120)<>'ok' then raise exception 'Reintento';end if;
 if (select status||':'||(next_attempt_at=now()+interval '120 seconds')::text||':'||last_error from notification_deliveries where id=d1)
  is distinct from 'pendiente:true:quota' then raise exception 'Backoff';end if;
 if notification_ack_delivery(d1,l1,'sent',null,null)<>'stale' then raise exception 'Acuse repetido';end if;
 update notification_deliveries set next_attempt_at=now() where id=d1;
 c2:=notification_claim_deliveries(100,60);
 l2:=(c2->0->>'lease_id')::uuid;
 if jsonb_array_length(c2)<>1 or (select attempts from notification_deliveries where id=d1) is distinct from 2 then
  raise exception 'Segundo intento';end if;
 if notification_ack_delivery(d1,l1,'invalid_token','unregistered',null)<>'stale' then raise exception 'Lease viejo aceptado';end if;
 -- Worker caído: el lease vence y otro lo recupera; el acuse del primero ya no vale.
 update notification_deliveries set lease_expires_at=now()-interval '1 second' where id=d1;
 l3:=(notification_claim_deliveries(100,60)->0->>'lease_id')::uuid;
 if l3 is null or l3=l2 then raise exception 'Lease vencido no recuperado';end if;
 if notification_ack_delivery(d1,l2,'sent',null,null)<>'stale' then raise exception 'Acuse tras vencer';end if;
 -- 5xx agotando intentos: termina en fallida.
 update notification_deliveries set attempts=5 where id=d1;
 if notification_ack_delivery(d1,l3,'retry','unavailable',null)<>'ok' then raise exception 'Acuse del último intento';end if;
 if (select status from notification_deliveries where id=d1) is distinct from 'fallida' then raise exception 'Máximo de intentos';end if;
 if exists(select 1 from push_tokens where member_id='7d000000-0000-0000-0000-000000000001') is not true then
  raise exception 'Un 5xx retiró el token';end if;
 for cl in select y from jsonb_array_elements(c) y where (y->>'delivery_id')::uuid<>d1 loop
  if notification_ack_delivery((cl->>'delivery_id')::uuid,(cl->>'lease_id')::uuid,'sent',null,null)<>'ok' then raise exception 'Envío';end if;
 end loop;
 if (select count(*) from notification_deliveries where status='enviada')<>2 then raise exception 'Enviadas';end if;
 begin perform notification_ack_delivery(d1,l3,'borrar',null,null);raise exception 'Resultado libre';
 exception when invalid_parameter_value then null;end;
 begin perform notification_claim_deliveries(1000,60);raise exception 'Lote sin límite';
 exception when invalid_parameter_value then null;end;
end $$;
select pass('Claim SKIP LOCKED, leases, acuses antiguos, Retry-After, backoff y máximo de intentos');

-- 8. Plan listo y token trasladado durante el envío: el UNREGISTERED viejo no lo borra.
reset role;
insert into routines(gym_id,member_id,title) values('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000001','Rutina nueva');
insert into nutrition_plans(gym_id,member_id) values('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000001');
insert into routines(gym_id,member_id,title,active) values('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000001','Inactiva',false);
set local role service_role;
do $$declare c jsonb;x jsonb;begin
 if (select count(*) from notification_events where kind='plan' and member_id='7d000000-0000-0000-0000-000000000001')<>2 then
  raise exception 'Eventos de plan';end if;
 perform notification_expand_events(100);
 c:=notification_claim_deliveries(1,60);
 x:=c->0;
 if x->>'kind'<>'plan' or x ? 'notice_id' and x->'notice_id'<>'null' then raise exception 'Plan: %',x-'token';end if;
 insert into test_push_ids values('plan_delivery',(x->>'delivery_id')::uuid),('plan_lease',(x->>'lease_id')::uuid);
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000002',true);
do $$begin
 -- Mientras FCM responde, el teléfono de A1 pasa a la cuenta A2.
 perform register_my_push_token(auth.uid(),'token-1-xxxxxxxxxxxxxxxxxxxxxxxx','android','a0000000-0000-0000-0000-000000000001');
end $$;
reset role;
set local role service_role;
do $$declare c jsonb;begin
 if (select d.status||':'||d.last_error from notification_deliveries d join notification_events e on e.id=d.event_id
   where e.kind='plan' and d.status<>'enviando') is distinct from 'cancelada:token_moved' then
  raise exception 'Pendiente de A1 no cancelada';end if;
 if notification_ack_delivery((select id from test_push_ids where name='plan_delivery'),(select id from test_push_ids where name='plan_lease'),
   'invalid_token','unregistered',null)<>'ok' then raise exception 'Acuse';end if;
 if (select member_id from push_tokens where token='token-1-xxxxxxxxxxxxxxxxxxxxxxxx') is distinct from '7d000000-0000-0000-0000-000000000002' then
  raise exception 'Borró el token trasladado';end if;
 -- UNREGISTERED vigente: retira solo ese registro.
 perform set_config('request.jwt.claim.sub','',true);
 insert into routines(gym_id,member_id,title) values('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000002','Rutina A2');
 perform notification_expand_events(100);
 c:=notification_claim_deliveries(10,60);
 if jsonb_array_length(c)<>2 then raise exception 'Dispositivos A2: %',jsonb_array_length(c);end if;
 perform notification_ack_delivery((x->>'delivery_id')::uuid,(x->>'lease_id')::uuid,
   case when x->>'token'='token-1-xxxxxxxxxxxxxxxxxxxxxxxx' then 'invalid_token' else 'sent' end,
   case when x->>'token'='token-1-xxxxxxxxxxxxxxxxxxxxxxxx' then 'unregistered' end,null)
  from jsonb_array_elements(c) x;
 if exists(select 1 from push_tokens where token='token-1-xxxxxxxxxxxxxxxxxxxxxxxx')
  or not exists(select 1 from push_tokens where token='token-2-xxxxxxxxxxxxxxxxxxxxxxxx') then raise exception 'Retiro UNREGISTERED';end if;
end $$;
select pass('Plan activo nuevo, traslado durante el envío y UNREGISTERED condicionado');

-- 9. Preferencias desactivadas: no crea entregas y cancela las pendientes.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000006',true);
do $$begin perform admin_save_notice(null,'{"type":"aviso","title":"Sede B segundo","segment":"todos"}');end $$;
reset role;
set local role service_role;
do $$begin
 perform notification_expand_events(100);
 if (select count(*) from notification_deliveries where member_id='7d000000-0000-0000-0000-000000000005' and status='pendiente')<>1 then
  raise exception 'Fixture B1 sin pendiente';end if;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000005',true);
do $$begin perform save_my_notification_preferences(auth.uid(),'{"enabled":false}');end $$;
reset role;
set local role service_role;
do $$declare c jsonb;begin
 c:=notification_claim_deliveries(100,60);
 if exists(select 1 from jsonb_array_elements(c) x where x->>'recipient'='7d000000-0000-0000-0000-000000000005') then
  raise exception 'Envió con preferencias apagadas';end if;
 if (select status||':'||last_error from notification_deliveries
   where member_id='7d000000-0000-0000-0000-000000000005' and status<>'enviada') is distinct from 'cancelada:not_eligible' then
  raise exception 'Pendiente no cancelada';end if;
 perform notification_ack_delivery((x->>'delivery_id')::uuid,(x->>'lease_id')::uuid,'sent',null,null) from jsonb_array_elements(c) x;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','7d000000-0000-0000-0000-000000000006',true);
do $$begin perform admin_save_notice(null,'{"type":"aviso","title":"Sede B tercero","segment":"todos"}');end $$;
reset role;
set local role service_role;
do $$begin
 perform notification_expand_events(100);
 if (select count(*) from notification_deliveries where member_id='7d000000-0000-0000-0000-000000000005')<>2 then
  raise exception 'Creó entrega con preferencias apagadas';end if;
end $$;
select pass('Preferencias apagadas: sin entregas nuevas y pendientes canceladas');

-- 10. Recordatorios: día y hora elegidos en la zona del gimnasio, sin duplicar ni vencidos.
reset role;
update notification_preferences set enabled=true,recordatorios=true,reminder_days='{1,2,3,4,5,6,7}',
 reminder_at=((now() at time zone 'America/Lima')-interval '30 minutes')::time
 where member_id in ('7d000000-0000-0000-0000-000000000002','7d000000-0000-0000-0000-000000000003');
update notification_preferences set enabled=true,recordatorios=true,reminder_days='{1,2,3,4,5,6,7}',
 reminder_at=((now() at time zone 'Asia/Tokyo')-interval '30 minutes')::time
 where member_id='7d000000-0000-0000-0000-000000000005';
set local role service_role;
do $$declare due timestamptz;begin
 if notification_generate_reminders(100)<>2 then raise exception 'Recordatorios generados';end if;
 if notification_generate_reminders(100)<>0 then raise exception 'Recordatorio duplicado';end if;
 if exists(select 1 from notification_events where kind='reminder' and member_id='7d000000-0000-0000-0000-000000000003') then
  raise exception 'Recordatorio a membresía vencida';end if;
 select e.due_at into due from notification_events e where e.kind='reminder' and e.member_id='7d000000-0000-0000-0000-000000000005';
 if due is distinct from now()-interval '30 minutes' then raise exception 'Hora de Tokio: %',due;end if;
 if (select dedupe_key from notification_events where kind='reminder' and member_id='7d000000-0000-0000-0000-000000000002')
  is distinct from 'reminder:7d000000-0000-0000-0000-000000000002:'||((now() at time zone 'America/Lima')-interval '30 minutes')::date::text
  then raise exception 'Fecha local de Lima';end if;
end $$;
reset role;
delete from notification_events where kind='reminder';
-- Día no elegido (el de la hora de recordatorio) y hora pasada hace más de 3 h: nada.
update notification_preferences set reminder_days=array(select d::smallint from generate_series(1,7) d
  where d<>extract(isodow from ((now() at time zone 'America/Lima')-interval '30 minutes'))::int)
 where member_id='7d000000-0000-0000-0000-000000000002';
update notification_preferences set reminder_at=((now() at time zone 'Asia/Tokyo')-interval '4 hours')::time
 where member_id='7d000000-0000-0000-0000-000000000005';
set local role service_role;
do $$begin
 if notification_generate_reminders(100)<>0 then raise exception 'Recordatorio fuera de día u hora';end if;
end $$;
select pass('Recordatorios por día ISO y hora local, una vez por día, sin atrasados');

-- 11. Eliminación de cuenta: borra tokens/preferencias/entregas sin bloquear begin/finish.
reset role;
insert into routines(gym_id,member_id,title) values('7e000000-0000-0000-0000-00000000000a','7d000000-0000-0000-0000-000000000002','Otra');
set local role service_role;
do $$declare me uuid:='7d000000-0000-0000-0000-000000000002';begin
 perform notification_expand_events(100);
 if not exists(select 1 from notification_deliveries where member_id=me) then raise exception 'Fixture sin entregas';end if;
 perform begin_member_account_deletion(me);
 if exists(select 1 from notification_deliveries where member_id=me) or exists(select 1 from notification_events where member_id=me)
  or exists(select 1 from push_tokens where member_id=me) or exists(select 1 from notification_preferences where member_id=me)
  then raise exception 'Quedan datos push';end if;
end $$;
reset role;
delete from auth.users where id='7d000000-0000-0000-0000-000000000002';
set local role service_role;
do $$begin perform finish_member_account_deletion('7d000000-0000-0000-0000-000000000002',0);end $$;
select pass('Borrado de cuenta limpia la cola y no bloquea begin/finish');

-- 12. Limpieza acotada: eventos antiguos salen y el worker no hace backfill.
reset role;
update notification_events set created_at=now()-interval '31 days',status='pendiente',due_at=now()-interval '31 days',
 expires_at=now()-interval '28 days';
set local role service_role;
do $$declare r jsonb;begin
 r:=notification_worker_prepare();
 if exists(select 1 from notification_events where created_at<now()-interval '30 days') then raise exception 'Limpieza';end if;
 if not (r ? 'reminders' and r ? 'events' and r ? 'deliveries') then raise exception 'Resumen: %',r;end if;
end $$;
select pass('Limpieza de 30 días y resumen del ciclo');
select * from finish();
rollback;
