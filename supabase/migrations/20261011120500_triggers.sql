-- =====================================================================
-- Migración 0006: triggers
--  a) updated_at automático en todas las tablas (§4.1)
--  b) actualización automática de personal_records al registrar series (§4.3)
-- =====================================================================

-- ---------------------------------------------------------------------
-- a) updated_at: engancha set_updated_at() a cada tabla del esquema public
-- ---------------------------------------------------------------------
do $$
declare
  t text;
begin
  foreach t in array array[
    'gyms','profiles','membership_plans','memberships',
    'exercises','machines','machine_exercises','foods','food_substitutes','pantry_items',
    'onboarding_responses','routines','routine_days','routine_items',
    'workout_sessions','workout_sets','personal_records',
    'nutrition_plans','meals','meal_items','progress_entries','progress_photos','check_ins',
    'notices','notice_reads','push_tokens','notification_preferences','ai_generations','audit_log'
  ]
  loop
    execute format(
      'create trigger trg_%1$s_updated_at before update on %1$I
         for each row execute function set_updated_at();', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------
-- b) personal_records: cuando una serie supera la marca del socio en ese
--    ejercicio, se inserta/actualiza el récord. El member_id y gym_id se
--    toman de la sesión a la que pertenece la serie.
-- ---------------------------------------------------------------------
create or replace function update_personal_record()
returns trigger
language plpgsql
as $$
declare
  v_member uuid;
  v_gym    uuid;
begin
  if new.weight_kg is null then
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

create trigger trg_workout_sets_pr
  after insert or update of weight_kg on workout_sets
  for each row execute function update_personal_record();
