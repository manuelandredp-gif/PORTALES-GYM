begin;
create extension if not exists pgtap;
select plan(8);
insert into auth.users(id) values('9c000000-0000-0000-0000-000000000001'),('9c000000-0000-0000-0000-000000000002');
insert into gyms(id,name,slug) values('9c000000-0000-0000-0000-000000000010','Portales fixture','portales'),
 ('9c000000-0000-0000-0000-000000000020','Other fixture','other-personalized');
insert into profiles(id,gym_id,full_name) values('9c000000-0000-0000-0000-000000000001','9c000000-0000-0000-0000-000000000010','Socio A'),
 ('9c000000-0000-0000-0000-000000000002','9c000000-0000-0000-0000-000000000020','Socio B');
insert into membership_plans(id,gym_id,name,duration_days) values('9c000000-0000-0000-0000-000000000030','9c000000-0000-0000-0000-000000000010','Mes',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values('9c000000-0000-0000-0000-000000000010',
 '9c000000-0000-0000-0000-000000000001','9c000000-0000-0000-0000-000000000030',current_date-1,current_date+30);
select set_config('request.jwt.claim.sub','9c000000-0000-0000-0000-000000000001',true);
set local role authenticated;
select accept_health_consent(auth.uid());
select complete_onboarding(auth.uid(),'{"goal":"musculo","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino", "level":"intermedio","training_status":"consistent","session_minutes":45,"days_per_week":3,"train_mode":"ppl","focus_zones":["brazos","piernas"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[]}'::jsonb);
select lives_ok($$select generate_personalized_routine(auth.uid())$$,'el socio genera una propuesta completa sin IA externa');
select throws_ok($$select generate_personalized_routine('9c000000-0000-0000-0000-000000000002')$$,'42501',null,'no puede generar para otro socio/gimnasio');
reset role;
do $$declare r uuid; n int; before_count int; total int; region text; items jsonb;
begin
 r:=generate_personalized_routine(auth.uid());
 if generate_personalized_routine(auth.uid())<>r then raise exception 'Reintento duplica rutina';end if;
 select count(*) into before_count from exercises where gym_id='9c000000-0000-0000-0000-000000000010';
 perform seed_personalized_training_catalog('9c000000-0000-0000-0000-000000000010');
 if (select count(*) from exercises where gym_id='9c000000-0000-0000-0000-000000000010')<>before_count then raise exception 'Catálogo duplicado';end if;
 if (select count(*) from machines where gym_id='9c000000-0000-0000-0000-000000000010' and inventory_source_id is not null)<>6 then raise exception 'No conserva seis máquinas';end if;
 if (select count(*) from machine_exercises me join machines m on m.id=me.machine_id and m.gym_id=me.gym_id
     where m.inventory_source_id is not null)<>6 then raise exception 'Duplica o pierde vínculos confirmados';end if;
 if not exists(select 1 from routine_items i join routine_days d on d.id=i.routine_day_id join exercises e on e.id=i.exercise_id
   where d.routine_id=r and e.source_id='pg-training-v1:hammer-curl') then raise exception 'Falta martillo';end if;
 if not exists(select 1 from routine_items i join routine_days d on d.id=i.routine_day_id join exercises e on e.id=i.exercise_id
   where d.routine_id=r and e.equipment='cable' and e.zone='espalda') then raise exception 'Falta tirón real';end if;
 if not exists(select 1 from routine_items i join routine_days d on d.id=i.routine_day_id join exercises e on e.id=i.exercise_id
   where d.routine_id=r and e.zone='core') then raise exception 'Falta abdomen';end if;
 if exists(select 1 from routine_items i join routine_days d on d.id=i.routine_day_id where d.routine_id=r and i.target_weight_kg<>0) then raise exception 'Inventa kilos';end if;
 items:=get_my_routine(auth.uid());
 if nullif(items->'prescription_context'->>'summary','') is null then raise exception 'No explica adaptación';end if;
 if not(items->'routine_days'->0->'routine_items'->0->'exercises' ? 'training_metadata') then raise exception 'Faltan metadatos para ficha';end if;
 for n in 1..7 loop
   update onboarding_responses set days_per_week=n,raw=raw||jsonb_build_object('days_per_week',n) where member_id=auth.uid();
   r:=generate_personalized_routine(auth.uid());
   if (select count(*) from routine_days where routine_id=r)<>n then raise exception 'Frecuencia incorrecta';end if;
   if exists(select 1 from routine_days d join routine_items i on i.routine_day_id=d.id
      where d.routine_id=r group by d.id having sum(i.sets)>24 or count(*)>6) then raise exception 'Volumen excesivo';end if;
   foreach region in array array['pecho','espalda','piernas'] loop
     select count(distinct d.id) into total from routine_days d join routine_items i on i.routine_day_id=d.id join exercises e on e.id=i.exercise_id
       where d.routine_id=r and e.zone::text=region and e.source_id not in ('base-scapula','base-wall-slide');
     if total<least(2,n) then raise exception 'No cubre región % en % días',region,n;end if;
   end loop;
 end loop;
end $$;
select pass('idempotencia, inventario, martillo, tirón, abdomen, metadatos y frecuencias 1–7');
do $$declare a jsonb; d jsonb; g text; lvl text; status text;
begin
 foreach g in array array['musculo','grasa','mantener','salud','rendimiento'] loop
  foreach lvl in array array['principiante','intermedio','avanzado'] loop
   foreach status in array array['starting','returning','consistent'] loop
    d:=personalized_training_dose(jsonb_build_object('goal',g,'level',lvl,'training_status',status,'session_minutes',30));
    if (d->>'max_items')::int<>5 then raise exception 'Ignora tiempo';end if;
    if (status<>'consistent' or lvl='principiante') and ((d->>'sets')::int<>2 or (d->>'max_skill')::int<>1) then raise exception 'Ignora estado físico';end if;
   end loop;
  end loop;
 end loop;
 if personalized_training_dose('{"goal":"musculo","level":"avanzado"}') ->>'max_skill'<>'1' then raise exception 'Inventa estado actual';end if;
 if personalized_training_dose('{"goal":"musculo","level":"intermedio","training_status":"consistent"}')->>'rest_seconds'=
    personalized_training_dose('{"goal":"rendimiento","level":"intermedio","training_status":"consistent"}')->>'rest_seconds' then raise exception 'Ignora objetivo';end if;
end $$;
select pass('45 perfiles de dosis, tiempo, objetivo y ausencia conservadora de estado');
do $$declare r uuid; candidate uuid;
begin
 update onboarding_responses set days_per_week=3,raw=raw||'{"days_per_week":3,"training_status":"returning","session_minutes":30}' where member_id=auth.uid();
 r:=generate_personalized_routine(auth.uid());
 if exists(select 1 from routine_items i join routine_days d on d.id=i.routine_day_id join exercises e on e.id=i.exercise_id
    where d.routine_id=r and (i.sets>2 or (e.training_metadata->>'skill')::int>1)) then raise exception 'Retorno demasiado exigente';end if;
 update machines set status='mantenimiento' where gym_id='9c000000-0000-0000-0000-000000000010' and name='Zona de mancuernas';
 if get_my_routine(auth.uid())->>'equipment_changed'<>'true' then raise exception 'No avisa del cambio de equipo';end if;
 candidate:=generate_personalized_routine(auth.uid());
 if candidate=r then raise exception 'Reutiliza rutina aunque cambió el equipo';end if;
 if exists(select 1 from routine_items i join routine_days d on d.id=i.routine_day_id join exercises e on e.id=i.exercise_id
   where d.routine_id=candidate and e.equipment='mancuerna') then raise exception 'Asigna mancuernas en mantenimiento';end if;
 r:=candidate;
 -- Staff status changes survive seeding. Provisional geometry is never a leg press.
 update machines set status='mantenimiento' where inventory_source_id is null and gym_id='9c000000-0000-0000-0000-000000000010';
 update machines set status='operativa' where inventory_source_id='user-photos-001-pair-002';
 begin
   update onboarding_responses set raw=raw||'{"session_minutes":60}' where member_id=auth.uid();
   perform generate_personalized_routine(auth.uid());raise exception 'Aceptó equipo no disponible';
 exception when invalid_parameter_value then null;end;
 if not exists(select 1 from routines where id=r and active) then raise exception 'Destruye propuesta ante fallo';end if;
 if exists(select 1 from machines where inventory_source_id is null and gym_id='9c000000-0000-0000-0000-000000000010' and status='operativa') then raise exception 'Reactiva equipo en mantenimiento';end if;
end $$;
select pass('retorno progresivo, mantenimiento, provisionalidad y sustitución atómica');
update onboarding_responses set raw=raw||'{"training_schedule":{"7":"manana","1":"manana"}}',days_per_week=2 where member_id=auth.uid();
select throws_ok($$select generate_personalized_routine(auth.uid())$$,'22023',
 'Separa los días de cuerpo completo con un día de recuperación. Ajusta tu calendario o consulta al entrenador','recuperación entre domingo y lunes');
update onboarding_responses set raw=raw-'training_schedule' where member_id=auth.uid();
update routines set source='coach' where member_id=auth.uid() and active;
select throws_ok($$select generate_personalized_routine(auth.uid())$$,'22023',
 'Tu entrenador debe revisar los cambios antes de sustituir su rutina','respeta el plan del entrenador');
update onboarding_responses set limitations='dolor de rodilla' where member_id=auth.uid();
select throws_ok($$select generate_personalized_routine(auth.uid())$$,'22023',
 'Un entrenador debe revisar tus limitaciones antes de asignar una rutina','no automatiza la rehabilitación de lesiones');
select * from finish();
rollback;
