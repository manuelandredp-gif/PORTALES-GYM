-- Forward-only: existing routines, questionnaires and catalog rows are retained.
-- This is an introductory fallback, not a complete machine-based prescription.
create or replace function public.basic_training_split(p_mode text,p_days int,p_day int)
returns text language plpgsql immutable set search_path=public,pg_temp as $$
begin
 if p_days is null or p_days not between 1 and 7 or p_day is null or p_day not between 1 and p_days then
   raise exception 'Frecuencia o día inválido' using errcode='22023'; end if;
 -- Seven available days must not become seven hard strength sessions.
 if p_days=7 and p_day=7 then return 'Movilidad y recuperación'; end if;
 -- A 1–3 day PPL would expose each region only once. Start with a general base.
 if p_days<=3 then return 'Cuerpo completo'; end if;
 if p_mode='ppl' and p_days=5 then
   return (array['Empuje','Tirón','Pierna','Torso','Pierna'])[p_day];
 elsif p_mode='ppl' and p_days>=6 then
   return (array['Empuje','Tirón','Pierna'])[((p_day-1)%3)+1];
 end if;
 return case when p_day%2=1 then 'Torso' else 'Pierna' end;
end $$;
revoke all on function public.basic_training_split(text,int,int) from public,anon,authenticated;

create or replace function public.generate_basic_routine(p_member uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; a public.onboarding_responses%rowtype; r uuid; d uuid; gen uuid; day int; n int; e record;
 zones public.body_zone[]; day_name text;
begin
 g:=public.require_active_member(p_member);
 if not exists(select 1 from profiles where id=p_member and consent_health_at is not null and onboarding_done) then
   raise exception 'Completa el consentimiento y cuestionario' using errcode='42501'; end if;
 select * into a from public.onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a.id is null or a.age<18 or coalesce((a.raw->>'professional_review')::boolean,false) or length(trim(coalesce(a.limitations,'')))>0 then
   raise exception 'Un entrenador debe revisar tus limitaciones antes de asignar una rutina' using errcode='22023'; end if;
 if not exists(select 1 from public.exercises where gym_id=g and equipment='peso_corporal') then
   raise exception 'El gimnasio debe cargar su catálogo de ejercicios' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,3));
 select id into r from public.routines where member_id=p_member and gym_id=g and active
   and onboarding_fingerprint=md5(a.raw::text) order by created_at desc limit 1;
 if r is not null then return r; end if;
 if exists(select 1 from public.routines where member_id=p_member and gym_id=g and active and source='coach') then
   raise exception 'Tu entrenador debe revisar los cambios antes de sustituir su rutina' using errcode='22023'; end if;
 update public.routines set active=false where member_id=p_member and gym_id=g and active;
 insert into public.ai_generations(gym_id,member_id,kind,status,model,output)
 values(g,p_member,'rutina','listo_con_plantilla','plantilla-local-v2',jsonb_build_object(
   'reason','Base introductoria de peso corporal; requiere revisión de cobertura y progresión',
   'policy','introductory-balance-v2')) returning id into gen;
 insert into public.routines(gym_id,member_id,title,goal,source,ai_generation_id,onboarding_fingerprint)
 values(g,p_member,'Base introductoria adaptada a tus días',a.goal,'plantilla',gen,md5(a.raw::text)) returning id into r;
 for day in 1..a.days_per_week loop
   day_name:=public.basic_training_split(a.train_mode::text,a.days_per_week,day);
   zones:=case day_name
     when 'Empuje' then array['pecho','hombros']::public.body_zone[]
     when 'Tirón' then array['espalda','core']::public.body_zone[]
     when 'Pierna' then array['piernas','core']::public.body_zone[]
     when 'Torso' then array['pecho','espalda','hombros','brazos','core']::public.body_zone[]
     when 'Movilidad y recuperación' then array['espalda','hombros']::public.body_zone[]
     else array['pecho','espalda','hombros','brazos','core','piernas']::public.body_zone[] end;
   insert into public.routine_days(gym_id,routine_id,day_index,name,day_label)
   values(g,r,day,day_name,'Día '||day) returning id into d;
   n:=0;
   for e in select * from public.exercises where gym_id=g and equipment='peso_corporal' and zone=any(zones)
     and (day_name<>'Movilidad y recuperación' or source_id in ('base-scapula','base-wall-slide'))
     -- Give each selected region a slot before adding more work to favorites.
     order by row_number() over(partition by zone order by md5(id::text||day::text)),
       case when zone=any(a.focus_zones) then 0 else 1 end,id limit 6 loop
     n:=n+1;
     insert into public.routine_items(gym_id,routine_day_id,exercise_id,"order",sets,reps,target_weight_kg,rest_seconds,notes)
     values(g,d,e.id,n,case when day_name='Movilidad y recuperación' then 1 when a.level='principiante' then 2 else 3 end,10,0,90,
       'Base introductoria sin carga externa asignada. La movilidad y retracción escapular no sustituyen el trabajo de fuerza de espalda. Revisa con tu entrenador ejercicios, carga y recuperación; no es un programa completo para tu objetivo.');
   end loop;
   if n=0 then raise exception 'Catálogo insuficiente para preparar el día: %',day_name using errcode='22023'; end if;
 end loop;
 return r;
end $$;
revoke all on function public.generate_basic_routine(uuid) from public,anon;
grant execute on function public.generate_basic_routine(uuid) to authenticated;

-- Include the metadata already in the exercise catalog, with the same member
-- authorization and fingerprint checks as the existing endpoint.
create or replace function public.get_my_routine(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a onboarding_responses%rowtype; r routines%rowtype; result jsonb;
begin
 g:=public.require_active_member(p_member);
 select * into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a.id is null or a.age<18 or coalesce((a.raw->>'professional_review')::boolean,false)
   or length(trim(coalesce(a.limitations,'')))>0 or not exists(select 1 from profiles where id=p_member and onboarding_done and consent_health_at is not null) then return null;end if;
 select * into r from routines where member_id=p_member and gym_id=g and active
   and onboarding_fingerprint=md5(a.raw::text) order by created_at desc limit 1;
 if r.id is null then return null;end if;
 select to_jsonb(r)||jsonb_build_object('routine_days',coalesce(jsonb_agg(to_jsonb(d)||jsonb_build_object('routine_items',
   (select coalesce(jsonb_agg(to_jsonb(i)||jsonb_build_object('exercises',jsonb_build_object('name',e.name,
     'instructions_es',e.instructions_es,'equipment',e.equipment,'zone',e.zone,'source_id',e.source_id,
     'primary_muscles',e.primary_muscles,'secondary_muscles',e.secondary_muscles)) order by i."order",i.id),'[]'::jsonb)
    from routine_items i join exercises e on e.id=i.exercise_id and e.gym_id=i.gym_id
    where i.routine_day_id=d.id and i.gym_id=g)) order by d.day_index),'[]'::jsonb)) into result
 from routine_days d where d.routine_id=r.id and d.gym_id=g;
 return result;
end $$;
revoke all on function public.get_my_routine(uuid) from public,anon;
grant execute on function public.get_my_routine(uuid) to authenticated;
