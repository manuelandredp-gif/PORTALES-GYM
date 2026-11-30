-- A dated request can change only the current template and the recipe shown.
create function public.substitute_current_plan_recipe(
  p_member uuid, p_plan uuid, p_date date, p_meal text,
  p_current_recipe uuid, p_recipe uuid
) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare
  g uuid;
  today date;
  plan jsonb;
  selected_meal jsonb;
  weekday int;
begin
  g := public.require_active_member(p_member);
  perform pg_advisory_xact_lock(hashtextextended(p_member::text, 2));
  select (clock_timestamp() at time zone gyms.timezone)::date into today
    from public.gyms where id = g;
  if p_date is null or date_trunc('week', p_date) is distinct from date_trunc('week', today) then
    raise exception 'Solo puedes cambiar recetas de la semana actual.' using errcode='22023';
  end if;

  plan := public.get_weekly_nutrition(p_member);
  if plan is null or p_plan is null or plan->>'id' is distinct from p_plan::text then
    raise exception 'Tu plan cambió. Actualízalo antes de sustituir la receta.' using errcode='22023';
  end if;

  if jsonb_array_length(coalesce(plan->'week', '[]'::jsonb)) > 0 then
    weekday := extract(isodow from p_date);
    select m.value into selected_meal
      from jsonb_array_elements(plan->'week') d
      cross join lateral jsonb_array_elements(d.value->'meals') m
      where (d.value->>'weekday')::int = weekday and m.value->>'id' = p_meal;
  else
    select m.value into selected_meal
      from jsonb_array_elements(plan->'meals') m where m.value->>'id' = p_meal;
  end if;

  if selected_meal is null or p_current_recipe is null
     or selected_meal->'recipe'->>'id' is distinct from p_current_recipe::text then
    raise exception 'La comida cambió o no corresponde a esa fecha. Vuelve a abrir el plan.' using errcode='22023';
  end if;

  if p_meal like '%:%' then
    perform public.substitute_weekly_recipe(p_member, p_meal, p_recipe);
  else
    perform public.substitute_recipe(p_member, p_meal::uuid, p_recipe);
  end if;
end $$;

revoke all on function public.substitute_current_plan_recipe(uuid,uuid,date,text,uuid,uuid)
  from public,anon;
grant execute on function public.substitute_current_plan_recipe(uuid,uuid,date,text,uuid,uuid)
  to authenticated;
