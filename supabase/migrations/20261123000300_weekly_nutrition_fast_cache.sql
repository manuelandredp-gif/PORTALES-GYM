-- Apertura de Comidas más rápida (23/11/2026). La semana guardada se validaba
-- con una búsqueda de recetas por cada una de las 28 comidas; ahora se hace una
-- por tipo de comida (4), con exactamente las mismas condiciones de validez.

-- Versión de las reglas de la semana; subirla invalida las semanas guardadas.
create or replace function public.weekly_nutrition_version() returns int
language sql immutable as $$ select 2 $$;

-- Una semana guardada es válida si cada receta sigue permitida para su tipo de
-- comida (alergias, dieta, despensa, gimnasio) y su contenido no cambió.
create or replace function public.weekly_nutrition_cache_valid(p_member uuid,p_days jsonb) returns boolean
language sql stable security definer set search_path=public,pg_temp as $$
 with meals as materialized (
   select (d->>'variety_version')::int version,(m->>'type')::meal_type kind,
     (m->'recipe'->>'id')::uuid recipe_id,m->'recipe' recipe
   from jsonb_array_elements(p_days) d cross join jsonb_array_elements(d->'meals') m),
 allowed as materialized (
   select k.kind,n.id from (select distinct kind from meals) k
   cross join lateral public.recommend_recipes(p_member,k.kind) n)
 select jsonb_typeof(p_days)='array' and exists(select 1 from meals) and not exists(
   select 1 from meals x where x.version is distinct from public.weekly_nutrition_version()
     or not exists(select 1 from allowed a where a.kind=x.kind and a.id=x.recipe_id)
     or public.recipe_with_ingredients(x.recipe_id) is distinct from x.recipe)
$$;
revoke all on function public.weekly_nutrition_cache_valid(uuid,jsonb) from public,anon,authenticated;

create or replace function public.get_weekly_nutrition(p_member uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; base jsonb; a jsonb; targets jsonb; training_ids uuid[]; rest_ids uuid[];
  day int; idx int; kind meal_type; fraction numeric; rec recipe_nutrients%rowtype;
  meals jsonb; days jsonb:='[]'; used_ids uuid[]:='{}'; previous_families jsonb:='[]'; candidate uuid[]; day_targets jsonb; training_carbs numeric; schedule jsonb; chosen uuid[]; training bool; cached jsonb; mult numeric;
begin
 g:=public.require_active_member(p_member);base:=public.get_recipe_plan(p_member);
 if base is null then return null;end if;
 select raw into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
 schedule:=coalesce(a->'training_schedule','{}');
 -- Legacy profiles have no schedule; do not invent chosen weekdays.
 if schedule='{}'::jsonb then return base;end if;
 select w.days into cached from weekly_nutrition w where w.member_id=p_member and w.gym_id=g and w.base_plan=(base->>'id')::uuid;
 if cached is not null and not public.weekly_nutrition_cache_valid(p_member,cached) then cached:=null;end if;
 if cached is not null then return base||jsonb_build_object('week',cached,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids');end if;
 targets:=public.nutrition_targets(p_member);
 training_ids:=public.choose_recipe_ids(p_member,targets||'{"recovery_snack":true}'::jsonb);
 if training_ids is null then raise exception 'No hay recetas para recuperación; añade una proteína y un carbohidrato a tu despensa.' using errcode='22023';end if;
 -- Carb ceiling relative to the actual selected training template.
 select sum(n.carbs_g*(targets->>'kcal')::numeric*
   case ord when 1 then .25 when 2 then .35 when 3 then .15 else .25 end/n.kcal)
 into mult from unnest(training_ids) with ordinality c(id,ord) join recipe_nutrients n on n.id=c.id;
 training_carbs:=mult;
 rest_ids:=public.choose_recipe_ids(p_member,targets||jsonb_build_object('max_carbs',mult*.95,
 'carbs_g',(targets->>'carbs_g')::numeric*.85,
 'fat_g',((targets->>'kcal')::numeric-4*(targets->>'protein_g')::numeric-4*(targets->>'carbs_g')::numeric*.85)/9));
 if rest_ids is null and (select count(*) from jsonb_each(schedule))<7 then
 raise exception 'No hay un menú de descanso compatible con menos carbohidratos. Agrega ingredientes o pide revisar el catálogo.' using errcode='22023';end if;
 for day in 1..7 loop
   training:=schedule ? day::text;chosen:=case when training then training_ids else rest_ids end;
   day_targets:=targets||jsonb_build_object('avoid_ids',to_jsonb(used_ids),'avoid_families',previous_families);
   if training then
     day_targets:=day_targets||jsonb_build_object('recovery_snack',true,'min_carbs',training_carbs);
   else
     day_targets:=day_targets||jsonb_build_object('max_carbs',training_carbs*.95,
       'carbs_g',(targets->>'carbs_g')::numeric*.85,
       'fat_g',((targets->>'kcal')::numeric-4*(targets->>'protein_g')::numeric-4*(targets->>'carbs_g')::numeric*.85)/9);
   end if;
   candidate:=public.choose_recipe_ids(p_member,day_targets);
   if candidate is not null then chosen:=candidate;end if;
   used_ids:=used_ids||chosen;
   select jsonb_agg(distinct regexp_replace(lower(split_part(name,' ',1)),'[^[:alpha:]]','','g')) into previous_families
     from recipe_nutrients where id=any(chosen);
   idx:=0;meals:='[]';
   foreach kind in array array['desayuno','almuerzo','snack','cena']::meal_type[] loop
     idx:=idx+1;select * into rec from recipe_nutrients where id=chosen[idx];
     fraction:=case idx when 1 then .25 when 2 then .35 when 3 then .15 else .25 end;
     meals:=meals||jsonb_build_array(jsonb_build_object('id',day||':'||idx,'type',kind,
       'portion_multiplier',round((targets->>'kcal')::numeric*fraction/rec.kcal,4),
       'recipe',public.recipe_with_ingredients(rec.id)));
   end loop;
   days:=days||jsonb_build_array(jsonb_build_object('variety_version',public.weekly_nutrition_version(),'weekday',day,'training',training,
     'slot',schedule->>day::text,'meals',meals));
 end loop;
 insert into weekly_nutrition(member_id,gym_id,base_plan,days) values(p_member,g,(base->>'id')::uuid,days)
 on conflict(member_id) do update set gym_id=excluded.gym_id,base_plan=excluded.base_plan,days=excluded.days;
 return base||jsonb_build_object('week',days,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids');
end $$;
