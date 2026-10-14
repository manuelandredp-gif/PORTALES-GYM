-- Recipe API metadata and gym-owned editing, without global catalog writes.
alter table recipe_library add column gym_id uuid references gyms(id);
alter table recipe_library add column image_url text check(image_url is null or image_url ~ '^https://.+[.]webp([?].*)?$');
alter table recipe_library add column thumbnail_url text check(thumbnail_url is null or thumbnail_url ~ '^https://.+[.]webp([?].*)?$');
alter table recipe_library add column difficulty text not null default 'Fácil' check(difficulty in ('Fácil','Media','Avanzada'));
alter table recipe_library add column recommended_goals text[] not null default array['mantener','tonificar','salud','rendimiento'];
drop policy library_recipes_read on recipe_library;
create policy library_recipes_read on recipe_library for select to authenticated
 using(status='published' and (gym_id is null or gym_id=public.auth_gym_id()));
create or replace view public.recipe_nutrients with(security_invoker=true) as
select r.id,r.slug,r.name,r.meal_types,r.servings,r.minutes,r.instructions,
 r.tags || case when bool_and(f.vegetarian) and not 'vegetariana'=any(r.tags) then array['vegetariana'] else '{}'::text[] end
 || case when bool_and(f.ingredient_reviewed and not f.allergens && array['gluten','desconocido']) and not 'sin_gluten'=any(r.tags) then array['sin_gluten'] else '{}'::text[] end
 || case when sum(i.grams*f.protein_g/100)/r.servings>=20 and not 'alta_proteina'=any(r.tags) then array['alta_proteina'] else '{}'::text[] end as tags,r.instructions_source,
  round(sum(i.grams*f.kcal/100)/r.servings,2) as kcal,
  round(sum(i.grams*f.protein_g/100)/r.servings,2) as protein_g,
  round(sum(i.grams*f.carbs_g/100)/r.servings,2) as carbs_g,
  round(sum(i.grams*f.fat_g/100)/r.servings,2) as fat_g,
  bool_and(f.kcal is not null and f.protein_g is not null and f.carbs_g is not null and f.fat_g is not null) as nutrients_complete,
  bool_and(f.vegan) as vegan,bool_and(f.vegetarian) as vegetarian,r.image_url,r.thumbnail_url,r.difficulty,r.recommended_goals,r.gym_id
from public.recipe_library r join public.recipe_ingredients i on i.recipe_id=r.id
join public.food_library f on f.id=i.food_id where r.status='published'
group by r.id;

create or replace function public.recipe_catalog_page(p_search text default '',p_goal text default null,
 p_food_ids uuid[] default '{}',p_min_kcal numeric default 0,p_max_kcal numeric default 10000,
 p_tags text[] default '{}',p_category public.meal_type default null,p_minutes int default 10000,
 p_page int default 0,p_size int default 20) returns jsonb
language plpgsql stable security invoker set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Sesión necesaria' using errcode='42501';end if;
 if p_size not between 1 and 50 or p_page not between 0 and 10000 or p_min_kcal<0 or p_max_kcal<p_min_kcal
 then raise exception 'Filtros inválidos' using errcode='22023';end if;
 return (with matching as (
 select n.* from recipe_nutrients n where n.nutrients_complete and n.name ilike '%'||left(p_search,120)||'%'
 and (p_goal is null or p_goal=any(n.recommended_goals)) and n.kcal between p_min_kcal and p_max_kcal
 and (p_category is null or p_category=any(n.meal_types)) and n.minutes<=p_minutes and n.tags @> p_tags
 and not exists(select 1 from gym_recipe_settings s where s.gym_id=public.auth_gym_id() and s.recipe_id=n.id and not s.enabled)
 and (cardinality(p_food_ids)=0 or not exists(select 1 from recipe_ingredients i where i.recipe_id=n.id and not i.food_id=any(p_food_ids))))
 select jsonb_build_object('total',(select count(*) from matching),'page',p_page,'size',p_size,
 'recipes',coalesce((select jsonb_agg(to_jsonb(x)) from (select * from matching order by name,id limit p_size offset p_page*p_size) x),'[]'::jsonb)));
end $$;
create or replace function public.admin_upsert_recipe(p_recipe uuid,p_data jsonb) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; rid uuid; item jsonb;
begin
 g:=public.require_staff();rid:=coalesce(p_recipe,gen_random_uuid());
 if p_recipe is not null and not exists(select 1 from recipe_library where id=p_recipe and gym_id=g)
 then raise exception 'Solo puedes editar recetas creadas por tu gimnasio' using errcode='42501';end if;
 if coalesce(length(trim(p_data->>'name')),0) not between 2 and 120 or
 jsonb_typeof(p_data->'ingredients') is distinct from 'array' or jsonb_array_length(p_data->'ingredients')=0
 or jsonb_typeof(p_data->'instructions') is distinct from 'array' or jsonb_array_length(p_data->'instructions')=0
 then raise exception 'Nombre, ingredientes y pasos obligatorios' using errcode='22023';end if;
 if coalesce(p_data->>'image_url','') !~ '^https://.+[.]webp([?].*)?$' then
 raise exception 'Añade una foto WebP HTTPS de esta receta' using errcode='22023';end if;
 insert into recipe_library(id,gym_id,slug,name,meal_types,servings,minutes,instructions,tags,status,
 image_url,thumbnail_url,difficulty,recommended_goals)
 values(rid,g,'gym-'||rid,p_data->>'name',array(select jsonb_array_elements_text(p_data->'meal_types'))::meal_type[],
 (p_data->>'servings')::numeric,(p_data->>'minutes')::int,array(select jsonb_array_elements_text(p_data->'instructions')),
 array(select jsonb_array_elements_text(coalesce(p_data->'tags','[]'))),'published',p_data->>'image_url',
 nullif(p_data->>'thumbnail_url',''),coalesce(p_data->>'difficulty','Fácil'),
 array(select jsonb_array_elements_text(coalesce(p_data->'recommended_goals','["mantener","tonificar"]'))))
 on conflict(id) do update set name=excluded.name,meal_types=excluded.meal_types,servings=excluded.servings,
 minutes=excluded.minutes,instructions=excluded.instructions,tags=excluded.tags,image_url=excluded.image_url,
 thumbnail_url=excluded.thumbnail_url,difficulty=excluded.difficulty,recommended_goals=excluded.recommended_goals;
 delete from recipe_ingredients where recipe_id=rid;
 for item in select * from jsonb_array_elements(p_data->'ingredients') loop
 if not exists(select 1 from food_library where id=(item->>'food_id')::uuid and ingredient_reviewed)
 then raise exception 'Ingrediente sin revisión nutricional' using errcode='22023';end if;
 insert into recipe_ingredients(recipe_id,food_id,grams) values(rid,(item->>'food_id')::uuid,(item->>'grams')::numeric);
 end loop;
 if exists(select 1 from recipe_library lib where lib.id=rid and
 ('sin_gluten'=any(lib.tags) and exists(select 1 from recipe_ingredients i join food_library f on f.id=i.food_id
   where i.recipe_id=rid and f.allergens && array['gluten','desconocido']) or
 'vegetariana'=any(lib.tags) and exists(select 1 from recipe_ingredients i join food_library f on f.id=i.food_id
   where i.recipe_id=rid and not f.vegetarian))) then
 raise exception 'Las etiquetas no coinciden con los ingredientes' using errcode='22023';end if;
 insert into gym_recipe_settings(gym_id,recipe_id,enabled) values(g,rid,true) on conflict(gym_id,recipe_id) do nothing;
 insert into audit_log(gym_id,actor_id,action,table_name) values(g,auth.uid(),'upsert_recipe','recipe_library');
 return rid;
end $$;
revoke all on function recipe_catalog_page(text,text,uuid[],numeric,numeric,text[],meal_type,int,int,int),admin_upsert_recipe(uuid,jsonb) from public,anon;
grant execute on function recipe_catalog_page(text,text,uuid[],numeric,numeric,text[],meal_type,int,int,int),admin_upsert_recipe(uuid,jsonb) to authenticated;

-- These nutrition-only helpers may be absent in dev; exclude unrelated admin operations.
create or replace function public.require_staff() returns uuid
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.auth_gym_id();
 if g is null or public.auth_user_role() not in ('admin','owner') then
 raise exception 'Solo administración' using errcode='42501';end if;return g;
end $$;
revoke all on function require_staff() from public,anon,authenticated;
create or replace function public.admin_recipe_setting(p_recipe uuid,p_enabled boolean) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 if p_enabled is null or not exists(select 1 from recipe_library where id=p_recipe and status='published'
 and (gym_id is null or gym_id=g)) then raise exception 'Receta inválida' using errcode='22023';end if;
 insert into gym_recipe_settings(gym_id,recipe_id,enabled) values(g,p_recipe,p_enabled)
 on conflict(gym_id,recipe_id) do update set enabled=excluded.enabled;
end $$;
revoke all on function admin_recipe_setting(uuid,boolean) from public,anon;
grant execute on function admin_recipe_setting(uuid,boolean) to authenticated;
