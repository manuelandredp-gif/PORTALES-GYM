"""Reuse isolated member fixture, add pantry edit and diversity regression checks."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
fixture=(root/'supabase/tests/visual_nutrition_v2_test.sql').read_text(encoding='utf-8').split('do $$')[0]
checks=r'''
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
'''
(root/'supabase/tests/pantry_edit_variety_test.sql').write_text(fixture+checks,encoding='utf-8')
