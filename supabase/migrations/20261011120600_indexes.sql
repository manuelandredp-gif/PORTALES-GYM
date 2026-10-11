-- =====================================================================
-- Migración 0007: índices (§4.1 y §16.5)
--  a) gym_id en todas las tablas (lo necesita RLS para ser rápido)
--  b) índices compuestos (member_id, fecha) y otros de consulta frecuente
-- =====================================================================

-- a) gym_id en todas las tablas de datos
do $$
declare
  t text;
begin
  foreach t in array array[
    'profiles','membership_plans','memberships',
    'exercises','machines','machine_exercises','foods','food_substitutes','pantry_items',
    'onboarding_responses','routines','routine_days','routine_items',
    'workout_sessions','workout_sets','personal_records',
    'nutrition_plans','meals','meal_items','progress_entries','progress_photos','check_ins',
    'notices','notice_reads','push_tokens','notification_preferences','ai_generations','audit_log'
  ]
  loop
    execute format('create index idx_%1$s_gym on %1$I (gym_id);', t);
  end loop;
end;
$$;

-- b) compuestos (member_id, fecha) y consultas del panel (§16.5)
create index idx_workout_sessions_member_fecha on workout_sessions (member_id, started_at desc);
create index idx_progress_entries_member_fecha on progress_entries (member_id, measured_on desc);
create index idx_check_ins_member_fecha        on check_ins (member_id, checked_in_at desc);
create index idx_check_ins_gym_fecha           on check_ins (gym_id, checked_in_at desc);   -- ocupación
create index idx_workout_sets_session          on workout_sets (session_id, set_number);
create index idx_onboarding_member             on onboarding_responses (member_id);
create index idx_routines_member_activa         on routines (member_id) where active;
create index idx_nutrition_plans_member_activa  on nutrition_plans (member_id) where active;
create index idx_routine_days_routine           on routine_days (routine_id);
create index idx_routine_items_day              on routine_items (routine_day_id);
create index idx_meals_plan                     on meals (plan_id);
create index idx_meal_items_meal                on meal_items (meal_id);
create index idx_profiles_coach                 on profiles (coach_id);
create index idx_memberships_member             on memberships (member_id);
create index idx_memberships_gym_vence          on memberships (gym_id, ends_on);           -- por vencer
create index idx_notices_gym_publica            on notices (gym_id, publish_at desc);
create index idx_notice_reads_member            on notice_reads (member_id);
create index idx_ai_generations_member          on ai_generations (member_id);
