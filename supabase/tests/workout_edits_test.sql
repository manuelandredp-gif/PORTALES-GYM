-- Ejecutar en una base de pruebas recién migrada; los datos se revierten.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('11000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values ('21000000-0000-0000-0000-000000000001','Ediciones','test-workout-edits');
insert into profiles(id,gym_id,full_name) values
 ('11000000-0000-0000-0000-000000000001','21000000-0000-0000-0000-000000000001','Socio ediciones');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('31000000-0000-0000-0000-000000000001','21000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('21000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000001',
 '31000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
select seed_basic_exercises('21000000-0000-0000-0000-000000000001');
set local role authenticated;
select set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000001',true);
select accept_health_consent(auth.uid());
select complete_onboarding(auth.uid(),'{"goal":"grasa","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"cuerpo_completo","focus_zones":["piernas","pecho"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[],"pantry":[]}'::jsonb);
do $$
declare r uuid; day_id uuid; exercise uuid; sid uuid:=gen_random_uuid(); other uuid:=gen_random_uuid();
 never_sent uuid:=gen_random_uuid(); a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid();
 session jsonb; close_snapshot jsonb; discard_snapshot jsonb; delayed jsonb;
 set_row jsonb:=jsonb_build_object('reps',10,'rpe','Justo','done_at',now(),'set_kind','work');
begin
 if has_table_privilege(current_user, 'public.discarded_workout_sessions', 'SELECT')
   or has_table_privilege(current_user, 'public.discarded_workout_sessions', 'INSERT')
   or has_table_privilege(current_user, 'public.discarded_workout_sessions', 'DELETE') then
   raise exception 'El socio tiene acceso directo a los abandonos';end if;
 r:=generate_basic_routine(auth.uid());
 select id into day_id from routine_days where routine_id=r order by day_index limit 1;
 select exercise_id into exercise from routine_items where routine_day_id=day_id limit 1;
 session:=jsonb_build_object('id',sid,'routine_day_id',day_id,'started_at',now()-interval '5 minutes');
 -- Una serie con un error de tipeo (400 kg) fija un récord falso...
 perform save_workout(auth.uid(),session||jsonb_build_object('sets',jsonb_build_array(
   set_row||jsonb_build_object('id',a,'exercise_id',exercise,'set_number',1,'weight_kg',40),
   set_row||jsonb_build_object('id',b,'exercise_id',exercise,'set_number',2,'weight_kg',400))));
 if (select weight_kg from personal_records where member_id=auth.uid() and exercise_id=exercise) <> 400 then
   raise exception 'Preparación: falta el récord';end if;
 -- ...corregirla actualiza la serie y recalcula el récord.
 perform save_workout(auth.uid(),session||jsonb_build_object('sets',jsonb_build_array(
   set_row||jsonb_build_object('id',a,'exercise_id',exercise,'set_number',1,'weight_kg',40),
   set_row||jsonb_build_object('id',b,'exercise_id',exercise,'set_number',2,'weight_kg',42,'reps',8))));
 if (select weight_kg from personal_records where member_id=auth.uid() and exercise_id=exercise) <> 42
   or (select reps from workout_sets where id=b) <> 8 then
   raise exception 'La corrección no se aplicó';end if;
 -- Borrar: la serie que ya no viene desaparece.
 perform save_workout(auth.uid(),session||jsonb_build_object('sets',jsonb_build_array(
   set_row||jsonb_build_object('id',a,'exercise_id',exercise,'set_number',1,'weight_kg',40))));
 if exists(select 1 from workout_sets where id=b)
   or (select weight_kg from personal_records where member_id=auth.uid() and exercise_id=exercise) <> 40 then
   raise exception 'El borrado no se aplicó';end if;
 -- El cierre incluye la foto final, incluso si el último guardado llegó incompleto.
 close_snapshot:=session||jsonb_build_object('finished_at',now(),'session_effort','Fácil',
   'notes','Cierre original','adjustment_reason','Técnica','sets',jsonb_build_array(
     set_row||jsonb_build_object('id',a,'exercise_id',exercise,'set_number',1,'weight_kg',45)));
 perform save_workout(auth.uid(),close_snapshot);
 perform save_workout(auth.uid(),close_snapshot); -- La respuesta del primer cierre pudo perderse.
 for delayed in select value from jsonb_array_elements(jsonb_build_array(
   close_snapshot - 'finished_at',
   close_snapshot || jsonb_build_object('finished_at',now()+interval '1 second','notes','Otro cierre'),
   close_snapshot || jsonb_build_object('session_effort','Al límite','notes','Otro cierre'),
   close_snapshot || jsonb_build_object('sets','[]'::jsonb),
   close_snapshot || jsonb_build_object('sets',jsonb_build_array(set_row||
     jsonb_build_object('id',b,'exercise_id',exercise,'set_number',1,'weight_kg',50))),
   session || jsonb_build_object('discarded',true)
 )) loop
   begin
     perform save_workout(auth.uid(),delayed);
     raise exception 'La copia atrasada se confirmó como cierre';
   exception when sqlstate 'PW001' then null;
   end;
 end loop;
 if not exists(select 1 from workout_sessions where id=sid and finished_at=now()
   and session_effort='Fácil' and notes='Cierre original' and adjustment_reason='Técnica')
   or (select count(*) from workout_sets where session_id=sid) <> 1
   or not exists(select 1 from workout_sets where id=a and weight_kg=45)
   or (select weight_kg from personal_records where member_id=auth.uid() and exercise_id=exercise)
     is distinct from 45::numeric then
   raise exception 'Una sesión terminada cambió su cabecera, series o récord';end if;
 -- Abandonar una sesión en curso la borra con sus series y su récord.
 discard_snapshot:=jsonb_build_object('id',other,'routine_day_id',day_id,
   'started_at',now()-interval '1 minute','sets',jsonb_build_array(
   set_row||jsonb_build_object('id',gen_random_uuid(),'exercise_id',exercise,'set_number',1,'weight_kg',90)));
 perform save_workout(auth.uid(),discard_snapshot);
 perform save_workout(auth.uid(),jsonb_build_object('id',other,'discarded',true));
 perform save_workout(auth.uid(),jsonb_build_object('id',other,'discarded',true));
 perform save_workout(auth.uid(),jsonb_build_object('id',never_sent,'discarded',true));
 for delayed in select value from jsonb_array_elements(jsonb_build_array(
   discard_snapshot,
   discard_snapshot || jsonb_build_object('finished_at',now()),
   discard_snapshot || jsonb_build_object('id',never_sent)
 )) loop
   begin
     perform save_workout(auth.uid(),delayed);
     raise exception 'Volvió una sesión abandonada';
   exception when sqlstate 'PW002' then null;
   end;
 end loop;
 if exists(select 1 from workout_sessions where id in (other,never_sent))
   or exists(select 1 from workout_sets where session_id in (other,never_sent))
   or (select weight_kg from personal_records where member_id=auth.uid() and exercise_id=exercise)
     is distinct from 45::numeric then
   raise exception 'Abandonar no borró la sesión';end if;
end $$;
select pass('Las sesiones abiertas se corrigen y las cerradas o abandonadas resisten reintentos tardíos');
select * from finish();
rollback;
