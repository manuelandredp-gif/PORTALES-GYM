-- Validación rápida de la semana guardada (20261123000300). Necesita el catálogo
-- de recetas cargado (corrida completa de scripts/check_database.mjs).
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('12000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values ('22000000-0000-0000-0000-000000000001','Caché semana','test-weekly-cache');
insert into profiles(id,gym_id,full_name) values
 ('12000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','Socio semana');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('32000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('22000000-0000-0000-0000-000000000001','12000000-0000-0000-0000-000000000001',
 '32000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
set local role authenticated;
select set_config('request.jwt.claim.sub','12000000-0000-0000-0000-000000000001',true);
select accept_health_consent(auth.uid());
select complete_onboarding(auth.uid(),'{"goal":"grasa","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"full_body","focus_zones":["piernas"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[],"pantry":[],"training_schedule":{"1":"manana","3":"manana","5":"manana"}}'::jsonb);
select generate_recipe_plan(auth.uid());
reset role;
do $$declare m uuid:='12000000-0000-0000-0000-000000000001'; week jsonb; again jsonb; recipe uuid;
begin
 week:=get_weekly_nutrition(m)->'week';
 if jsonb_array_length(week)<>7 then raise exception 'No se armó la semana';end if;
 if not weekly_nutrition_cache_valid(m,week) then raise exception 'Semana recién armada marcada como inválida';end if;
 again:=get_weekly_nutrition(m)->'week';
 if again is distinct from week then raise exception 'La segunda lectura no reutilizó la semana guardada';end if;
 if weekly_nutrition_cache_valid(m,jsonb_set(week,'{0,variety_version}','1')) then raise exception 'Acepta una versión antigua';end if;
 recipe:=(week->0->'meals'->1->'recipe'->>'id')::uuid;
 insert into gym_recipe_settings(gym_id,recipe_id,enabled) values('22000000-0000-0000-0000-000000000001',recipe,false);
 if weekly_nutrition_cache_valid(m,week) then raise exception 'Acepta una receta desactivada por el gimnasio';end if;
 if exists(select 1 from jsonb_array_elements(get_weekly_nutrition(m)->'week') d cross join jsonb_array_elements(d->'meals') x
   where (x->'recipe'->>'id')::uuid=recipe) then raise exception 'Sirve la receta desactivada';end if;
end $$;
select pass('La semana guardada se reutiliza y se invalida por versión o receta desactivada');
select * from finish();
rollback;
