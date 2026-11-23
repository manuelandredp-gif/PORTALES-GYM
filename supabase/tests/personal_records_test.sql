-- Ejecutar en una base de pruebas recién migrada; los datos se revierten.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('11000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values ('21000000-0000-0000-0000-000000000001','Récords','test-records');
insert into profiles(id,gym_id,full_name) values
 ('11000000-0000-0000-0000-000000000001','21000000-0000-0000-0000-000000000001','Socio récords');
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
declare r uuid; day_id uuid; exercise uuid; sid uuid:=gen_random_uuid();
 set_row jsonb:=jsonb_build_object('reps',10,'rpe','Justo','done_at',now());
begin
 r:=generate_basic_routine(auth.uid());
 select id into day_id from routine_days where routine_id=r order by day_index limit 1;
 select exercise_id into exercise from routine_items where routine_day_id=day_id limit 1;
 -- Un calentamiento más pesado que la serie de trabajo no debe ser récord.
 perform save_workout(auth.uid(),jsonb_build_object('id',sid,'routine_day_id',day_id,
   'started_at',now()-interval '1 minute','sets',jsonb_build_array(
   set_row||jsonb_build_object('id',gen_random_uuid(),'exercise_id',exercise,'set_number',1,'weight_kg',60,'set_kind','warmup'),
   set_row||jsonb_build_object('id',gen_random_uuid(),'exercise_id',exercise,'set_number',2,'weight_kg',40,'set_kind','work'))));
 if (select weight_kg from personal_records where member_id=auth.uid() and exercise_id=exercise) is distinct from 40 then
   raise exception 'El calentamiento cuenta como récord';end if;
end $$;
select pass('Los récords personales ignoran las series de calentamiento');
select * from finish();
rollback;
