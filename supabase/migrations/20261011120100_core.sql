-- =====================================================================
-- Migración 0002: tablas núcleo (§4.3)
-- gyms, profiles, membership_plans, memberships
-- =====================================================================

-- ---------------------------------------------------------------------
-- gyms — cada gimnasio cliente (raíz del multi-gimnasio)
-- ---------------------------------------------------------------------
create table gyms (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,                         -- "Portales Gym"
  slug        text not null unique,                  -- "portales" (se usa en URLs)
  city        text,                                  -- "Tacna"
  logo_url    text,                                  -- ruta en Storage
  timezone    text not null default 'America/Lima',
  max_members int  not null default 500,             -- tope del contrato
  active      bool not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- profiles — una por usuario; id = auth.users.id
-- ---------------------------------------------------------------------
create table profiles (
  id                 uuid primary key references auth.users (id) on delete cascade,
  gym_id             uuid not null references gyms (id),
  role               user_role not null default 'socio',
  full_name          text not null,                  -- "Diego Mamani Quispe"
  member_code        text,                           -- código de socio (único por gym); VO MemberCode del MVP
  email              text,
  phone              text,
  birth_date         date,                           -- para saber si es menor de edad
  sex                sex,                             -- para el cálculo metabólico
  coach_id           uuid references profiles (id) on delete set null, -- null = "Sin asignar"
  avatar_url         text,
  onboarding_done    bool not null default false,
  consent_health_at  timestamptz,                    -- consentimiento de datos de salud (§11.2)
  deleted_at         timestamptz,                    -- cuenta en proceso de borrado
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (gym_id, member_code)
);

comment on column profiles.member_code is 'Código de socio único por gimnasio (VO MemberCode del MVP).';

-- ---------------------------------------------------------------------
-- membership_plans — planes que vende el gym (Mensual/Trimestral/Anual)
-- ---------------------------------------------------------------------
create table membership_plans (
  id            uuid primary key default gen_random_uuid(),
  gym_id        uuid not null references gyms (id),
  name          text not null,                        -- Mensual, Trimestral, Anual
  duration_days int  not null,                        -- 30, 90, 365
  price_pen     numeric(10,2),                        -- informativo; no hay cobro en la app
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- memberships — membresía vigente de cada socio
-- ---------------------------------------------------------------------
create table memberships (
  id         uuid primary key default gen_random_uuid(),
  gym_id     uuid not null references gyms (id),
  member_id  uuid not null references profiles (id) on delete cascade,
  plan_id    uuid not null references membership_plans (id),
  starts_on  date not null,
  ends_on    date not null,
  status     membership_status not null default 'activa',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table memberships is 'La app bloquea rutina/nutrición (pantalla "membresía vencida") si ends_on < hoy.';
