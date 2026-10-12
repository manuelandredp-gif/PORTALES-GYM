alter table public.food_library add column ingredient_reviewed boolean not null default false;
update public.food_library set ingredient_reviewed=true where source_code in (
 'A2','A7','A53','B29','B79','B85','C34','C55','C71','D4','D16','F26','G11','G14','G20','J3','T43','T53');
-- La semilla posterior replica esta lista; otros alimentos requieren revisar ingredientes.
create or replace function public.recommend_recipes(p_member uuid,p_type public.meal_type)
returns setof public.recipe_nutrients
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; v_allergens text[]; diet text;
begin
 g:=public.require_member(p_member);
 select raw into a from public.onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a is null or (public.nutrition_targets(p_member)->>'requires_professional')::boolean then return;end if;
 v_allergens:=array(select jsonb_array_elements_text(coalesce(a->'allergens','[]'::jsonb)));
 diet:=a->>'diet_mode';
 return query select n.* from public.recipe_nutrients n
 where p_type=any(n.meal_types) and n.nutrients_complete and n.kcal>0
   and (diet<>'vegana' or n.vegan) and (diet<>'vegetariana' or n.vegetarian)
   and not exists(select 1 from gym_recipe_settings s where s.gym_id=g and s.recipe_id=n.id and not s.enabled)
   and not exists(select 1 from recipe_ingredients ri join food_library f on f.id=ri.food_id where ri.recipe_id=n.id
     and (not f.ingredient_reviewed or f.allergens && v_allergens or 'desconocido'=any(f.allergens)))
 order by (select count(*) from recipe_ingredients ri join food_library f on f.id=ri.food_id
     cross join jsonb_array_elements_text(coalesce(a->'pantry','[]'::jsonb)) as pantry(term)
     where ri.recipe_id=n.id and (f.name ilike '%'||pantry.term||'%' or f.food_group ilike '%'||pantry.term||'%')) desc,
   n.minutes,n.id;
end $$;
