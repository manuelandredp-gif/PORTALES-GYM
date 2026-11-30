begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values('8c000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values('8c000000-0000-0000-0000-000000000002','Nutri test','base-nutri-test');
insert into profiles(id,gym_id,full_name) values('8c000000-0000-0000-0000-000000000001','8c000000-0000-0000-0000-000000000002','Socio test');
insert into onboarding_responses(member_id,gym_id,goal,weight_kg,height_cm,age,level,days_per_week,train_mode,focus_zones,diet_mode,raw)
 values('8c000000-0000-0000-0000-000000000001','8c000000-0000-0000-0000-000000000002','grasa',80,180,30,'principiante',3,'full_body',array['pecho']::body_zone[],'omnivora',
 '{"goal":"grasa","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","activity_factor":1.375}'::jsonb);
do $$ declare target jsonb; goal_name text;
begin
 perform set_config('request.jwt.claim.sub','8c000000-0000-0000-0000-000000000001',true);
 target:=nutrition_targets(auth.uid());
 if (target->>'kcal')::numeric<>1947.5 or (target->>'protein_g')::numeric<>160 then
   raise exception 'Cambió la aritmética base';end if;
 update onboarding_responses set raw=raw||'{"activity_choice_required":true}'::jsonb where member_id=auth.uid();
 begin
   perform nutrition_targets(auth.uid());raise exception 'Permitió actividad no confirmada';
 exception when invalid_parameter_value then null;end;
 update onboarding_responses set raw=raw||'{"activity_manual":true}'::jsonb where member_id=auth.uid();
 if (nutrition_targets(auth.uid())->>'requires_professional')::boolean then raise exception 'No acepta actividad confirmada';end if;
 -- Peso normal (IMC 23) para provocar el conflicto de energía sin caer en "bajo peso".
 update onboarding_responses set raw=raw||'{"weight_kg":52,"height_cm":150,"age":65,"sex":"femenino","activity_factor":1.2}'::jsonb where member_id=auth.uid();
 target:=nutrition_targets(auth.uid());
 if target->>'reason' is distinct from 'goal_energy_conflict' or target->>'requires_professional'<>'true' then
   raise exception 'Presenta superávit como déficit';end if;
 for goal_name in select unnest(array['mantener','salud','tonificar','rendimiento','musculo']) loop
   update onboarding_responses set raw=raw||jsonb_build_object('goal',goal_name) where member_id=auth.uid();
   target:=nutrition_targets(auth.uid());
   if target->>'reason' is distinct from 'goal_energy_conflict' or target ? 'kcal' then
     raise exception 'Mostró meta incoherente para %',goal_name;
   end if;
 end loop;
 update onboarding_responses set raw=raw||'{"weight_kg":55,"height_cm":155,"age":60,"goal":"musculo"}'::jsonb where member_id=auth.uid();
 target:=nutrition_targets(auth.uid());
 if (target->>'kcal')::numeric is distinct from 1569.3 then raise exception 'Cambió un superávit válido';end if;
 update onboarding_responses set raw=raw||'{"weight_kg":70,"height_cm":170,"age":30,"goal":"grasa"}'::jsonb where member_id=auth.uid();
 target:=nutrition_targets(auth.uid());
 if (target->>'kcal')::numeric is distinct from 1500 or (target->>'tdee')::numeric <= 1500 then
   raise exception 'Rechazó un déficit reducido coherente';end if;
 -- Bajo peso: IMC 14,7 nunca recibe plan; IMC 19 no recibe déficit.
 update onboarding_responses set raw=raw||'{"weight_kg":40,"height_cm":165,"goal":"grasa","activity_factor":1.375}'::jsonb where member_id=auth.uid();
 target:=nutrition_targets(auth.uid());
 if target->>'reason' is distinct from 'low_bmi' or target ? 'kcal' then raise exception 'Dio plan con bajo peso: %',target;end if;
 update onboarding_responses set raw=raw||'{"weight_kg":52,"height_cm":165}'::jsonb where member_id=auth.uid();
 target:=nutrition_targets(auth.uid());
 if target->>'reason' is distinct from 'low_bmi_fat_loss' then raise exception 'Déficit con IMC < 20: %',target;end if;
 update onboarding_responses set raw=raw||'{"goal":"mantener"}'::jsonb where member_id=auth.uid();
 if (nutrition_targets(auth.uid())->>'requires_professional')::boolean then raise exception 'Bloqueó mantener con IMC 19';end if;
 -- Obesidad: proteína sobre peso ajustado y carbohidratos suficientes (antes 260 g de proteína y 46 g de carbohidratos).
 update onboarding_responses set raw=raw||'{"weight_kg":130,"height_cm":175,"age":45,"sex":"masculino","goal":"grasa","activity_factor":1.375}'::jsonb where member_id=auth.uid();
 target:=nutrition_targets(auth.uid());
 if abs((target->>'protein_g')::numeric-195.875)>0.01 or (target->>'carbs_g')::numeric<130
    or (target->>'fat_g')::numeric*9<(target->>'kcal')::numeric*.25-0.01 then
   raise exception 'Macros de obesidad: %',target;end if;
 update onboarding_responses set raw=raw||'{"weight_kg":70,"height_cm":170,"age":17}'::jsonb where member_id=auth.uid();
 if (nutrition_targets(auth.uid())->>'requires_professional')::boolean is distinct from true then raise exception 'Menor sin revisión';end if;
 update onboarding_responses set raw=raw||'{"age":30,"professional_review":true}'::jsonb where member_id=auth.uid();
 if (nutrition_targets(auth.uid())->>'requires_professional')::boolean is distinct from true then raise exception 'Ignora revisión';end if;
end $$;
select pass('cálculo conservado, actividad explícita, conflicto energético, bajo peso y obesidad revisados');
select * from finish();
rollback;
