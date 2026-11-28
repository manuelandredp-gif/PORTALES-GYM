-- Ejecutar en una base de pruebas recién migrada; los datos se revierten.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('10000000-0000-0000-0000-000000000001'),('10000000-0000-0000-0000-000000000002');
insert into gyms(id,name,slug) values
 ('20000000-0000-0000-0000-000000000001','Prueba A','test-a'),
 ('20000000-0000-0000-0000-000000000002','Prueba B','test-b');
insert into profiles(id,gym_id,full_name) values
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','Socio A'),
 ('10000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','Socio B');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001',
 '30000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
select seed_basic_exercises('20000000-0000-0000-0000-000000000001');
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000001',true);
select accept_health_consent(auth.uid());
select complete_onboarding(auth.uid(),'{"goal":"grasa","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"cuerpo_completo","focus_zones":["piernas","pecho"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[],"pantry":[]}'::jsonb);
do $$
declare t jsonb; p jsonb; replacement uuid; meal uuid; before_kcal numeric; after_kcal numeric;
 r uuid; day_id uuid; exercise uuid; payload jsonb; sid uuid:=gen_random_uuid();
begin
 t:=nutrition_targets(auth.uid());
 if (t->>'bmr')::numeric is distinct from 1780 or (t->>'kcal')::numeric is distinct from 1947.5 then raise exception 'Fórmula incorrecta: %',t; end if;
 perform generate_recipe_plan(auth.uid());
 p:=get_recipe_plan(auth.uid());
 if jsonb_array_length(p->'meals') is distinct from 4 then raise exception 'Faltan comidas'; end if;
 select sum((v->'recipe'->>'kcal')::numeric*(v->>'portion_multiplier')::numeric) into before_kcal
 from jsonb_array_elements(p->'meals') v;
 if before_kcal is null or abs(before_kcal-1947.5)>1 then raise exception 'Las porciones no suman las kcal: %',before_kcal; end if;
 meal:=(p->'meals'->0->>'id')::uuid;
 select id into replacement from recommend_recipes(auth.uid(),'desayuno')
 where id<>(p->'meals'->0->>'recipe_id')::uuid order by kcal desc limit 1;
 perform substitute_recipe(auth.uid(),meal,replacement);
 p:=get_recipe_plan(auth.uid());
 select sum((v->'recipe'->>'kcal')::numeric*(v->>'portion_multiplier')::numeric) into after_kcal
 from jsonb_array_elements(p->'meals') v;
 if after_kcal is null or abs(before_kcal-after_kcal)>1 then raise exception 'Sustitución altera presupuesto'; end if;
 begin
   perform get_recipe_plan('10000000-0000-0000-0000-000000000002');
   raise exception 'Acceso cruzado permitido';
 exception when insufficient_privilege then null; end;
 if exists(select 1 from profiles where id='10000000-0000-0000-0000-000000000002') then raise exception 'RLS filtra mal'; end if;
 begin
   update profiles set onboarding_done=false where id=auth.uid();
   raise exception 'Cambio de estado directo permitido';
 exception when insufficient_privilege then null; end;
 r:=generate_basic_routine(auth.uid());
 if generate_basic_routine(auth.uid())<>r then raise exception 'Reintento duplica rutina';end if;
 if jsonb_array_length(get_my_routine(auth.uid())->'routine_days') is distinct from 3 then raise exception 'Lectura de rutina incorrecta';end if;
 select id into day_id from routine_days where routine_id=r order by day_index limit 1;
 select exercise_id into exercise from routine_items where routine_day_id=day_id limit 1;
 payload:=jsonb_build_object('id',sid,'routine_day_id',day_id,'started_at',now()-interval '1 minute',
   'finished_at',now(),'sets',jsonb_build_array(jsonb_build_object('id',gen_random_uuid(),
   'exercise_id',exercise,'set_number',1,'reps',10,'weight_kg',12.5,'done_at',now())));
 perform save_workout(auth.uid(),payload);perform save_workout(auth.uid(),payload);
 if (select count(*) from workout_sets where session_id=sid)<>1 then raise exception 'Se duplicó una serie';end if;
 if not exists(select 1 from personal_records where member_id=auth.uid() and exercise_id=exercise and weight_kg=12.5) then
   raise exception 'No se calculó el récord';end if;
 perform check_in(auth.uid(),'test-a');
 -- Un reintento inmediato (red lenta) devuelve la misma entrada, sin duplicarla.
 perform check_in(auth.uid(),'test-a');
 if (select count(*) from check_ins where member_id=auth.uid())<>1 then raise exception 'El reintento duplicó la entrada';end if;
 reset role;
 update check_ins set checked_in_at=checked_in_at-interval '30 minutes' where member_id=auth.uid();
 set local role authenticated;
 begin perform check_in(auth.uid(),'test-a');raise exception 'Entrada duplicada en menos de 3 h';
 exception when invalid_parameter_value then null;end;
 begin perform check_in(auth.uid(),'test-b');raise exception 'Entrada a gym ajeno';
 exception when insufficient_privilege then null;end;
 begin insert into check_ins(gym_id,member_id) values(auth_gym_id(),auth.uid());raise exception 'Insert directo de entrada';
 exception when insufficient_privilege then null;end;
end $$;
select complete_onboarding(auth.uid(),'{"goal":"mantener","weight_kg":65,"height_cm":170,"age":26,"sex":"femenino","level":"principiante","days_per_week":3,"train_mode":"cuerpo_completo","focus_zones":["piernas"],"diet_mode":"vegana","allergies_confirmed":true,"allergens":["mani","nueces"],"pantry":[]}'::jsonb);
do $$ begin
 if exists(select 1 from recommend_recipes(auth.uid(),'almuerzo') where not vegan) then raise exception 'Filtro vegano incorrecto'; end if;
 if exists(select 1 from recommend_recipes(auth.uid(),'desayuno') n join recipe_ingredients ri on ri.recipe_id=n.id
   join food_library f on f.id=ri.food_id where f.allergens && array['mani','nueces']) then raise exception 'Alergeno no excluido'; end if;
 perform generate_recipe_plan(auth.uid());
end $$;
select complete_onboarding(auth.uid(),'{"goal":"grasa","weight_kg":60,"height_cm":165,"age":16,"sex":"femenino","level":"principiante","days_per_week":2,"train_mode":"cuerpo_completo","focus_zones":["piernas"],"diet_mode":"omnivora","allergies_confirmed":true}'::jsonb);
do $$ begin
 if (nutrition_targets(auth.uid())->>'requires_professional')::boolean is distinct from true then raise exception 'Menor recibe déficit automático'; end if;
 if get_recipe_plan(auth.uid()) is not null then raise exception 'Se muestra un plan previo incompatible';end if;
 if get_my_routine(auth.uid()) is not null then raise exception 'Se muestra una rutina previa incompatible';end if;
 begin
   perform generate_recipe_plan(auth.uid());
   raise exception 'Plan automático para menor';
 exception when invalid_parameter_value then null; end;
end $$;
select pass('Flujo de miembro/nutrición, alérgenos, acceso y asistencia verificados');
select * from finish();
rollback;
