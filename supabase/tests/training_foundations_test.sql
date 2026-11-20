begin;
create extension if not exists pgtap;
select plan(10);
select has_column('public','workout_sets','rpe','cada serie puede conservar el esfuerzo percibido');
select is((select array_agg(basic_training_split('ppl',5,d) order by d) from generate_series(1,5) d),
  array['Empuje','Tirón','Pierna','Torso','Pierna'],'cinco días PPL incluye dos exposiciones de piernas y torso');
select is(basic_training_split('ppl',3,1),'Cuerpo completo','tres días no separan cada zona a una sola sesión');
select is(basic_training_split('ppl',7,7),'Movilidad y recuperación','séptimo día de recuperación');
select throws_ok($$select basic_training_split('ppl',8,1)$$,'22023','Frecuencia o día inválido','rechaza frecuencia fuera de rango');

insert into auth.users(id) values('8b000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values('8b000000-0000-0000-0000-000000000002','Base test','base-training-test');
insert into profiles(id,gym_id,full_name) values('8b000000-0000-0000-0000-000000000001','8b000000-0000-0000-0000-000000000002','Socio test');
insert into membership_plans(id,gym_id,name,duration_days) values('8b000000-0000-0000-0000-000000000003','8b000000-0000-0000-0000-000000000002','Mes',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values(
 '8b000000-0000-0000-0000-000000000002','8b000000-0000-0000-0000-000000000001',
 '8b000000-0000-0000-0000-000000000003',current_date-1,current_date+30);
select seed_basic_exercises('8b000000-0000-0000-0000-000000000002');
set local role authenticated;
select set_config('request.jwt.claim.sub','8b000000-0000-0000-0000-000000000001',true);
select accept_health_consent(auth.uid());
select complete_onboarding(auth.uid(),'{"goal":"musculo","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":5,"train_mode":"ppl","focus_zones":["pecho","brazos"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[]}'::jsonb);
do $$ declare r uuid; payload jsonb; e jsonb;
begin
 r:=generate_basic_routine(auth.uid());
 if generate_basic_routine(auth.uid())<>r then raise exception 'Reintento crea otra rutina';end if;
 payload:=get_my_routine(auth.uid());
 if jsonb_array_length(payload->'routine_days')<>5 then raise exception 'No respeta frecuencia';end if;
 if payload->'routine_days'->3->>'name'<>'Torso' or payload->'routine_days'->4->>'name'<>'Pierna' then
   raise exception 'Distribución cinco días incorrecta';end if;
 e:=payload->'routine_days'->0->'routine_items'->0->'exercises';
 if not(e ?& array['zone','source_id','primary_muscles','secondary_muscles']) or nullif(e->>'zone','') is null then
   raise exception 'La app no recibe metadatos musculares';end if;
 if exists(select 1 from routine_items i join routine_days d on d.id=i.routine_day_id
   where d.routine_id=r and (i.target_weight_kg<>0 or i.sets<>2)) then
   raise exception 'Asigna carga inventada o ignora nivel principiante';end if;
end $$;
reset role;
-- Existing coach plans cannot be silently replaced after an answer change.
update routines set source='coach' where member_id='8b000000-0000-0000-0000-000000000001';
update onboarding_responses set raw=raw||'{"goal":"salud","ai_consent":true}'::jsonb where member_id='8b000000-0000-0000-0000-000000000001';
set local role authenticated;
select throws_ok($$select generate_basic_routine(auth.uid())$$,'22023',
 'Tu entrenador debe revisar los cambios antes de sustituir su rutina','conserva el plan del entrenador');
select throws_ok($$select claim_ai_routine(auth.uid())$$,'22023',
 'Se conserva la rutina de tu entrenador','IA tampoco reclama un trabajo sobre la rutina del entrenador');
set local role service_role;
select throws_ok($$select apply_ai_routine('8b000000-0000-0000-0000-000000000001',
 '[{},{},{},{},{}]'::jsonb,'test',gen_random_uuid())$$,'22023',
 'Se conserva la rutina de tu entrenador','guardia transaccional impide sustituir el plan del entrenador');
reset role;
update routines set active=false where member_id='8b000000-0000-0000-0000-000000000001';
update onboarding_responses set days_per_week=2,raw=raw||'{"days_per_week":2}'::jsonb
 where member_id='8b000000-0000-0000-0000-000000000001';
insert into ai_generations(gym_id,member_id,kind,status,model)
 select '8b000000-0000-0000-0000-000000000002','8b000000-0000-0000-0000-000000000001',
 'rutina','listo_con_plantilla','plantilla-local-v2' from generate_series(1,3);
insert into exercises(id,gym_id,name,zone,equipment,source,source_id) values
 ('8b000000-0000-0000-0000-000000000004','8b000000-0000-0000-0000-000000000002','Tirón de prueba','espalda','peso_corporal','propio','fixture-pull'),
 ('8b000000-0000-0000-0000-000000000005','8b000000-0000-0000-0000-000000000002','Máquina sin vínculo','espalda','maquina','propio','fixture-unverified');
set local role authenticated;
select lives_ok($$select claim_ai_routine(auth.uid())$$,'las plantillas v2 no consumen cuota del proveedor');
set local role service_role;
do $$ declare job uuid; chest uuid; leg uuid; mobility uuid; row jsonb; bad jsonb; r uuid;
begin
 select id into job from ai_generations where member_id=auth.uid() and status='procesando' and model='external-pending';
 select id into chest from exercises where gym_id='8b000000-0000-0000-0000-000000000002' and source_id='base-wall-push';
 select id into leg from exercises where gym_id='8b000000-0000-0000-0000-000000000002' and source_id='base-squat';
 select id into mobility from exercises where gym_id='8b000000-0000-0000-0000-000000000002' and source_id='base-scapula';
 row:=jsonb_build_object('name','Base revisada','sets',2,'reps',10,'rest_seconds',90,
   'exercise_ids',jsonb_build_array(chest,'8b000000-0000-0000-0000-000000000004',leg));
 bad:=row||jsonb_build_object('exercise_ids',jsonb_build_array(chest,leg));
 begin
   perform apply_ai_routine(auth.uid(),jsonb_build_array(row,bad),'test',job);
   raise exception 'Aceptó ausencia de espalda en la segunda sesión';
 exception when invalid_parameter_value then
   if sqlerrm<>'Cobertura semanal insuficiente' then raise;end if;end;
 bad:=row||jsonb_build_object('exercise_ids',jsonb_build_array(chest,mobility,leg));
 begin
   perform apply_ai_routine(auth.uid(),jsonb_build_array(row,bad),'test',job);
   raise exception 'Cuenta activación como fuerza';
 exception when invalid_parameter_value then
   if sqlerrm<>'Cobertura semanal insuficiente' then raise;end if;end;
 bad:=row||jsonb_build_object('exercise_ids',jsonb_build_array(chest,'8b000000-0000-0000-0000-000000000005',leg));
 begin
   perform apply_ai_routine(auth.uid(),jsonb_build_array(row,bad),'test',job);
   raise exception 'Aceptó máquina no confirmada';
 exception when insufficient_privilege then
   if sqlerrm<>'Ejercicio no autorizado' then raise;end if;end;
 r:=apply_ai_routine(auth.uid(),jsonb_build_array(row,row),'test',job);
 if r is null or not exists(select 1 from routines where id=r and active and source='ia') then
   raise exception 'No acepta base válida';end if;
end $$;
select pass('validación transaccional de cobertura, movilidad e inventario y aceptación válida');
select * from finish();
rollback;
