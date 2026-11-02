-- Fase VII · eliminación de cuenta con fixtures desechables. Nunca toca cuentas reales; se revierte.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values
 ('7a000000-0000-0000-0000-000000000001'),('7a000000-0000-0000-0000-000000000002'),('7a000000-0000-0000-0000-000000000003');
insert into gyms(id,name,slug) values ('7b000000-0000-0000-0000-00000000000a','Baja A','baja-a');
insert into profiles(id,gym_id,full_name,role,email,phone,member_code) values
 ('7a000000-0000-0000-0000-000000000001','7b000000-0000-0000-0000-00000000000a','Socio desechable','socio','borrar@fixture.test','999','D-1'),
 ('7a000000-0000-0000-0000-000000000002','7b000000-0000-0000-0000-00000000000a','Socio que se queda','socio','queda@fixture.test','888','D-2'),
 ('7a000000-0000-0000-0000-000000000003','7b000000-0000-0000-0000-00000000000a','Admin A','admin','admin@fixture.test',null,null);
insert into membership_plans(id,gym_id,name,duration_days) values ('7c000000-0000-0000-0000-00000000000a','7b000000-0000-0000-0000-00000000000a','Mensual',30);
select seed_basic_exercises('7b000000-0000-0000-0000-00000000000a');
-- Datos de ambos socios en cada tabla personal.
do $$declare m uuid;g uuid:='7b000000-0000-0000-0000-00000000000a';r uuid;d uuid;s uuid;n uuid;np uuid;e uuid;
begin
 select id into e from exercises where gym_id=g limit 1;
 insert into notices(gym_id,title) values(g,'Aviso') returning id into n;
 foreach m in array array['7a000000-0000-0000-0000-000000000001','7a000000-0000-0000-0000-000000000002']::uuid[] loop
  insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values(g,m,'7c000000-0000-0000-0000-00000000000a',current_date-1,current_date+29);
  insert into onboarding_responses(gym_id,member_id,goal,train_mode,limitations) values(g,m,'salud','full_body','rodilla');
  insert into onboarding_drafts(gym_id,member_id,answers) values(g,m,'{"weight_kg":80}');
  insert into routines(gym_id,member_id,title) values(g,m,'Rutina') returning id into r;
  insert into routine_days(gym_id,routine_id,day_index,name) values(g,r,1,'Día 1') returning id into d;
  insert into workout_sessions(id,gym_id,member_id,routine_day_id) values(gen_random_uuid(),g,m,d) returning id into s;
  insert into workout_sets(id,gym_id,session_id,exercise_id,set_number,reps,weight_kg) values(gen_random_uuid(),g,s,e,1,10,20);
  insert into personal_records(gym_id,member_id,exercise_id,weight_kg,achieved_on) select g,m,e,20,current_date
   where not exists(select 1 from personal_records where member_id=m);
  insert into nutrition_plans(gym_id,member_id) values(g,m) returning id into np;
  insert into weekly_nutrition(member_id,gym_id,base_plan,days) values(m,g,np,'[]');
  insert into member_weight_history(gym_id,member_id,measured_on,weight_kg) values(g,m,current_date,80);
  insert into progress_entries(gym_id,member_id,measured_on,waist_cm) values(g,m,current_date,80);
  insert into progress_photos(gym_id,member_id,taken_on,storage_path) values(g,m,current_date,g::text||'/'||m::text||'/a.png');
  insert into check_ins(gym_id,member_id) values(g,m);
  insert into ai_generations(gym_id,member_id,kind,input,output,input_tokens,cost_usd) values(g,m,'rutina','{"edad":30}','{"dias":[]}',1200,0.02);
  insert into push_tokens(gym_id,member_id,token,platform) values(g,m,'tok-'||m::text,'android');
  insert into notification_preferences(gym_id,member_id) values(g,m);
  insert into notice_reads(gym_id,notice_id,member_id) values(g,n,m);
  insert into member_achievement_events(gym_id,member_id,kind) values(g,m,'card_viewed');
 end loop;
 insert into member_invitation_requests(gym_id,request_id,actor_id,email,full_name,member_code,status,member_id)
 values(g,gen_random_uuid(),'7a000000-0000-0000-0000-000000000003','borrar@fixture.test','Socio desechable','D-1','ready','7a000000-0000-0000-0000-000000000001');
end $$;

set local role authenticated;
select set_config('request.jwt.claim.sub','7a000000-0000-0000-0000-000000000001',true);
do $$begin
 begin perform begin_member_account_deletion(auth.uid());raise exception 'El cliente ejecutó el borrado';exception when insufficient_privilege then null;end;
 begin perform count(*) from account_deletions;raise exception 'El cliente lee registros de baja';exception when insufficient_privilege then null;end;
end $$;
reset role;
set local role service_role;
select set_config('request.jwt.claim.sub','',true);
create temp table before_other on commit drop as
 select (select count(*) from check_ins where member_id='7a000000-0000-0000-0000-000000000002') c,
  (select count(*) from progress_entries where member_id='7a000000-0000-0000-0000-000000000002') p,
  (select count(*) from routines where member_id='7a000000-0000-0000-0000-000000000002') r;
do $$declare me uuid:='7a000000-0000-0000-0000-000000000001';res jsonb;t text;cnt int;begin
 begin perform begin_member_account_deletion('7a000000-0000-0000-0000-000000000003');raise exception 'Borró personal';exception when insufficient_privilege then null;end;
 begin perform begin_member_account_deletion('7a000000-0000-0000-0000-0000000000ff');raise exception 'Cuenta inexistente';exception when no_data_found then null;end;
 res:=begin_member_account_deletion(me);
 if res->>'gym_id'<>'7b000000-0000-0000-0000-00000000000a' then raise exception 'Respuesta: %',res;end if;
 perform begin_member_account_deletion(me);
 if exists(select 1 from profiles where id=me and (deleted_at is null or email is not null or phone is not null
   or member_code is not null or full_name<>'Cuenta eliminada')) then raise exception 'Perfil no anonimizado';end if;
 foreach t in array array['onboarding_responses','onboarding_drafts','routines','workout_sessions','personal_records','nutrition_plans',
   'weekly_nutrition','member_weight_history','progress_entries','progress_photos','push_tokens','notification_preferences',
   'notice_reads','member_achievement_events','check_ins','ai_generations'] loop
  execute format('select count(*) from %I where member_id=$1',t) into cnt using me;
  if cnt<>0 then raise exception 'Quedan datos en %',t;end if;
 end loop;
 if (select count(*) from check_ins where member_id is null)<>1 then raise exception 'Asistencia no anonimizada';end if;
 if exists(select 1 from ai_generations where member_id is null and (input is not null or output is not null))
  or (select sum(input_tokens) from ai_generations)<>2400 then raise exception 'IA: contabilidad o contenido incorrectos';end if;
 if exists(select 1 from member_invitation_requests where email='borrar@fixture.test' or member_id=me) then raise exception 'Invitación conserva datos';end if;
 if (select c from before_other)<>(select count(*) from check_ins where member_id='7a000000-0000-0000-0000-000000000002')
  or (select p from before_other)<>(select count(*) from progress_entries where member_id='7a000000-0000-0000-0000-000000000002')
  or (select r from before_other)<>(select count(*) from routines where member_id='7a000000-0000-0000-0000-000000000002')
  then raise exception 'Afectó a otro socio';end if;
 begin perform finish_member_account_deletion(me,2);raise exception 'Cerró antes de borrar Auth';exception when object_not_in_prerequisite_state then null;end;
end $$;
-- La cuenta queda bloqueada para cualquier RPC aunque el JWT siga vigente.
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','7a000000-0000-0000-0000-000000000001',true);
do $$begin
 if auth_gym_id() is not null then raise exception 'La cuenta bloqueada conserva gimnasio';end if;
 begin perform save_progress_measurement(auth.uid(),current_date,'{"waist_cm":80}');raise exception 'Cuenta bloqueada escribió';exception when insufficient_privilege then null;end;
 begin perform list_my_notices(auth.uid());raise exception 'Cuenta bloqueada leyó avisos';exception when insufficient_privilege then null;end;
end $$;
-- Simula auth.admin.deleteUser: la cascada no debe encontrar referencias que la bloqueen.
reset role;
delete from auth.users where id='7a000000-0000-0000-0000-000000000001';
set local role service_role;
do $$declare me uuid:='7a000000-0000-0000-0000-000000000001';res jsonb;begin
 if exists(select 1 from profiles where id=me) or exists(select 1 from memberships where member_id=me) then raise exception 'Cascada incompleta';end if;
 res:=begin_member_account_deletion(me);
 if (res->>'profile_removed')::boolean is not true then raise exception 'Reintento tras Auth: %',res;end if;
 perform finish_member_account_deletion(me,2);
 if exists(select 1 from account_deletions where member_id=me)
  or (select count(*) from account_deletions where status='completada' and photos_removed=2)<>1 then raise exception 'Registro final';end if;
 begin perform begin_member_account_deletion(me);raise exception 'Reabrió cuenta borrada';exception when no_data_found then null;end;
 if (select count(*) from check_ins)<>2 then raise exception 'Se perdió la estadística de asistencia';end if;
end $$;
select pass('Borrado y anonimización por servidor, bloqueo inmediato, cascada de Auth e idempotencia');
select * from finish();
rollback;
