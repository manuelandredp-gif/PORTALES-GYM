-- Datos artificiales de prueba, nunca se publican como recetas nutricionales.
begin;
create extension if not exists pgtap;
select plan(1);
insert into gyms(id,name,slug) values('22000000-0000-0000-0000-000000000001','Despensa','pantry-test');
insert into auth.users(id) values('12000000-0000-0000-0000-000000000001');
insert into profiles(id,gym_id,full_name) values('12000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','Prueba');
insert into membership_plans(id,gym_id,name,duration_days) values('32000000-0000-0000-0000-000000000001','22000000-0000-0000-0000-000000000001','Mes',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('22000000-0000-0000-0000-000000000001','12000000-0000-0000-0000-000000000001','32000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
insert into food_library(id,source_code,name,food_group,kcal,protein_g,carbs_g,fat_g,source_name,source_url,retrieved_at,ingredient_reviewed,allergens) values
 ('62000000-0000-0000-0000-000000000001','TEST-ALPHA','Ingrediente alpha','prueba',500,30,60,10,'fixture','https://test.example',current_date,true,'{}'),
 ('62000000-0000-0000-0000-000000000002','TEST-BETA','Ingrediente beta','prueba',500,30,60,10,'fixture','https://test.example',current_date,true,'{}'),
 ('62000000-0000-0000-0000-000000000003','TEST-NUT','Ingrediente beta alérgeno','prueba',500,30,60,10,'fixture','https://test.example',current_date,true,array['nueces']);
insert into recipe_library(id,slug,name,meal_types,servings,minutes,instructions,status) values
 ('72000000-0000-0000-0000-000000000001','test-alpha','Alpha',array['desayuno','almuerzo','snack','cena']::meal_type[],1,5,array['Fixture'],'published'),
 ('72000000-0000-0000-0000-000000000002','test-beta','Beta',array['desayuno','almuerzo','snack','cena']::meal_type[],1,5,array['Fixture'],'published'),
 ('72000000-0000-0000-0000-000000000003','test-nut','Alérgeno',array['desayuno','almuerzo','snack','cena']::meal_type[],1,1,array['Fixture'],'published');
insert into recipe_ingredients(recipe_id,food_id,grams) values
 ('72000000-0000-0000-0000-000000000001','62000000-0000-0000-0000-000000000001',100),
 ('72000000-0000-0000-0000-000000000002','62000000-0000-0000-0000-000000000002',100),
 ('72000000-0000-0000-0000-000000000003','62000000-0000-0000-0000-000000000003',100);
insert into gym_recipe_settings(gym_id,recipe_id,enabled)
 select '22000000-0000-0000-0000-000000000001',id,false from recipe_library
 where id not in ('72000000-0000-0000-0000-000000000001','72000000-0000-0000-0000-000000000002','72000000-0000-0000-0000-000000000003');
do $$
declare raw jsonb; a uuid[]; b uuid[]; t jsonb;
begin
 perform set_config('request.jwt.claim.sub','12000000-0000-0000-0000-000000000001',true);
 perform accept_health_consent(auth.uid());
 raw:='{"goal":"mantener","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"full_body","focus_zones":["piernas"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":["nueces"],"pantry":["alpha"]}'::jsonb;
 perform complete_onboarding(auth.uid(),raw);
 t:=nutrition_targets(auth.uid());
 a:=choose_recipe_ids(auth.uid(),t);
 perform complete_onboarding(auth.uid(),jsonb_set(raw,'{pantry}','["beta"]'::jsonb));
 b:=choose_recipe_ids(auth.uid(),nutrition_targets(auth.uid()));
 if cardinality(a)<>4 or cardinality(b)<>4 or a=b then raise exception 'Despensa no cambia selección';end if;
 if (select count(*) from unnest(a) id where id='72000000-0000-0000-0000-000000000001')<3
   or (select count(*) from unnest(b) id where id='72000000-0000-0000-0000-000000000002')<3 then
   raise exception 'No favorece ingredientes disponibles';end if;
 if '72000000-0000-0000-0000-000000000003'::uuid=any(a)
   or '72000000-0000-0000-0000-000000000003'::uuid=any(b) then raise exception 'Preferencia ignora alergias';end if;
 if pantry_hits(a[1],array[' ','%'])<>0 then raise exception 'Término vacío o comodín coincide';end if;
end $$;
select pass('Despensa cambia selección a igual composición sin permitir alérgenos');
select finish();
rollback;
