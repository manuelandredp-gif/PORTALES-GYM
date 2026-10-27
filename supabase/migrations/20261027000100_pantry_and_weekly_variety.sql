-- Editable pantry and bounded weekly diversity; recipe facts and existing cached weeks are preserved.
-- Catálogos grandes: hasta 16 candidatos por comida, no N^4 recetas.
-- Mantiene filtros autoritativos y una alternativa de mínimo carbohidrato
-- por comida para no perder la factibilidad del día de descanso.
create or replace function public.choose_recipe_ids(p_member uuid, p_targets jsonb)
returns uuid[]
language sql stable security definer set search_path=public,pg_temp as $$
 with targets as (select (p_targets->>'kcal')::numeric k,
   (p_targets->>'protein_g')::numeric p,(p_targets->>'carbs_g')::numeric c,
   (p_targets->>'fat_g')::numeric f),
 pan as (select
 array(select jsonb_array_elements_text(coalesce((select raw->'pantry' from onboarding_responses
  where member_id=p_member order by created_at desc limit 1),'[]'))) terms,
 array(select id::uuid from jsonb_array_elements_text(coalesce((select raw->'pantry_food_ids' from onboarding_responses
  where member_id=p_member order by created_at desc limit 1),'[]')) x(id)) ids),
 raw as materialized (
   select r.*,q.category,q.share,t.k*q.share/nullif(r.kcal,0) m,(select count(*) from recipe_ingredients ri join food_library f on f.id=ri.food_id
    where ri.recipe_id=r.id and (ri.food_id=any(pan.ids) or exists(select 1 from unnest(pan.terms) x(term)
    where f.name ilike '%'||x.term||'%' or f.food_group ilike '%'||x.term||'%'))) hits,
   case when coalesce(p_targets->'avoid_ids','[]') @> jsonb_build_array(r.id) then .25 else 0 end
   +case when coalesce(p_targets->'avoid_families','[]') @> jsonb_build_array(regexp_replace(lower(split_part(r.name,' ',1)),'[^[:alpha:]]','','g')) then .12 else 0 end repeat_penalty
   from (values ('desayuno'::meal_type,.25),('almuerzo'::meal_type,.35),
     ('snack'::meal_type,.15),('cena'::meal_type,.25)) q(category,share)
   cross join targets t cross join pan
   cross join lateral recommend_recipes(p_member,q.category) r
   where r.kcal>0 and t.k*q.share/nullif(r.kcal,0) between .25 and 4
   and (q.category<>'snack' or not coalesce((p_targets->>'recovery_snack')::boolean,false)
     or r.protein_g>0 and r.carbs_g>0)
 ),
 ranked as materialized (
   select r.*,
   row_number() over(partition by category order by
     2*abs(r.protein_g*r.m-t.p*r.share)/greatest(1,t.p)
     +abs(r.carbs_g*r.m-t.c*r.share)/greatest(1,t.c)
     +abs(r.fat_g*r.m-t.f*r.share)/greatest(1,t.f)-.03*r.hits+r.repeat_penalty,
     r.minutes,r.id) balanced_rank,
   row_number() over(partition by category order by r.carbs_g*r.m,r.minutes,r.id) low_carbs_rank
   from raw r cross join targets t
 ),
 shortlist as materialized(select * from ranked where balanced_rank<=12 or low_carbs_rank<=4),
 b as (select * from shortlist where category='desayuno'),
 l as (select * from shortlist where category='almuerzo'),
 s as (select * from shortlist where category='snack'),
 d as (select * from shortlist where category='cena')
 select array[b.id,l.id,s.id,d.id]
 from b cross join l cross join s cross join d cross join targets t
 where (p_targets->>'max_carbs' is null
   or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m<=(p_targets->>'max_carbs')::numeric)
 and (p_targets->>'min_carbs' is null
   or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m>=(p_targets->>'min_carbs')::numeric)
 order by
   2*abs(b.protein_g*b.m+l.protein_g*l.m+s.protein_g*s.m+d.protein_g*d.m-t.p)/greatest(1,t.p)
   +abs(b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m-t.c)/greatest(1,t.c)
   +abs(b.fat_g*b.m+l.fat_g*l.m+s.fat_g*s.m+d.fat_g*d.m-t.f)/greatest(1,t.f)
   +case when l.id=d.id then .1 else 0 end-.03*(b.hits+l.hits+s.hits+d.hits)
   +b.repeat_penalty+l.repeat_penalty+s.repeat_penalty+d.repeat_penalty,
   b.minutes+l.minutes+s.minutes+d.minutes,b.id,l.id,s.id,d.id limit 1
$$;
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;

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
   days:=days||jsonb_build_array(jsonb_build_object('variety_version',2,'weekday',day,'training',training,
     'slot',schedule->>day::text,'meals',meals));
 end loop;
 insert into weekly_nutrition(member_id,gym_id,base_plan,days) values(p_member,g,(base->>'id')::uuid,days)
 on conflict(member_id) do update set gym_id=excluded.gym_id,base_plan=excluded.base_plan,days=excluded.days;
 return base||jsonb_build_object('week',days,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids');
end $$;

create or replace function public.get_member_pantry(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb;
begin
 if p_member is distinct from auth.uid() then raise exception 'Solo tu despensa' using errcode='42501';end if;
 g:=public.require_active_member(p_member);
 select raw into a from onboarding_responses where member_id=p_member and gym_id=g order by created_at desc limit 1;
 return jsonb_build_object('gym_id',g,'food_ids',coalesce(a->'pantry_food_ids','[]'),
   'strict',coalesce((a->>'pantry_strict')::boolean,false));
end $$;
create or replace function public.update_member_pantry(p_member uuid,p_food_ids uuid[],p_strict boolean,p_expected_gym uuid default null) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; a jsonb; response_id uuid; selected_ids uuid[]; old_ids uuid[];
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
 if old_ids=selected_ids and coalesce((a->>'pantry_strict')::boolean,false)=p_strict then
  delete from weekly_nutrition where member_id=p_member and gym_id=g and
   exists(select 1 from jsonb_array_elements(days) d where coalesce((d->>'variety_version')::int,0)<>2);
  return;end if;
 a:=a||jsonb_build_object('pantry_food_ids',to_jsonb(selected_ids),'pantry_strict',p_strict,'pantry','[]'::jsonb);
 update onboarding_responses set raw=a,food_prefs=coalesce(food_prefs,'{}')||jsonb_build_object('pantry','[]'::jsonb)
  where id=response_id and member_id=p_member and gym_id=g;
 delete from weekly_nutrition where member_id=p_member and gym_id=g;
 if not coalesce((public.nutrition_targets(p_member)->>'requires_professional')::boolean,true) then
  perform public.generate_recipe_plan(p_member);
 end if;
 -- Any incompatible strict pantry raises and rolls back both selection and plan.
end $$;
revoke all on function public.get_member_pantry(uuid),public.update_member_pantry(uuid,uuid[],boolean,uuid) from public,anon;
grant execute on function public.get_member_pantry(uuid),public.update_member_pantry(uuid,uuid[],boolean,uuid) to authenticated;
