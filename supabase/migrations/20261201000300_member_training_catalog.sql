-- Member read access and append-only editing of a self-managed active routine.
create or replace function public.get_my_training_catalog()
returns table (
  id uuid, name text, name_en text, zone text, equipment text,
  primary_muscles text[], instructions_es text, source_id text,
  training_metadata jsonb, can_add boolean
)
language plpgsql stable security definer set search_path = public, pg_temp
as $$
declare
  gym uuid := require_active_member(auth.uid());
begin
  return query
  select e.id, e.name, e.name_en, e.zone::text, e.equipment::text,
         e.primary_muscles, e.instructions_es, e.source_id,
         e.training_metadata, available.id is not null
  from exercises e
  left join eligible_personalized_exercises(gym, 3) available on available.id = e.id
  where e.gym_id = gym
  order by e.name, e.id;
end;
$$;

create or replace function public.add_my_routine_exercise(p_day uuid, p_exercise uuid)
returns void
language plpgsql security definer set search_path = public, pg_temp
as $$
declare
  member uuid := auth.uid();
  gym uuid := require_active_member(member);
  current_routine jsonb;
  active_routine_id uuid;
  exercise exercises%rowtype;
  work_sets int;
  repetitions int;
  rest int;
  next_order int;
  current_sets int;
begin
  -- Use the generation lock and lock the actual routine to serialize appends.
  perform pg_advisory_xact_lock(hashtextextended(member::text, 3));
  current_routine := get_my_routine(member);
  active_routine_id := (current_routine->>'id')::uuid;
  perform 1 from routines r
  where r.id = active_routine_id and r.gym_id = gym and r.member_id = member and r.active
  for update;
  if not found or not exists (
    select 1 from routine_days d
    where d.id = p_day and d.routine_id = active_routine_id and d.gym_id = gym
  ) then
    raise exception 'Ese día ya no pertenece a tu rutina activa.' using errcode = '22023';
  end if;

  if current_routine->>'source' = 'coach' then
    raise exception 'Tu entrenador puede editar esta rutina asignada.' using errcode = '22023';
  end if;

  -- A retry after a lost response has no effect if the row was already saved.
  if exists (
    select 1 from routine_items i
    where i.routine_day_id = p_day and i.gym_id = gym and i.exercise_id = p_exercise
  ) then
    return;
  end if;

  select * into exercise
  from eligible_personalized_exercises(gym, 3) e where e.id = p_exercise;
  if not found then
    raise exception 'El ejercicio no está disponible para agregar a tu rutina.' using errcode = '22023';
  end if;

  work_sets := least(10, greatest(1, coalesce(
    exercise.default_sets, (current_routine#>>'{prescription_context,sets}')::int, 2)));
  repetitions := least(100, greatest(1, coalesce(
    exercise.default_reps, (current_routine#>>'{prescription_context,reps}')::int, 10)));
  rest := coalesce((current_routine#>>'{prescription_context,rest_seconds}')::int, 90);
  select coalesce(max(i."order"), 0) + 1, coalesce(sum(coalesce(i.sets, 2)), 0)
    into next_order, current_sets
  from routine_items i where i.routine_day_id = p_day and i.gym_id = gym;
  if current_sets + work_sets > 200 then
    raise exception 'Este día alcanzó el límite de series.' using errcode = '22023';
  end if;

  insert into routine_items (
    gym_id, routine_day_id, exercise_id, "order", sets, reps, rest_seconds, target_weight_kg
  ) values (gym, p_day, exercise.id, next_order, work_sets, repetitions, rest, 0);
end;
$$;

revoke all on function public.get_my_training_catalog() from public, anon;
grant execute on function public.get_my_training_catalog() to authenticated;
revoke all on function public.add_my_routine_exercise(uuid, uuid) from public, anon;
grant execute on function public.add_my_routine_exercise(uuid, uuid) to authenticated;
