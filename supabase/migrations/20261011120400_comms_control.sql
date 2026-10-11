-- =====================================================================
-- Migración 0005: comunicación y control (§4.3)
-- notices, notice_reads, push_tokens, notification_preferences,
-- ai_generations, audit_log
-- =====================================================================

-- ---------------------------------------------------------------------
-- notices — avisos, eventos y clases
-- ---------------------------------------------------------------------
create table notices (
  id           uuid primary key default gen_random_uuid(),
  gym_id       uuid not null references gyms (id),
  type         notice_type not null default 'aviso',
  title        text not null,
  body         text,
  image_url    text,                                  -- banner
  audience     jsonb not null default '{"todos": true}'::jsonb,
  starts_at    timestamptz,                            -- eventos y clases
  ends_at      timestamptz,
  publish_at   timestamptz not null default now(),     -- permite programar
  push_sent_at timestamptz,
  created_by   uuid references profiles (id) on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

create table notice_reads (
  id         uuid primary key default gen_random_uuid(),
  gym_id     uuid not null references gyms (id),
  notice_id  uuid not null references notices (id) on delete cascade,
  member_id  uuid not null references profiles (id) on delete cascade,
  read_at    timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (notice_id, member_id)
);

-- ---------------------------------------------------------------------
-- push_tokens — tokens de notificaciones por dispositivo
-- ---------------------------------------------------------------------
create table push_tokens (
  id           uuid primary key default gen_random_uuid(),
  gym_id       uuid not null references gyms (id),
  member_id    uuid not null references profiles (id) on delete cascade,
  token        text not null,
  platform     text not null,                          -- android / ios
  last_seen_at timestamptz not null default now(),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (member_id, token)
);

-- ---------------------------------------------------------------------
-- notification_preferences — una por socio
-- ---------------------------------------------------------------------
create table notification_preferences (
  id            uuid primary key default gen_random_uuid(),
  gym_id        uuid not null references gyms (id),
  member_id     uuid not null references profiles (id) on delete cascade unique,
  avisos        bool not null default true,
  recordatorios bool not null default true,
  plan_listo    bool not null default true,
  quiet_from    time,                                  -- horario silencioso
  quiet_to      time,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- ai_generations — registro de cada uso de la IA (costos y auditoría)
-- Al borrar la cuenta se limpian input/output pero se conservan tokens/costo (§4.8).
-- ---------------------------------------------------------------------
create table ai_generations (
  id            uuid primary key default gen_random_uuid(),
  gym_id        uuid not null references gyms (id),
  member_id     uuid references profiles (id) on delete set null,
  kind          ai_kind not null,
  status        ai_status not null default 'pendiente',
  model         text,
  input         jsonb,                                 -- sin nombre ni correo
  output        jsonb,
  input_tokens  int,
  output_tokens int,
  cost_usd      numeric(10,4),
  error         text,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- FK lógicas desde rutinas/nutrición hacia la generación que las produjo.
alter table routines
  add constraint routines_ai_generation_fk
  foreign key (ai_generation_id) references ai_generations (id) on delete set null;

alter table nutrition_plans
  add constraint nutrition_plans_ai_generation_fk
  foreign key (ai_generation_id) references ai_generations (id) on delete set null;

-- ---------------------------------------------------------------------
-- audit_log — quién hizo qué en el panel
-- ---------------------------------------------------------------------
create table audit_log (
  id         uuid primary key default gen_random_uuid(),
  gym_id     uuid not null references gyms (id),
  actor_id   uuid references profiles (id) on delete set null,
  action     text not null,
  table_name text,
  row_id     uuid,
  at         timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
