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
declare answers jsonb:='{"workflow_version":2,"goal":"grasa","weight_kg":84.5,"height_cm":172,"age":29,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"full_body","focus_zones":["piernas"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":["nueces"],"training_schedule":{"1":"manana","3":"tarde","5":"noche"},"activity_factor":1.375}';
 p jsonb;plan_id uuid;meal_key text;recipe uuid;food uuid;nut uuid;unreviewed uuid;items jsonb;rows jsonb;too_many jsonb;
 monday date:=current_date-extract(isodow from current_date)::int+1;
begin
 perform complete_onboarding(auth.uid(),answers);
 plan_id:=generate_recipe_plan(auth.uid());p:=get_weekly_nutrition(auth.uid());
 meal_key:=p->'week'->0->'meals'->0->>'id';recipe:=(p->'week'->0->'meals'->0->'recipe'->>'id')::uuid;
 select (x->>'id')::uuid into food from jsonb_array_elements(get_recipe_extra_foods(auth.uid())) x
  where x->>'name' ilike '%aceite%' limit 1;
 select id into nut from food_library where ingredient_reviewed and allergens&&array['nueces'] limit 1;
 select id into unreviewed from food_library where not ingredient_reviewed limit 1;
 if food is null or nut is null or unreviewed is null then raise exception 'Faltan casos de prueba';end if;
 if exists(select 1 from jsonb_array_elements(get_recipe_extra_foods(auth.uid())) x join food_library f on f.id=(x->>'id')::uuid
  where not f.ingredient_reviewed or f.allergens&&array['nueces']) then raise exception 'Catálogo extra incompatible';end if;
 items:=jsonb_build_array(jsonb_build_object('food_id',food,'grams',12.34,'kcal',1));
 rows:=set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,items);
 if rows is distinct from get_member_meal_extras(auth.uid(),monday) then raise exception 'Respuesta del guardado incompleta';end if;
 if jsonb_array_length(rows)<>1 or (rows->0->>'grams')::numeric<>12.34 then raise exception 'Cantidad no guardada';end if;
 if (rows->0->'food'->>'kcal')::numeric<>(select kcal from food_library where id=food) then raise exception 'Confía kcal del cliente';end if;
 if (rows->0->>'kcal')::numeric<>(select round(kcal*12.34/100,2) from food_library where id=food) then raise exception 'Cálculo de aporte incorrecto';end if;
 perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,items);
 if get_member_meal_extras(auth.uid(),monday) is distinct from rows then raise exception 'Guardado no idempotente';end if;
 if jsonb_array_length(get_member_meal_extras(auth.uid(),monday+7))<>0 then raise exception 'Mezcla semanas';end if;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,items||items);
  raise exception 'Duplica ingredientes';exception when invalid_parameter_value then null;end;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,jsonb_build_array(jsonb_build_object('food_id',food,'grams',2.001)));
  raise exception 'Aceptó precisión oculta';exception when invalid_parameter_value then null;end;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,jsonb_build_array(jsonb_build_object('food_id',food,'grams',0)));
  raise exception 'Aceptó cero gramos';exception when invalid_parameter_value then null;end;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,jsonb_build_array(jsonb_build_object('food_id',food,'grams','25')));
  raise exception 'Aceptó gramos como texto';exception when invalid_parameter_value then null;end;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,jsonb_build_array(jsonb_build_object('food_id',nut,'grams',20)));
  raise exception 'Aceptó alérgeno';exception when invalid_parameter_value then null;end;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,jsonb_build_array(jsonb_build_object('food_id',unreviewed,'grams',20)));
  raise exception 'Aceptó ingrediente sin revisar';exception when invalid_parameter_value then null;end;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday+1,meal_key,recipe,items);
  raise exception 'Aceptó comida de otro día';exception when invalid_parameter_value then null;end;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,'00000000-0000-0000-0000-000000000001',items);
  raise exception 'Aceptó receta cambiada';exception when invalid_parameter_value then null;end;
 begin perform set_member_meal_extras(auth.uid(),'00000000-0000-0000-0000-000000000001',monday,meal_key,recipe,items);
  raise exception 'Aceptó plan cambiado';exception when invalid_parameter_value then null;end;
 begin perform get_member_meal_extras('10000000-0000-0000-0000-000000000002',monday);
  raise exception 'Leyó otro socio';exception when insufficient_privilege then null;end;
 begin insert into member_meal_extras(member_id,gym_id,plan_id,meal_date,meal_key,recipe_id,food_id,grams)
  values(auth.uid(),auth_gym_id(),plan_id,monday,meal_key,recipe,food,100);
  raise exception 'Escritura directa';exception when insufficient_privilege then null;end;
 select jsonb_agg(jsonb_build_object('food_id',x->>'id','grams',10)) into too_many
  from (select x from jsonb_array_elements(get_recipe_extra_foods(auth.uid())) x limit 21) t;
 begin perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,too_many);
  raise exception 'Aceptó más de veinte';exception when invalid_parameter_value then null;end;
 if get_member_meal_extras(auth.uid(),monday) is distinct from rows then raise exception 'Fallo deja cambios parciales';end if;
 if get_weekly_nutrition(auth.uid()) is distinct from p then raise exception 'Cambió plantilla automática';end if;
 perform set_member_meal_extras(auth.uid(),plan_id,monday,meal_key,recipe,'[]');
 if jsonb_array_length(get_member_meal_extras(auth.uid(),monday))<>0 then raise exception 'No puede quitar extras';end if;
end $$;
select pass('Extras por fecha y comida, hechos del servidor, alergias, precisión, atomicidad e identidad');
select * from finish();
rollback;
