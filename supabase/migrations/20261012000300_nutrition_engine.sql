-- Cálculos y recomendaciones autoritativos en Postgres, compartidos entre gimnasios.
create or replace function public.nutrition_targets(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; p public.nutrition_policies%rowtype; w numeric; h numeric; age int;
  bmr numeric; activity numeric; tdee numeric; target numeric; protein numeric; fat numeric; carbs numeric;
  adjustment numeric; floor numeric;
begin
  g:=public.require_member(p_member);
  select raw into a from public.onboarding_responses where member_id=p_member order by created_at desc limit 1;
  if a is null then raise exception 'Completa el cuestionario' using errcode='22023'; end if;
  select np.* into p from public.nutrition_policies np
    where np.id=coalesce((select policy_id from public.gym_nutrition_settings where gym_id=g),'adult-balanced-v1') and np.active;
  if p.id is null then raise exception 'Política no disponible' using errcode='22023'; end if;
  age:=(a->>'age')::int;
  if age<18 or coalesce((a->>'professional_review')::boolean,false)
    or coalesce(length(trim(a->>'allergies')),0)>0 then
    return jsonb_build_object('requires_professional',true,'policy_id',p.id,'policy_version',p.version,
      'message','Tu caso requiere revisión profesional antes de asignar metas o comidas.');
  end if;
  w:=(a->>'weight_kg')::numeric; h:=(a->>'height_cm')::numeric;
  if w not between 20 and 400 or h not between 100 and 250 or age not between 18 and 100 then
    raise exception 'Medidas fuera de rango' using errcode='22023'; end if;
  bmr:=p.weight_coefficient*w+p.height_coefficient*h+p.age_coefficient*age+
    case when a->>'sex'='masculino' then p.male_offset else p.female_offset end;
  activity:=coalesce(nullif(a->>'activity_factor','')::numeric,p.default_activity_factor);
  if activity not between 1.2 and 2.0 then raise exception 'Actividad inválida' using errcode='22023'; end if;
  tdee:=bmr*activity;
  adjustment:=case a->>'goal' when 'grasa' then -p.deficit_fraction when 'musculo' then p.surplus_fraction else 0 end;
  floor:=case when a->>'sex'='masculino' then p.male_floor_kcal else p.female_floor_kcal end;
  target:=greatest(floor,round((tdee*(1+adjustment))/10)*10);
  protein:=round(w*p.protein_g_kg,1); fat:=round(w*p.fat_g_kg,1);
  -- No se devuelve un objetivo imposible: el presupuesto calórico debe cubrir P/G.
  if 4*protein+9*fat>target then
    return jsonb_build_object('requires_professional',true,'message','Las metas requieren revisión profesional.');
  end if;
  carbs:=round((target-4*protein-9*fat)/4,1);
  return jsonb_build_object('requires_professional',false,'policy_id',p.id,'policy_version',p.version,
    'bmr',round(bmr,2),'activity_factor',activity,'tdee',round(tdee,2),'adjustment_fraction',adjustment,
    'kcal',target,'protein_g',protein,'fat_g',fat,'carbs_g',carbs,'floor_applied',target>round(tdee*(1+adjustment)/10)*10,
    'method','mifflin_st_jeor','sources',p.source_urls,'estimated',true);
end $$;

create or replace function public.recommend_recipes(p_member uuid,p_type public.meal_type)
returns setof public.recipe_nutrients
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; v_allergens text[]; diet text;
begin
  g:=public.require_member(p_member);
  select raw into a from public.onboarding_responses where member_id=p_member order by created_at desc limit 1;
  if a is null or (public.nutrition_targets(p_member)->>'requires_professional')::boolean then return; end if;
  v_allergens:=array(select jsonb_array_elements_text(coalesce(a->'allergens','[]'::jsonb)));
  diet:=a->>'diet_mode';
  return query select n.* from public.recipe_nutrients n
    where p_type=any(n.meal_types) and n.nutrients_complete and n.kcal>0
      and (diet<>'vegana' or n.vegan) and (diet<>'vegetariana' or n.vegetarian)
      and not exists(select 1 from public.gym_recipe_settings s where s.gym_id=g and s.recipe_id=n.id and not s.enabled)
      and not exists(select 1 from public.recipe_ingredients ri join public.food_library f on f.id=ri.food_id
        where ri.recipe_id=n.id and (f.allergens && v_allergens or 'desconocido'=any(f.allergens)))
    order by n.minutes,n.id;
end $$;

create or replace function public.generate_recipe_plan(p_member uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; targets jsonb; plan uuid; meal uuid; recipe public.recipe_nutrients%rowtype;
  kind public.meal_type; fraction numeric; multiplier numeric; idx int:=0; chosen uuid[];
begin
  g:=public.require_member(p_member);
  if not exists(select 1 from public.profiles where id=p_member and onboarding_done and consent_health_at is not null) then
    raise exception 'Completa el cuestionario y consentimiento' using errcode='42501'; end if;
  if not exists(select 1 from public.memberships m join public.gyms gy on gy.id=m.gym_id
    where m.member_id=p_member and m.gym_id=g and m.starts_on<=(now() at time zone gy.timezone)::date
      and m.ends_on>=(now() at time zone gy.timezone)::date and m.status in ('activa','por_vencer')) then
    raise exception 'Membresía no vigente' using errcode='42501'; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_member::text,2));
  targets:=public.nutrition_targets(p_member);
  if (targets->>'requires_professional')::boolean then
    raise exception 'Se necesita revisión profesional; no se genera un plan automático' using errcode='22023'; end if;
  -- Se valida todo el catálogo antes de desactivar el plan previo.
  foreach kind in array array['desayuno','almuerzo','snack','cena']::public.meal_type[] loop
    if not exists(select 1 from public.recommend_recipes(p_member,kind)) then
      raise exception 'No hay recetas compatibles para %; revisa catálogo/alergias',kind using errcode='22023'; end if;
  end loop;
  chosen:=public.choose_recipe_ids(p_member,targets);
  if chosen is null then raise exception 'No hay porciones compatibles con tus metas' using errcode='22023'; end if;
  update public.nutrition_plans set active=false where member_id=p_member and gym_id=g and active;
  insert into public.nutrition_plans(gym_id,member_id,kcal_target,protein_g,carbs_g,fat_g,water_ml,
    source,policy_id,policy_version,calculation,onboarding_fingerprint)
  values(g,p_member,(targets->>'kcal')::numeric,(targets->>'protein_g')::numeric,
    (targets->>'carbs_g')::numeric,(targets->>'fat_g')::numeric,3000,'plantilla',
    targets->>'policy_id',(targets->>'policy_version')::int,targets,
    md5((select raw::text from onboarding_responses where member_id=p_member order by created_at desc limit 1))) returning id into plan;
  foreach kind in array array['desayuno','almuerzo','snack','cena']::public.meal_type[] loop
    idx:=idx+1;
    fraction:=case kind when 'desayuno' then 0.25 when 'almuerzo' then 0.35 when 'snack' then 0.15 else 0.25 end;
    select * into recipe from public.recipe_nutrients where id=chosen[idx];
    multiplier:=round(((targets->>'kcal')::numeric*fraction)/recipe.kcal,4);
    if multiplier not between 0.25 and 4 then
      raise exception 'No hay una porción razonable en el catálogo' using errcode='22023'; end if;
    insert into public.meals(gym_id,plan_id,type,"order",recipe_id,portion_multiplier)
      values(g,plan,kind,idx,recipe.id,multiplier) returning id into meal;
  end loop;
  return plan;
end $$;

-- Sustituir comida exige el mismo filtro de alergias/preferencias y conserva kcal.
create or replace function public.substitute_recipe(p_member uuid,p_meal uuid,p_recipe uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; m public.meals%rowtype; oldkcal numeric; replacement public.recipe_nutrients%rowtype;
begin
  g:=public.require_active_member(p_member);
  perform pg_advisory_xact_lock(hashtextextended(p_member::text,2));
  select mm.* into m from public.meals mm join public.nutrition_plans np on np.id=mm.plan_id
    where mm.id=p_meal and np.member_id=p_member and np.gym_id=g and np.active for update of mm;
  if m.id is null then raise exception 'Comida no autorizada' using errcode='42501'; end if;
  select * into replacement from public.recommend_recipes(p_member,m.type) where id=p_recipe;
  if replacement.id is null then raise exception 'Receta no compatible' using errcode='22023'; end if;
  select kcal*m.portion_multiplier into oldkcal from public.recipe_nutrients where id=m.recipe_id;
  if oldkcal is null or oldkcal/replacement.kcal not between 0.25 and 4 then raise exception 'Porción no válida' using errcode='22023'; end if;
  update public.meals set recipe_id=p_recipe,portion_multiplier=round(oldkcal/replacement.kcal,4) where id=p_meal;
end $$;

revoke all on function public.nutrition_targets(uuid),public.recommend_recipes(uuid,public.meal_type),
  public.generate_recipe_plan(uuid),public.substitute_recipe(uuid,uuid,uuid) from public,anon;
grant execute on function public.nutrition_targets(uuid),public.recommend_recipes(uuid,public.meal_type),
  public.generate_recipe_plan(uuid),public.substitute_recipe(uuid,uuid,uuid) to authenticated;
