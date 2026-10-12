-- =====================================================================
-- Migración 0012: integridad entre gimnasios + protección de perfil (§4.6)
--
-- (A) FKs COMPUESTAS: las FK simples no impiden relacionar recursos de
--     gimnasios distintos (p. ej. un routine_item de Gym A apuntando a un
--     exercise de Gym B). Se añade `unique (id, gym_id)` a cada padre y se
--     reemplaza la FK simple por una compuesta `(hijo_col, gym_id) -> padre
--     (id, gym_id)`, forzando que hijo y padre sean del MISMO gimnasio.
--     La FK vieja se deja caer con `if exists`; si el nombre no coincidiera,
--     la compuesta igual se añade (solo endurece).
--
-- (B) PERFIL: la migración 0009 (…120800_rls, líneas 104-107) YA protege con
--     grants de columna `role` y `gym_id` (un socio no puede cambiarlos:
--     `revoke update ... ; grant update(<columnas seguras sin role/gym_id>)`).
--     PERO el grant SÍ incluye `coach_id`, `member_code`, `onboarding_done` y
--     `consent_health_at`, así que un socio puede reasignarse de coach o cambiar
--     su código por su cuenta. Un trigger restaura `coach_id` y `member_code` a
--     su valor anterior cuando quien actualiza es el propio dueño y NO es staff.
--     Los flags de flujo (`onboarding_done`/`consent_health_at`) se controlarán
--     con RPCs validados en el módulo de la Fase IV (consentimiento y cierre de
--     cuestionario); aquí NO se tocan para no romper ese flujo antes de tiempo.
--
-- NOTA: pendiente de aplicar/validar en dev (requiere Docker/CLI). No se afirma
-- que haya pasado ninguna prueba SQL. Ver supabase/README.md.
-- =====================================================================

-- (A) Claves candidatas (id, gym_id) en los padres -------------------
alter table exercises        add constraint exercises_id_gym_uk        unique (id, gym_id);
alter table foods            add constraint foods_id_gym_uk            unique (id, gym_id);
alter table machines         add constraint machines_id_gym_uk         unique (id, gym_id);
alter table membership_plans add constraint membership_plans_id_gym_uk unique (id, gym_id);

-- routine_items.exercise_id -> exercises (mismo gym)
alter table routine_items drop constraint if exists routine_items_exercise_id_fkey;
alter table routine_items add constraint routine_items_exercise_gym_fk
  foreign key (exercise_id, gym_id) references exercises (id, gym_id);

-- workout_sets.exercise_id -> exercises (mismo gym)
alter table workout_sets drop constraint if exists workout_sets_exercise_id_fkey;
alter table workout_sets add constraint workout_sets_exercise_gym_fk
  foreign key (exercise_id, gym_id) references exercises (id, gym_id);

-- personal_records.exercise_id -> exercises (mismo gym)
alter table personal_records drop constraint if exists personal_records_exercise_id_fkey;
alter table personal_records add constraint personal_records_exercise_gym_fk
  foreign key (exercise_id, gym_id) references exercises (id, gym_id);

-- meal_items.food_id -> foods (mismo gym)
alter table meal_items drop constraint if exists meal_items_food_id_fkey;
alter table meal_items add constraint meal_items_food_gym_fk
  foreign key (food_id, gym_id) references foods (id, gym_id);

-- machine_exercises.machine_id -> machines, .exercise_id -> exercises (mismo gym, con cascade)
alter table machine_exercises drop constraint if exists machine_exercises_machine_id_fkey;
alter table machine_exercises add constraint machine_exercises_machine_gym_fk
  foreign key (machine_id, gym_id) references machines (id, gym_id) on delete cascade;
alter table machine_exercises drop constraint if exists machine_exercises_exercise_id_fkey;
alter table machine_exercises add constraint machine_exercises_exercise_gym_fk
  foreign key (exercise_id, gym_id) references exercises (id, gym_id) on delete cascade;

-- memberships.plan_id -> membership_plans (mismo gym)
alter table memberships drop constraint if exists memberships_plan_id_fkey;
alter table memberships add constraint memberships_plan_gym_fk
  foreign key (plan_id, gym_id) references membership_plans (id, gym_id);

-- food_substitutes.food_id / substitute_food_id -> foods (mismo gym, con cascade)
alter table food_substitutes drop constraint if exists food_substitutes_food_id_fkey;
alter table food_substitutes add constraint food_substitutes_food_gym_fk
  foreign key (food_id, gym_id) references foods (id, gym_id) on delete cascade;
alter table food_substitutes drop constraint if exists food_substitutes_substitute_food_id_fkey;
alter table food_substitutes add constraint food_substitutes_sub_gym_fk
  foreign key (substitute_food_id, gym_id) references foods (id, gym_id) on delete cascade;

-- (B) Protección de columnas privilegiadas de profiles ----------------
create or replace function public.profiles_guard_self_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- Dueño de la fila y NO staff → no puede reasignarse de coach ni cambiar su
  -- código (asignaciones que corresponden al staff). `role`/`gym_id` ya están
  -- protegidos por grants de columna (0009), pero se restauran igual como
  -- defensa en profundidad por si un grant cambiara.
  if old.id = (select auth.uid())
     and coalesce(auth_user_role(), 'socio') not in ('admin', 'owner', 'coach') then
    new.role        := old.role;
    new.gym_id      := old.gym_id;
    new.coach_id    := old.coach_id;
    new.member_code := old.member_code;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_profiles_guard_self_update on profiles;
create trigger trg_profiles_guard_self_update
  before update on profiles
  for each row execute function public.profiles_guard_self_update();
