-- Additional guards discovered during integration; no existing rows are changed.
-- El JSON de un proveedor nunca se escribe directamente en tablas del socio.
create or replace function public.apply_ai_routine(p_member uuid,p_days jsonb,p_model text,p_generation uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; a onboarding_responses%rowtype; r uuid; gen uuid; d jsonb; day_id uuid; ex text; idx int:=0; n int; region text;
begin
 select p.gym_id into g from profiles p join gyms gy on gy.id=p.gym_id
 where p.id=p_member and p.deleted_at is null and gy.active;
 if g is null or not exists(select 1 from memberships m join gyms gy on gy.id=m.gym_id
   where m.member_id=p_member and m.gym_id=g and m.status in ('activa','por_vencer')
   and m.starts_on<=(now() at time zone gy.timezone)::date and m.ends_on>=(now() at time zone gy.timezone)::date) then
   raise exception 'Membresía no vigente' using errcode='42501';end if;
 select * into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a.id is null or not exists(select 1 from profiles where id=p_member and onboarding_done and consent_health_at is not null)
   or a.age<18 or coalesce((a.raw->>'professional_review')::boolean,false)
   or length(trim(coalesce(a.limitations,'')))>0 or not coalesce((a.raw->>'ai_consent')::boolean,false) then
   raise exception 'No autorizado para generación externa' using errcode='42501';end if;
 if jsonb_typeof(p_days) is distinct from 'array' or jsonb_array_length(p_days)<>a.days_per_week
   or length(p_model) not between 1 and 100 then raise exception 'Plan inválido' using errcode='22023';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,3));
 if exists(select 1 from routines where member_id=p_member and gym_id=g and active and source='coach') then
   raise exception 'Se conserva la rutina de tu entrenador' using errcode='22023';end if;
 select id into gen from ai_generations where id=p_generation and member_id=p_member and gym_id=g and kind='rutina' and status='procesando' for update;
 if gen is null then raise exception 'Generación no autorizada' using errcode='42501';end if;
 for d in select jsonb_array_elements(p_days) loop
   if length(d->>'name') not between 2 and 80 or coalesce((d->>'sets')::int,0) not between 1 and 6
     or coalesce((d->>'reps')::int,0) not between 1 and 30 or coalesce((d->>'rest_seconds')::int,0) not between 30 and 300
     or jsonb_typeof(d->'exercise_ids') is distinct from 'array' or jsonb_array_length(d->'exercise_ids') not between 2 and 8
     or (d->>'sets')::int*jsonb_array_length(d->'exercise_ids')>24
     or (select count(distinct v) from jsonb_array_elements_text(d->'exercise_ids') v)<>jsonb_array_length(d->'exercise_ids') then
     raise exception 'Día inválido' using errcode='22023';end if;
   for ex in select jsonb_array_elements_text(d->'exercise_ids') loop
     if not exists(select 1 from exercises e where e.id=ex::uuid and e.gym_id=g
       and (e.equipment='peso_corporal' or exists(select 1 from machine_exercises me
         join machines m on m.id=me.machine_id and m.gym_id=me.gym_id
         where me.exercise_id=e.id and me.gym_id=g and m.status='operativa'))) then raise exception 'Ejercicio no autorizado' using errcode='42501';end if;
   end loop;
 end loop;
 -- Check broad-region coverage, not individual effective muscle sets.
 foreach region in array array['pecho','espalda','piernas'] loop
   if (select count(*) from jsonb_array_elements(p_days) proposed
       where exists(select 1 from jsonb_array_elements_text(proposed->'exercise_ids') chosen
         join exercises e on e.id=chosen::uuid and e.gym_id=g
         where e.zone::text=region and coalesce(e.source_id,'') not in ('base-scapula','base-wall-slide')))<least(2,a.days_per_week) then
     raise exception 'Cobertura semanal insuficiente' using errcode='22023';end if;
 end loop;
 update routines set active=false where member_id=p_member and gym_id=g and active;
 update ai_generations set status='listo',model=p_model,output=jsonb_build_object('days',p_days) where id=gen;
 insert into routines(gym_id,member_id,title,goal,source,ai_generation_id,onboarding_fingerprint)
 values(g,p_member,'Rutina personalizada',a.goal,'ia',gen,md5(a.raw::text)) returning id into r;
 for d in select jsonb_array_elements(p_days) loop
   idx:=idx+1;insert into routine_days(gym_id,routine_id,day_index,name) values(g,r,idx,d->>'name') returning id into day_id;
   n:=0;for ex in select jsonb_array_elements_text(d->'exercise_ids') loop
     n:=n+1;insert into routine_items(gym_id,routine_day_id,exercise_id,"order",sets,reps,target_weight_kg,rest_seconds,notes)
     values(g,day_id,ex::uuid,n,(d->>'sets')::int,(d->>'reps')::int,0,(d->>'rest_seconds')::int,'Consulta la carga inicial con tu entrenador.');
   end loop;
 end loop;return r;
end $$;
revoke all on function public.apply_ai_routine(uuid,jsonb,text,uuid) from public,anon,authenticated;
grant execute on function public.apply_ai_routine(uuid,jsonb,text,uuid) to service_role;

create or replace function public.claim_ai_routine(p_member uuid) returns uuid
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; result uuid; a onboarding_responses%rowtype;
begin
 g:=public.require_active_member(p_member);
 select * into a from onboarding_responses where member_id=p_member order by created_at desc limit 1;
 if a.id is null or not coalesce((a.raw->>'ai_consent')::boolean,false) or a.age<18
   or coalesce((a.raw->>'professional_review')::boolean,false) or length(trim(coalesce(a.limitations,'')))>0 then
   raise exception 'No autorizado para IA externa' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_member::text,3));
 if exists(select 1 from routines where member_id=p_member and gym_id=g and active and source='coach') then
   raise exception 'Se conserva la rutina de tu entrenador' using errcode='22023';end if;
 if exists(select 1 from ai_generations where member_id=p_member and kind='rutina' and status='procesando' and created_at>now()-interval '2 minutes') then
   raise exception 'Ya hay una generación en curso' using errcode='22023';end if;
 if (select count(*) from ai_generations where member_id=p_member and kind='rutina' and model not like 'plantilla-local-%' and created_at>now()-interval '24 hours')>=3 then
   raise exception 'Límite diario de generaciones alcanzado' using errcode='22023';end if;
 update ai_generations set status='error',error='Tiempo de espera agotado' where member_id=p_member and kind='rutina' and status='procesando';
 insert into ai_generations(gym_id,member_id,kind,status,model,input)
 values(g,p_member,'rutina','procesando','external-pending',jsonb_build_object('goal',a.goal,'level',a.level,'days_per_week',a.days_per_week)) returning id into result;
 return result;
end $$;
revoke all on function public.claim_ai_routine(uuid) from public,anon;
grant execute on function public.claim_ai_routine(uuid) to authenticated;
