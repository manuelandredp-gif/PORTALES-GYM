begin;
create extension if not exists pgtap;
select plan(1);
insert into gyms(id,name,slug) values
 ('21000000-0000-0000-0000-000000000001','QR A','qr-a'),
 ('21000000-0000-0000-0000-000000000002','QR B','qr-b');
insert into auth.users(id) values
 ('11000000-0000-0000-0000-000000000001'),
 ('11000000-0000-0000-0000-000000000002'),
 ('11000000-0000-0000-0000-000000000003');
insert into profiles(id,gym_id,full_name,role) values
 ('11000000-0000-0000-0000-000000000001','21000000-0000-0000-0000-000000000001','Admin','admin'),
 ('11000000-0000-0000-0000-000000000002','21000000-0000-0000-0000-000000000001','Coach','coach'),
 ('11000000-0000-0000-0000-000000000003','21000000-0000-0000-0000-000000000001','Socio','socio');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('31000000-0000-0000-0000-000000000001','21000000-0000-0000-0000-000000000001','Mes',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('21000000-0000-0000-0000-000000000001','11000000-0000-0000-0000-000000000003',
  '31000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
insert into machines(id,gym_id,qr_code,name,zone) values
 ('41000000-0000-0000-0000-000000000001','21000000-0000-0000-0000-000000000001','TEST-QR-A','A','piernas'),
 ('41000000-0000-0000-0000-000000000002','21000000-0000-0000-0000-000000000002','TEST-QR-B','B','piernas');
insert into exercises(id,gym_id,name,zone,equipment) values
 ('51000000-0000-0000-0000-000000000002','21000000-0000-0000-0000-000000000002','Ajeno','piernas','maquina');
select seed_basic_exercises('21000000-0000-0000-0000-000000000001');
do $$
declare e uuid; targets jsonb;
begin
 perform set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000003',true);
 perform accept_health_consent(auth.uid());
 perform complete_onboarding(auth.uid(),'{"goal":"mantener","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"full_body","focus_zones":["piernas"],"diet_mode":"omnivora","allergies_confirmed":true}'::jsonb);
 begin
   perform complete_onboarding(auth.uid(),'{"goal":"mantener","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"gimnasio","focus_zones":["piernas"],"diet_mode":"omnivora","allergies_confirmed":true}'::jsonb);
   raise exception 'Modo de entrenamiento inválido permitido';
 exception when invalid_parameter_value then null;end;
 if (select train_mode from onboarding_responses where member_id=auth.uid())<>'full_body' then
   raise exception 'Intento inválido borró respuestas válidas';end if;
 perform generate_basic_routine(auth.uid());
 select exercise_id into e from routine_items where gym_id='21000000-0000-0000-0000-000000000001' order by id limit 1;
 perform set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000001',true);
 begin
   perform admin_set_machine_exercises('41000000-0000-0000-0000-000000000001',array['51000000-0000-0000-0000-000000000002'::uuid]);
   raise exception 'Vínculo ajeno permitido';
 exception when insufficient_privilege then null;end;
 begin
   perform admin_set_machine_exercises('41000000-0000-0000-0000-000000000002',array[e]);
   raise exception 'Máquina ajena permitida';
 exception when insufficient_privilege then null;end;
 begin
   perform admin_set_machine_exercises('41000000-0000-0000-0000-000000000001',array[e,e]);
   raise exception 'Duplicados permitidos';
 exception when invalid_parameter_value then null;end;
 perform set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000002',true);
 begin
   perform admin_set_machine_exercises('41000000-0000-0000-0000-000000000001',array[e]);
   raise exception 'Coach pudo escribir';
 exception when insufficient_privilege then null;end;
 perform set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000001',true);
 perform admin_set_machine_exercises('41000000-0000-0000-0000-000000000001',array[e]);
 perform admin_set_machine_exercises('41000000-0000-0000-0000-000000000001',array[e]);
 if (select count(*) from machine_exercises where machine_id='41000000-0000-0000-0000-000000000001')<>1 then raise exception 'Vínculo no idempotente';end if;
 perform set_config('request.jwt.claim.sub','11000000-0000-0000-0000-000000000003',true);
 targets:=machine_workout_targets(auth.uid(),'TEST-QR-A');
 if jsonb_array_length(targets)=0 or (targets->0->>'exercise_id')::uuid<>e then raise exception 'QR no retorna ejercicio vigente';end if;
 begin
   perform machine_workout_targets(auth.uid(),'TEST-QR-B');
   raise exception 'QR ajeno permitido';
 exception when insufficient_privilege then null;end;
 update machines set status='mantenimiento' where id='41000000-0000-0000-0000-000000000001';
 begin
   perform machine_workout_targets(auth.uid(),'TEST-QR-A');
   raise exception 'Máquina en mantenimiento permitida';
 exception when insufficient_privilege then null;end;
end $$;
select pass('Vínculos, idempotencia, permisos, QR vigente y mantenimiento validados');
select finish();
rollback;
