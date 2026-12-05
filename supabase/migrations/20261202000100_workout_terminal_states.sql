-- El primer cierre o abandono confirmado es definitivo para ese UUID.
create table public.discarded_workout_sessions (
  id uuid primary key,
  gym_id uuid not null references public.gyms(id) on delete cascade,
  member_id uuid not null references public.profiles(id) on delete cascade
);
create index discarded_workout_sessions_member_idx
  on public.discarded_workout_sessions(member_id);
alter table public.discarded_workout_sessions enable row level security;
revoke all on public.discarded_workout_sessions from public, anon, authenticated;

create or replace function public.save_workout(p_member uuid, p_session jsonb) returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  g uuid;
  sid uuid;
  did uuid;
  s jsonb;
  started timestamptz;
  finished timestamptz;
  session_effort text;
  session_notes text;
  reason text;
  kind text;
  discarding boolean;
  existing public.workout_sessions%rowtype;
  discarded public.discarded_workout_sessions%rowtype;
  touched uuid[];
begin
  g := public.require_active_member(p_member);
  sid := (p_session->>'id')::uuid;
  if sid is null then
    raise exception 'Sesión inválida' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(sid::text, 4));

  select * into existing from public.workout_sessions where id = sid;
  select * into discarded from public.discarded_workout_sessions where id = sid;
  if (existing.id is not null and (existing.member_id <> p_member or existing.gym_id <> g))
    or (discarded.id is not null and (discarded.member_id <> p_member or discarded.gym_id <> g)) then
    raise exception 'Sesión no autorizada' using errcode = '42501';
  end if;

  discarding := coalesce((p_session->>'discarded')::boolean, false);
  if discarded.id is not null then
    if discarding then return; end if;
    raise exception 'La sesión ya fue abandonada' using errcode = 'PW002';
  end if;
  if discarding then
    if existing.finished_at is not null then
      raise exception 'La sesión ya fue cerrada' using errcode = 'PW001';
    end if;
    -- Registrar el abandono aun si la primera copia sigue en tránsito.
    insert into public.discarded_workout_sessions(id, gym_id, member_id)
      values (sid, g, p_member);
    select array_agg(distinct exercise_id) into touched
      from public.workout_sets where session_id = sid;
    delete from public.workout_sessions where id = sid and finished_at is null;
    if touched is not null then
      perform public.refresh_personal_records(p_member, touched);
    end if;
    return;
  end if;

  did := (p_session->>'routine_day_id')::uuid;
  started := (p_session->>'started_at')::timestamptz;
  finished := (p_session->>'finished_at')::timestamptz;
  session_effort := nullif(trim(coalesce(p_session->>'session_effort', '')), '');
  session_notes := trim(coalesce(p_session->>'notes', ''));
  reason := trim(coalesce(p_session->>'adjustment_reason', ''));

  if existing.finished_at is not null then
    -- Un reintento del mismo cierre se confirma sin tocar el historial, incluso
    -- si el día original o sus ejercicios ya no están en la rutina.
    if (existing.routine_day_id is null or existing.routine_day_id = did)
      and (existing.started_at, existing.finished_at, existing.session_effort,
           coalesce(existing.notes, ''), coalesce(existing.adjustment_reason, ''))
        is not distinct from (started, finished, session_effort, session_notes, reason)
      and jsonb_typeof(p_session->'sets') = 'array' then
      if jsonb_array_length(p_session->'sets') = (
          select count(*) from public.workout_sets where session_id = sid
        )
        and jsonb_array_length(p_session->'sets') = (
          select count(distinct payload.id)
          from jsonb_to_recordset(p_session->'sets') as payload(id uuid)
        )
        and not exists (
          select 1
          from jsonb_to_recordset(p_session->'sets') as payload(
            id uuid, exercise_id uuid, set_number int, reps int, weight_kg numeric(6,2),
            rpe text, set_kind text, done_at timestamptz
          )
          left join public.workout_sets ws on ws.session_id = sid and ws.id = payload.id
          where ws.id is null
            or (ws.exercise_id, ws.set_number, ws.reps, ws.weight_kg, ws.rpe, ws.set_kind, ws.done_at)
              is distinct from (payload.exercise_id, payload.set_number, payload.reps,
                payload.weight_kg, nullif(payload.rpe, ''), coalesce(payload.set_kind, 'work'),
                coalesce(payload.done_at, ws.done_at))
        ) then
        return;
      end if;
    end if;
    raise exception 'La sesión ya fue cerrada' using errcode = 'PW001';
  end if;

  if started is null or started > now()+interval '5 minutes'
    or finished < started or finished > now()+interval '5 minutes'
    or jsonb_typeof(p_session->'sets') is distinct from 'array'
    or jsonb_array_length(p_session->'sets') > 200
    or session_effort not in ('Fácil', 'Justo', 'Al límite')
    or length(session_notes) > 1000 or length(reason) > 500 then
    raise exception 'Sesión inválida' using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.routine_days rd join public.routines r on r.id = rd.routine_id
    where rd.id = did and r.member_id = p_member and r.gym_id = g
  ) then
    raise exception 'Rutina no autorizada' using errcode = '42501';
  end if;
  if existing.id is not null and existing.routine_day_id is distinct from did then
    raise exception 'Sesión no autorizada' using errcode = '42501';
  end if;
  if (existing.id is not null and existing.started_at <> started)
    or jsonb_array_length(p_session->'sets') <> (
      select count(distinct entry->>'id') from jsonb_array_elements(p_session->'sets') entry
    ) then
    raise exception 'Sesión inválida' using errcode = '22023';
  end if;

  insert into public.workout_sessions(id, gym_id, member_id, routine_day_id, started_at,
    finished_at, session_effort, notes, adjustment_reason)
  values (sid, g, p_member, did, started, finished, session_effort, session_notes, reason)
  on conflict (id) do update set finished_at = excluded.finished_at,
    session_effort = excluded.session_effort, notes = excluded.notes,
    adjustment_reason = excluded.adjustment_reason;

  select array_agg(distinct exercise_id) into touched from public.workout_sets where session_id = sid;
  delete from public.workout_sets where session_id = sid and id not in (
    select (item->>'id')::uuid from jsonb_array_elements(p_session->'sets') item
    where item->>'id' is not null
  );
  for s in select jsonb_array_elements(p_session->'sets') loop
    kind := coalesce(s->>'set_kind', 'work');
    if (s->>'id') is null
      or coalesce((s->>'reps')::int, 0) not between 1 and 100
      or coalesce((s->>'weight_kg')::numeric, -1) not between 0 and 1000
      or coalesce((s->>'set_number')::int, 0) not between 1 and 100
      or coalesce(s->>'rpe', 'Justo') not in ('Fácil', 'Justo', 'Al límite')
      or kind not in ('work', 'warmup') then
      raise exception 'Serie inválida' using errcode = '22023';
    end if;
    if not exists (
      select 1 from public.routine_items
      where routine_day_id = did and exercise_id = (s->>'exercise_id')::uuid and gym_id = g
    ) then
      raise exception 'Ejercicio o serie no autorizado' using errcode = '42501';
    end if;
    insert into public.workout_sets(id, gym_id, session_id, exercise_id, set_number, reps,
      weight_kg, rpe, set_kind, done_at)
    values ((s->>'id')::uuid, g, sid, (s->>'exercise_id')::uuid, (s->>'set_number')::int,
      (s->>'reps')::int, (s->>'weight_kg')::numeric, nullif(s->>'rpe', ''), kind,
      coalesce((s->>'done_at')::timestamptz, now()))
    on conflict (id) do update set set_number = excluded.set_number, reps = excluded.reps,
      weight_kg = excluded.weight_kg, rpe = excluded.rpe, set_kind = excluded.set_kind,
      done_at = coalesce((s->>'done_at')::timestamptz, workout_sets.done_at), updated_at = now()
    where workout_sets.session_id = sid and (workout_sets.set_number,
      workout_sets.reps, workout_sets.weight_kg, workout_sets.rpe, workout_sets.set_kind, workout_sets.done_at)
      is distinct from (excluded.set_number, excluded.reps, excluded.weight_kg,
      excluded.rpe, excluded.set_kind, coalesce((s->>'done_at')::timestamptz, workout_sets.done_at));
    if not exists (
      select 1 from public.workout_sets where id = (s->>'id')::uuid
        and session_id = sid and exercise_id = (s->>'exercise_id')::uuid
    ) then
      raise exception 'Ejercicio o serie no autorizado' using errcode = '42501';
    end if;
  end loop;
  if touched is not null then
    perform public.refresh_personal_records(p_member, touched);
  end if;
end $$;

revoke all on function public.save_workout(uuid, jsonb) from public, anon;
grant execute on function public.save_workout(uuid, jsonb) to authenticated;
