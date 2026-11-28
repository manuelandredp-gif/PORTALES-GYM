-- Correcciones del 27/11/2026 (20261127000100). Necesita el catálogo de recetas:
-- solo es válida en la corrida completa de check_database.mjs.
begin;
create extension if not exists pgtap;
select plan(1);
-- UTC-12: durante medio día la fecha del gimnasio es la de ayer en UTC.
insert into auth.users(id) values ('19000000-0000-0000-0000-000000000001'),('19000000-0000-0000-0000-000000000002');
insert into gyms(id,name,slug,timezone) values ('29000000-0000-0000-0000-000000000001','Revisión','test-review','Etc/GMT+12');
insert into profiles(id,gym_id,full_name,role) values
 ('19000000-0000-0000-0000-000000000001','29000000-0000-0000-0000-000000000001','Socio revisión','socio'),
 ('19000000-0000-0000-0000-000000000002','29000000-0000-0000-0000-000000000001','Admin revisión','admin');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('39000000-0000-0000-0000-000000000001','29000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(id,gym_id,member_id,plan_id,starts_on,ends_on) values
 ('49000000-0000-0000-0000-000000000001','29000000-0000-0000-0000-000000000001','19000000-0000-0000-0000-000000000001',
 '39000000-0000-0000-0000-000000000001',current_date-10,current_date+5);
select seed_basic_exercises('29000000-0000-0000-0000-000000000001');
select set_config('request.jwt.claim.sub','19000000-0000-0000-0000-000000000001',true);
select accept_health_consent(auth.uid());
select complete_onboarding(auth.uid(),'{"goal":"grasa","weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"cuerpo_completo","focus_zones":["piernas","pecho"],"diet_mode":"omnivora","allergies_confirmed":true,"allergens":[],"pantry":[]}'::jsonb);

do $$
declare m uuid:=auth.uid(); r uuid; entry uuid; today date:=(now() at time zone 'Etc/GMT+12')::date;
 rice uuid:=(select id from food_library where source_code='A2');
begin
 -- 1) Guardar la despensa conserva la rutina vigente.
 r:=generate_basic_routine(m);
 if (get_my_routine(m)->>'id')::uuid is distinct from r then raise exception 'Fixture: sin rutina vigente';end if;
 perform update_member_pantry(m,array[rice],false);
 if (get_my_routine(m)->>'id')::uuid is distinct from r then raise exception 'La despensa escondió la rutina';end if;

 -- 2) El peso se guarda aunque no se pueda rehacer el plan de comidas.
 update onboarding_responses set raw=raw||jsonb_build_object('pantry_strict',true,'pantry_food_ids',jsonb_build_array(rice))
  where member_id=m;
 perform record_member_weight(m,today,81.5);
 if not exists(select 1 from member_weight_history where member_id=m and measured_on=today and weight_kg=81.5) then
  raise exception 'El peso no se guardó';end if;
 -- 5) La sugerencia para completar la despensa no propone suplementos.
 begin
  perform generate_recipe_plan(m);
  raise exception 'Fixture: la despensa de solo arroz no debía alcanzar';
 exception when sqlstate '22023' then
  if sqlerrm ilike '%whey%' or sqlerrm ilike '%proteína de soya%' or sqlerrm ilike '%proteínas, (proteína%' then
   raise exception 'Sugiere un suplemento: %',sqlerrm;end if;
 end;

 -- 3) Reprogramar para la fecha de hoy del gimnasio.
 insert into training_calendar_entries(gym_id,member_id,scheduled_for)
  values('29000000-0000-0000-0000-000000000001',m,today+5) returning id into entry;
 perform reschedule_my_training_entry(entry,today);
 if (select scheduled_for from training_calendar_entries where id=entry)<>today then raise exception 'No reprogramó para hoy';end if;

 -- 4) Renovar antes de vencer: sin cruce, la vigente sigue; con cruce, se recorta.
 perform set_config('request.jwt.claim.sub','19000000-0000-0000-0000-000000000002',true);
 perform admin_save_membership(m,'39000000-0000-0000-0000-000000000001',current_date+6,current_date+36,'activa');
 if (select status from memberships where id='49000000-0000-0000-0000-000000000001')<>'activa' then
  raise exception 'La renovación adelantada venció la membresía vigente';end if;
 perform admin_save_membership(m,'39000000-0000-0000-0000-000000000001',current_date-2,current_date+28,'activa');
 if (select (status,ends_on) from memberships where id='49000000-0000-0000-0000-000000000001')<>('activa'::membership_status,current_date-3) then
  raise exception 'La membresía cruzada no se recortó';end if;
 if exists(select 1 from memberships where member_id=m and starts_on=current_date+6 and status<>'vencida') then
  raise exception 'La renovación reemplazada sigue activa';end if;
 perform set_config('request.jwt.claim.sub',m::text,true);
 perform require_active_member(m);
end $$;
select pass('Despensa, peso, sugerencias, reprogramación y renovación anticipada');
select * from finish();
rollback;
