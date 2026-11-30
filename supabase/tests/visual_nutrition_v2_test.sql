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
do $$
declare answers jsonb:='{"workflow_version":2,"goal":"grasa","weight_kg":84.5,"height_cm":172,"age":29,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"full_body","focus_zones":["piernas"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[],"training_schedule":{"1":"manana","3":"tarde","5":"noche"},"activity_factor":1.375}';
 t jsonb; p jsonb; day_row jsonb; recovery_meal jsonb; k numeric; train_min numeric; rest_max numeric; count_weights int; today date:=(now() at time zone 'America/Lima')::date;
begin
 begin perform complete_onboarding(auth.uid(),answers||'{"days_per_week":2}'::jsonb);
 raise exception 'Aceptó calendario incompleto';exception when invalid_parameter_value then null;end;
 perform complete_onboarding(auth.uid(),answers);
 t:=nutrition_targets(auth.uid());
 if (t->>'kcal')::numeric<>1947.5 or (t->>'bmr')::numeric<>1780 or
   (t->>'protein_g')::numeric<>169 or abs((t->>'fat_g')::numeric-54.0972222)>1e-6 or
   abs((t->>'carbs_g')::numeric-196.15625)>1e-6 then raise exception 'Desacuerdo con cálculo Dart/manual %',t;end if;
 perform generate_recipe_plan(auth.uid());p:=get_weekly_nutrition(auth.uid());
 if jsonb_array_length(p->'week')<>7 then raise exception 'No hay siete días';end if;
 for day_row in select * from jsonb_array_elements(p->'week') loop
  select sum((m->'recipe'->>'kcal')::numeric*(m->>'portion_multiplier')::numeric) into k from jsonb_array_elements(day_row->'meals') m;
  if abs(k-1947.5)/1947.5>.05 then raise exception 'Día fuera de tolerancia %',k;end if;
  if (day_row->>'training')::boolean then
    select value into recovery_meal from jsonb_array_elements(day_row->'meals') where value->>'type'='snack';
    if (recovery_meal->'recipe'->>'protein_g')::numeric*(recovery_meal->>'portion_multiplier')::numeric<=0 or
      (recovery_meal->'recipe'->>'carbs_g')::numeric*(recovery_meal->>'portion_multiplier')::numeric<=0 then raise exception 'Recuperación insuficiente';end if;
  end if;
 end loop;
 select min(c) into train_min from (select sum((m->'recipe'->>'carbs_g')::numeric*(m->>'portion_multiplier')::numeric) c
 from jsonb_array_elements(p->'week') d cross join jsonb_array_elements(d->'meals') m where (d->>'training')::boolean group by d->>'weekday') x;
 select max(c) into rest_max from (select sum((m->'recipe'->>'carbs_g')::numeric*(m->>'portion_multiplier')::numeric) c
 from jsonb_array_elements(p->'week') d cross join jsonb_array_elements(d->'meals') m where not (d->>'training')::boolean group by d->>'weekday') x;
 if rest_max>=train_min then raise exception 'Descanso no tiene menos carbohidratos';end if;
 if get_weekly_nutrition(auth.uid()) is distinct from p then raise exception 'Cache semanal inestable';end if;
 perform substitute_weekly_recipe(auth.uid(),'1:1',(p->'week'->0->'meals'->0->'recipe'->>'id')::uuid);
 begin perform get_weekly_nutrition('10000000-0000-0000-0000-000000000002');raise exception 'Lectura cruzada';exception when insufficient_privilege then null;end;
 perform record_member_weight(auth.uid(),today,85);
 if (nutrition_targets(auth.uid())->>'kcal')::numeric<>1954.375 then raise exception 'Peso no recalcula';end if;
 perform record_member_weight(auth.uid(),today,85);
 select count(*) into count_weights from member_weight_history where member_id=auth.uid();
 if count_weights<>1 then raise exception 'Peso duplicado';end if;
 begin perform record_member_weight(auth.uid(),today+1,85);raise exception 'Peso futuro';exception when invalid_parameter_value then null;end;
 begin insert into member_weight_history(gym_id,member_id,measured_on,weight_kg) values(auth_gym_id(),auth.uid(),today-1,85);
 raise exception 'Escritura directa';exception when insufficient_privilege then null;end;
 perform complete_onboarding(auth.uid(),answers||'{"pantry_strict":true,"pantry_food_ids":[]}'::jsonb);
 if exists(select 1 from recommend_recipes(auth.uid(),'almuerzo')) then raise exception 'Despensa estricta ignorada';end if;
 begin perform generate_recipe_plan(auth.uid());raise exception 'Generó con despensa vacía';exception when invalid_parameter_value then null;end;
end $$;
select pass('Cálculos exactos, semana, descanso, recuperación, peso, despensa y aislamiento');
select * from finish();
rollback;
