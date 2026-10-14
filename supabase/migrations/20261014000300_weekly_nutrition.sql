-- Exact pantry availability rather than fuzzy preference.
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
   and (diet<>'vegana' or n.vegan) and (diet<>'vegetariana' or n.vegetarian)
   and not exists(select 1 from gym_recipe_settings s where s.gym_id=g and s.recipe_id=n.id and not s.enabled)
   and not exists(select 1 from recipe_ingredients ri join food_library f on f.id=ri.food_id where ri.recipe_id=n.id
     and (not f.ingredient_reviewed or f.allergens && v_allergens or 'desconocido'=any(f.allergens)))
 order by (select count(*) from recipe_ingredients ri join food_library f on f.id=ri.food_id
     cross join jsonb_array_elements_text(coalesce(a->'pantry','[]'::jsonb)) as pantry(term)
     where ri.recipe_id=n.id and (f.name ilike '%'||pantry.term||'%' or f.food_group ilike '%'||pantry.term||'%')) desc,
   n.minutes,n.id;
end $$;

create or replace function public.choose_recipe_ids(p_member uuid, p_targets jsonb)
returns uuid[]
language sql stable security definer set search_path = public, pg_temp as $$
 with targets as (select (p_targets->>'kcal')::numeric k,(p_targets->>'protein_g')::numeric p,
   (p_targets->>'carbs_g')::numeric c,(p_targets->>'fat_g')::numeric f),
 -- Despensa del socio (última respuesta del cuestionario) como arreglo de texto.
 pan as (select coalesce(array(
   select jsonb_array_elements_text(
     coalesce((select raw->'pantry' from public.onboarding_responses
               where member_id=p_member order by created_at desc limit 1),'[]'::jsonb))
   union select f.name from food_library f where f.id::text in (
     select jsonb_array_elements_text(coalesce((select raw->'pantry_food_ids' from onboarding_responses
       where member_id=p_member order by created_at desc limit 1),'[]')))
 ),'{}'::text[]) terms),
 b as materialized(select r.*,t.k*.25/r.kcal m,
   public.pantry_hits(r.id,pan.terms) hits
   from public.recommend_recipes(p_member,'desayuno') r cross join targets t cross join pan
   where t.k*.25/r.kcal between .25 and 4),
 l as materialized(select r.*,t.k*.35/r.kcal m,
   public.pantry_hits(r.id,pan.terms) hits
   from public.recommend_recipes(p_member,'almuerzo') r cross join targets t cross join pan
   where t.k*.35/r.kcal between .25 and 4),
 s as materialized(select r.*,t.k*.15/r.kcal m,
   public.pantry_hits(r.id,pan.terms) hits
   from public.recommend_recipes(p_member,'snack') r cross join targets t cross join pan
   where t.k*.15/r.kcal between .25 and 4),
 d as materialized(select r.*,t.k*.25/r.kcal m,
   public.pantry_hits(r.id,pan.terms) hits
   from public.recommend_recipes(p_member,'cena') r cross join targets t cross join pan
   where t.k*.25/r.kcal between .25 and 4)
 select array[b.id,l.id,s.id,d.id]
 from b cross join l cross join s cross join d cross join targets t
 where (p_targets->>'max_carbs' is null or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m<=(p_targets->>'max_carbs')::numeric)
   and (not coalesce((p_targets->>'recovery_snack')::boolean,false) or s.protein_g*s.m>0 and s.carbs_g*s.m>0)
 order by
   2*abs(b.protein_g*b.m+l.protein_g*l.m+s.protein_g*s.m+d.protein_g*d.m-t.p)/greatest(1,t.p)
   +abs(b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m-t.c)/greatest(1,t.c)
   +abs(b.fat_g*b.m+l.fat_g*l.m+s.fat_g*s.m+d.fat_g*d.m-t.f)/greatest(1,t.f)
   +case when l.id=d.id then .1 else 0 end
   -- Preferencia de despensa: resta un poco por cada ingrediente de la despensa
   -- usado (más uso => clave de orden menor => se prefiere esa combinación).
   -0.03*(b.hits+l.hits+s.hits+d.hits),
   b.minutes+l.minutes+s.minutes+d.minutes,b.id,l.id,s.id,d.id limit 1
$$;

create table public.weekly_nutrition(
 member_id uuid primary key references profiles(id),gym_id uuid not null references gyms(id),
 base_plan uuid not null references nutrition_plans(id),days jsonb not null);
alter table weekly_nutrition enable row level security;
revoke all on weekly_nutrition from anon,authenticated;
-- Mutations are exclusively through validated RPCs; no direct member writes.
create or replace function public.recipe_with_ingredients(p_recipe uuid) returns jsonb
language sql stable security invoker set search_path=public,pg_temp as $$
 select to_jsonb(n)||jsonb_build_object('ingredients',coalesce((select jsonb_agg(jsonb_build_object(
 'food_id',f.id,'name',f.name,'grams',i.grams/n.servings,'kcal',f.kcal*i.grams/100/n.servings,
 'source_url',f.source_url,'preparation_state',f.preparation_state)) from recipe_ingredients i
 join food_library f on f.id=i.food_id where i.recipe_id=n.id),'[]'::jsonb)) from recipe_nutrients n where n.id=p_recipe;
$$;
create or replace function public.get_weekly_nutrition(p_member uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; base jsonb; a jsonb; targets jsonb; training_ids uuid[]; rest_ids uuid[];
  day int; idx int; kind meal_type; fraction numeric; rec recipe_nutrients%rowtype;
  meals jsonb; days jsonb:='[]'; schedule jsonb; chosen uuid[]; training bool; cached jsonb; mult numeric;
begin
 g:=public.require_active_member(p_member);base:=public.get_recipe_plan(p_member);
 if base is null then return null;end if;
 select raw into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
 schedule:=coalesce(a->'training_schedule','{}');
 -- Legacy profiles have no schedule; do not invent chosen weekdays.
 if schedule='{}'::jsonb then return base;end if;
 select w.days into cached from weekly_nutrition w where w.member_id=p_member and w.gym_id=g and w.base_plan=(base->>'id')::uuid;
 if cached is not null and exists(select 1 from jsonb_array_elements(cached) d
 cross join jsonb_array_elements(d->'meals') m where not exists(select 1 from public.recommend_recipes(p_member,(m->>'type')::meal_type) n
 where n.id=(m->'recipe'->>'id')::uuid and public.recipe_with_ingredients(n.id)=m->'recipe')) then cached:=null;end if;
 if cached is not null then return base||jsonb_build_object('week',cached,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids');end if;
 targets:=public.nutrition_targets(p_member);
 training_ids:=public.choose_recipe_ids(p_member,targets||'{"recovery_snack":true}'::jsonb);
 if training_ids is null then raise exception 'No hay recetas para recuperación; añade una proteína y un carbohidrato a tu despensa.' using errcode='22023';end if;
 -- Carb ceiling relative to the actual selected training template.
 select sum(n.carbs_g*(targets->>'kcal')::numeric*
   case ord when 1 then .25 when 2 then .35 when 3 then .15 else .25 end/n.kcal)
 into mult from unnest(training_ids) with ordinality c(id,ord) join recipe_nutrients n on n.id=c.id;
 rest_ids:=public.choose_recipe_ids(p_member,targets||jsonb_build_object('max_carbs',mult*.95,
 'carbs_g',(targets->>'carbs_g')::numeric*.85,
 'fat_g',((targets->>'kcal')::numeric-4*(targets->>'protein_g')::numeric-4*(targets->>'carbs_g')::numeric*.85)/9));
 if rest_ids is null and (select count(*) from jsonb_each(schedule))<7 then
 raise exception 'No hay un menú de descanso compatible con menos carbohidratos. Agrega ingredientes o pide revisar el catálogo.' using errcode='22023';end if;
 for day in 1..7 loop
   training:=schedule ? day::text;chosen:=case when training then training_ids else rest_ids end;
   idx:=0;meals:='[]';
   foreach kind in array array['desayuno','almuerzo','snack','cena']::meal_type[] loop
     idx:=idx+1;select * into rec from recipe_nutrients where id=chosen[idx];
     fraction:=case idx when 1 then .25 when 2 then .35 when 3 then .15 else .25 end;
     meals:=meals||jsonb_build_array(jsonb_build_object('id',day||':'||idx,'type',kind,
       'portion_multiplier',round((targets->>'kcal')::numeric*fraction/rec.kcal,4),
       'recipe',public.recipe_with_ingredients(rec.id)));
   end loop;
   days:=days||jsonb_build_array(jsonb_build_object('weekday',day,'training',training,
     'slot',schedule->>day::text,'meals',meals));
 end loop;
 insert into weekly_nutrition(member_id,gym_id,base_plan,days) values(p_member,g,(base->>'id')::uuid,days)
 on conflict(member_id) do update set gym_id=excluded.gym_id,base_plan=excluded.base_plan,days=excluded.days;
 return base||jsonb_build_object('week',days,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids');
end $$;
create or replace function public.substitute_weekly_recipe(p_member uuid,p_meal text,p_recipe uuid) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; base jsonb; days jsonb; d jsonb; m jsonb; new_days jsonb:='[]'; new_meals jsonb; found bool:=false;
 replacement recipe_nutrients%rowtype; kcal numeric; mult numeric; old_carbs numeric; new_carbs numeric; train_carbs numeric;
begin
 g:=public.require_active_member(p_member);perform pg_advisory_xact_lock(hashtextextended(p_member::text,2));
 base:=public.get_weekly_nutrition(p_member);days:=base->'week';
 if days is null then raise exception 'Plan semanal no disponible' using errcode='22023';end if;
 for d in select * from jsonb_array_elements(days) loop
 new_meals:='[]';
 for m in select * from jsonb_array_elements(d->'meals') loop
 if m->>'id'=p_meal then
   select * into replacement from public.recommend_recipes(p_member,(m->>'type')::meal_type) where id=p_recipe;
   if replacement.id is null then raise exception 'Receta incompatible' using errcode='22023';end if;
   kcal:=(m->'recipe'->>'kcal')::numeric*(m->>'portion_multiplier')::numeric;
   mult:=round(kcal/replacement.kcal,4);
   if mult not between .25 and 4 then raise exception 'Porción no válida' using errcode='22023';end if;
   if (d->>'training')::boolean and m->>'type'='snack' and
     (replacement.protein_g*mult<=0 or replacement.carbs_g*mult<=0) then
     raise exception 'Elige una recuperación con proteína y carbohidratos' using errcode='22023';end if;
   m:=m||jsonb_build_object('portion_multiplier',mult,'recipe',public.recipe_with_ingredients(p_recipe));found:=true;
 end if;
 new_meals:=new_meals||jsonb_build_array(m);
 end loop;
 new_days:=new_days||jsonb_build_array(d||jsonb_build_object('meals',new_meals));
 end loop;
 if not found then raise exception 'Comida no autorizada' using errcode='42501';end if;
 select min(c) into train_carbs from (select sum((meal_node->'recipe'->>'carbs_g')::numeric*(meal_node->>'portion_multiplier')::numeric) c
 from jsonb_array_elements(new_days) day_node cross join jsonb_array_elements(day_node->'meals') meal_node where (day_node->>'training')::boolean group by day_node->>'weekday') x;
 if exists(select 1 from jsonb_array_elements(new_days) day_node where not (day_node->>'training')::boolean and
 (select sum((meal_node->'recipe'->>'carbs_g')::numeric*(meal_node->>'portion_multiplier')::numeric) from jsonb_array_elements(day_node->'meals') meal_node)>=train_carbs)
 then raise exception 'La sustitución rompe la diferencia entre entrenamiento y descanso' using errcode='22023';end if;
 update weekly_nutrition set days=new_days where member_id=p_member and gym_id=g;
end $$;
revoke all on function recipe_with_ingredients(uuid),get_weekly_nutrition(uuid),substitute_weekly_recipe(uuid,text,uuid) from public,anon;
grant execute on function get_weekly_nutrition(uuid),substitute_weekly_recipe(uuid,text,uuid) to authenticated;
-- Existing detail URL remains stable; ingredient identities enable shopping lists.
create or replace function public.get_recipe(p_recipe uuid) returns jsonb
language sql stable security invoker set search_path=public,pg_temp as $$
 select public.recipe_with_ingredients(p_recipe) where not exists(select 1 from gym_recipe_settings
 where gym_id=public.auth_gym_id() and recipe_id=p_recipe and not enabled)
$$;
grant execute on function public.recipe_with_ingredients(uuid) to authenticated;

create or replace function public.missing_pantry_ingredients(p_member uuid,p_type meal_type) returns text
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; candidate uuid; result text; banned text[];
begin
 g:=public.require_active_member(p_member);
 select raw into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a is null then return 'Completa tu cuestionario';end if;
 banned:=array(select jsonb_array_elements_text(coalesce(a->'allergens','[]'))) || array(select jsonb_array_elements_text(coalesce(a->'excluded_allergens','[]')));
 select n.id into candidate from recipe_nutrients n join recipe_library lib on lib.id=n.id
 where p_type=any(n.meal_types) and n.nutrients_complete and n.kcal>0 and (lib.gym_id is null or lib.gym_id=g)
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
revoke all on function missing_pantry_ingredients(uuid,meal_type) from public,anon,authenticated;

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
    if not exists(select 1 from public.recommend_recipes(p_member,kind)) then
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

