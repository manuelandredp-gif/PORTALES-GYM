-- Catálogo real de semillas, no 950 copias de una receta sintética.
begin;
create extension if not exists pgtap;
select plan(1);

do $$ begin
 if (select count(*) from recipe_nutrients where gym_id is null and nutrients_complete)<>1255 then
   raise exception 'No hay 1255 recetas compartidas con nutrientes completos';end if;
 if exists(select 1 from recipe_ingredients i join food_library f on f.id=i.food_id
   where not f.ingredient_reviewed or f.preparation_state='Según denominación original') then
   raise exception 'Ingrediente sin revisión o sin estado de pesado';end if;
 if (select name from food_library where source_code='J4') not like '%gallina%crudo%' then
   raise exception 'El huevo para tortilla no corresponde al alimento INS revisado';end if;
 if exists(select 1 from recipe_nutrients where gym_id is null and (kcal<80 or kcal>1000)) then
   raise exception 'Porción fuera del intervalo revisado';end if;
end $$;

insert into auth.users(id) values ('a1000000-0000-0000-0000-000000001200');
insert into gyms(id,name,slug) values
 ('a2000000-0000-0000-0000-000000001200','Catálogo 1200','catalogo-1200-test');
insert into profiles(id,gym_id,full_name) values
 ('a1000000-0000-0000-0000-000000001200','a2000000-0000-0000-0000-000000001200','Prueba de catálogo');
insert into membership_plans(id,gym_id,name,duration_days) values
 ('a3000000-0000-0000-0000-000000001200','a2000000-0000-0000-0000-000000001200','Mensual',30);
insert into memberships(gym_id,member_id,plan_id,starts_on,ends_on) values
 ('a2000000-0000-0000-0000-000000001200','a1000000-0000-0000-0000-000000001200',
 'a3000000-0000-0000-0000-000000001200',current_date-1,current_date+30);
select seed_basic_exercises('a2000000-0000-0000-0000-000000001200');
set local role authenticated;
select set_config('request.jwt.claim.sub','a1000000-0000-0000-0000-000000001200',true);
select accept_health_consent(auth.uid());
select complete_onboarding(auth.uid(),'{"workflow_version":2,"goal":"mantener","weight_kg":65,"height_cm":170,"age":26,"sex":"femenino","level":"principiante","days_per_week":3,"train_mode":"full_body","focus_zones":["piernas"],"diet_mode":"vegana","allergies_confirmed":true,"allergens":["mani","nueces","gluten","leche","huevo","pescado"],"training_schedule":{"1":"manana","3":"tarde","5":"noche"},"activity_factor":1.375}'::jsonb);

do $$
declare page jsonb; row jsonb; ids uuid[]:='{}'; n int;
begin
 for n in 0..24 loop
   page:=recipe_catalog_page(p_page=>n,p_size=>50);
   if (page->>'total')::int<>1255 or jsonb_array_length(page->'recipes')<>50 then
     raise exception 'Paginación incompleta en página %',n;end if;
   for row in select * from jsonb_array_elements(page->'recipes') loop
     if (row->>'id')::uuid=any(ids) then raise exception 'Receta duplicada entre páginas';end if;
     ids:=array_append(ids,(row->>'id')::uuid);
   end loop;
 end loop;
 page:=recipe_catalog_page(p_page=>25,p_size=>50);
 if (page->>'total')::int<>1255 or jsonb_array_length(page->'recipes')<>5 then
   raise exception 'Página final incompleta';end if;
 for row in select * from jsonb_array_elements(page->'recipes') loop
   if (row->>'id')::uuid=any(ids) then raise exception 'Receta duplicada en página final';end if;
   ids:=array_append(ids,(row->>'id')::uuid);
 end loop;
 if cardinality(ids)<>1255 or jsonb_array_length(recipe_catalog_page(p_page=>26,p_size=>50)->'recipes')<>0 then
   raise exception 'No termina después de 1255 fichas';end if;
 if not exists(select 1 from recommend_recipes(auth.uid(),'almuerzo') n
    where n.instructions_source like 'Preparación original Portales Gym; pesos%') then
   raise exception 'Las recetas nuevas no participan en las recomendaciones';end if;
 if exists(select 1 from recommend_recipes(auth.uid(),'almuerzo') n
   join recipe_ingredients i on i.recipe_id=n.id join food_library f on f.id=i.food_id
   where not f.vegan or f.allergens && array['mani','nueces','gluten','leche','huevo','pescado','desconocido']) then
   raise exception 'Una receta nueva elude dieta o alérgenos';end if;
end $$;
select pass('1255 fichas paginadas, nutrientes/estados revisados y recomendaciones con dieta/alérgenos');
select * from finish();
rollback;
