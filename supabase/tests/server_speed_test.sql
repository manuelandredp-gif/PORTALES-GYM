-- Velocidad del servidor (20261128100000): mismas respuestas, menos trabajo.
-- Necesita el catálogo de recetas: solo es válida en la corrida completa.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('1b000000-0000-0000-0000-000000000001'),('1b000000-0000-0000-0000-000000000002');
insert into gyms(id,name,slug) values ('2b000000-0000-0000-0000-000000000001','Velocidad','test-speed');
insert into profiles(id,gym_id,full_name,role) values
 ('1b000000-0000-0000-0000-000000000001','2b000000-0000-0000-0000-000000000001','Con semana','socio'),
 ('1b000000-0000-0000-0000-000000000002','2b000000-0000-0000-0000-000000000001','Sin semana','socio');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('3b000000-0000-0000-0000-000000000001','2b000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('2b000000-0000-0000-0000-000000000001','1b000000-0000-0000-0000-000000000001','3b000000-0000-0000-0000-000000000001',current_date-40,current_date+30),
 ('2b000000-0000-0000-0000-000000000001','1b000000-0000-0000-0000-000000000002','3b000000-0000-0000-0000-000000000001',current_date-40,current_date+30);

do $$
declare m uuid:='1b000000-0000-0000-0000-000000000001'; legacy uuid:='1b000000-0000-0000-0000-000000000002';
 g uuid:='2b000000-0000-0000-0000-000000000001'; week jsonb; recipe uuid; base_recipe uuid; first jsonb; n int;
 answers jsonb:='{"weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","train_mode":"full_body","focus_zones":["piernas"],"allergies_confirmed":true,"pantry":[],"goal":"grasa","diet_mode":"omnivora","allergens":[],"days_per_week":3}';
begin
 -- Semana guardada: el acierto devuelve lo mismo y se invalida con cada cambio.
 perform set_config('request.jwt.claim.sub',m::text,true);
 perform accept_health_consent(m);
 perform complete_onboarding(m,answers||'{"training_schedule":{"1":"manana","3":"manana","5":"manana"}}');
 perform generate_recipe_plan(m);
 first:=get_weekly_nutrition(m)->'week';
 if get_weekly_nutrition(m)->'week' is distinct from first then raise exception 'El acierto de caché cambió la semana';end if;
 select days into week from weekly_nutrition where member_id=m;
 if not weekly_nutrition_cache_valid(m,week) then raise exception 'Semana recién guardada inválida';end if;
 recipe:=(first->0->'meals'->1->'recipe'->>'id')::uuid;
 update recipe_library set minutes=minutes where id=recipe;
 if weekly_nutrition_cache_valid(m,week) then raise exception 'Editar una receta no invalidó la semana';end if;
 perform get_weekly_nutrition(m);
 select days into week from weekly_nutrition where member_id=m;
 update recipe_ingredients set grams=grams where recipe_id=recipe;
 if weekly_nutrition_cache_valid(m,week) then raise exception 'Editar ingredientes no invalidó la semana';end if;
 perform get_weekly_nutrition(m);
 select days into week from weekly_nutrition where member_id=m;
 insert into gym_recipe_settings(gym_id,recipe_id,enabled) values(g,(week->0->'meals'->0->'recipe'->>'id')::uuid,false);
 if weekly_nutrition_cache_valid(m,week) then raise exception 'Desactivar una receta no invalidó la semana';end if;
 if exists(select 1 from jsonb_array_elements(get_weekly_nutrition(m)->'week') d cross join jsonb_array_elements(d->'meals') x
   where (x->'recipe'->>'id')::uuid=(week->0->'meals'->0->'recipe'->>'id')::uuid) then
   raise exception 'La semana nueva usa la receta desactivada';end if;

 -- Sin semana (perfil antiguo) el plan base sigue validando sus recetas.
 perform set_config('request.jwt.claim.sub',legacy::text,true);
 perform accept_health_consent(legacy);
 perform complete_onboarding(legacy,answers||'{"training_schedule":{"1":"manana"}}');
 perform generate_recipe_plan(legacy);
 update onboarding_responses set raw=raw-'training_schedule' where member_id=legacy;
 update nutrition_plans set onboarding_fingerprint=md5((select raw::text from onboarding_responses where member_id=legacy order by created_at desc limit 1)) where member_id=legacy and active;
 if get_weekly_nutrition(legacy) is null then raise exception 'Fixture: el plan base debía mostrarse';end if;
 select mm.recipe_id into base_recipe from meals mm join nutrition_plans p on p.id=mm.plan_id where p.member_id=legacy and p.active limit 1;
 insert into gym_recipe_settings(gym_id,recipe_id,enabled) values(g,base_recipe,false) on conflict(gym_id,recipe_id) do update set enabled=false;
 if get_weekly_nutrition(legacy) is not null then raise exception 'Plan base con receta desactivada visible';end if;

 -- Riesgo de un socio = el del panel para ese socio.
 if exists(select 1 from member_risk_snapshot(g) s where s.level is distinct from member_risk_level(g,s.member_id)) then
   raise exception 'El riesgo por socio no coincide con el panel';end if;

 -- Logros: sin actividad nueva no cambia; con un check-in nuevo sí se recalcula.
 perform set_config('request.jwt.claim.sub',m::text,true);
 select coalesce(sum(progress),0) into n from refresh_my_achievements(m);
 if (select coalesce(sum(progress),0) from refresh_my_achievements(m))<>n then raise exception 'Logros cambian sin actividad';end if;
 insert into check_ins(gym_id,member_id,checked_in_at) values(g,m,now());
 if (select coalesce(sum(progress),0) from refresh_my_achievements(m))<=n then raise exception 'Logros no se recalculan con actividad nueva';end if;
 if not (member_achievement_activity_marker(m,g) ? 'day') then raise exception 'La marca de logros no incluye el día';end if;
end $$;
select pass('Semana, plan base, riesgo y logros: mismas respuestas con menos trabajo');
select * from finish();
rollback;
