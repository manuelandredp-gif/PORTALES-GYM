-- Correcciones de la revisión del 27/11/2026. Cada función conserva su firma,
-- permisos y validaciones; solo cambia lo indicado en su comentario.

-- 1) Despensa sin perder la rutina.
create or replace function public.update_member_pantry(p_member uuid,p_food_ids uuid[],p_strict boolean,p_expected_gym uuid default null) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; old_fingerprint text; response_id uuid; selected_ids uuid[]; old_ids uuid[];
begin
 if p_member is distinct from auth.uid() then raise exception 'Solo tu despensa' using errcode='42501';end if;
 g:=public.require_active_member(p_member);
 if p_expected_gym is not null and p_expected_gym is distinct from g then
  raise exception 'El gimnasio de tu sesión cambió' using errcode='42501';end if;
 if p_food_ids is null or p_strict is null or cardinality(p_food_ids)>2000 or array_position(p_food_ids,null) is not null then
  raise exception 'Selección de ingredientes inválida' using errcode='22023';end if;
 select coalesce(array_agg(distinct id order by id),'{}') into selected_ids from unnest(p_food_ids) x(id);
 if exists(select 1 from unnest(selected_ids) x(id) where not exists(select 1 from food_library f where f.id=x.id)) then
  raise exception 'Un ingrediente ya no está disponible' using errcode='22023';end if;
 if p_strict and cardinality(selected_ids)=0 then raise exception 'Marca tus ingredientes o desactiva el modo estricto' using errcode='22023';end if;
 if not exists(select 1 from profiles where id=p_member and consent_health_at is not null and onboarding_done) then
  raise exception 'Completa primero tus preferencias' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,1));
 select id,raw into response_id,a from onboarding_responses where member_id=p_member and gym_id=g order by created_at desc limit 1 for update;
 if a is null then raise exception 'Completa primero tus preferencias' using errcode='22023';end if;
 select coalesce(array_agg(distinct id::uuid order by id::uuid),'{}') into old_ids
  from jsonb_array_elements_text(coalesce(a->'pantry_food_ids','[]')) x(id);
 if old_ids=selected_ids and coalesce((a->>'pantry_strict')::boolean,false)=p_strict and coalesce(a->'pantry','[]')='[]'::jsonb then
  delete from weekly_nutrition where member_id=p_member and gym_id=g and
   exists(select 1 from jsonb_array_elements(days) d where coalesce((d->>'variety_version')::int,0)<>2);
  return;end if;
 old_fingerprint:=md5(a::text);
 a:=a||jsonb_build_object('pantry_food_ids',to_jsonb(selected_ids),'pantry_strict',p_strict,'pantry','[]'::jsonb);
 update onboarding_responses set raw=a,food_prefs=coalesce(food_prefs,'{}')||jsonb_build_object('pantry','[]'::jsonb)
  where id=response_id and member_id=p_member and gym_id=g;
 -- La despensa no cambia el entrenamiento: la rutina vigente sigue siendo la misma.
 update routines set onboarding_fingerprint=md5(a::text)
  where member_id=p_member and gym_id=g and active and onboarding_fingerprint=old_fingerprint;
 delete from weekly_nutrition where member_id=p_member and gym_id=g;
 if not coalesce((public.nutrition_targets(p_member)->>'requires_professional')::boolean,true) then
  perform public.generate_recipe_plan(p_member);
 end if;
 -- Any incompatible strict pantry raises and rolls back both selection and plan.
end $$;

-- 2) Renovación anticipada.
create or replace function public.admin_save_membership(p_member uuid,p_plan uuid,p_start date,p_end date,p_status public.membership_status)
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; mid uuid;
begin
 g:=public.require_staff();
 if not exists(select 1 from profiles where id=p_member and gym_id=g and role='socio' and deleted_at is null)
   or not exists(select 1 from membership_plans where id=p_plan and gym_id=g) then raise exception 'Socio o plan no autorizado' using errcode='42501'; end if;
 if p_start is null or p_end is null or p_end<p_start or p_end-p_start>1095 or p_status is null then
   raise exception 'Revisa las fechas de membresía' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,6));
 -- Solo se reemplaza lo que se cruza con la nueva: la vigente termina el día
 -- anterior y las que empezaban desde esa fecha quedan vencidas.
 update public.memberships set ends_on=p_start-1 where member_id=p_member and gym_id=g
   and status in ('activa','por_vencer') and starts_on<p_start and ends_on>=p_start;
 update public.memberships set status='vencida' where member_id=p_member and gym_id=g
   and status in ('activa','por_vencer') and starts_on>=p_start;
 insert into public.memberships(gym_id,member_id,plan_id,starts_on,ends_on,status)
 values(g,p_member,p_plan,p_start,p_end,p_status) returning id into mid;
 insert into public.audit_log(gym_id,actor_id,action,table_name,row_id) values(g,auth.uid(),'renovar_membresia','memberships',mid);
 return mid;
end $$;

-- 3) Reprogramar para hoy por la noche.
create or replace function public.reschedule_my_training_entry(
  p_entry uuid,
  p_next_date date,
  p_note text default ''
) returns public.training_calendar_entries
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; entry public.training_calendar_entries;
begin
  g := public.auth_gym_id();
  select * into entry from public.training_calendar_entries
    where id=p_entry and member_id=auth.uid() and gym_id=g for update;
  if entry.id is null then raise exception 'Calendario no autorizado' using errcode='42501'; end if;
  if entry.state in ('completed','planned_rest') then
    raise exception 'No se puede reprogramar una sesión realizada o un descanso planificado' using errcode='22023';
  end if;
  if p_next_date < (select (now() at time zone gy.timezone)::date from public.gyms gy where gy.id=g) then raise exception 'No se puede reprogramar hacia el pasado' using errcode='22023'; end if;
  -- Guard conservative recovery: until editorial recovery groups are assigned
  -- to every template, no session may be placed next to another planned one.
  if exists(
    select 1 from public.training_calendar_entries other
    where other.gym_id=g and other.member_id=auth.uid() and other.id<>entry.id
      and other.state in ('scheduled','rescheduled')
      and abs(other.scheduled_for - p_next_date) <= 1
  ) then
    raise exception 'La fecha crea un conflicto de recuperación; elige otro día o consulta al entrenador' using errcode='22023';
  end if;
  update public.training_calendar_entries
    set original_scheduled_for=coalesce(original_scheduled_for, scheduled_for),
        scheduled_for=p_next_date, state='rescheduled', note=left(trim(coalesce(p_note,'')),500)
    where id=entry.id returning * into entry;
  insert into public.audit_log(gym_id,actor_id,action,table_name,row_id)
    values(g,auth.uid(),'reprogramar_sesion_entrenamiento','training_calendar_entries',entry.id);
  return entry;
end $$;

-- 4) Registrar peso con despensa estricta.
create or replace function public.record_member_weight(p_member uuid,p_date date,p_weight numeric) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; today date;
begin
 g:=public.require_active_member(p_member);
 select (now() at time zone timezone)::date into today from gyms where id=g;
 if p_date is null or p_date>today or p_date<today-3650 or p_weight is null or p_weight not between 20 and 400
 then raise exception 'Fecha o peso inválidos' using errcode='22023';end if;
 if not exists(select 1 from profiles where id=p_member and consent_health_at is not null and onboarding_done)
 then raise exception 'Falta consentimiento o cuestionario' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,2));
 insert into member_weight_history(gym_id,member_id,measured_on,weight_kg) values(g,p_member,p_date,p_weight)
 on conflict(member_id,measured_on) do update set gym_id=excluded.gym_id,weight_kg=excluded.weight_kg,created_at=now();
 -- All derived plans are regenerated using the latest chronological measurement.
 if not coalesce((public.nutrition_targets(p_member)->>'requires_professional')::boolean,true) then
 begin perform public.generate_recipe_plan(p_member);
 -- Sin porciones compatibles el plan anterior queda oculto por sus metas; el peso no se pierde.
 exception when sqlstate '22023' then null; end;
 end if;
end $$;

-- 5) Despensa insuficiente: no sugerir ni contar recetas con suplemento.
create or replace function public.missing_pantry_ingredients(p_member uuid,p_type meal_type) returns text
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; candidate uuid; result text; banned text[];
begin
 g:=public.require_active_member(p_member);
 select raw into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a is null then return 'Completa tu cuestionario';end if;
 banned:=array(select jsonb_array_elements_text(coalesce(a->'allergens','[]'))) || array(select jsonb_array_elements_text(coalesce(a->'excluded_allergens','[]')));
 select n.id into candidate from recipe_nutrients n join recipe_library lib on lib.id=n.id
 where p_type=any(n.meal_types) and n.nutrients_complete and n.kcal>0
 -- El plan automático no usa recetas con suplemento: sugerirlas no ayuda.
 and not 'requiere_suplemento'=any(n.tags) and (lib.gym_id is null or lib.gym_id=g)
 and (a->>'diet_mode'<>'vegana' or n.vegan) and (a->>'diet_mode'<>'vegetariana' or n.vegetarian)
 and not exists(select 1 from gym_recipe_settings gs where gs.gym_id=g and gs.recipe_id=n.id and not gs.enabled)
 and not exists(select 1 from recipe_ingredients i join food_library f on f.id=i.food_id where i.recipe_id=n.id
   and (not f.ingredient_reviewed or f.allergens && banned or 'desconocido'=any(f.allergens)))
 order by (select count(*) from recipe_ingredients i where i.recipe_id=n.id and not i.food_id::text in
 (select jsonb_array_elements_text(coalesce(a->'pantry_food_ids','[]')))),n.minutes,n.id limit 1;
 select string_agg(f.name,', ' order by f.name) into result from recipe_ingredients i join food_library f on f.id=i.food_id
 where i.recipe_id=candidate and not f.id::text in (select jsonb_array_elements_text(coalesce(a->'pantry_food_ids','[]')));
 return coalesce(result,'consulta con tu gimnasio para ampliar el catálogo compatible');
end $$;

create or replace function public.generate_recipe_plan(p_member uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; targets jsonb; plan uuid; meal uuid; recipe public.recipe_nutrients%rowtype;
  kind public.meal_type; fraction numeric; multiplier numeric; idx int:=0; chosen uuid[]; suggestion text;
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
    -- Solo cuentan las recetas que el plan automático puede elegir.
    if not exists(select 1 from public.recommend_recipes(p_member,kind) r where not 'requiere_suplemento'=any(r.tags)) then
      suggestion:=public.missing_pantry_ingredients(p_member,kind);
      raise exception 'No hay recetas compatibles para %. Ingredientes que puedes agregar: %',kind,suggestion using errcode='22023'; end if;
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
