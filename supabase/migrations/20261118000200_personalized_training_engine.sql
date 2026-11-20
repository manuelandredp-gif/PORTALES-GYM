-- Deterministic, auditable equipment-aware proposals. No external AI or inferred loads.
alter table public.routines add column prescription_context jsonb not null default '{}'
 check(jsonb_typeof(prescription_context)='object');

create or replace function public.personalized_training_dose(a jsonb) returns jsonb
language plpgsql immutable set search_path=public,pg_temp as $$
declare status text:=coalesce(nullif(a->>'training_status',''),'unknown');
 lvl text:=a->>'level'; goal_name text:=a->>'goal'; minutes int:=coalesce((a->>'session_minutes')::int,45);
 cautious boolean; work_sets int; repetitions int; rest int;
begin
 if status not in ('starting','returning','consistent','unknown') or lvl is null or goal_name is null or lvl not in ('principiante','intermedio','avanzado')
   or goal_name not in ('grasa','musculo','mantener','tonificar','salud','rendimiento')
   or minutes not in (30,45,60,75) then raise exception 'Revisa experiencia, estado actual y tiempo de entrenamiento' using errcode='22023';end if;
 cautious:=status<>'consistent' or lvl='principiante';
 work_sets:=case when cautious or goal_name in ('salud','grasa') then 2 else 3 end;
 repetitions:=case when cautious then 10 when goal_name='rendimiento' then 8 when goal_name='musculo' then 10 else 12 end;
 rest:=case when cautious then 90 when goal_name='rendimiento' then 150 when goal_name='musculo' then 120 else 90 end;
 return jsonb_build_object('policy','equipment-personalized-v1','training_status',status,
   'sets',work_sets,'reps',repetitions,'rest_seconds',rest,'max_skill',case when cautious then 1 when lvl='avanzado' then 3 else 2 end,
   'max_items',case when minutes=30 then 5 else 6 end,'session_minutes',minutes,'cautious',cautious,
   'summary',case when status='returning' then 'Vuelta progresiva tras una pausa: menor volumen y movimientos sencillos.'
     when cautious then 'Inicio progresivo: menor volumen y movimientos sencillos; ajusta las cargas con el entrenador.'
     when goal_name='musculo' then 'Prioridad en fuerza e hipertrofia: volumen moderado y progresión según tu registro.'
     when goal_name='rendimiento' then 'Base de fuerza general para tu rendimiento; el trabajo específico deportivo requiere entrenador.'
     when goal_name='grasa' then 'Fuerza para acompañar tu objetivo de composición corporal; no se promete pérdida localizada de grasa.'
     else 'Fuerza general y constancia con un volumen que puedas mantener.' end);
end $$;
revoke all on function public.personalized_training_dose(jsonb) from public,anon,authenticated;

create or replace function public.eligible_personalized_exercises(g uuid,skill_limit int)
returns setof public.exercises language sql stable security definer set search_path=public,pg_temp as $$
 select e.* from exercises e where e.gym_id=g and e.training_metadata ? 'pattern'
 and e.training_metadata->>'unit'='reps' and (e.training_metadata->>'skill')::int<=skill_limit
 and (e.equipment='peso_corporal' or exists(
   select 1 from machine_exercises me join machines m on m.id=me.machine_id and m.gym_id=me.gym_id
   where me.gym_id=g and me.exercise_id=e.id and m.gym_id=g and m.status='operativa'
   and (m.inventory_evidence->>'confidence' is distinct from 'provisional_geometry'
     or m.inventory_evidence->>'identification_confirmed'='true')));
$$;
revoke all on function public.eligible_personalized_exercises(uuid,int) from public,anon,authenticated;

create or replace function public.generate_personalized_routine(p_member uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; a onboarding_responses%rowtype; dose jsonb; r uuid; gen uuid; d uuid; day int; title text;
 patterns text[]; required_patterns text[]; pattern text; e exercises%rowtype; n int; chosen uuid[];
 prescribed_sets int; prescribed_reps int; notes text; inventory_signature text;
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
   order by created_at desc limit 1;
 if r is not null then return r;end if;
 -- A real pulling exercise is necessary; scapular activation is not a substitute.
 if not exists(select 1 from eligible_personalized_exercises(g,(dose->>'max_skill')::int)
     where training_metadata->>'pattern'='pull_horizontal') then
   raise exception 'El entrenador debe confirmar una polea de remo o mancuernas operativas para completar tu rutina' using errcode='22023';end if;
 insert into ai_generations(gym_id,member_id,kind,status,model,output)
 values(g,p_member,'rutina','listo_con_plantilla','plantilla-equipo-v3',dose) returning id into gen;
 insert into routines(gym_id,member_id,title,goal,source,ai_generation_id,onboarding_fingerprint,prescription_context,active)
 values(g,p_member,'Tu propuesta de entrenamiento',a.goal,'plantilla',gen,md5(a.raw::text),dose,false) returning id into r;
 for day in 1..a.days_per_week loop
   title:=basic_training_split(a.train_mode::text,a.days_per_week,day);
   case title
    when 'Empuje' then patterns:=array['push','shoulder','triceps','core','chest_accessory','shoulder_accessory'];required_patterns:=array['push','core'];
    when 'Tirón' then patterns:=array['pull_horizontal','pull_vertical','curl','core','rear_delts'];required_patterns:=array['pull_horizontal','core'];
    when 'Torso' then patterns:=array['push','pull_horizontal','pull_vertical','shoulder','core','curl','triceps'];required_patterns:=array['push','pull_horizontal','core'];
    when 'Pierna' then patterns:=array['knee','hinge','calf','core','hip_accessory','knee_accessory','hinge_accessory'];required_patterns:=array['knee','hinge','core'];
    when 'Movilidad y recuperación' then patterns:=array['mobility'];required_patterns:=array[]::text[];
    else patterns:=array['push','pull_horizontal','knee','hinge','core','curl','shoulder_accessory'];required_patterns:=array['push','pull_horizontal','knee','hinge','core'];
   end case;
   insert into routine_days(gym_id,routine_id,day_index,name,day_label) values(g,r,day,title,'Día '||day) returning id into d;
   n:=0;chosen:=array[]::uuid[];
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
     where candidate.training_metadata->>'pattern'=pattern and not(candidate.id=any(chosen))
     order by case when candidate.source_id like 'base-%' then 1 else 0 end,
       case when pattern='curl' and candidate.source_id='pg-training-v1:hammer-curl' then (day+1)%2
         when pattern='curl' and candidate.source_id='pg-training-v1:dumbbell-curl' then day%2 else 2 end,
       md5(candidate.id::text||day::text),candidate.id limit 1;
     if e.id is null then
       if pattern=any(required_patterns) then raise exception 'Equipo insuficiente para el patrón %; solicita revisión del entrenador',pattern using errcode='22023';end if;
       continue;
     end if;
     n:=n+1;chosen:=array_append(chosen,e.id);
     prescribed_sets:=(dose->>'sets')::int;
     prescribed_reps:=(dose->>'reps')::int;
     if pattern in ('curl','triceps','core','calf','hip_accessory','chest_accessory','rear_delts','shoulder_accessory','knee_accessory','hinge_accessory') then
       prescribed_sets:=least(prescribed_sets,2);prescribed_reps:=12;end if;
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

create or replace function public.get_my_routine(p_member uuid) returns jsonb
language plpgsql stable security definer set search_path=public,pg_temp as $$
declare g uuid; a onboarding_responses%rowtype; r routines%rowtype; result jsonb;
begin
 g:=require_active_member(p_member);
 select * into a from onboarding_responses where member_id=p_member and gym_id=g order by created_at desc limit 1;
 if a.id is null or a.age<18 or coalesce((a.raw->>'professional_review')::boolean,false)
   or length(trim(coalesce(a.limitations,'')))>0 or not exists(select 1 from profiles where id=p_member and onboarding_done and consent_health_at is not null) then return null;end if;
 select * into r from routines where member_id=p_member and gym_id=g and active and onboarding_fingerprint=md5(a.raw::text) order by created_at desc limit 1;
 if r.id is null then return null;end if;
 select to_jsonb(r)||jsonb_build_object('routine_days',coalesce(jsonb_agg(to_jsonb(d)||jsonb_build_object('routine_items',
   (select coalesce(jsonb_agg(to_jsonb(i)||jsonb_build_object('exercises',jsonb_build_object('name',e.name,
     'instructions_es',e.instructions_es,'equipment',e.equipment,'zone',e.zone,'source_id',e.source_id,
     'primary_muscles',e.primary_muscles,'secondary_muscles',e.secondary_muscles,'training_metadata',e.training_metadata)) order by i."order",i.id),'[]'::jsonb)
    from routine_items i join exercises e on e.id=i.exercise_id and e.gym_id=i.gym_id where i.routine_day_id=d.id and i.gym_id=g)) order by d.day_index),'[]'::jsonb)) into result
 from routine_days d where d.routine_id=r.id and d.gym_id=g;
 if r.prescription_context->>'policy'='equipment-personalized-v1' then
   result:=result||jsonb_build_object('equipment_changed',r.prescription_context->>'inventory_signature' is distinct from
     (select md5(coalesce(string_agg(id::text,',' order by id),'')) from eligible_personalized_exercises(g,(r.prescription_context->>'max_skill')::int)));
 end if;
 return result;
end $$;
revoke all on function public.get_my_routine(uuid) from public,anon;
grant execute on function public.get_my_routine(uuid) to authenticated;
