-- Fase 5: historial del propio socio. La función no consulta fotos de
-- progreso, cuestionario ni otras cuentas; es apta para gráficas y exportación.

create or replace function public.my_training_history(
  p_from date default null,
  p_to date default null
) returns jsonb
language sql stable security definer set search_path=public,pg_temp as $$
  select coalesce(jsonb_agg(session_data order by (session_data->>'started_at') desc), '[]'::jsonb)
  from (
    select jsonb_build_object(
      'id', ws.id,
      'routine_day_id', ws.routine_day_id,
      'started_at', ws.started_at,
      'finished_at', ws.finished_at,
      'session_effort', ws.session_effort,
      'notes', ws.notes,
      'adjustment_reason', ws.adjustment_reason,
      'sets', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', s.id,
          'exercise_id', s.exercise_id,
          'exercise_name', e.name,
          'reps', s.reps,
          'weight_kg', s.weight_kg,
          'rpe', s.rpe,
          'set_kind', s.set_kind,
          'done_at', s.done_at
        ) order by s.done_at, s.set_number)
        from public.workout_sets s
        join public.exercises e on e.id=s.exercise_id and e.gym_id=s.gym_id
        where s.session_id=ws.id and s.gym_id=ws.gym_id
      ), '[]'::jsonb)
    ) session_data
    from public.workout_sessions ws
    where ws.member_id=auth.uid() and ws.gym_id=public.auth_gym_id()
      and (p_from is null or ws.started_at::date >= p_from)
      and (p_to is null or ws.started_at::date <= p_to)
  ) history;
$$;

revoke all on function public.my_training_history(date,date) from public,anon;
grant execute on function public.my_training_history(date,date) to authenticated;
