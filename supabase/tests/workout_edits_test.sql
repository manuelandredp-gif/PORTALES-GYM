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
 a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); session jsonb;
 set_row jsonb:=jsonb_build_object('reps',10,'rpe','Justo','done_at',now(),'set_kind','work');
begin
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
 -- Terminada, ya no se reescriben ni borran series.
 perform save_workout(auth.uid(),session||jsonb_build_object('finished_at',now(),'sets',jsonb_build_array(
   set_row||jsonb_build_object('id',a,'exercise_id',exercise,'set_number',1,'weight_kg',40))));
 perform save_workout(auth.uid(),session||jsonb_build_object('finished_at',now(),'sets','[]'::jsonb));
 perform save_workout(auth.uid(),session||jsonb_build_object('discarded',true));
 if not exists(select 1 from workout_sets where id=a and weight_kg=40) then
   raise exception 'Una sesión terminada perdió series';end if;
 -- Abandonar una sesión en curso la borra con sus series y su récord.
 perform save_workout(auth.uid(),jsonb_build_object('id',other,'routine_day_id',day_id,
   'started_at',now()-interval '1 minute','sets',jsonb_build_array(
   set_row||jsonb_build_object('id',gen_random_uuid(),'exercise_id',exercise,'set_number',1,'weight_kg',90))));
 perform save_workout(auth.uid(),jsonb_build_object('id',other,'discarded',true));
 if exists(select 1 from workout_sessions where id=other)
   or (select weight_kg from personal_records where member_id=auth.uid() and exercise_id=exercise) <> 40 then
   raise exception 'Abandonar no borró la sesión';end if;
 -- Abandonar algo que nunca llegó al servidor no falla.
 perform save_workout(auth.uid(),jsonb_build_object('id',gen_random_uuid(),'discarded',true));
end $$;
select pass('Se corrigen, borran y abandonan series de una sesión en curso; una terminada no cambia');
select * from finish();
rollback;
