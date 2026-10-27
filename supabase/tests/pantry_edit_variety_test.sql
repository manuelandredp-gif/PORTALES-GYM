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
 ids uuid[]; before_raw jsonb; after_raw jsonb; p jsonb; original_plan uuid; menus int;
begin
 perform complete_onboarding(auth.uid(),answers||'{"pantry":["arroz"]}'::jsonb);
 perform update_member_pantry(auth.uid(),'{}',false,auth_gym_id());
 if (select raw->'pantry' from onboarding_responses where member_id=auth.uid())<>'[]'::jsonb then
  raise exception 'No permite vaciar despensa heredada';end if;
 original_plan:=generate_recipe_plan(auth.uid());
 select array_agg(id order by id) into ids from food_library;
 select raw into before_raw from onboarding_responses where member_id=auth.uid();
 perform update_member_pantry(auth.uid(),ids,false,auth_gym_id());
 select raw into after_raw from onboarding_responses where member_id=auth.uid();
 if (after_raw-'pantry_food_ids'-'pantry_strict'-'pantry') is distinct from
    (before_raw-'pantry_food_ids'-'pantry_strict'-'pantry') then raise exception 'Se modificaron otras respuestas';end if;
 if jsonb_array_length(get_member_pantry(auth.uid())->'food_ids')<>cardinality(ids) then raise exception 'Despensa truncada';end if;
 if get_member_pantry(auth.uid())->>'gym_id' is distinct from auth_gym_id()::text then raise exception 'Falta alcance gimnasio';end if;
 p:=get_weekly_nutrition(auth.uid());
 select count(distinct (select jsonb_agg(m->'recipe'->>'id') from jsonb_array_elements(d->'meals') m))
 into menus from jsonb_array_elements(p->'week') d;
 if menus<5 then raise exception 'Menos de cinco menús distintos con el catálogo completo: %',menus;end if;
 perform update_member_pantry(auth.uid(),ids,false,auth_gym_id());
 if get_weekly_nutrition(auth.uid()) is distinct from p then raise exception 'Guardar sin cambios destruye semana';end if;
 begin perform update_member_pantry(auth.uid(),ids,false,'20000000-0000-0000-0000-000000000002');
  raise exception 'Aceptó otro gimnasio';exception when insufficient_privilege then null;end;
 begin perform update_member_pantry('10000000-0000-0000-0000-000000000002',ids,false);
  raise exception 'Aceptó otro socio';exception when insufficient_privilege then null;end;
 begin perform update_member_pantry(auth.uid(),array['00000000-0000-0000-0000-000000000001']::uuid[],false);
  raise exception 'Aceptó ingrediente inexistente';exception when invalid_parameter_value then null;end;
 begin perform update_member_pantry(auth.uid(),array[null]::uuid[],false);
  raise exception 'Aceptó ingrediente nulo';exception when invalid_parameter_value then null;end;
 begin perform update_member_pantry(auth.uid(),'{}',true);
  raise exception 'Aceptó despensa estricta vacía';exception when invalid_parameter_value then null;end;
 begin perform update_member_pantry(auth.uid(),array[ids[1]],true);
  raise exception 'Generó plan con un solo ingrediente';exception when invalid_parameter_value then null;end;
 if (select raw from onboarding_responses where member_id=auth.uid()) is distinct from after_raw then
  raise exception 'Fallo deja cambios parciales';end if;
 if get_weekly_nutrition(auth.uid()) is distinct from p then raise exception 'Fallo destruye plan previo';end if;
end $$;
select pass('Despensa completa, variedad semanal, guardado atómico, idempotencia y aislamiento');
select * from finish();
rollback;
