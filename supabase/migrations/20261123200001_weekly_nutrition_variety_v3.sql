-- La ruta de caché de 20261123000300 se conserva literalmente; esta versión
-- solo sustituye la selección que ocurre cuando esa caché no es válida.
create or replace function public.weekly_nutrition_version() returns int language sql immutable as $$ select 3 $$;

create or replace function public.get_weekly_nutrition(p_member uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; base jsonb; a jsonb; targets jsonb; training_ids uuid[]; rest_ids uuid[];
 day int; idx int; kind meal_type; fraction numeric; rec recipe_nutrients%rowtype; meals jsonb; days jsonb:='[]';
 used_ids uuid[]:='{}'; used_proteins text[]:='{}'; used_carbs text[]:='{}'; day_proteins text[]; day_carbs text[];
 blocked_p text[]; blocked_c text[]; weekly_p text[]; weekly_c text[]; candidate uuid[]; day_targets jsonb;
 training_carbs numeric; schedule jsonb; chosen uuid[]; training bool; cached jsonb; mult numeric; relaxed jsonb:='[]';
 used_b text[]:='{}'; used_s text[]:='{}'; last_p text[]; blocked_b text[]; blocked_s text[]; bp text; sp text;
begin
 g:=public.require_active_member(p_member); base:=public.get_recipe_plan(p_member); if base is null then return null; end if;
 select raw into a from onboarding_responses where member_id=p_member order by created_at desc limit 1; schedule:=coalesce(a->'training_schedule','{}');
 if schedule='{}'::jsonb then return base; end if;
 -- Ruta de caché intacta de 20261123000300_weekly_nutrition_fast_cache.sql.
 select w.days into cached from weekly_nutrition w where w.member_id=p_member and w.gym_id=g and w.base_plan=(base->>'id')::uuid;
 if cached is not null and not public.weekly_nutrition_cache_valid(p_member,cached) then cached:=null;end if;
 if cached is not null then return base||jsonb_build_object('week',cached,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids');end if;
 perform public.ensure_recipe_variety_facts();
 targets:=public.nutrition_targets(p_member);
 training_ids:=public.choose_recipe_ids(p_member,targets||'{"recovery_snack":true}'::jsonb);
 if training_ids is null then raise exception 'No hay recetas para recuperación; añade una proteína y un carbohidrato a tu despensa.' using errcode='22023';end if;
 select sum(n.carbs_g*(targets->>'kcal')::numeric*case ord when 1 then .25 when 2 then .35 when 3 then .15 else .25 end/n.kcal) into mult from unnest(training_ids) with ordinality c(id,ord) join recipe_nutrients n on n.id=c.id;
 training_carbs:=mult;
 rest_ids:=public.choose_recipe_ids(p_member,targets||jsonb_build_object('max_carbs',mult*.95,'carbs_g',(targets->>'carbs_g')::numeric*.85,'fat_g',((targets->>'kcal')::numeric-4*(targets->>'protein_g')::numeric-4*(targets->>'carbs_g')::numeric*.85)/9));
 if rest_ids is null and (select count(*) from jsonb_each(schedule))<7 then raise exception 'No hay un menú de descanso compatible con menos carbohidratos. Agrega ingredientes o pide revisar el catálogo.' using errcode='22023';end if;
 for day in 1..7 loop
  training:=schedule ? day::text; relaxed:='[]'; day_proteins:='{}'; day_carbs:='{}';
  select coalesce(array_agg(x),'{}') into weekly_p from (select x from unnest(used_proteins) x group by x having count(*)>=6) q;
  select coalesce(array_agg(x),'{}') into weekly_c from (select x from unnest(used_carbs) x group by x having count(*)>=4) q;
  select coalesce(array_agg(x),'{}') into last_p from (select x from unnest(used_proteins) x group by x having count(*)=5) q;
  select coalesce(array_agg(x),'{}') into blocked_b from (select x from unnest(used_b) x group by x having count(*)>=2) q;
  select coalesce(array_agg(x),'{}') into blocked_s from (select x from unnest(used_s) x group by x having count(*)>=2) q;
  blocked_p:=weekly_p; blocked_c:=weekly_c;
  day_targets:=targets||jsonb_build_object('avoid_ids',to_jsonb(used_ids),'blocked_protein_codes',to_jsonb(blocked_p),'blocked_carb_codes',to_jsonb(blocked_c),
    'last_protein_families',to_jsonb(last_p),'blocked_breakfast_proteins',to_jsonb(blocked_b),'blocked_snack_proteins',to_jsonb(blocked_s),'enforce_daily_variety',true);
  if training then day_targets:=day_targets||jsonb_build_object('recovery_snack',true,'min_carbs',training_carbs); else day_targets:=day_targets||jsonb_build_object('max_carbs',training_carbs*.95,'carbs_g',(targets->>'carbs_g')::numeric*.85,'fat_g',((targets->>'kcal')::numeric-4*(targets->>'protein_g')::numeric-4*(targets->>'carbs_g')::numeric*.85)/9); end if;
  candidate:=public.choose_recipe_ids(p_member,day_targets);
  if candidate is null then
   day_targets:=day_targets-'blocked_protein_codes'-'blocked_carb_codes'-'last_protein_families'-'blocked_breakfast_proteins'-'blocked_snack_proteins'; candidate:=public.choose_recipe_ids(p_member,day_targets);
   relaxed:=jsonb_build_array('límite semanal de proteína, carbohidrato, desayuno o snack');
  end if;
  if candidate is null then
   day_targets:=day_targets-'avoid_ids'-'enforce_daily_variety'; candidate:=public.choose_recipe_ids(p_member,day_targets);
   relaxed:=relaxed||jsonb_build_array('receta repetida por restricción de catálogo');
  end if;
  if candidate is null then relaxed:=relaxed||jsonb_build_array('menú base por falta de alternativas');end if;
  chosen:=coalesce(candidate,case when training then training_ids else rest_ids end);
  used_ids:=used_ids||chosen;
  -- Por posición, para contar dos veces una familia repetida en el mismo día.
  select coalesce(array_agg(v.protein_family) filter (where v.protein_family is not null),'{}'),
    coalesce(array_agg(v.carb_family) filter (where v.carb_family is not null),'{}'),
    max(v.protein_family) filter (where c.ord=1),max(v.protein_family) filter (where c.ord=3)
    into day_proteins,day_carbs,bp,sp
    from unnest(chosen) with ordinality c(id,ord) left join public.recipe_variety_facts v on v.id=c.id;
  used_proteins:=used_proteins||day_proteins; used_carbs:=used_carbs||day_carbs;
  if bp is not null then used_b:=used_b||bp;end if;
  if sp is not null then used_s:=used_s||sp;end if;
  idx:=0; meals:='[]'; foreach kind in array array['desayuno','almuerzo','snack','cena']::meal_type[] loop
   idx:=idx+1; select * into rec from recipe_nutrients where id=chosen[idx]; fraction:=case idx when 1 then .25 when 2 then .35 when 3 then .15 else .25 end;
   meals:=meals||jsonb_build_array(jsonb_build_object('id',day||':'||idx,'type',kind,'portion_multiplier',round((targets->>'kcal')::numeric*fraction/rec.kcal,4),'recipe',public.recipe_with_ingredients(rec.id)));
  end loop;
  days:=days||jsonb_build_array(jsonb_build_object('variety_version',public.weekly_nutrition_version(),'weekday',day,'training',training,'slot',schedule->>day::text,'variety_relaxed',relaxed,'meals',meals));
 end loop;
 insert into weekly_nutrition(member_id,gym_id,base_plan,days) values(p_member,g,(base->>'id')::uuid,days) on conflict(member_id) do update set gym_id=excluded.gym_id,base_plan=excluded.base_plan,days=excluded.days;
 return base||jsonb_build_object('week',days,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids');
end $$;
