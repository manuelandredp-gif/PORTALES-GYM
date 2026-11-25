-- Recetas con suplemento (20261124000100). Necesita el catálogo cargado: solo es
-- válida en la corrida completa de check_database.mjs.
begin;
create extension if not exists pgtap;
select plan(1);
insert into auth.users(id) values ('f1000000-0000-0000-0000-000000000001');
insert into gyms(id,name,slug) values ('f2000000-0000-0000-0000-000000000001','Batidos','batidos-test');
insert into profiles(id,gym_id,full_name) values
 ('f1000000-0000-0000-0000-000000000001','f2000000-0000-0000-0000-000000000001','Socio batidos');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('f3000000-0000-0000-0000-000000000001','f2000000-0000-0000-0000-000000000001','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('f2000000-0000-0000-0000-000000000001','f1000000-0000-0000-0000-000000000001',
 'f3000000-0000-0000-0000-000000000001',current_date-1,current_date+30);
select set_config('request.jwt.claim.sub','f1000000-0000-0000-0000-000000000001',true);
select accept_health_consent(auth.uid());

-- Catálogo: preparación y porciones.
do $$ begin
 if (select count(*) from recipe_library where 'requiere_suplemento'=any(tags))<>55
   or (select count(*) from recipe_library where 'batido_reemplazo'=any(tags))<>18 then
   raise exception 'No hay 55 recetas con suplemento y 18 reemplazos';end if;
 if exists(select 1 from recipe_library where 'batido_reemplazo'=any(tags) and not 'requiere_suplemento'=any(tags)) then
   raise exception 'Reemplazo que no declara suplemento';end if;
 if exists(select 1 from recipe_library r where 'requiere_suplemento'=any(r.tags)
   and exists(select 1 from recipe_ingredients i join food_library f on f.id=i.food_id
     where i.recipe_id=r.id and 'huevo'=any(f.allergens))
   and array_to_string(r.instructions,' ') !~* '(cocina|hornea|dora|microondas)') then
   raise exception 'Receta con huevo sin cocción';end if;
 -- 46 rinde 2 porciones: los nutrientes son de una.
 if (select abs(kcal-200) from recipe_nutrients where slug='barritas-horneadas-de-avena-y-proteina')>1 then
   raise exception 'La receta por tanda no divide sus nutrientes';end if;
end $$;

do $$
declare m uuid:=auth.uid(); p jsonb; week jsonb; d jsonb; lunch text; dinner text; plan jsonb; pantry uuid[]; whey uuid; n int; stale bool;
 base jsonb:='{"workflow_version":2,"weight_kg":80,"height_cm":180,"age":30,"sex":"masculino","level":"principiante","days_per_week":3,"train_mode":"full_body","focus_zones":["piernas"],"allergies_confirmed":true,"allergens":[],"training_schedule":{"1":"manana","3":"manana","5":"manana"}}';
 shake uuid:=(select id from recipe_library where slug='batido-completo-de-platano-avena-y-mani');
 shake2 uuid:=(select id from recipe_library where slug='batido-completo-de-fresa-avena-y-chia');
begin
 select id into whey from food_library where source_code='ISO-WHEY-90';

 -- Automático: nunca pone suplementos, ni en el plan base ni en la semana.
 foreach p in array array[
   '{"goal":"grasa","diet_mode":"omnivora"}','{"goal":"musculo","diet_mode":"omnivora"}',
   '{"goal":"grasa","diet_mode":"vegetariana"}','{"goal":"musculo","diet_mode":"vegana"}']::jsonb[] loop
   perform complete_onboarding(m,base||p);
   perform generate_recipe_plan(m);
   if exists(select 1 from jsonb_array_elements(get_recipe_plan(m)->'meals') x join recipe_library r
     on r.id=(x->'recipe'->>'id')::uuid where 'requiere_suplemento'=any(r.tags)) then
     raise exception 'El plan base puso un suplemento: %',p;end if;
   week:=get_weekly_nutrition(m)->'week';
   if jsonb_array_length(week)<>7 then raise exception 'Semana incompleta: %',p;end if;
   if exists(select 1 from jsonb_array_elements(week) w cross join jsonb_array_elements(w->'meals') x join recipe_library r
     on r.id=(x->'recipe'->>'id')::uuid where 'requiere_suplemento'=any(r.tags)) then
     raise exception 'La semana automática puso un suplemento: %',p;end if;
 end loop;
 -- (Sigue el perfil vegano) Ve las vegetales y ninguna con suero.
 if (select count(*) from recommend_recipes(m,'almuerzo') r where 'batido_reemplazo'=any(r.tags))<>4 then
   raise exception 'La dieta vegana no ofrece sus 4 reemplazos vegetales';end if;
 if exists(select 1 from unnest(enum_range(null::meal_type)) k cross join lateral recommend_recipes(m,k) r
   join recipe_ingredients i on i.recipe_id=r.id where i.food_id=whey) then raise exception 'Suero en dieta vegana';end if;

 -- Manual: las 55 se ofrecen a quien no tiene restricciones y salen al final.
 perform complete_onboarding(m,base||'{"goal":"musculo","diet_mode":"omnivora"}');
 perform generate_recipe_plan(m);
 select count(distinct r.id) into n from unnest(enum_range(null::meal_type)) k
   cross join lateral recommend_recipes(m,k) r where 'requiere_suplemento'=any(r.tags);
 if n<>55 then raise exception 'Solo se ofrecen % de 55 recetas con suplemento',n;end if;
 if (select 'requiere_suplemento'=any(tags) from recommend_recipes(m,'almuerzo') limit 1) then
   raise exception 'Los suplementos encabezan las alternativas';end if;

 -- Semana: cambiar por un batido funciona con la semana guardada y recalculada;
 -- un segundo reemplazo el mismo día se rechaza por esa razón y no por otra.
 foreach stale in array array[false,true] loop
   perform get_weekly_nutrition(m);
   select w into d from jsonb_array_elements(get_weekly_nutrition(m)->'week') w where w->>'weekday'='1';
   select x->>'id' into lunch from jsonb_array_elements(d->'meals') x where x->>'type'='almuerzo';
   select x->>'id' into dinner from jsonb_array_elements(d->'meals') x where x->>'type'='cena';
   if stale then delete from weekly_nutrition where member_id=m;end if;
   perform substitute_weekly_recipe(m,lunch,shake);
   begin
     perform substitute_weekly_recipe(m,dinner,shake2);
     raise exception 'Aceptó dos reemplazos el mismo día de la semana';
   exception when sqlstate '22023' then
     if sqlerrm<>'Máximo un batido de reemplazo por día' then raise;end if;
   end;
   perform substitute_weekly_recipe(m,lunch,shake2);  -- cambiar un batido por otro sí vale
   if (select count(*) from jsonb_array_elements(get_weekly_nutrition(m)->'week') w cross join jsonb_array_elements(w->'meals') x
     join recipe_library r on r.id=(x->'recipe'->>'id')::uuid where 'batido_reemplazo'=any(r.tags))<>1 then
     raise exception 'La semana no guardó el batido elegido';end if;
   delete from weekly_nutrition where member_id=m;
 end loop;

 -- Plan base: mismo límite.
 plan:=get_recipe_plan(m);
 select x->>'id' into lunch from jsonb_array_elements(plan->'meals') x where x->>'type'='almuerzo';
 select x->>'id' into dinner from jsonb_array_elements(plan->'meals') x where x->>'type'='cena';
 perform substitute_recipe(m,lunch::uuid,shake);
 begin
   perform substitute_recipe(m,dinner::uuid,shake2);
   raise exception 'Aceptó dos reemplazos en el plan base';
 exception when sqlstate '22023' then
   if sqlerrm<>'Máximo un batido de reemplazo por día' then raise;end if;
 end;

 -- Alergias por separado: ninguna receta contiene lo declarado.
 foreach p in array array['{"allergens":["leche"]}','{"allergens":["mani"]}','{"allergens":["huevo"]}']::jsonb[] loop
   perform complete_onboarding(m,base||'{"goal":"musculo","diet_mode":"omnivora"}'||p);
   if exists(select 1 from unnest(enum_range(null::meal_type)) k cross join lateral recommend_recipes(m,k) r
     join recipe_ingredients i on i.recipe_id=r.id join food_library f on f.id=i.food_id
     where 'requiere_suplemento'=any(r.tags) and f.allergens && array(select jsonb_array_elements_text(p->'allergens'))) then
     raise exception 'Suplemento con alérgeno declarado: %',p;end if;
   if not exists(select 1 from recommend_recipes(m,'snack') r where 'requiere_suplemento'=any(r.tags)) then
     raise exception 'La alergia oculta también los suplementos seguros: %',p;end if;
 end loop;

 -- Despensa estricta sin suero: nada con ingredientes fuera de la despensa.
 perform complete_onboarding(m,base||'{"goal":"musculo","diet_mode":"omnivora"}');
 select array_agg(id) into pantry from food_library where id<>whey;
 perform update_member_pantry(m,pantry,true);
 if exists(select 1 from unnest(enum_range(null::meal_type)) k cross join lateral recommend_recipes(m,k) r
   join recipe_ingredients i on i.recipe_id=r.id where not i.food_id=any(pantry)) then
   raise exception 'Despensa estricta filtrada incorrectamente';end if;
 if not exists(select 1 from recommend_recipes(m,'almuerzo') r where 'batido_reemplazo'=any(r.tags)) then
   raise exception 'La despensa estricta ocultó los batidos que sí se pueden preparar';end if;

 if exists(select 1 from pg_proc f cross join unnest(array['anon','authenticated']) who
   where f.proname in ('choose_recipe_ids_automatic_base','substitute_recipe_base','substitute_weekly_recipe_base')
   and has_function_privilege(who,f.oid,'execute')) then
   raise exception 'Se pueden evadir los envoltorios';end if;
end $$;
select pass('Suplementos: solo a mano, un reemplazo por día, dieta, alergias, despensa y permisos');
select * from finish();
rollback;
