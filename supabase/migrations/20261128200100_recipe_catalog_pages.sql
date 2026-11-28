-- Recetario: páginas de hasta 500 recetas para cargar el catálogo en 3 consultas
-- en vez de 26 (cada página recalcula la vista recipe_nutrients).
create or replace function public.recipe_catalog_page(p_search text default '',p_goal text default null,
 p_food_ids uuid[] default '{}',p_min_kcal numeric default 0,p_max_kcal numeric default 10000,
 p_tags text[] default '{}',p_category public.meal_type default null,p_minutes int default 10000,
 p_page int default 0,p_size int default 20) returns jsonb
language plpgsql stable security invoker set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Sesión necesaria' using errcode='42501';end if;
 if p_size not between 1 and 500 or p_page not between 0 and 10000 or p_min_kcal<0 or p_max_kcal<p_min_kcal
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
