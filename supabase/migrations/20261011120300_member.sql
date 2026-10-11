-- =====================================================================
-- Migración 0004: tablas del socio (§4.3)
-- onboarding, rutinas, sesiones, PR, nutrición, progreso, asistencia.
-- Todas con gym_id (§4.1). Las hijas llevan gym_id + FK al padre con
-- ON DELETE CASCADE para el borrado de cuenta (§4.8).
-- =====================================================================

-- ---------------------------------------------------------------------
-- onboarding_responses — respuestas del cuestionario
-- ---------------------------------------------------------------------
create table onboarding_responses (
  id          uuid primary key default gen_random_uuid(),
  gym_id      uuid not null references gyms (id),
  member_id   uuid not null references profiles (id) on delete cascade,
  goal        goal not null,
  weight_kg   numeric(6,2),
  height_cm   numeric(6,2),
  age         int,
  train_mode  text,                                  -- "Push / Pull / Legs", etc.
  level       level,
  days_per_week int,                                 -- 2 a 6
  focus_zones body_zone[] not null default '{}',
  limitations text,                                  -- lesiones/dolores — DATO DE SALUD
  diet_mode   text,
  food_prefs  jsonb not null default '{}'::jsonb,    -- gustos, alergias
  raw         jsonb not null default '{}'::jsonb,    -- todas las respuestas (auditoría IA)
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- routines / routine_days / routine_items
-- ---------------------------------------------------------------------
create table routines (
  id               uuid primary key default gen_random_uuid(),
  gym_id           uuid not null references gyms (id),
  member_id        uuid not null references profiles (id) on delete cascade,
  title            text not null,
  goal             goal,
  source           plan_source not null default 'ia',
  ai_generation_id uuid,                              -- FK lógica a ai_generations (se agrega en 0005)
  active           bool not null default true,        -- solo una activa por socio
  valid_until      date,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

create table routine_days (
  id         uuid primary key default gen_random_uuid(),
  gym_id     uuid not null references gyms (id),
  routine_id uuid not null references routines (id) on delete cascade,
  day_index  int not null,                            -- 1..n
  name       text not null,                           -- "Push"
  day_label  text,                                    -- "Día 1"
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (routine_id, day_index)
);

create table routine_items (
  id              uuid primary key default gen_random_uuid(),
  gym_id          uuid not null references gyms (id),
  routine_day_id  uuid not null references routine_days (id) on delete cascade,
  exercise_id     uuid not null references exercises (id),
  "order"         int not null default 1,
  sets            int,
  reps            int,
  target_weight_kg numeric(6,2),
  rest_seconds    int,
  notes           text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- workout_sessions / workout_sets — lo que el socio hizo de verdad
-- El id lo crea el teléfono (UUID) para que la sincronización sea idempotente.
-- ---------------------------------------------------------------------
create table workout_sessions (
  id             uuid primary key,                    -- UUID creado en el teléfono
  gym_id         uuid not null references gyms (id),
  member_id      uuid not null references profiles (id) on delete cascade,
  routine_day_id uuid references routine_days (id) on delete set null,
  started_at     timestamptz not null default now(),
  finished_at    timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

create table workout_sets (
  id          uuid primary key,                       -- UUID del teléfono
  gym_id      uuid not null references gyms (id),
  session_id  uuid not null references workout_sessions (id) on delete cascade,
  exercise_id uuid not null references exercises (id),
  set_number  int not null,
  reps        int,
  weight_kg   numeric(6,2),
  done_at     timestamptz not null default now(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- personal_records — récord vigente por socio/ejercicio (se actualiza por trigger)
-- ---------------------------------------------------------------------
create table personal_records (
  id          uuid primary key default gen_random_uuid(),
  gym_id      uuid not null references gyms (id),
  member_id   uuid not null references profiles (id) on delete cascade,
  exercise_id uuid not null references exercises (id),
  weight_kg   numeric(6,2) not null,
  reps        int,
  achieved_on date not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (member_id, exercise_id)
);

-- ---------------------------------------------------------------------
-- nutrition_plans / meals / meal_items
-- ---------------------------------------------------------------------
create table nutrition_plans (
  id               uuid primary key default gen_random_uuid(),
  gym_id           uuid not null references gyms (id),
  member_id        uuid not null references profiles (id) on delete cascade,
  kcal_target      numeric(7,2),
  protein_g        numeric(6,2),
  carbs_g          numeric(6,2),
  fat_g            numeric(6,2),
  water_ml         int,
  source           plan_source not null default 'ia',
  ai_generation_id uuid,
  active           bool not null default true,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

create table meals (
  id         uuid primary key default gen_random_uuid(),
  gym_id     uuid not null references gyms (id),
  plan_id    uuid not null references nutrition_plans (id) on delete cascade,
  type       meal_type not null,
  "order"    int not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table meal_items (
  id         uuid primary key default gen_random_uuid(),
  gym_id     uuid not null references gyms (id),
  meal_id    uuid not null references meals (id) on delete cascade,
  food_id    uuid not null references foods (id),
  quantity   numeric(7,2) not null default 1,
  unit       text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- progress_entries — peso y medidas
-- ---------------------------------------------------------------------
create table progress_entries (
  id           uuid primary key default gen_random_uuid(),
  gym_id       uuid not null references gyms (id),
  member_id    uuid not null references profiles (id) on delete cascade,
  measured_on  date not null,
  weight_kg    numeric(6,2),
  waist_cm     numeric(6,2),
  hip_cm       numeric(6,2),
  chest_cm     numeric(6,2),
  arm_cm       numeric(6,2),
  thigh_cm     numeric(6,2),
  body_fat_pct numeric(5,2),                          -- si el gym tiene InBody
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- progress_photos — DATO SENSIBLE: bucket privado, URL firmada (§4.7)
-- ---------------------------------------------------------------------
create table progress_photos (
  id           uuid primary key default gen_random_uuid(),
  gym_id       uuid not null references gyms (id),
  member_id    uuid not null references profiles (id) on delete cascade,
  taken_on     date not null,
  storage_path text not null,                          -- {gym_id}/{member_id}/{fecha}.jpg
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- check_ins — asistencia. Al borrar la cuenta se ANONIMIZAN (member_id = null, §4.8)
-- ---------------------------------------------------------------------
create table check_ins (
  id            uuid primary key default gen_random_uuid(),
  gym_id        uuid not null references gyms (id),
  member_id     uuid references profiles (id) on delete set null,
  checked_in_at timestamptz not null default now(),
  method        checkin_method not null default 'qr_puerta',
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

comment on table check_ins is 'Regla de negocio (en la app/Edge): máximo 1 check-in por socio cada 3 horas.';
