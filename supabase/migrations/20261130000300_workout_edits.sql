-- Corregir o abandonar una sesión en curso (auditoría 30/11/2026).
-- Antes save_workout solo agregaba series (on conflict do nothing): una serie mal escrita
-- quedaba para siempre y podía fijar un récord falso. Ahora, mientras la sesión no esté
-- terminada en el servidor, el envío del teléfono es la foto completa: se actualizan las
-- series que cambiaron, se borran las que ya no vienen y se recalculan los récords de los
-- ejercicios tocados. Con 'discarded': true se borra la sesión sin terminar.
-- Una sesión ya terminada no se modifica (solo su reflexión, como antes).

create or replace function public.refresh_personal_records(p_member uuid, p_exercises uuid[])
returns void language sql security definer set search_path=public,pg_temp as $$
  delete from personal_records where member_id=p_member and exercise_id=any(p_exercises);
  insert into personal_records(gym_id,member_id,exercise_id,weight_kg,reps,achieved_on)
  select distinct on (ws.exercise_id) s.gym_id,p_member,ws.exercise_id,ws.weight_kg,ws.reps,
    (ws.done_at at time zone 'America/Lima')::date
  from workout_sets ws join workout_sessions s on s.id=ws.session_id
  where s.member_id=p_member and ws.exercise_id=any(p_exercises)
    and ws.set_kind<>'warmup' and ws.weight_kg is not null
  order by ws.exercise_id, ws.weight_kg desc, ws.done_at;
$$;
revoke all on function public.refresh_personal_records(uuid,uuid[]) from public,anon,authenticated;

create or replace function public.save_workout(p_member uuid,p_session jsonb) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; sid uuid; did uuid; s jsonb; started timestamptz; finished timestamptz;
  session_effort text; session_notes text; reason text; kind text;
  was_open boolean; touched uuid[];
begin
 g:=public.require_active_member(p_member);
 sid:=(p_session->>'id')::uuid; did:=(p_session->>'routine_day_id')::uuid;
 if sid is null then raise exception 'Sesión inválida' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(sid::text,4));
 if exists(select 1 from public.workout_sessions where id=sid and (member_id<>p_member or gym_id<>g)) then
   raise exception 'Sesión no autorizada' using errcode='42501'; end if;
 -- Abandonar: va antes de validar la rutina, que pudo regenerarse mientras tanto.
 if coalesce((p_session->>'discarded')::boolean,false) then
   select array_agg(distinct ws.exercise_id) into touched from public.workout_sets ws
     join public.workout_sessions ws_s on ws_s.id=ws.session_id
     where ws.session_id=sid and ws_s.finished_at is null;
   delete from public.workout_sessions where id=sid and finished_at is null;
   if touched is not null then perform public.refresh_personal_records(p_member,touched); end if;
   return;
 end if;
 started:=(p_session->>'started_at')::timestamptz; finished:=(p_session->>'finished_at')::timestamptz;
 session_effort:=nullif(trim(coalesce(p_session->>'session_effort','')), '');
 session_notes:=trim(coalesce(p_session->>'notes',''));
 reason:=trim(coalesce(p_session->>'adjustment_reason',''));
 if started is null or started>now()+interval '5 minutes' or finished<started or finished>now()+interval '5 minutes'
   or jsonb_typeof(p_session->'sets') is distinct from 'array' or jsonb_array_length(p_session->'sets')>200
   or session_effort not in ('Fácil','Justo','Al límite') and session_effort is not null
   or length(session_notes)>1000 or length(reason)>500 then
   raise exception 'Sesión inválida' using errcode='22023'; end if;
 if not exists(select 1 from public.routine_days rd join public.routines r on r.id=rd.routine_id
   where rd.id=did and r.member_id=p_member and r.gym_id=g) then
   raise exception 'Rutina no autorizada' using errcode='42501'; end if;
 if exists(select 1 from public.workout_sessions where id=sid and routine_day_id<>did) then
   raise exception 'Sesión no autorizada' using errcode='42501'; end if;
 was_open:=not exists(select 1 from public.workout_sessions where id=sid and finished_at is not null);
 insert into public.workout_sessions(id,gym_id,member_id,routine_day_id,started_at,finished_at,session_effort,notes,adjustment_reason)
 values(sid,g,p_member,did,started,finished,session_effort,session_notes,reason)
 on conflict(id) do update set finished_at=excluded.finished_at,session_effort=excluded.session_effort,
   notes=excluded.notes,adjustment_reason=excluded.adjustment_reason;
 if was_open then
   select array_agg(distinct exercise_id) into touched from public.workout_sets where session_id=sid;
   delete from public.workout_sets where session_id=sid and id not in (
     select (x->>'id')::uuid from jsonb_array_elements(p_session->'sets') x where x->>'id' is not null);
 end if;
 for s in select jsonb_array_elements(p_session->'sets') loop
   kind:=coalesce(s->>'set_kind','work');
   if (s->>'id') is null or coalesce((s->>'reps')::int,0) not between 1 and 100
     or coalesce((s->>'weight_kg')::numeric,-1) not between 0 and 1000
     or coalesce((s->>'set_number')::int,0) not between 1 and 100
     or coalesce(s->>'rpe','Justo') not in ('Fácil','Justo','Al límite')
     or kind not in ('work','warmup') then
     raise exception 'Serie inválida' using errcode='22023'; end if;
   if not exists(select 1 from public.routine_items where routine_day_id=did and exercise_id=(s->>'exercise_id')::uuid and gym_id=g)
     or exists(select 1 from public.workout_sets where id=(s->>'id')::uuid and session_id<>sid) then
     raise exception 'Ejercicio o serie no autorizado' using errcode='42501'; end if;
   insert into public.workout_sets(id,gym_id,session_id,exercise_id,set_number,reps,weight_kg,rpe,set_kind,done_at)
   values((s->>'id')::uuid,g,sid,(s->>'exercise_id')::uuid,(s->>'set_number')::int,(s->>'reps')::int,
     (s->>'weight_kg')::numeric,nullif(s->>'rpe',''),kind,coalesce((s->>'done_at')::timestamptz,now()))
   on conflict(id) do update set set_number=excluded.set_number,reps=excluded.reps,
     weight_kg=excluded.weight_kg,rpe=excluded.rpe,set_kind=excluded.set_kind,updated_at=now()
   where was_open and (workout_sets.set_number,workout_sets.reps,workout_sets.weight_kg,workout_sets.rpe,workout_sets.set_kind)
     is distinct from (excluded.set_number,excluded.reps,excluded.weight_kg,excluded.rpe,excluded.set_kind);
 end loop;
 if touched is not null then perform public.refresh_personal_records(p_member,touched); end if;
end $$;
revoke all on function public.save_workout(uuid,jsonb) from public,anon;
grant execute on function public.save_workout(uuid,jsonb) to authenticated;
