-- Datos sintéticos; no altera respuestas de socios reales.
begin;
create extension if not exists pgtap;
select plan(1);
create temporary table recipe_search_timing(operation text,elapsed_ms numeric) on commit drop;
grant select,insert on recipe_search_timing to authenticated;
insert into auth.users(id) values ('96000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values ('97000000-0000-0000-0000-000000000001','Prueba 250','test-250-recipes');
insert into profiles(id,gym_id,full_name) values
 ('96000000-0000-0000-0000-000000000001','97000000-0000-0000-0000-000000000001','Socio sintético');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('98000000-0000-0000-0000-000000000001','97000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('97000000-0000-0000-0000-000000000001','96000000-0000-0000-0000-000000000001',
 '98000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
select seed_basic_exercises('97000000-0000-0000-0000-000000000001');
-- Una receta de cero energía no debe provocar división por cero.
insert into food_library(id,source_code,name,food_group,kcal,protein_g,carbs_g,fat_g,
 source_name,source_url,retrieved_at,ingredient_reviewed,vegan,vegetarian)
 values ('99000000-0000-0000-0000-000000000001','ZERO-250','Agua de prueba','fixture',0,0,0,0,
 'fixture','https://example.test',current_date,true,true,true);
insert into recipe_library(id,slug,name,meal_types,servings,minutes,instructions,status)
 values ('99000000-0000-0000-0000-000000000002','zero-250','Receta cero de prueba',
 array['desayuno','almuerzo','snack','cena']::meal_type[],1,1,array['Fixture'],'published');
insert into recipe_ingredients(recipe_id,food_id,grams) values
 ('99000000-0000-0000-0000-000000000002','99000000-0000-0000-0000-000000000001',100);
set local role authenticated;
select set_config('request.jwt.claim.sub','96000000-0000-0000-0000-000000000001',true);
select accept_health_consent(auth.uid());
do $$
declare started timestamptz; daily jsonb; weekly jsonb; day_row jsonb; k numeric;
begin
 perform complete_onboarding(auth.uid(),'{"workflow_version":2,"goal":"grasa","weight_kg":84.5,"height_cm":172,"age":29,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"full_body","focus_zones":["piernas"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[],"training_schedule":{"1":"manana","3":"tarde","5":"noche"},"activity_factor":1.375}'::jsonb);
 started:=clock_timestamp();
 perform generate_recipe_plan(auth.uid());
 daily:=get_recipe_plan(auth.uid());weekly:=get_weekly_nutrition(auth.uid());
 insert into recipe_search_timing values ('Generar día y semana',round(extract(epoch from clock_timestamp()-started)*1000,2));
 if jsonb_array_length(daily->'meals')<>4 or jsonb_array_length(weekly->'week')<>7 then
 raise exception 'Catálogo grande no produce las cuatro comidas y siete días';end if;
 for day_row in select * from jsonb_array_elements(weekly->'week') loop
  select sum((m->'recipe'->>'kcal')::numeric*(m->>'portion_multiplier')::numeric) into k
  from jsonb_array_elements(day_row->'meals') m;
  if abs(k-1947.5)>1947.5*.05 then raise exception 'No conserva kcal: %',k;end if;
  if exists(select 1 from jsonb_array_elements(day_row->'meals') m
   where m->'recipe'->>'id'='99000000-0000-0000-0000-000000000002') then
   raise exception 'Se seleccionó una receta de energía cero';end if;
 end loop;
end $$;
select pass('Catálogo grande: día/semana, kcal y descarte de energía cero');
select * from finish();
select * from recipe_search_timing;
rollback;
