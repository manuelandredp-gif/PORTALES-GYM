-- Aperturas rápidas: la versión del catálogo evita reconstruir las 28 recetas
-- de una semana ya guardada.  Los triggers son deliberadamente globales para
-- recetas/alimentos (un cambio puede afectar varios gimnasios) y por gimnasio
-- para habilitaciones.
create table public.nutrition_catalog_state (
  id boolean primary key default true check (id), version bigint not null default 1
);
insert into public.nutrition_catalog_state(id) values (true) on conflict do nothing;
create table public.gym_recipe_settings_state (
  gym_id uuid primary key references public.gyms(id) on delete cascade, version bigint not null default 1
);

create or replace function public.bump_nutrition_catalog_version() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin update public.nutrition_catalog_state set version=version+1 where id; return null; end $$;
create or replace function public.bump_gym_recipe_settings_version() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid:=coalesce(new.gym_id,old.gym_id); begin
 insert into public.gym_recipe_settings_state(gym_id) values(g)
 on conflict(gym_id) do update set version=gym_recipe_settings_state.version+1;
 return coalesce(new,old);
end $$;
create trigger nutrition_catalog_recipe_version after insert or update or delete on public.recipe_library for each statement execute function public.bump_nutrition_catalog_version();
create trigger nutrition_catalog_ingredient_version after insert or update or delete on public.recipe_ingredients for each statement execute function public.bump_nutrition_catalog_version();
create trigger nutrition_catalog_food_version after insert or update or delete on public.food_library for each statement execute function public.bump_nutrition_catalog_version();
create trigger gym_recipe_settings_version after insert or update or delete on public.gym_recipe_settings for each row execute function public.bump_gym_recipe_settings_version();

create or replace function public.weekly_nutrition_version() returns int language sql immutable as $$ select 4 $$;

-- A cache hit only builds the permitted set once per meal type.  Content is
-- represented by catalog versions instead of the expensive recipe JSON.
create or replace function public.weekly_nutrition_cache_valid(p_member uuid,p_days jsonb) returns boolean
language sql stable security definer set search_path=public,pg_temp as $$
 with meals as materialized (
   select (d->>'variety_version')::int version,(d->>'catalog_version')::bigint catalog_version,
     (d->>'gym_recipe_settings_version')::bigint settings_version,
     (m->>'type')::meal_type kind,(m->'recipe'->>'id')::uuid recipe_id
   from jsonb_array_elements(p_days) d cross join jsonb_array_elements(d->'meals') m),
 allowed as materialized (
   select k.kind,n.id from (select distinct kind from meals) k
   cross join lateral public.recommend_recipes(p_member,k.kind) n)
 select jsonb_typeof(p_days)='array' and exists(select 1 from meals)
   and not exists(select 1 from meals x where x.version is distinct from public.weekly_nutrition_version()
     or x.catalog_version is distinct from (select version from public.nutrition_catalog_state where id)
     or x.settings_version is distinct from coalesce((select version from public.gym_recipe_settings_state where gym_id=(select gym_id from profiles where id=p_member)),1)
     or not exists(select 1 from allowed a where a.kind=x.kind and a.id=x.recipe_id))
$$;
revoke all on function public.weekly_nutrition_cache_valid(uuid,jsonb) from public,anon,authenticated;

-- get_recipe_plan llama recommend_recipes una vez por comida para comprobar que
-- el plan base sigue permitido. Dentro de la semana esa comprobación sobra: la
-- semana valida sus propias recetas. Esta copia interna, sin esa comprobación,
-- la usa solo get_weekly_nutrition; get_recipe_plan (pública) no cambia.
create or replace function public.recipe_plan_unchecked(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; plan public.nutrition_plans%rowtype; result jsonb; targets jsonb;
begin
 g:=public.require_active_member(p_member);
 select * into plan from public.nutrition_plans where member_id=p_member and gym_id=g and active order by created_at desc limit 1;
 if plan.id is null then return null; end if;
 targets:=public.nutrition_targets(p_member);
 if (targets->>'requires_professional')::boolean
   or plan.onboarding_fingerprint is distinct from md5((select raw::text from onboarding_responses where member_id=p_member order by created_at desc limit 1))
   or (plan.kcal_target,plan.protein_g,plan.carbs_g,plan.fat_g,plan.policy_id,plan.policy_version)
      is distinct from ((targets->>'kcal')::numeric,(targets->>'protein_g')::numeric,(targets->>'carbs_g')::numeric,(targets->>'fat_g')::numeric,targets->>'policy_id',(targets->>'policy_version')::int) then return null; end if;
 select to_jsonb(plan)||jsonb_build_object('meals',coalesce(jsonb_agg(to_jsonb(m)||jsonb_build_object('recipe',to_jsonb(n)||jsonb_build_object('ingredients',(select jsonb_agg(jsonb_build_object('name',f.name,'grams',i.grams/n.servings,'kcal',f.kcal*i.grams/100/n.servings,'source_url',f.source_url,'preparation_state',f.preparation_state)) from public.recipe_ingredients i join public.food_library f on f.id=i.food_id where i.recipe_id=n.id))) order by m."order"),'[]'::jsonb)) into result from public.meals m join public.recipe_nutrients n on n.id=m.recipe_id where m.plan_id=plan.id;
 return result;
end $$;

revoke all on function public.recipe_plan_unchecked(uuid) from public,anon,authenticated;

-- Reuse the variety-v3 builder; cached days carry the two cheap versions.
create or replace function public.get_weekly_nutrition(p_member uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; base jsonb; a jsonb; targets jsonb; training_ids uuid[]; rest_ids uuid[]; day int; idx int; kind meal_type; fraction numeric; rec recipe_nutrients%rowtype; meals jsonb; days jsonb:='[]'; used_ids uuid[]:='{}'; used_proteins text[]:='{}'; used_carbs text[]:='{}'; day_proteins text[]; day_carbs text[]; blocked_p text[]; blocked_c text[]; weekly_p text[]; weekly_c text[]; candidate uuid[]; day_targets jsonb; training_carbs numeric; schedule jsonb; chosen uuid[]; training bool; cached jsonb; mult numeric; relaxed jsonb:='[]'; used_b text[]:='{}'; used_s text[]:='{}'; last_p text[]; blocked_b text[]; blocked_s text[]; bp text; sp text; catalog_version bigint; settings_version bigint;
begin
 g:=public.require_active_member(p_member); base:=public.recipe_plan_unchecked(p_member); if base is null then return null; end if;
 select raw into a from onboarding_responses where member_id=p_member order by created_at desc limit 1; schedule:=coalesce(a->'training_schedule','{}');
 -- Sin semana se muestra el plan base tal cual: ahí sí se exige que siga permitido.
 if schedule='{}'::jsonb then return public.get_recipe_plan(p_member); end if;
 select w.days into cached from weekly_nutrition w where w.member_id=p_member and w.gym_id=g and w.base_plan=(base->>'id')::uuid;
 if cached is not null and not public.weekly_nutrition_cache_valid(p_member,cached) then cached:=null; end if;
 if cached is not null then return base||jsonb_build_object('week',cached,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids'); end if;
 select version into catalog_version from public.nutrition_catalog_state where id; select coalesce(version,1) into settings_version from public.gym_recipe_settings_state where gym_id=g;
 settings_version:=coalesce(settings_version,1); perform public.ensure_recipe_variety_facts(); targets:=public.nutrition_targets(p_member);
 training_ids:=public.choose_recipe_ids(p_member,targets||'{"recovery_snack":true}'::jsonb); if training_ids is null then raise exception 'No hay recetas para recuperación; añade una proteína y un carbohidrato a tu despensa.' using errcode='22023'; end if;
 select sum(n.carbs_g*(targets->>'kcal')::numeric*case ord when 1 then .25 when 2 then .35 when 3 then .15 else .25 end/n.kcal) into mult from unnest(training_ids) with ordinality c(id,ord) join recipe_nutrients n on n.id=c.id; training_carbs:=mult;
 rest_ids:=public.choose_recipe_ids(p_member,targets||jsonb_build_object('max_carbs',mult*.95,'carbs_g',(targets->>'carbs_g')::numeric*.85,'fat_g',((targets->>'kcal')::numeric-4*(targets->>'protein_g')::numeric-4*(targets->>'carbs_g')::numeric*.85)/9));
 if rest_ids is null and (select count(*) from jsonb_each(schedule))<7 then raise exception 'No hay un menú de descanso compatible con menos carbohidratos. Agrega ingredientes o pide revisar el catálogo.' using errcode='22023'; end if;
 for day in 1..7 loop
  training:=schedule ? day::text; relaxed:='[]'; day_proteins:='{}'; day_carbs:='{}'; select coalesce(array_agg(x),'{}') into weekly_p from (select x from unnest(used_proteins) x group by x having count(*)>=6) q; select coalesce(array_agg(x),'{}') into weekly_c from (select x from unnest(used_carbs) x group by x having count(*)>=4) q; select coalesce(array_agg(x),'{}') into last_p from (select x from unnest(used_proteins) x group by x having count(*)=5) q; select coalesce(array_agg(x),'{}') into blocked_b from (select x from unnest(used_b) x group by x having count(*)>=2) q; select coalesce(array_agg(x),'{}') into blocked_s from (select x from unnest(used_s) x group by x having count(*)>=2) q;
  blocked_p:=weekly_p; blocked_c:=weekly_c; day_targets:=targets||jsonb_build_object('avoid_ids',to_jsonb(used_ids),'blocked_protein_codes',to_jsonb(blocked_p),'blocked_carb_codes',to_jsonb(blocked_c),'last_protein_families',to_jsonb(last_p),'blocked_breakfast_proteins',to_jsonb(blocked_b),'blocked_snack_proteins',to_jsonb(blocked_s),'enforce_daily_variety',true);
  if training then day_targets:=day_targets||jsonb_build_object('recovery_snack',true,'min_carbs',training_carbs); else day_targets:=day_targets||jsonb_build_object('max_carbs',training_carbs*.95,'carbs_g',(targets->>'carbs_g')::numeric*.85,'fat_g',((targets->>'kcal')::numeric-4*(targets->>'protein_g')::numeric-4*(targets->>'carbs_g')::numeric*.85)/9); end if;
  candidate:=public.choose_recipe_ids(p_member,day_targets); if candidate is null then day_targets:=day_targets-'blocked_protein_codes'-'blocked_carb_codes'-'last_protein_families'-'blocked_breakfast_proteins'-'blocked_snack_proteins'; candidate:=public.choose_recipe_ids(p_member,day_targets); relaxed:=jsonb_build_array('límite semanal de proteína, carbohidrato, desayuno o snack'); end if; if candidate is null then day_targets:=day_targets-'avoid_ids'-'enforce_daily_variety'; candidate:=public.choose_recipe_ids(p_member,day_targets); relaxed:=relaxed||jsonb_build_array('receta repetida por restricción de catálogo'); end if; if candidate is null then relaxed:=relaxed||jsonb_build_array('menú base por falta de alternativas'); end if;
  chosen:=coalesce(candidate,case when training then training_ids else rest_ids end); used_ids:=used_ids||chosen;
  select coalesce(array_agg(v.protein_family) filter(where v.protein_family is not null),'{}'),coalesce(array_agg(v.carb_family) filter(where v.carb_family is not null),'{}'),max(v.protein_family) filter(where c.ord=1),max(v.protein_family) filter(where c.ord=3) into day_proteins,day_carbs,bp,sp from unnest(chosen) with ordinality c(id,ord) left join public.recipe_variety_facts v on v.id=c.id; used_proteins:=used_proteins||day_proteins; used_carbs:=used_carbs||day_carbs; if bp is not null then used_b:=used_b||bp; end if; if sp is not null then used_s:=used_s||sp; end if;
  idx:=0; meals:='[]'; foreach kind in array array['desayuno','almuerzo','snack','cena']::meal_type[] loop idx:=idx+1; select * into rec from recipe_nutrients where id=chosen[idx]; fraction:=case idx when 1 then .25 when 2 then .35 when 3 then .15 else .25 end; meals:=meals||jsonb_build_array(jsonb_build_object('id',day||':'||idx,'type',kind,'portion_multiplier',round((targets->>'kcal')::numeric*fraction/rec.kcal,4),'recipe',public.recipe_with_ingredients(rec.id))); end loop;
  days:=days||jsonb_build_array(jsonb_build_object('variety_version',public.weekly_nutrition_version(),'catalog_version',catalog_version,'gym_recipe_settings_version',settings_version,'weekday',day,'training',training,'slot',schedule->>day::text,'variety_relaxed',relaxed,'meals',meals));
 end loop;
 insert into weekly_nutrition(member_id,gym_id,base_plan,days) values(p_member,g,(base->>'id')::uuid,days) on conflict(member_id) do update set gym_id=excluded.gym_id,base_plan=excluded.base_plan,days=excluded.days;
 return base||jsonb_build_object('week',days,'schedule',schedule,'pantry_food_ids',a->'pantry_food_ids');
end $$;

-- Same risk rule as member_risk_snapshot, scoped before aggregating check-ins.
create or replace function public.member_risk_level(g uuid,p_member uuid) returns public.risk_level
language sql stable security definer set search_path=public,pg_temp as $$
 with cfg as (select public.retention_rules_json(g) r,(now() at time zone gy.timezone)::date today,gy.timezone tz from gyms gy where gy.id=g), active as (select m.starts_on from memberships m,cfg where m.member_id=p_member and m.gym_id=g and m.status in ('activa','por_vencer') and m.starts_on<=cfg.today and m.ends_on>=cfg.today order by m.starts_on limit 1), visits as (select max((c.checked_in_at at time zone cfg.tz)::date) last_visit,count(*) filter(where (c.checked_in_at at time zone cfg.tz)::date>cfg.today-(cfg.r->>'window_days')::int) in_window from check_ins c,cfg where c.gym_id=g and c.member_id=p_member), plan as (select coalesce((select count(*)::int from routines r join routine_days d on d.routine_id=r.id where r.member_id=p_member and r.gym_id=g and r.active),0) routine_days,(select o.days_per_week from onboarding_responses o where o.member_id=p_member order by o.created_at desc limit 1) survey_days) select case when a.starts_on is null then null else case when (cfg.today-coalesce(v.last_visit,a.starts_on))>=(cfg.r->>'high_days')::int or (nullif(case when p.routine_days between 1 and 7 then p.routine_days else p.survey_days end,0)>0 and 100.0*coalesce(v.in_window,0)/(nullif(case when p.routine_days between 1 and 7 then p.routine_days else p.survey_days end,0)*(cfg.r->>'window_days')::int/7)<(cfg.r->>'high_adherence_pct')::int) then 'alto' when (cfg.today-coalesce(v.last_visit,a.starts_on))>=(cfg.r->>'medium_days')::int or (nullif(case when p.routine_days between 1 and 7 then p.routine_days else p.survey_days end,0)>0 and 100.0*coalesce(v.in_window,0)/(nullif(case when p.routine_days between 1 and 7 then p.routine_days else p.survey_days end,0)*(cfg.r->>'window_days')::int/7)<(cfg.r->>'medium_adherence_pct')::int) then 'medio' else 'bajo' end::public.risk_level end from cfg cross join active a cross join visits v cross join plan p
$$;
revoke all on function public.member_risk_level(uuid,uuid) from public,anon,authenticated;

create or replace function public.notice_visible_to(p_notice uuid,p_member uuid) returns boolean
language sql stable security definer set search_path=public,pg_temp as $$ select exists(select 1 from notices n join profiles p on p.id=p_member and p.gym_id=n.gym_id and p.deleted_at is null join gyms gy on gy.id=n.gym_id and gy.active where n.id=p_notice and not n.is_draft and n.archived_at is null and n.publish_at<=now() and public.notice_matches(n.audience,public.member_has_active_membership(p_member,n.gym_id),case when public.notice_segment(n.audience)='en_riesgo' then public.member_risk_level(n.gym_id,p_member) end)) $$;
create or replace function public.list_my_notices(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$ declare g uuid;active boolean;risk public.risk_level; begin g:=public.require_member(p_member); active:=public.member_has_active_membership(p_member,g); if exists(select 1 from notices where gym_id=g and notice_segment(audience)='en_riesgo' and not is_draft and archived_at is null and publish_at<=now()) then risk:=public.member_risk_level(g,p_member); end if; return coalesce((select jsonb_agg(public.notice_json(n)||jsonb_build_object('read_at',r.read_at) order by n.publish_at desc,n.id) from (select * from notices where gym_id=g and not is_draft and archived_at is null and publish_at<=now() and publish_at>now()-interval '180 days' and (ends_at is null or ends_at>now()-interval '7 days') and public.notice_matches(audience,active,risk) order by publish_at desc,id limit 50) n left join notice_reads r on r.notice_id=n.id and r.member_id=p_member),'[]'::jsonb); end $$;

create table public.member_achievement_refresh_state (member_id uuid primary key references public.profiles(id) on delete cascade,gym_id uuid not null references public.gyms(id),activity_marker jsonb not null,metrics jsonb not null);
create or replace function public.member_achievement_activity_marker(p_member uuid,p_gym uuid) returns jsonb language sql stable security definer set search_path=public,pg_temp as $$ select jsonb_build_object(
 -- Algunas métricas dependen del día (antigüedad): se recalcula al menos una vez al día.
 'day',(select (now() at time zone gy.timezone)::date from gyms gy where gy.id=p_gym),'checkins',(select count(*) from check_ins where member_id=p_member and gym_id=p_gym),'sessions',(select count(*) from workout_sessions where member_id=p_member and gym_id=p_gym),'sets',(select count(*) from workout_sets ws join workout_sessions s on s.id=ws.session_id where s.member_id=p_member and s.gym_id=p_gym),'events',(select count(*) from member_achievement_events where member_id=p_member and gym_id=p_gym),'plans',(select count(*) from nutrition_plans where member_id=p_member and gym_id=p_gym),'weights',(select count(*) from member_weight_history where member_id=p_member and gym_id=p_gym)) $$;
create or replace function public.refresh_my_achievements(p_member uuid) returns table(achievement_key text,progress int,unlocked_on timestamptz) language plpgsql security definer set search_path=public,pg_temp as $$ #variable_conflict use_column declare g uuid;m jsonb;total int;marker jsonb; begin g:=public.require_member(p_member); perform pg_advisory_xact_lock(hashtextextended(p_member::text,7)); marker:=public.member_achievement_activity_marker(p_member,g); select metrics into m from member_achievement_refresh_state where member_id=p_member and gym_id=g and activity_marker=marker; if m is null then m:=public.member_achievement_metrics(p_member,g); insert into member_achievement_refresh_state(member_id,gym_id,activity_marker,metrics) values(p_member,g,marker,m) on conflict(member_id) do update set gym_id=excluded.gym_id,activity_marker=excluded.activity_marker,metrics=excluded.metrics; end if; insert into member_achievements(gym_id,member_id,achievement_id) select g,p_member,a.id from achievements a where a.metric<>'total_achievements' and coalesce((m->>a.metric)::int,0)>=a.threshold on conflict(member_id,achievement_id) do nothing; select count(*) into total from member_achievements ma join achievements a on a.id=ma.achievement_id where ma.member_id=p_member and a.metric<>'total_achievements'; m:=m||jsonb_build_object('total_achievements',total); insert into member_achievements(gym_id,member_id,achievement_id) select g,p_member,a.id from achievements a where a.metric='total_achievements' and total>=a.threshold on conflict(member_id,achievement_id) do nothing; return query select a.id,least(coalesce((m->>a.metric)::int,0),a.threshold),ma.unlocked_at from achievements a left join member_achievements ma on ma.achievement_id=a.id and ma.member_id=p_member order by a.difficulty; end $$;
revoke all on function public.member_achievement_activity_marker(uuid,uuid) from public,anon,authenticated;
