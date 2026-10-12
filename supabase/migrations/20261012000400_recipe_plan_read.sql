create or replace function public.get_recipe_plan(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; plan public.nutrition_plans%rowtype; result jsonb; targets jsonb;
begin
  g:=public.require_active_member(p_member);
  select * into plan from public.nutrition_plans where member_id=p_member and gym_id=g and active
    order by created_at desc limit 1;
  if plan.id is null then return null; end if;
  -- Cambiar alergias/edad o deshabilitar una receta invalida su presentación.
  -- Se conserva el historial, pero nunca se sirve un plan incompatible vigente.
  targets:=public.nutrition_targets(p_member);
  if (targets->>'requires_professional')::boolean
    or plan.onboarding_fingerprint is distinct from md5((select raw::text from onboarding_responses where member_id=p_member order by created_at desc limit 1))
    or (plan.kcal_target,plan.protein_g,plan.carbs_g,plan.fat_g,plan.policy_id,plan.policy_version)
       is distinct from ((targets->>'kcal')::numeric,(targets->>'protein_g')::numeric,
         (targets->>'carbs_g')::numeric,(targets->>'fat_g')::numeric,targets->>'policy_id',(targets->>'policy_version')::int)
    or exists(select 1 from public.meals mm where mm.plan_id=plan.id and not exists(
      select 1 from public.recommend_recipes(p_member,mm.type) candidate where candidate.id=mm.recipe_id)) then return null;end if;
  select to_jsonb(plan)||jsonb_build_object('meals',coalesce(jsonb_agg(
    to_jsonb(m)||jsonb_build_object('recipe',to_jsonb(n)||jsonb_build_object('ingredients',
      (select jsonb_agg(jsonb_build_object('name',f.name,'grams',i.grams/n.servings,
        'kcal',f.kcal*i.grams/100/n.servings,'source_url',f.source_url,
        'preparation_state',f.preparation_state)) from public.recipe_ingredients i
         join public.food_library f on f.id=i.food_id where i.recipe_id=n.id)))
    order by m."order"),'[]'::jsonb)) into result
    from public.meals m join public.recipe_nutrients n on n.id=m.recipe_id where m.plan_id=plan.id;
  return result;
end $$;
revoke all on function public.get_recipe_plan(uuid) from public,anon;
grant execute on function public.get_recipe_plan(uuid) to authenticated;

create or replace function public.get_recipe(p_recipe uuid) returns jsonb
language sql stable security invoker set search_path=public,pg_temp as $$
  select to_jsonb(n)||jsonb_build_object('ingredients',
    (select jsonb_agg(jsonb_build_object('name',f.name,'grams',i.grams/n.servings,
      'kcal',f.kcal*i.grams/100/n.servings,'source_url',f.source_url,'preparation_state',f.preparation_state))
     from public.recipe_ingredients i join public.food_library f on f.id=i.food_id where i.recipe_id=n.id))
  from public.recipe_nutrients n where n.id=p_recipe
$$;
revoke all on function public.get_recipe(uuid) from public,anon;
grant execute on function public.get_recipe(uuid) to authenticated;
