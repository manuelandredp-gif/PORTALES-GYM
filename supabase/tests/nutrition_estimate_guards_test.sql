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
   raise exception 'Cambió la aritmética adult-fixed-v2';end if;
 update onboarding_responses set raw=raw||'{"activity_choice_required":true}'::jsonb where member_id=auth.uid();
 begin
   perform nutrition_targets(auth.uid());raise exception 'Permitió actividad no confirmada';
 exception when invalid_parameter_value then null;end;
 update onboarding_responses set raw=raw||'{"activity_manual":true}'::jsonb where member_id=auth.uid();
 if (nutrition_targets(auth.uid())->>'requires_professional')::boolean then raise exception 'No acepta actividad confirmada';end if;
 update onboarding_responses set raw=raw||'{"weight_kg":45,"height_cm":150,"age":65,"sex":"femenino","activity_factor":1.2}'::jsonb where member_id=auth.uid();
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
 update onboarding_responses set raw=raw||'{"age":17}'::jsonb where member_id=auth.uid();
 if (nutrition_targets(auth.uid())->>'requires_professional')::boolean is distinct from true then raise exception 'Menor sin revisión';end if;
 update onboarding_responses set raw=raw||'{"age":30,"professional_review":true}'::jsonb where member_id=auth.uid();
 if (nutrition_targets(auth.uid())->>'requires_professional')::boolean is distinct from true then raise exception 'Ignora revisión';end if;
end $$;
select pass('cálculo conservado, actividad explícita y conflicto energético revisados');
select * from finish();
rollback;
