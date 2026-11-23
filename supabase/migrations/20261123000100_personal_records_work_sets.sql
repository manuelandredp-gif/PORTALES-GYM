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
