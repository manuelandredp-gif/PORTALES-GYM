-- Fase 3: la ejecución conserva aproximaciones y reflexión del socio sin
-- convertirlas en prescripción automática ni modificar el historial previo.

alter table public.workout_sessions
  add column if not exists session_effort text,
  add column if not exists notes text not null default '',
  add column if not exists adjustment_reason text not null default '',
  add constraint workout_sessions_session_effort_check
    check (session_effort is null or session_effort in ('Fácil', 'Justo', 'Al límite'));

alter table public.workout_sets
  add column if not exists set_kind text not null default 'work',
  add constraint workout_sets_set_kind_check check (set_kind in ('work', 'warmup'));

comment on column public.workout_sets.set_kind is
  'warmup no cuenta como serie efectiva, récord o señal de progresión.';
comment on column public.workout_sessions.session_effort is
  'Reflexión opcional del socio; no es una métrica clínica.';

create or replace function public.save_workout(p_member uuid,p_session jsonb) returns void
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; sid uuid; did uuid; s jsonb; started timestamptz; finished timestamptz;
  session_effort text; session_notes text; reason text; kind text;
begin
 g:=public.require_active_member(p_member);
 sid:=(p_session->>'id')::uuid; did:=(p_session->>'routine_day_id')::uuid;
 started:=(p_session->>'started_at')::timestamptz; finished:=(p_session->>'finished_at')::timestamptz;
 session_effort:=nullif(trim(coalesce(p_session->>'session_effort','')), '');
 session_notes:=trim(coalesce(p_session->>'notes',''));
 reason:=trim(coalesce(p_session->>'adjustment_reason',''));
 if sid is null or started is null or started>now()+interval '5 minutes' or finished<started or finished>now()+interval '5 minutes'
   or jsonb_typeof(p_session->'sets') is distinct from 'array' or jsonb_array_length(p_session->'sets')>200
   or session_effort not in ('Fácil','Justo','Al límite') and session_effort is not null
   or length(session_notes)>1000 or length(reason)>500 then
   raise exception 'Sesión inválida' using errcode='22023'; end if;
 if not exists(select 1 from public.routine_days rd join public.routines r on r.id=rd.routine_id
   where rd.id=did and r.member_id=p_member and r.gym_id=g) then
   raise exception 'Rutina no autorizada' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(sid::text,4));
 if exists(select 1 from public.workout_sessions where id=sid and (member_id<>p_member or gym_id<>g or routine_day_id<>did)) then
   raise exception 'Sesión no autorizada' using errcode='42501'; end if;
 insert into public.workout_sessions(id,gym_id,member_id,routine_day_id,started_at,finished_at,session_effort,notes,adjustment_reason)
 values(sid,g,p_member,did,started,finished,session_effort,session_notes,reason)
 on conflict(id) do update set finished_at=excluded.finished_at,session_effort=excluded.session_effort,
   notes=excluded.notes,adjustment_reason=excluded.adjustment_reason;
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
   on conflict(id) do nothing;
 end loop;
end $$;
