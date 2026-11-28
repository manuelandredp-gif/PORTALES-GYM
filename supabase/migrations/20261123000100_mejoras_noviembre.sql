-- Mejoras de noviembre 2026 en una sola migración (antes 13 archivos:
-- 20261123000100_personal_records_work_sets.sql … 20261128400000_rotating_entrance_code.sql).
-- Cada función aparece una vez, con su versión final. El orden de los pasos
-- es el original. Ver el historial de Git para el detalle de cada cambio.


-- ===== 20261123000100_personal_records_work_sets =====
-- Los récords personales solo cuentan series de trabajo. El disparador original
-- (20261011120500) es anterior a set_kind y también contaba el calentamiento.
create or replace function update_personal_record()
returns trigger
language plpgsql
as $$
declare
  v_member uuid;
  v_gym    uuid;
begin
  if new.weight_kg is null or new.set_kind = 'warmup' then
    return new;
  end if;

  select member_id, gym_id into v_member, v_gym
  from workout_sessions
  where id = new.session_id;

  if v_member is null then
    return new;  -- sesión anonimizada o inexistente
  end if;

  insert into personal_records (gym_id, member_id, exercise_id, weight_kg, reps, achieved_on)
  values (
    v_gym, v_member, new.exercise_id, new.weight_kg, new.reps,
    (new.done_at at time zone 'America/Lima')::date
  )
  on conflict (member_id, exercise_id) do update
    set weight_kg   = excluded.weight_kg,
        reps        = excluded.reps,
        achieved_on = excluded.achieved_on,
        updated_at  = now()
    where excluded.weight_kg > personal_records.weight_kg;

  return new;
end;
$$;

-- Recalcula los récords existentes solo con series de trabajo: el mayor peso y,
-- ante empate, la primera vez que se logró (igual que el disparador).
create temporary table best_work_sets as
select distinct on (s.member_id, ws.exercise_id)
  s.gym_id, s.member_id, ws.exercise_id, ws.weight_kg, ws.reps,
  (ws.done_at at time zone 'America/Lima')::date as achieved_on
from workout_sets ws
join workout_sessions s on s.id = ws.session_id
where ws.set_kind <> 'warmup' and ws.weight_kg is not null and s.member_id is not null
order by s.member_id, ws.exercise_id, ws.weight_kg desc, ws.done_at;

delete from personal_records pr
where not exists (
  select 1 from best_work_sets b
  where b.member_id = pr.member_id and b.exercise_id = pr.exercise_id
);

insert into personal_records (gym_id, member_id, exercise_id, weight_kg, reps, achieved_on)
select gym_id, member_id, exercise_id, weight_kg, reps, achieved_on from best_work_sets
on conflict (member_id, exercise_id) do update
  set weight_kg   = excluded.weight_kg,
      reps        = excluded.reps,
      achieved_on = excluded.achieved_on,
      updated_at  = now()
  where (personal_records.weight_kg, personal_records.reps, personal_records.achieved_on)
    is distinct from (excluded.weight_kg, excluded.reps, excluded.achieved_on);

drop table best_work_sets;


-- ===== 20261123000200_training_distribution_v2 =====
-- Ajustes de distribución (23/11/2026), sobre 20261118000200:
--  1. Principiantes y quienes vuelven de una pausa: máximo 4 días de fuerza;
--     los días extra pasan a movilidad y recuperación.
--  2. Objetivo músculo sin perfil cauteloso: un segundo ejercicio de empuje en
--     días de Torso y Empuje (~10 series semanales de pecho, ACSM 2026).
--  3. Ejercicios por sesión según el tiempo: 30→5, 45→6, 60→7, 75→8.
--  4. Objetivos grasa y salud: indicación de 150 min semanales de cardio (OMS).
-- Tope de seguridad: nunca más de 24 series de fuerza por día.
create or replace function public.personalized_training_dose(a jsonb) returns jsonb
language plpgsql immutable set search_path=public,pg_temp as $$
declare status text:=coalesce(nullif(a->>'training_status',''),'unknown');
 lvl text:=a->>'level'; goal_name text:=a->>'goal'; minutes int:=coalesce((a->>'session_minutes')::int,45);
 cautious boolean; work_sets int; repetitions int; rest int; cardio boolean;
begin
 if status not in ('starting','returning','consistent','unknown') or lvl is null or goal_name is null or lvl not in ('principiante','intermedio','avanzado')
   or goal_name not in ('grasa','musculo','mantener','tonificar','salud','rendimiento')
   or minutes not in (30,45,60,75) then raise exception 'Revisa experiencia, estado actual y tiempo de entrenamiento' using errcode='22023';end if;
 cautious:=status<>'consistent' or lvl='principiante';
 cardio:=goal_name in ('grasa','salud');
 work_sets:=case when cautious or goal_name in ('salud','grasa') then 2 else 3 end;
 repetitions:=case when cautious then 10 when goal_name='rendimiento' then 8 when goal_name='musculo' then 10 else 12 end;
 rest:=case when cautious then 90 when goal_name='rendimiento' then 150 when goal_name='musculo' then 120 else 90 end;
 return jsonb_build_object('policy','equipment-personalized-v1','design','distribution-2026-11-23','training_status',status,
   'sets',work_sets,'reps',repetitions,'rest_seconds',rest,'max_skill',case when cautious then 1 when lvl='avanzado' then 3 else 2 end,
   'max_items',case minutes when 30 then 5 when 45 then 6 when 60 then 7 else 8 end,'session_minutes',minutes,'cautious',cautious,
   'max_strength_days',case when cautious then 4 else 7 end,'max_day_sets',24,
   'aerobic_minutes_week',case when cardio then 150 else 0 end,
   'summary',case when status='returning' then 'Vuelta progresiva tras una pausa: menor volumen y movimientos sencillos.'
     when cautious then 'Inicio progresivo: menor volumen y movimientos sencillos; ajusta las cargas con el entrenador.'
     when goal_name='musculo' then 'Prioridad en fuerza e hipertrofia: volumen moderado y progresión según tu registro.'
     when goal_name='rendimiento' then 'Base de fuerza general para tu rendimiento; el trabajo específico deportivo requiere entrenador.'
     when goal_name='grasa' then 'Fuerza para acompañar tu objetivo de composición corporal; no se promete pérdida localizada de grasa.'
     else 'Fuerza general y constancia con un volumen que puedas mantener.' end
   ||case when cardio then ' Suma cardio moderado (caminata rápida, bici o cinta) hasta llegar a 150 minutos por semana.' else '' end);
end $$;
revoke all on function public.personalized_training_dose(jsonb) from public,anon,authenticated;

create or replace function public.generate_personalized_routine(p_member uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; a onboarding_responses%rowtype; dose jsonb; r uuid; gen uuid; d uuid; day int; title text;
 patterns text[]; required_patterns text[]; pattern text; e exercises%rowtype; n int; chosen uuid[];
 prescribed_sets int; prescribed_reps int; notes text; inventory_signature text;
 strength_days int; day_sets int;
begin
 g:=require_active_member(p_member);
 if not exists(select 1 from profiles where id=p_member and gym_id=g and consent_health_at is not null and onboarding_done) then
   raise exception 'Completa el consentimiento y cuestionario' using errcode='42501';end if;
 select * into a from onboarding_responses where member_id=p_member and gym_id=g order by created_at desc limit 1;
 if a.id is null or a.age<18 or coalesce((a.raw->>'professional_review')::boolean,false)
   or length(trim(coalesce(a.limitations,'')))>0 then
   raise exception 'Un entrenador debe revisar tus limitaciones antes de asignar una rutina' using errcode='22023';end if;
 dose:=personalized_training_dose(a.raw||jsonb_build_object('level',a.level,'goal',a.goal));
 if a.days_per_week<=3 and jsonb_typeof(a.raw->'training_schedule')='object' and exists(
   select 1 from jsonb_object_keys(a.raw->'training_schedule') x
   where x in ('1','2','3','4','5','6','7') and a.raw->'training_schedule' ? (((x::int)%7)+1)::text) then
   raise exception 'Separa los días de cuerpo completo con un día de recuperación. Ajusta tu calendario o consulta al entrenador' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,3));
 if exists(select 1 from routines where member_id=p_member and gym_id=g and active and source='coach') then
   raise exception 'Tu entrenador debe revisar los cambios antes de sustituir su rutina' using errcode='22023';end if;
 perform seed_personalized_training_catalog(g);
 select md5(coalesce(string_agg(id::text,',' order by id),'')) into inventory_signature
   from eligible_personalized_exercises(g,(dose->>'max_skill')::int);
 dose:=dose||jsonb_build_object('inventory_signature',inventory_signature);
 select id into r from routines where member_id=p_member and gym_id=g and active
   and onboarding_fingerprint=md5(a.raw::text) and prescription_context->>'policy'='equipment-personalized-v1'
   and prescription_context->>'inventory_signature'=inventory_signature
   and prescription_context->>'design' is not distinct from dose->>'design'
   order by created_at desc limit 1;
 if r is not null then return r;end if;
 -- A real pulling exercise is necessary; scapular activation is not a substitute.
 if not exists(select 1 from eligible_personalized_exercises(g,(dose->>'max_skill')::int)
     where training_metadata->>'pattern'='pull_horizontal') then
   raise exception 'El entrenador debe confirmar una polea de remo o mancuernas operativas para completar tu rutina' using errcode='22023';end if;
 insert into ai_generations(gym_id,member_id,kind,status,model,output)
 values(g,p_member,'rutina','listo_con_plantilla','plantilla-equipo-v4',dose) returning id into gen;
 insert into routines(gym_id,member_id,title,goal,source,ai_generation_id,onboarding_fingerprint,prescription_context,active)
 values(g,p_member,'Tu propuesta de entrenamiento',a.goal,'plantilla',gen,md5(a.raw::text),dose,false) returning id into r;
 strength_days:=least(a.days_per_week,(dose->>'max_strength_days')::int);
 for day in 1..a.days_per_week loop
   title:=case when day>strength_days then 'Movilidad y recuperación'
     else basic_training_split(a.train_mode::text,strength_days,day) end;
   case title
    when 'Empuje' then patterns:=array['push','shoulder','triceps','core','chest_accessory','shoulder_accessory'];required_patterns:=array['push','core'];
    when 'Tirón' then patterns:=array['pull_horizontal','pull_vertical','curl','core','rear_delts'];required_patterns:=array['pull_horizontal','core'];
    when 'Torso' then patterns:=array['push','pull_horizontal','pull_vertical','shoulder','core','curl','triceps'];required_patterns:=array['push','pull_horizontal','core'];
    when 'Pierna' then patterns:=array['knee','hinge','calf','core','hip_accessory','knee_accessory','hinge_accessory'];required_patterns:=array['knee','hinge','core'];
    when 'Movilidad y recuperación' then patterns:=array['mobility'];required_patterns:=array[]::text[];
    else patterns:=array['push','pull_horizontal','knee','hinge','core','curl','shoulder_accessory'];required_patterns:=array['push','pull_horizontal','knee','hinge','core'];
   end case;
   -- "_extra" pide otro ejercicio distinto del mismo patrón; es opcional.
   if a.goal::text='musculo' and not (dose->>'cautious')::boolean then
     if title='Torso' then patterns:=array['push','pull_horizontal','push_extra','pull_vertical','core','shoulder','curl','triceps'];
     elsif title='Empuje' then patterns:=array['push','push_extra','shoulder','triceps','core','shoulder_accessory'];
     end if;
   end if;
   insert into routine_days(gym_id,routine_id,day_index,name,day_label) values(g,r,day,title,'Día '||day) returning id into d;
   n:=0;chosen:=array[]::uuid[];day_sets:=0;
   if title='Movilidad y recuperación' then
     for e in select * from exercises where gym_id=g and source_id in ('base-scapula','base-wall-slide') order by source_id loop
       n:=n+1;insert into routine_items(gym_id,routine_day_id,exercise_id,"order",sets,reps,target_weight_kg,rest_seconds,notes)
       values(g,d,e.id,n,1,8,0,30,'Movimiento suave y cómodo. Este día no es otra sesión intensa de fuerza.');
     end loop;
     continue;
   end if;
   foreach pattern in array patterns loop
     if n>=(dose->>'max_items')::int then exit;end if;
     select * into e from eligible_personalized_exercises(g,(dose->>'max_skill')::int) candidate
     where candidate.training_metadata->>'pattern'=replace(pattern,'_extra','') and not(candidate.id=any(chosen))
     order by case when candidate.source_id like 'base-%' then 1 else 0 end,
       case when pattern='curl' and candidate.source_id='pg-training-v1:hammer-curl' then (day+1)%2
         when pattern='curl' and candidate.source_id='pg-training-v1:dumbbell-curl' then day%2 else 2 end,
       md5(candidate.id::text||day::text),candidate.id limit 1;
     if e.id is null then
       if pattern=any(required_patterns) then raise exception 'Equipo insuficiente para el patrón %; solicita revisión del entrenador',pattern using errcode='22023';end if;
       continue;
     end if;
     prescribed_sets:=(dose->>'sets')::int;
     prescribed_reps:=(dose->>'reps')::int;
     if pattern in ('curl','triceps','core','calf','hip_accessory','chest_accessory','rear_delts','shoulder_accessory','knee_accessory','hinge_accessory') then
       prescribed_sets:=least(prescribed_sets,2);prescribed_reps:=12;end if;
     if day_sets+prescribed_sets>(dose->>'max_day_sets')::int then exit;end if;
     n:=n+1;chosen:=array_append(chosen,e.id);day_sets:=day_sets+prescribed_sets;
     notes:=(dose->>'summary')||' Carga inicial por ajustar con el entrenador: termina con margen y técnica estable, sin buscar el fallo. El cero inicial no es una carga prescrita para mancuernas o máquinas.';
     insert into routine_items(gym_id,routine_day_id,exercise_id,"order",sets,reps,target_weight_kg,rest_seconds,notes)
     values(g,d,e.id,n,prescribed_sets,prescribed_reps,0,(dose->>'rest_seconds')::int,notes);
   end loop;
   if n<3 then raise exception 'Catálogo insuficiente para preparar el día: %',title using errcode='22023';end if;
 end loop;
 -- Replacement is last and atomic: failures preserve the previous active routine.
 update routines set active=false where member_id=p_member and gym_id=g and active;
 update routines set active=true where id=r and gym_id=g;
 return r;
end $$;
revoke all on function public.generate_personalized_routine(uuid) from public,anon;
grant execute on function public.generate_personalized_routine(uuid) to authenticated;


-- ===== 20261123000300_weekly_nutrition_fast_cache =====
-- Apertura de Comidas más rápida (23/11/2026). La semana guardada se validaba
-- con una búsqueda de recetas por cada una de las 28 comidas; ahora se hace una
-- por tipo de comida (4), con exactamente las mismas condiciones de validez.

-- Versión de las reglas de la semana; subirla invalida las semanas guardadas.
-- (weekly_nutrition_version(): versión final más abajo)

-- Una semana guardada es válida si cada receta sigue permitida para su tipo de
-- comida (alergias, dieta, despensa, gimnasio) y su contenido no cambió.
-- (weekly_nutrition_cache_valid(uuid,jsonb): versión final más abajo)


-- (get_weekly_nutrition(uuid): versión final más abajo)


-- ===== 20261123100000_rate_limits =====
-- Rate limits server-side. PGRL1 es el SQLSTATE propio y estable para
-- "demasiadas solicitudes"; los clientes no deben depender del texto.
create table public.rate_limit_counters(
  rate_key text not null,
  bucket_start timestamptz not null,
  window_seconds integer not null check(window_seconds between 1 and 86400),
  request_count integer not null check(request_count > 0),
  updated_at timestamptz not null default clock_timestamp(),
  primary key(rate_key,bucket_start,window_seconds)
);
create index rate_limit_counters_updated_at_idx on public.rate_limit_counters(updated_at);
alter table public.rate_limit_counters enable row level security;
revoke all on table public.rate_limit_counters from public,anon,authenticated;

-- Incrementa y comprueba en una única sentencia con bloqueo de la fila de la
-- ventana. p_now permite comprobar límites determinísticamente en las pruebas.
create or replace function public.consume_rate_limit(
  p_key text,p_window_seconds integer,p_limit integer,p_now timestamptz default clock_timestamp()
) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_bucket timestamptz;
begin
  if p_key is null or length(p_key) not between 1 and 300
     or p_window_seconds not in (60,3600) or p_limit < 1 then
    raise exception 'Parámetros de límite inválidos' using errcode='22023';
  end if;
  v_bucket:=to_timestamp(floor(extract(epoch from p_now)/p_window_seconds)*p_window_seconds);
  insert into public.rate_limit_counters(rate_key,bucket_start,window_seconds,request_count,updated_at)
  values(p_key,v_bucket,p_window_seconds,1,clock_timestamp())
  on conflict(rate_key,bucket_start,window_seconds) do update
    set request_count=rate_limit_counters.request_count+1,updated_at=clock_timestamp()
    where rate_limit_counters.request_count<p_limit;
  if not found then
    raise exception 'Demasiadas solicitudes' using errcode='PGRL1';
  end if;
  delete from public.rate_limit_counters where updated_at<clock_timestamp()-interval '2 days';
end $$;
revoke all on function public.consume_rate_limit(text,integer,integer,timestamptz) from public,anon,authenticated;
grant execute on function public.consume_rate_limit(text,integer,integer,timestamptz) to service_role;

-- (machine_by_qr(text): versión final más abajo)


-- ===== 20261123200000_recipe_variety_facts =====
-- Hechos de variedad calculados desde ingredientes INS; nunca desde el nombre
-- de la receta. La familia es la primera palabra del alimento INS, para que
-- "Pollo, carne pulpa" y "Pollo, pechuga…" cuenten como la misma proteína.
create or replace function public.food_family(p_name text) returns text
language sql immutable as $$ select nullif(regexp_replace(lower(split_part(trim(p_name),' ',1)),'[^a-záéíóúñü]','','g'),'') $$;

-- Precalculada: el selector la consulta varias veces por semana armada. Los
-- cambios de catálogo solo la marcan como pendiente (la carga del catálogo son
-- miles de sentencias) y ensure_recipe_variety_facts() la refresca una vez,
-- justo antes de armar una semana. Solo afecta la variedad: la seguridad
-- (alérgenos, dieta, despensa) la filtra siempre recommend_recipes.
create materialized view public.recipe_variety_facts as
select r.id,
  (select public.food_family(f.name) from public.recipe_ingredients ri join public.food_library f on f.id=ri.food_id
   where ri.recipe_id=r.id and upper(f.food_group) in ('CARNES Y DERIVADOS','PESCADOS Y MARISCOS','HUEVOS Y DERIVADOS','LECHES Y DERIVADOS','LEGUMINOSAS Y DERIVADOS')
   order by ri.grams*greatest(f.protein_g,0) desc, f.source_code limit 1) as protein_family,
  (select public.food_family(f.name) from public.recipe_ingredients ri join public.food_library f on f.id=ri.food_id
   where ri.recipe_id=r.id and upper(f.food_group) in ('CEREALES Y DERIVADOS','TUBÉRCULOS, RAÍCES Y DERIVADOS','LEGUMINOSAS Y DERIVADOS')
   order by ri.grams*greatest(f.carbs_g,0) desc, f.source_code limit 1) as carb_family,
  exists(select 1 from unnest(r.tags) t(tag) where tag='cena_ligera') as cena_ligera
from public.recipe_library r;
create unique index recipe_variety_facts_id_idx on public.recipe_variety_facts(id);
revoke all on public.recipe_variety_facts from anon,authenticated;

create table public.recipe_variety_facts_state(id boolean primary key default true check(id),stale boolean not null);
insert into public.recipe_variety_facts_state values(true,false);
alter table public.recipe_variety_facts_state enable row level security;
revoke all on public.recipe_variety_facts_state from anon,authenticated;

create or replace function public.mark_recipe_variety_facts_stale() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 update public.recipe_variety_facts_state set stale=true where not stale;
 return null;
end $$;
revoke all on function public.mark_recipe_variety_facts_stale() from public,anon,authenticated;
create trigger recipe_library_variety_facts after insert or update or delete or truncate on public.recipe_library
 for each statement execute function public.mark_recipe_variety_facts_stale();
create trigger recipe_ingredients_variety_facts after insert or update or delete or truncate on public.recipe_ingredients
 for each statement execute function public.mark_recipe_variety_facts_stale();
create trigger food_library_variety_facts after insert or update or delete or truncate on public.food_library
 for each statement execute function public.mark_recipe_variety_facts_stale();

create or replace function public.ensure_recipe_variety_facts() returns void
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if (select stale from public.recipe_variety_facts_state) then
   refresh materialized view public.recipe_variety_facts;
   update public.recipe_variety_facts_state set stale=false;
 end if;
end $$;
revoke all on function public.ensure_recipe_variety_facts() from public,anon,authenticated;

create index if not exists recipe_ingredients_recipe_food_idx on public.recipe_ingredients(recipe_id,food_id);

create or replace function public.choose_recipe_ids(p_member uuid, p_targets jsonb)
returns uuid[] language sql stable security definer set search_path=public,pg_temp as $$
 with targets as (select (p_targets->>'kcal')::numeric k,(p_targets->>'protein_g')::numeric p,
   (p_targets->>'carbs_g')::numeric c,(p_targets->>'fat_g')::numeric f),
 -- La despensa llega por IDs (pantry_food_ids) o como texto heredado (pantry).
 pan as (select array(select jsonb_array_elements_text(coalesce((select raw->'pantry' from onboarding_responses
   where member_id=p_member order by created_at desc limit 1),'[]'))) terms,
   array(select id::uuid from jsonb_array_elements_text(coalesce((select raw->'pantry_food_ids' from onboarding_responses where member_id=p_member order by created_at desc limit 1),'[]')) x(id)) ids),
 raw as materialized (
  select r.*,q.category,q.share,t.k*q.share/nullif(r.kcal,0) m,v.protein_family,v.carb_family,v.cena_ligera,
   (select count(*) from public.recipe_ingredients ri join public.food_library f on f.id=ri.food_id
    where ri.recipe_id=r.id and (ri.food_id=any(pan.ids) or exists(select 1 from unnest(pan.terms) x(term)
    where f.name ilike '%'||x.term||'%' or f.food_group ilike '%'||x.term||'%'))) hits,
   case when coalesce(p_targets->'avoid_ids','[]') @> jsonb_build_array(r.id) then 9 else 0 end
   +case when q.category='cena' and not coalesce(v.cena_ligera,false) then .35 else 0 end repeat_penalty
  from (values('desayuno'::meal_type,.25),('almuerzo'::meal_type,.35),('snack'::meal_type,.15),('cena'::meal_type,.25)) q(category,share)
  cross join targets t cross join pan cross join lateral public.recommend_recipes(p_member,q.category) r
  left join public.recipe_variety_facts v on v.id=r.id
  where r.kcal>0 and t.k*q.share/nullif(r.kcal,0) between .25 and 4
   and (v.protein_family is null or not coalesce(p_targets->'blocked_protein_codes','[]') @> jsonb_build_array(v.protein_family))
   and (v.carb_family is null or not coalesce(p_targets->'blocked_carb_codes','[]') @> jsonb_build_array(v.carb_family))
   -- Desayunos y snacks: la misma proteína base como máximo 2 veces por semana en cada uno.
   and (q.category<>'desayuno' or v.protein_family is null or not coalesce(p_targets->'blocked_breakfast_proteins','[]') @> jsonb_build_array(v.protein_family))
   and (q.category<>'snack' or v.protein_family is null or not coalesce(p_targets->'blocked_snack_proteins','[]') @> jsonb_build_array(v.protein_family))
   and (q.category<>'snack' or not coalesce((p_targets->>'recovery_snack')::boolean,false) or r.protein_g>0 and r.carbs_g>0)
 ), scored as materialized (
  select r.*,2*abs(r.protein_g*r.m-t.p*r.share)/greatest(1,t.p)+abs(r.carbs_g*r.m-t.c*r.share)/greatest(1,t.c)
    +abs(r.fat_g*r.m-t.f*r.share)/greatest(1,t.f)-.03*r.hits+r.repeat_penalty score
  from raw r cross join targets t
 ), ranked as materialized (
  select s.*,row_number() over(partition by category,coalesce(protein_family,'-') order by score,minutes,id) family_rank,
   row_number() over(partition by category order by carbs_g*m,minutes,id) low_carbs_rank from scored s
 -- Lista corta diversa: como máximo 3 candidatos por familia de proteína, para
 -- que las reglas de variedad no descarten casi todas las combinaciones.
 ), diverse as materialized (
  select r.*,row_number() over(partition by category,family_rank<=2 order by score,minutes,id) diverse_rank from ranked r
 ), shortlist as materialized(select * from diverse where family_rank<=2 and diverse_rank<=14 or low_carbs_rank<=4),
 b as(select * from shortlist where category='desayuno'),l as(select * from shortlist where category='almuerzo'),s as(select * from shortlist where category='snack'),d as(select * from shortlist where category='cena')
 select array[b.id,l.id,s.id,d.id] from b cross join l cross join s cross join d cross join targets t
 where (p_targets->>'max_carbs' is null or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m<=(p_targets->>'max_carbs')::numeric)
  and (p_targets->>'min_carbs' is null or b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m>=(p_targets->>'min_carbs')::numeric)
  and (not coalesce((p_targets->>'enforce_daily_variety')::boolean,false) or (
    coalesce(l.protein_family,'l')<>coalesce(d.protein_family,'d')
    -- Cuatro recetas distintas: hay recetas válidas a la vez para desayuno y snack.
    and b.id<>l.id and b.id<>s.id and b.id<>d.id and l.id<>s.id and l.id<>d.id and s.id<>d.id
    -- Carbohidrato base distinto en las cuatro comidas (comparaciones directas:
    -- se evalúan en cada combinación, así que no usan subconsultas).
    and coalesce(b.carb_family,'b')<>coalesce(l.carb_family,'l') and coalesce(b.carb_family,'b')<>coalesce(s.carb_family,'s') and coalesce(b.carb_family,'b')<>coalesce(d.carb_family,'d') and coalesce(l.carb_family,'l')<>coalesce(s.carb_family,'s') and coalesce(l.carb_family,'l')<>coalesce(d.carb_family,'d') and coalesce(s.carb_family,'s')<>coalesce(d.carb_family,'d')
    -- Máximo 2 por día de la misma proteína; 1 si esa familia ya va en 5 esa semana.
    and not (coalesce(b.protein_family,'b')=coalesce(l.protein_family,'l') and coalesce(l.protein_family,'l')=coalesce(s.protein_family,'s')) and not (coalesce(b.protein_family,'b')=coalesce(l.protein_family,'l') and coalesce(l.protein_family,'l')=coalesce(d.protein_family,'d')) and not (coalesce(b.protein_family,'b')=coalesce(s.protein_family,'s') and coalesce(s.protein_family,'s')=coalesce(d.protein_family,'d')) and not (coalesce(l.protein_family,'l')=coalesce(s.protein_family,'s') and coalesce(s.protein_family,'s')=coalesce(d.protein_family,'d'))
    and not ((coalesce(b.protein_family,'b')=coalesce(l.protein_family,'l') and coalesce(p_targets->'last_protein_families' ? b.protein_family,false)) or (coalesce(b.protein_family,'b')=coalesce(s.protein_family,'s') and coalesce(p_targets->'last_protein_families' ? b.protein_family,false)) or (coalesce(b.protein_family,'b')=coalesce(d.protein_family,'d') and coalesce(p_targets->'last_protein_families' ? b.protein_family,false)) or (coalesce(l.protein_family,'l')=coalesce(s.protein_family,'s') and coalesce(p_targets->'last_protein_families' ? l.protein_family,false)) or (coalesce(s.protein_family,'s')=coalesce(d.protein_family,'d') and coalesce(p_targets->'last_protein_families' ? s.protein_family,false)))
  ))
 order by 2*abs(b.protein_g*b.m+l.protein_g*l.m+s.protein_g*s.m+d.protein_g*d.m-t.p)/greatest(1,t.p)+abs(b.carbs_g*b.m+l.carbs_g*l.m+s.carbs_g*s.m+d.carbs_g*d.m-t.c)/greatest(1,t.c)+abs(b.fat_g*b.m+l.fat_g*l.m+s.fat_g*s.m+d.fat_g*d.m-t.f)/greatest(1,t.f)+b.repeat_penalty+l.repeat_penalty+s.repeat_penalty+d.repeat_penalty-.03*(b.hits+l.hits+s.hits+d.hits),b.minutes+l.minutes+s.minutes+d.minutes,b.id,l.id,s.id,d.id limit 1
$$;
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;


-- ===== 20261123200001_weekly_nutrition_variety_v3 =====
-- La ruta de caché de 20261123000300 se conserva literalmente; esta versión
-- solo sustituye la selección que ocurre cuando esa caché no es válida.
-- (weekly_nutrition_version(): versión final más abajo)

-- (get_weekly_nutrition(uuid): versión final más abajo)


-- ===== 20261124000100_protein_shake_replacements =====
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


-- ===== 20261127000100_review_fixes =====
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
-- (reschedule_my_training_entry(uuid,date,text): versión final más abajo)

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


-- ===== 20261128100000_server_speed =====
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


-- ===== 20261128200000_retention_and_qr_fixes =====
-- Correcciones del 28/11/2026.

-- 1) Riesgo de abandono: las visitas esperadas se calculan sobre los días que el
-- socio lleva en el gimnasio, no sobre la ventana completa.
-- Opcionalmente para un solo socio: Inicio y los avisos usan la misma regla que
-- el panel sin calcular todo el gimnasio.
drop function public.member_risk_snapshot(uuid);
create function public.member_risk_snapshot(g uuid,p_member uuid default null)
returns table(member_id uuid,full_name text,member_code text,last_visit date,days_since int,
 visits int,planned int,adherence_pct int,level public.risk_level)
language sql stable security definer set search_path=public,pg_temp as $$
 with cfg as (select public.retention_rules_json(g) r,(now() at time zone gy.timezone)::date today,gy.timezone tz
   from gyms gy where gy.id=g),
 active as (
   select distinct on (m.member_id) m.member_id,m.starts_on,
     -- Antigüedad real: un socio nuevo no puede haber cumplido 4 semanas de visitas.
     (select min(f.starts_on) from memberships f where f.member_id=m.member_id and f.gym_id=g) first_start
   from memberships m join profiles p on p.id=m.member_id,cfg
   where m.gym_id=g and p.gym_id=g and p.role='socio' and p.deleted_at is null
     and m.status in ('activa','por_vencer') and m.starts_on<=cfg.today and m.ends_on>=cfg.today
     and (p_member is null or m.member_id=p_member)
   order by m.member_id,m.starts_on),
 visits as (
   select c.member_id,max((c.checked_in_at at time zone cfg.tz)::date) last_visit,
     count(*) filter (where (c.checked_in_at at time zone cfg.tz)::date>cfg.today-(cfg.r->>'window_days')::int) in_window
   from check_ins c,cfg where c.gym_id=g and c.member_id in (select a.member_id from active a) group by c.member_id),
 plan as (
   select a.member_id,coalesce(
     (select count(*)::int from routines r join routine_days d on d.routine_id=r.id
       where r.member_id=a.member_id and r.gym_id=g and r.active),
     0) routine_days,
     (select o.days_per_week from onboarding_responses o where o.member_id=a.member_id
       order by o.created_at desc limit 1) survey_days
   from active a),
 scored as (
   select a.member_id,p.full_name,p.member_code,v.last_visit,
     (cfg.today-coalesce(v.last_visit,a.starts_on))::int days_since,
     coalesce(v.in_window,0)::int visits,
     (nullif(case when pl.routine_days between 1 and 7 then pl.routine_days else pl.survey_days end,0)
       *least((cfg.r->>'window_days')::int,cfg.today-a.first_start+1)/7)::int planned,cfg.r
   from active a join profiles p on p.id=a.member_id left join visits v using(member_id)
   join plan pl using(member_id),cfg)
 select s.member_id,s.full_name,s.member_code,s.last_visit,s.days_since,s.visits,s.planned,
   case when s.planned>0 then least(100,round(100.0*s.visits/s.planned))::int end,
   case
     when s.days_since>=(s.r->>'high_days')::int
       or (s.planned>0 and 100.0*s.visits/s.planned<(s.r->>'high_adherence_pct')::int) then 'alto'
     when s.days_since>=(s.r->>'medium_days')::int
       or (s.planned>0 and 100.0*s.visits/s.planned<(s.r->>'medium_adherence_pct')::int) then 'medio'
     else 'bajo' end::public.risk_level
 from scored s
$$;
revoke all on function public.member_risk_snapshot(uuid,uuid) from public,anon,authenticated;

create or replace function public.member_risk_level(g uuid,p_member uuid) returns public.risk_level
language sql stable security definer set search_path=public,pg_temp as $$
 select level from public.member_risk_snapshot(g,p_member)
$$;
revoke all on function public.member_risk_level(uuid,uuid) from public,anon,authenticated;

-- 2) Códigos QR de máquinas únicos por gimnasio, no entre todos los gimnasios.
alter table public.machines drop constraint if exists machines_qr_code_key;
create unique index if not exists machines_gym_qr_code_key on public.machines(gym_id,qr_code);

create or replace function public.machine_by_qr(p_qr text)
returns table(id uuid,gym_id uuid,name text,brand_model text,zone public.body_zone,photo_url text,video_url text,instructions text,status public.machine_status)
language plpgsql security definer set search_path=public,pg_temp as $$
declare v_headers jsonb:=coalesce(nullif(current_setting('request.headers',true),'')::jsonb,'{}'::jsonb);
declare v_ip text;
declare v_uid uuid:=auth.uid();
declare v_gym uuid;
begin
  if v_uid is not null then
    perform public.consume_rate_limit('machine_by_qr:user:'||v_uid::text,60,60);
  else
    v_ip:=nullif(trim(coalesce(v_headers->>'cf-connecting-ip',split_part(coalesce(v_headers->>'x-forwarded-for',''),',',1))),'');
    -- Sin cabecera fiable se usa una clave compartida y conservadora; nunca se
    -- acepta una IP enviada como argumento por el cliente.
    -- 120 por minuto: todo el wifi del gimnasio comparte la misma IP pública.
    perform public.consume_rate_limit('machine_by_qr:ip:'||coalesce(v_ip,'unknown'),60,120);
  end if;
  -- El código es único por gimnasio: primero el del socio; sin sesión (o si no
  -- es de su gimnasio) solo se responde cuando el código no es ambiguo.
  if v_uid is not null then v_gym:=public.auth_gym_id(); end if;
  if v_gym is null or not exists(select 1 from public.machines m where m.gym_id=v_gym and m.qr_code=p_qr) then
    select min(m.gym_id::text)::uuid into v_gym from public.machines m join public.gyms g on g.id=m.gym_id
      where m.qr_code=p_qr and m.status='operativa' and g.active having count(*)=1;
  end if;
  return query select m.id,m.gym_id,m.name,m.brand_model,m.zone,m.photo_url,m.video_url,m.instructions,m.status
  from public.machines m join public.gyms g on g.id=m.gym_id
  where m.gym_id=v_gym and m.qr_code=p_qr and m.status='operativa' and g.active;
end $$;
revoke all on function public.machine_by_qr(text) from public;
grant execute on function public.machine_by_qr(text) to anon,authenticated;


-- ===== 20261128200100_recipe_catalog_pages =====
-- Recetario: páginas de hasta 500 recetas para cargar el catálogo en 3 consultas
-- en vez de 26 (cada página recalcula la vista recipe_nutrients).
create or replace function public.recipe_catalog_page(p_search text default '',p_goal text default null,
 p_food_ids uuid[] default '{}',p_min_kcal numeric default 0,p_max_kcal numeric default 10000,
 p_tags text[] default '{}',p_category public.meal_type default null,p_minutes int default 10000,
 p_page int default 0,p_size int default 20) returns jsonb
language plpgsql stable security invoker set search_path=public,pg_temp as $$
begin
 if auth.uid() is null then raise exception 'Sesión necesaria' using errcode='42501';end if;
 if p_size not between 1 and 500 or p_page not between 0 and 10000 or p_min_kcal<0 or p_max_kcal<p_min_kcal
 then raise exception 'Filtros inválidos' using errcode='22023';end if;
 return (with matching as (
 select n.* from recipe_nutrients n where n.nutrients_complete and n.name ilike '%'||left(p_search,120)||'%'
 and (p_goal is null or p_goal=any(n.recommended_goals)) and n.kcal between p_min_kcal and p_max_kcal
 and (p_category is null or p_category=any(n.meal_types)) and n.minutes<=p_minutes and n.tags @> p_tags
 and not exists(select 1 from gym_recipe_settings s where s.gym_id=public.auth_gym_id() and s.recipe_id=n.id and not s.enabled)
 and (cardinality(p_food_ids)=0 or not exists(select 1 from recipe_ingredients i where i.recipe_id=n.id and not i.food_id=any(p_food_ids))))
 select jsonb_build_object('total',(select count(*) from matching),'page',p_page,'size',p_size,
 'recipes',coalesce((select jsonb_agg(to_jsonb(x)) from (select * from matching order by name,id limit p_size offset p_page*p_size) x),'[]'::jsonb)));
end $$;


-- ===== 20261128300000_production_hardening =====
-- Endurecimiento para producción (28/11/2026), tras la revisión del servidor.

-- 1) Tablas internas de 20261128100000 sin RLS: con los permisos por defecto de
-- Supabase cualquiera las leía o modificaba con la clave pública. Solo las usan
-- funciones security definer.
alter table public.nutrition_catalog_state enable row level security;
alter table public.gym_recipe_settings_state enable row level security;
alter table public.member_achievement_refresh_state enable row level security;
revoke all on table public.nutrition_catalog_state,public.gym_recipe_settings_state,
  public.member_achievement_refresh_state from public,anon,authenticated;
revoke all on function public.bump_nutrition_catalog_version(),
  public.bump_gym_recipe_settings_version() from public,anon,authenticated;

-- 2) El selector automático de recetas es interno (lo llaman el plan y la semana).
revoke all on function public.choose_recipe_ids(uuid,jsonb) from public,anon,authenticated;

-- 3) Las filas que referencian al socio se borran con él: sin esto, una escritura
-- que llega durante la eliminación de la cuenta hace fallar el borrado del usuario.

do $$
declare c record;
begin
 for c in select con.conname, rel.relname, att.attname
   from pg_constraint con join pg_class rel on rel.oid=con.conrelid
   join pg_attribute att on att.attrelid=con.conrelid and att.attnum=any(con.conkey)
   where con.contype='f' and con.confrelid='public.profiles'::regclass and con.confdeltype<>'c'
     and rel.relname in ('weekly_nutrition','member_weight_history') loop
  execute format('alter table public.%I drop constraint %I',c.relname,c.conname);
  execute format('alter table public.%I add constraint %I foreign key (%I) references public.profiles(id) on delete cascade',
    c.relname,c.conname,c.attname);
 end loop;
end $$;

-- 4) La eliminación de cuenta borra también el estado de logros.
create or replace function public.begin_member_account_deletion(p_member uuid) returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare prof record;
begin
 if p_member is null then raise exception 'Cuenta inválida' using errcode='22023';end if;
 select id,gym_id,role into prof from profiles where id=p_member for update;
 if prof.id is null then
  -- El perfil ya cayó con el usuario de Auth: solo falta cerrar el registro.
  if exists(select 1 from account_deletions where member_id=p_member and status='en_proceso') then
   return jsonb_build_object('gym_id',(select gym_id from account_deletions where member_id=p_member),'profile_removed',true);
  end if;
  raise exception 'Cuenta no encontrada' using errcode='P0002';
 end if;
 if prof.role<>'socio' then
  raise exception 'Las cuentas del personal se gestionan con el dueño del gimnasio' using errcode='42501';end if;
 insert into account_deletions(gym_id,member_id,status) values(prof.gym_id,p_member,'en_proceso')
 on conflict(member_id) do nothing;
 -- Bloqueo inmediato: require_member, auth_gym_id y auth_user_role ignoran perfiles con deleted_at.
 update profiles set deleted_at=coalesce(deleted_at,now()),full_name='Cuenta eliminada',email=null,phone=null,
  member_code=null,birth_date=null,sex=null,avatar_url=null,coach_id=null,updated_at=now() where id=p_member;
 update profiles set coach_id=null where coach_id=p_member;
 -- Anonimización que el gimnasio conserva para estadística y contabilidad.
 update check_ins set member_id=null,updated_at=now() where member_id=p_member;
 update ai_generations set member_id=null,input=null,output=null,error=null,updated_at=now() where member_id=p_member;
 update member_invitation_requests set member_id=null,full_name='Cuenta eliminada',
  email='eliminado+'||request_id::text||'@invalid',member_code='eliminado',updated_at=now() where member_id=p_member;
 -- Datos personales y de salud: se borran ya, sin esperar a la cascada de Auth.
 delete from weekly_nutrition where member_id=p_member;
 delete from member_weight_history where member_id=p_member;
 delete from member_meal_extras where member_id=p_member;
 delete from nutrition_plans where member_id=p_member;
 delete from workout_sessions where member_id=p_member;
 delete from personal_records where member_id=p_member;
 delete from routines where member_id=p_member;
 delete from progress_entries where member_id=p_member;
 delete from progress_photos where member_id=p_member;
 delete from onboarding_drafts where member_id=p_member;
 delete from onboarding_responses where member_id=p_member;
 delete from pantry_items where member_id=p_member;
 delete from notice_reads where member_id=p_member;
 delete from push_tokens where member_id=p_member;
 delete from notification_preferences where member_id=p_member;
 delete from member_achievement_events where member_id=p_member;
 delete from member_achievements where member_id=p_member;
 delete from member_achievement_refresh_state where member_id=p_member;
 return jsonb_build_object('gym_id',prof.gym_id,'profile_removed',false);
end $$;

-- 5) Reprogramar exige membresía y gimnasio activos.
create or replace function public.reschedule_my_training_entry(
  p_entry uuid,
  p_next_date date,
  p_note text default ''
) returns public.training_calendar_entries
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; entry public.training_calendar_entries;
begin
  g := public.require_active_member(auth.uid());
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

-- 6) Avisos programados lejos y avisos republicados.
create or replace function public.notification_worker_prepare() returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare r int;x jsonb;
begin
 delete from notification_events where created_at<now()-interval '30 days' and (status<>'pendiente' or expires_at<now());
 r:=public.notification_generate_reminders(500);
 x:=public.notification_expand_events(20);
 return x||jsonb_build_object('reminders',r);
end $$;

create or replace function public.notification_enqueue_notice() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
 if new.is_draft or new.archived_at is not null then return new;end if;
 insert into notification_events(gym_id,kind,notice_id,dedupe_key,due_at,expires_at)
 values(new.gym_id,'notice',new.id,'notice:'||new.id::text,new.publish_at,new.publish_at+interval '3 days')
 -- Reprogramar un aviso aún no expandido mueve su evento; uno ya enviado no se repite.
 on conflict(dedupe_key) do update set due_at=excluded.due_at,expires_at=excluded.expires_at
  ,status='pendiente'
  where notification_events.status in ('pendiente','descartado');
 return new;
end $$;

-- 7) Check-in repetido por un reintento de red: devuelve la entrada ya guardada.
create or replace function public.check_in(p_member uuid,p_gym_slug text) returns timestamptz
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; last_visit timestamptz; visit timestamptz;
begin
 g:=public.require_active_member(p_member);
 if not exists(select 1 from public.gyms where id=g and slug=p_gym_slug) then raise exception 'QR de otro gimnasio' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,5));
 select max(checked_in_at) into last_visit from public.check_ins where member_id=p_member and gym_id=g;
 -- Un reintento de red tras una entrada que sí se guardó no es un error.
 if last_visit>now()-interval '2 minutes' then return last_visit; end if;
 if last_visit>now()-interval '3 hours' then raise exception 'Ya registraste asistencia. Espera 3 horas desde tu última entrada.' using errcode='22023'; end if;
 insert into public.check_ins(gym_id,member_id) values(g,p_member) returning checked_in_at into visit;
 return visit;
end $$;


-- ===== 20261128400000_rotating_entrance_code =====
-- QR de entrada que cambia cada 5 minutos (28/11/2026), activable por gimnasio.
-- Con el QR impreso fijo, un socio podía registrar asistencia desde su casa e
-- inflar rachas, logros y estadísticas. Mientras el gimnasio no lo active,
-- check_in funciona igual que antes.

alter table public.gyms add column if not exists entrance_code_required boolean not null default false;

-- El secreto vive aparte: los socios pueden leer su fila de gyms.
create table public.gym_entrance_secrets(
  gym_id uuid primary key references public.gyms(id) on delete cascade,
  secret text not null default replace(gen_random_uuid()::text||gen_random_uuid()::text,'-','')
);
alter table public.gym_entrance_secrets enable row level security;
revoke all on table public.gym_entrance_secrets from public,anon,authenticated;

create or replace function public.entrance_code(p_gym uuid,p_window bigint) returns text
language sql stable security definer set search_path=public,pg_temp as $$
 select upper(left(md5(s.secret||':'||p_window::text),6)) from public.gym_entrance_secrets s where s.gym_id=p_gym
$$;
revoke all on function public.entrance_code(uuid,bigint) from public,anon,authenticated;

-- Para la pantalla de recepción del panel (solo administración del gimnasio).
create or replace function public.admin_entrance_code() returns jsonb
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; w bigint;
begin
 g:=public.require_staff();
 insert into public.gym_entrance_secrets(gym_id) values(g) on conflict(gym_id) do nothing;
 w:=floor(extract(epoch from now())/300);
 return jsonb_build_object(
  'slug',(select slug from public.gyms where id=g),
  'code',public.entrance_code(g,w),
  'expires_at',to_timestamp((w+1)*300),
  'required',(select entrance_code_required from public.gyms where id=g));
end $$;
revoke all on function public.admin_entrance_code() from public,anon;
grant execute on function public.admin_entrance_code() to authenticated;

create or replace function public.admin_set_entrance_code_required(p_required boolean) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid;
begin
 g:=public.require_staff();
 if p_required is null then raise exception 'Valor inválido' using errcode='22023';end if;
 insert into public.gym_entrance_secrets(gym_id) values(g) on conflict(gym_id) do nothing;
 update public.gyms set entrance_code_required=p_required where id=g;
 insert into public.audit_log(gym_id,actor_id,action,table_name,row_id)
  values(g,auth.uid(),case when p_required then 'exigir_codigo_entrada' else 'quitar_codigo_entrada' end,'gyms',g);
end $$;
revoke all on function public.admin_set_entrance_code_required(boolean) from public,anon;
grant execute on function public.admin_set_entrance_code_required(boolean) to authenticated;

drop function public.check_in(uuid,text);
create function public.check_in(p_member uuid,p_gym_slug text,p_code text default null) returns timestamptz
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; last_visit timestamptz; visit timestamptz; w bigint;
begin
 g:=public.require_active_member(p_member);
 if not exists(select 1 from public.gyms where id=g and slug=p_gym_slug) then raise exception 'QR de otro gimnasio' using errcode='42501'; end if;
 -- Gimnasios que lo exigen: el código de la pantalla de recepción (cambia cada
 -- 5 minutos; se acepta también el anterior por si el socio escaneó al cambiar).
 if (select entrance_code_required from public.gyms where id=g) then
  w:=floor(extract(epoch from now())/300);
  if p_code is null or upper(trim(p_code)) not in (public.entrance_code(g,w),public.entrance_code(g,w-1)) then
   raise exception 'Escanea el código de la pantalla de recepción: el QR impreso ya no registra asistencia en este gimnasio.' using errcode='22023';
  end if;
 end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,5));
 select max(checked_in_at) into last_visit from public.check_ins where member_id=p_member and gym_id=g;
 -- Un reintento de red tras una entrada que sí se guardó no es un error.
 if last_visit>now()-interval '2 minutes' then return last_visit; end if;
 if last_visit>now()-interval '3 hours' then raise exception 'Ya registraste asistencia. Espera 3 horas desde tu última entrada.' using errcode='22023'; end if;
 insert into public.check_ins(gym_id,member_id) values(g,p_member) returning checked_in_at into visit;
 return visit;
end $$;
revoke all on function public.check_in(uuid,text,text) from public,anon;
grant execute on function public.check_in(uuid,text,text) to authenticated;
