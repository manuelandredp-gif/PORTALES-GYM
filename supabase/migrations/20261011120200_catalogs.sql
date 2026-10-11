-- =====================================================================
-- Migración 0003: catálogos (§4.3)
-- exercises, machines, machine_exercises, foods, food_substitutes, pantry_items
-- (Los datos reales se cargan en la Fase III; aquí solo la estructura.)
-- =====================================================================

-- ---------------------------------------------------------------------
-- exercises — catálogo de ejercicios
-- ---------------------------------------------------------------------
create table exercises (
  id                 uuid primary key default gen_random_uuid(),
  gym_id             uuid not null references gyms (id),
  name               text not null,                 -- español: "Press de banca con barra"
  name_en            text,                           -- original para cruzar con plantillas/dataset
  zone               body_zone not null,
  equipment          equipment not null,
  primary_muscles    text[] not null default '{}',
  secondary_muscles  text[] not null default '{}',
  instructions_es    text,                           -- pasos en español (dataset, licencia MIT)
  image_url          text,                           -- solo si su licencia lo permite (§15.5)
  video_url          text,                           -- video propio del gimnasio
  source             text not null default 'mvp',    -- mvp, exercises-dataset, free-exercise-db, wger, propio
  source_id          text,
  media_license      text,                           -- MIT, Unlicense, CC-BY-SA-3.0, GymVisual-comercial, propio
  media_author       text,                           -- obligatorio con CC-BY-SA y GymVisual
  default_sets       int,
  default_reps       int,
  default_weight_kg  numeric(6,2),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);

comment on column exercises.image_url is 'La app solo muestra la imagen si media_license está en la lista permitida (§15.5); si no, ícono de zona.';

-- ---------------------------------------------------------------------
-- machines — máquinas con QR (GYM-001 … GYM-028)
-- ---------------------------------------------------------------------
create table machines (
  id          uuid primary key default gen_random_uuid(),
  gym_id      uuid not null references gyms (id),
  qr_code     text not null unique,                  -- formato del MVP: GYM-001 .. GYM-028
  name        text not null,                         -- "Prensa de piernas"
  brand_model text,                                  -- marca/modelo de la placa
  zone        body_zone not null,
  photo_url   text,                                  -- foto propia
  video_url   text,                                  -- video propio (≤45 s, 720p)
  instructions text,                                 -- pasos de uso
  status      machine_status not null default 'operativa',
  usage_count int not null default 0,                -- se incrementa con cada escaneo
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- machine_exercises — qué ejercicios se hacen en cada máquina (N:N)
-- Lleva gym_id para cumplir §4.1 y acelerar RLS.
-- ---------------------------------------------------------------------
create table machine_exercises (
  id          uuid primary key default gen_random_uuid(),
  gym_id      uuid not null references gyms (id),
  machine_id  uuid not null references machines (id) on delete cascade,
  exercise_id uuid not null references exercises (id) on delete cascade,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (machine_id, exercise_id)
);

-- ---------------------------------------------------------------------
-- foods — catálogo nutricional
-- ---------------------------------------------------------------------
create table foods (
  id         uuid primary key default gen_random_uuid(),
  gym_id     uuid not null references gyms (id),
  name       text not null,                          -- "Pechuga de pollo"
  portion    text not null,                          -- "150 g"
  kcal       numeric(7,2) not null,
  protein_g  numeric(6,2) not null,
  carbs_g    numeric(6,2) not null,
  fat_g      numeric(6,2) not null,
  category   food_category not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- food_substitutes — equivalencias entre alimentos
-- ---------------------------------------------------------------------
create table food_substitutes (
  id                  uuid primary key default gen_random_uuid(),
  gym_id              uuid not null references gyms (id),
  food_id             uuid not null references foods (id) on delete cascade,
  substitute_food_id  uuid not null references foods (id) on delete cascade,
  note                text,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now(),
  unique (food_id, substitute_food_id),
  check (food_id <> substitute_food_id)
);

-- ---------------------------------------------------------------------
-- pantry_items — lo que el socio tiene en casa (paso "pantry")
-- ---------------------------------------------------------------------
create table pantry_items (
  id         uuid primary key default gen_random_uuid(),
  gym_id     uuid not null references gyms (id),
  member_id  uuid not null references profiles (id) on delete cascade,
  food_id    uuid not null references foods (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (member_id, food_id)
);
