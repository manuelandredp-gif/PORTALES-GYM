-- Ajustes de distribución del 23/11/2026 (20261123000200). Los datos se revierten.
begin;
create extension if not exists pgtap;
select plan(4);
insert into auth.users(id) values('9d000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values('9d000000-0000-0000-0000-000000000010','Portales fixture','portales');
insert into profiles(id,gym_id,full_name) values('9d000000-0000-0000-0000-000000000001','9d000000-0000-0000-0000-000000000010','Socio distribución');
insert into membership_plans(id,gym_id,name,duration_days) values('9d000000-0000-0000-0000-000000000030','9d000000-0000-0000-0000-000000000010','Mes',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values('9d000000-0000-0000-0000-000000000010',
 '9d000000-0000-0000-0000-000000000001','9d000000-0000-0000-0000-000000000030',current_date-1,current_date+30);
select set_config('request.jwt.claim.sub','9d000000-0000-0000-0000-000000000001',true);
set local role authenticated;
select accept_health_consent(auth.uid());
select complete_onboarding(auth.uid(),'{"goal":"musculo","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"intermedio","training_status":"consistent","session_minutes":45,"days_per_week":4,"train_mode":"upper_lower","focus_zones":["pecho"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[]}'::jsonb);
reset role;

do $$declare m int; expected int; d jsonb;
begin
 foreach m in array array[30,45,60,75] loop
   expected:=case m when 30 then 5 when 45 then 6 when 60 then 7 else 8 end;
   d:=personalized_training_dose(jsonb_build_object('goal','musculo','level','intermedio','training_status','consistent','session_minutes',m));
   if (d->>'max_items')::int<>expected then raise exception 'Tiempo % no da % ejercicios',m,expected;end if;
 end loop;
 d:=personalized_training_dose('{"goal":"grasa","level":"principiante","training_status":"starting"}');
 if (d->>'max_strength_days')::int<>4 then raise exception 'Principiante sin tope de días';end if;
 if position('150 minutos' in d->>'summary')=0 or (d->>'aerobic_minutes_week')::int<>150 then raise exception 'Grasa sin cardio';end if;
 d:=personalized_training_dose('{"goal":"musculo","level":"intermedio","training_status":"consistent"}');
 if position('150 minutos' in d->>'summary')>0 or (d->>'max_strength_days')::int<>7 then raise exception 'Músculo con reglas de principiante';end if;
end $$;
select pass('dosis: ejercicios por tiempo, tope de días y cardio');

do $$declare r uuid; extra int;
begin
 -- Intermedio, músculo, torso/pierna 4 días: dos ejercicios de empuje en cada Torso.
 r:=generate_personalized_routine(auth.uid());
 select count(*) into extra from routine_days d where d.routine_id=r and d.name='Torso' and (
   select count(*) from routine_items i join exercises e on e.id=i.exercise_id
   where i.routine_day_id=d.id and e.training_metadata->>'pattern'='push')>=2;
 if extra<>2 then raise exception 'Torso sin segundo empuje (% días)',extra;end if;
end $$;
select pass('músculo intermedio recibe volumen extra de pecho');

do $$declare r uuid; strength int; mobility int;
begin
 update onboarding_responses set level='principiante',days_per_week=6,
   raw=raw||'{"level":"principiante","training_status":"starting","days_per_week":6}' where member_id=auth.uid();
 r:=generate_personalized_routine(auth.uid());
 select count(*) filter (where name<>'Movilidad y recuperación'),count(*) filter (where name='Movilidad y recuperación')
   into strength,mobility from routine_days where routine_id=r;
 if strength<>4 or mobility<>2 then raise exception 'Principiante con % días de fuerza y % de movilidad',strength,mobility;end if;
 if exists(select 1 from routine_days where routine_id=r and day_index>4 and name<>'Movilidad y recuperación') then
   raise exception 'Los días extra no son de recuperación';end if;
end $$;
select pass('principiante: máximo 4 días de fuerza');

do $$declare r uuid;
begin
 update onboarding_responses set level='intermedio',days_per_week=4,
   raw=raw||'{"level":"intermedio","training_status":"consistent","days_per_week":4,"session_minutes":75}' where member_id=auth.uid();
 r:=generate_personalized_routine(auth.uid());
 if not exists(select 1 from routine_days d where d.routine_id=r and (select count(*) from routine_items where routine_day_id=d.id)>6) then
   raise exception '75 minutos no agrega ejercicios';end if;
 if exists(select 1 from routine_days d join routine_items i on i.routine_day_id=d.id where d.routine_id=r
    group by d.id having count(*)>8 or sum(i.sets)>24) then raise exception 'Supera 8 ejercicios o 24 series';end if;
end $$;
select pass('75 minutos: más ejercicios sin pasar 24 series');
select * from finish();
rollback;
