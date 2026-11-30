begin;
create extension if not exists pgtap;
select plan(1);

insert into auth.users(id) values ('d9800000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug,timezone)
 values ('d9800000-0000-0000-0000-000000000002','Prueba de fechas','prueba-fechas','America/Lima');
insert into profiles(id,gym_id,full_name)
 values ('d9800000-0000-0000-0000-000000000001','d9800000-0000-0000-0000-000000000002','Socio de prueba');
insert into membership_plans(id,gym_id,name,duration_days)
 values ('d9800000-0000-0000-0000-000000000003','d9800000-0000-0000-0000-000000000002','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on)
 values ('d9800000-0000-0000-0000-000000000002','d9800000-0000-0000-0000-000000000001',
 'd9800000-0000-0000-0000-000000000003',current_date-2,current_date+30);
insert into food_library(id,source_code,name,food_group,kcal,protein_g,carbs_g,fat_g,source_name,source_url,retrieved_at,ingredient_reviewed)
 values ('d9800000-0000-0000-0000-000000000004','fixture-fecha','Alimento synthetic','Test',200,10,25,6,'Fixture','https://example.invalid',current_date,true),
 ('d9800000-0000-0000-0000-000000000009','fixture-carbohidratos','Alimento synthetic alto en fibra','Test',200,10,60,6,'Fixture','https://example.invalid',current_date,true);
insert into recipe_library(id,slug,name,meal_types,servings,minutes,instructions,status)
 values ('d9800000-0000-0000-0000-000000000005','fixture-base-fecha','Plato base',array['desayuno','almuerzo','snack','cena']::meal_type[],1,10,array['Prueba'],'published'),
 ('d9800000-0000-0000-0000-000000000006','fixture-alt-fecha','Plato alterno',array['desayuno','almuerzo','snack','cena']::meal_type[],1,10,array['Prueba'],'published');
insert into recipe_ingredients(recipe_id,food_id,grams)
 values ('d9800000-0000-0000-0000-000000000005','d9800000-0000-0000-0000-000000000004',100),
 ('d9800000-0000-0000-0000-000000000006','d9800000-0000-0000-0000-000000000009',100);
insert into onboarding_responses(member_id,gym_id,goal,weight_kg,height_cm,age,level,days_per_week,train_mode,focus_zones,diet_mode,raw)
 values ('d9800000-0000-0000-0000-000000000001','d9800000-0000-0000-0000-000000000002','mantener',
 80,180,30,'principiante',3,'full_body',array['pecho']::body_zone[],'omnivora',
 '{"goal":"mantener","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","activity_factor":1.375,"diet_mode":"omnivora"}');
select set_config('request.jwt.claim.sub','d9800000-0000-0000-0000-000000000001',true);

do $$
declare
  p constant uuid := 'd9800000-0000-0000-0000-000000000007';
  m constant uuid := 'd9800000-0000-0000-0000-000000000008';
  old_recipe constant uuid := 'd9800000-0000-0000-0000-000000000005';
  new_recipe constant uuid := 'd9800000-0000-0000-0000-000000000006';
  g constant uuid := 'd9800000-0000-0000-0000-000000000002';
  monday date := date_trunc('week', statement_timestamp() at time zone 'America/Lima')::date;
  t jsonb := nutrition_targets(auth.uid());
  days jsonb;
  first_choice uuid[];
begin
  first_choice := choose_recipe_ids(auth.uid(),'{"kcal":400,"protein_g":20,"fat_g":12,"carbs_g":40}');
  if array_length(first_choice, 1) is distinct from 4 or
     first_choice is distinct from choose_recipe_ids(auth.uid(),
       '{"kcal":400,"protein_g":20,"fat_g":12,"carbs_g":120}') then
    raise exception 'La selección comparó carbohidratos totales con la meta energética';
  end if;
  first_choice := choose_recipe_ids(auth.uid(),jsonb_build_object(
    'kcal',400,'protein_g',20,'fat_g',12,'avoid_ids',jsonb_build_array(old_recipe)
  ));
  if array_length(first_choice, 1) is distinct from 4 or old_recipe = any(first_choice) then
    raise exception 'La selección normal repitió una receta excluida';
  end if;
  insert into nutrition_plans(id,gym_id,member_id,kcal_target,protein_g,carbs_g,fat_g,water_ml,
    source,policy_id,policy_version,calculation,onboarding_fingerprint)
  select p,g,auth.uid(),(t->>'kcal')::numeric,(t->>'protein_g')::numeric,(t->>'carbs_g')::numeric,
    (t->>'fat_g')::numeric,3000,'plantilla',t->>'policy_id',(t->>'policy_version')::int,t,md5(raw::text)
    from onboarding_responses where member_id=auth.uid();
  insert into meals(id,gym_id,plan_id,type,"order",recipe_id,portion_multiplier)
    values(m,g,p,'desayuno',1,old_recipe,1);

  set local role authenticated;
  begin
    perform substitute_current_plan_recipe(auth.uid(),p,monday-7,m::text,old_recipe,new_recipe);
    raise exception 'Permitió la semana pasada';
  exception when invalid_parameter_value then null; end;
  begin
    perform substitute_current_plan_recipe(auth.uid(),p,monday+7,m::text,old_recipe,new_recipe);
    raise exception 'Permitió la próxima semana';
  exception when invalid_parameter_value then null; end;
  begin
    perform substitute_current_plan_recipe(auth.uid(),m,monday,m::text,old_recipe,new_recipe);
    raise exception 'Permitió una versión de plan distinta';
  exception when invalid_parameter_value then null; end;
  begin
    perform substitute_current_plan_recipe(auth.uid(),p,monday,m::text,new_recipe,old_recipe);
    raise exception 'Permitió una edición obsoleta';
  exception when invalid_parameter_value then null; end;
  perform substitute_current_plan_recipe(auth.uid(),p,monday,m::text,old_recipe,new_recipe);
  reset role;
  if (select recipe_id from meals where id=m) is distinct from new_recipe then
    raise exception 'No cambió el plan diario vigente';
  end if;

  update onboarding_responses set raw=raw||'{"training_schedule":{"1":"manana"}}' where member_id=auth.uid();
  update nutrition_plans set onboarding_fingerprint=(select md5(raw::text) from onboarding_responses where member_id=auth.uid()) where id=p;
  select jsonb_build_array(jsonb_build_object(
    'variety_version',public.weekly_nutrition_version(),
    'catalog_version',(select version from nutrition_catalog_state where id),
    'gym_recipe_settings_version',1,
    'weekday',1,
    'training',true,
    'meals',jsonb_build_array(jsonb_build_object(
      'id','1:1','type','desayuno','portion_multiplier',1,'recipe',recipe_with_ingredients(old_recipe)
    ))
  )) into days;
  insert into weekly_nutrition(member_id,gym_id,base_plan,days) values(auth.uid(),g,p,days);

  set local role authenticated;
  begin
    perform substitute_current_plan_recipe(auth.uid(),p,monday+1,'1:1',old_recipe,new_recipe);
    raise exception 'Permitió editar el lunes desde el martes';
  exception when invalid_parameter_value then null; end;
  perform substitute_current_plan_recipe(auth.uid(),p,monday,'1:1',old_recipe,new_recipe);
  reset role;
  if (select w.days #>> '{0,meals,0,recipe,id}' from weekly_nutrition w where w.member_id=auth.uid())
       is distinct from new_recipe::text then
    raise exception 'No cambió la receta del día válido en la semana vigente';
  end if;
end $$;
select pass('fecha, plan y receta vigentes antes de sustituir');
select * from finish();
rollback;
