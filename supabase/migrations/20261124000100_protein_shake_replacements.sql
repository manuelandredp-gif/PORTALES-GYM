-- Las recetas con suplemento (requiere_suplemento) son de elección manual: no
-- entran al plan base ni a la semana automática. En las recomendaciones manuales
-- pasan los mismos filtros de alergias, dieta y despensa, y salen al final.
-- batido_reemplazo solo marca las que cuentan para el máximo de una por día.
alter function public.choose_recipe_ids(uuid,jsonb) rename to choose_recipe_ids_automatic_base;

create or replace function public.recommend_recipes(p_member uuid,p_type public.meal_type)
returns setof public.recipe_nutrients
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; v_allergens text[]; diet text;
begin
 g:=public.require_member(p_member);
 select raw into a from public.onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a is null or (public.nutrition_targets(p_member)->>'requires_professional')::boolean then return;end if;
 v_allergens:=array(select jsonb_array_elements_text(coalesce(a->'allergens','[]'::jsonb))) || array(select jsonb_array_elements_text(coalesce(a->'excluded_allergens','[]'::jsonb)));
 diet:=a->>'diet_mode';
 return query select n.* from public.recipe_nutrients n
 where exists(select 1 from recipe_library lib where lib.id=n.id and (lib.gym_id is null or lib.gym_id=g))
   and (not coalesce((a->>'pantry_strict')::boolean,false) or not exists(
     select 1 from recipe_ingredients ingredient where ingredient.recipe_id=n.id
     and not ingredient.food_id::text in (select jsonb_array_elements_text(coalesce(a->'pantry_food_ids','[]')))))
   and p_type=any(n.meal_types) and n.nutrients_complete and n.kcal>0
   and (current_setting('app.automatic_recipe_selection',true) is distinct from 'true'
     or not 'requiere_suplemento'=any(n.tags))
   and (diet<>'vegana' or n.vegan) and (diet<>'vegetariana' or n.vegetarian)
   and not exists(select 1 from gym_recipe_settings s where s.gym_id=g and s.recipe_id=n.id and not s.enabled)
   and not exists(select 1 from recipe_ingredients ri join food_library f on f.id=ri.food_id where ri.recipe_id=n.id
     and (not f.ingredient_reviewed or f.allergens && v_allergens or 'desconocido'=any(f.allergens)))
 order by ('requiere_suplemento'=any(n.tags)),(select count(*) from recipe_ingredients ri join food_library f on f.id=ri.food_id
     cross join jsonb_array_elements_text(coalesce(a->'pantry','[]'::jsonb)) as pantry(term)
     where ri.recipe_id=n.id and (f.name ilike '%'||pantry.term||'%' or f.food_group ilike '%'||pantry.term||'%')) desc,
   n.minutes,n.id;
end $$;

create function public.choose_recipe_ids(p_member uuid,p_targets jsonb)
returns uuid[] language plpgsql stable security definer set search_path=public,pg_temp as $$
declare previous_setting text; result uuid[];
begin
 previous_setting:=current_setting('app.automatic_recipe_selection',true);
 perform set_config('app.automatic_recipe_selection','true',true);
 begin
   result:=public.choose_recipe_ids_automatic_base(p_member,p_targets);
 exception when others then
   perform set_config('app.automatic_recipe_selection',coalesce(previous_setting,''),true);
   raise;
 end;
 perform set_config('app.automatic_recipe_selection',coalesce(previous_setting,''),true);
 return result;
end $$;
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon;
grant execute on function public.choose_recipe_ids(uuid,jsonb) to authenticated;
revoke all on function public.choose_recipe_ids_automatic_base(uuid,jsonb) from public,anon,authenticated;

-- Un plan base representa un día. La sustitución manual no puede agregar un
-- segundo reemplazo con suplemento a ese mismo plan.
alter function public.substitute_recipe(uuid,uuid,uuid) rename to substitute_recipe_base;
create function public.substitute_recipe(p_member uuid,p_meal uuid,p_recipe uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 perform public.require_active_member(p_member);
 -- Mismo candado que la función base: dos cambios simultáneos no evaden el límite.
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,2));
 if exists(select 1 from recipe_library where id=p_recipe and 'batido_reemplazo'=any(tags))
    and exists(select 1 from meals m join nutrition_plans p on p.id=m.plan_id
               join recipe_library r on r.id=m.recipe_id
               where p.member_id=p_member and m.plan_id=(select plan_id from meals where id=p_meal)
                 and m.id<>p_meal and 'batido_reemplazo'=any(r.tags)) then
   raise exception 'Máximo un batido de reemplazo por día' using errcode='22023';
 end if;
 perform public.substitute_recipe_base(p_member,p_meal,p_recipe);
end $$;
revoke all on function public.substitute_recipe(uuid,uuid,uuid) from public,anon;
grant execute on function public.substitute_recipe(uuid,uuid,uuid) to authenticated;
revoke all on function public.substitute_recipe_base(uuid,uuid,uuid) from public,anon,authenticated;

-- La misma regla se aplica a una sustitución manual dentro de una semana.
alter function public.substitute_weekly_recipe(uuid,text,uuid) rename to substitute_weekly_recipe_base;
create function public.substitute_weekly_recipe(p_member uuid,p_meal text,p_recipe uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare days jsonb;
begin
 perform public.require_active_member(p_member);
 -- Mismo candado que la función base: dos cambios simultáneos no evaden el límite.
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,2));
 if exists(select 1 from recipe_library where id=p_recipe and 'batido_reemplazo'=any(tags)) then
   days:=public.get_weekly_nutrition(p_member)->'week';
   if exists(
     select 1 from jsonb_array_elements(coalesce(days,'[]'::jsonb)) d
     cross join jsonb_array_elements(d->'meals') m
     join recipe_library r on r.id=(m->'recipe'->>'id')::uuid
     where m->>'id'<>p_meal and 'batido_reemplazo'=any(r.tags)
       and exists(select 1 from jsonb_array_elements(d->'meals') target where target->>'id'=p_meal)
   ) then
     raise exception 'Máximo un batido de reemplazo por día' using errcode='22023';
   end if;
 end if;
 perform public.substitute_weekly_recipe_base(p_member,p_meal,p_recipe);
end $$;
revoke all on function public.substitute_weekly_recipe(uuid,text,uuid) from public,anon;
grant execute on function public.substitute_weekly_recipe(uuid,text,uuid) to authenticated;
revoke all on function public.substitute_weekly_recipe_base(uuid,text,uuid) from public,anon,authenticated;
