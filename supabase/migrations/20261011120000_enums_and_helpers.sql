-- =====================================================================
-- Portales Gym — Esquema de base de datos
-- Migración 0001: enumeraciones (§4.4) y funciones auxiliares
-- Convenciones §4.1: nombres en snake_case (inglés), textos de usuario en
-- español, PK uuid con gen_random_uuid(), created_at/updated_at timestamptz.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Enumeraciones del dominio (§4.4)
-- Los valores van sin tildes para evitar problemas de codificación.
-- ---------------------------------------------------------------------
create type user_role         as enum ('socio', 'coach', 'admin', 'owner');
create type goal              as enum ('grasa', 'musculo', 'mantener', 'rendimiento', 'salud');
create type body_zone         as enum ('pecho', 'espalda', 'hombros', 'brazos', 'core', 'piernas');
create type level             as enum ('principiante', 'intermedio', 'avanzado');
create type membership_status as enum ('activa', 'por_vencer', 'vencida', 'suspendida');
create type notice_type       as enum ('aviso', 'evento', 'clase');
create type risk_level        as enum ('alto', 'medio', 'bajo');
create type food_category     as enum ('proteinas', 'carbohidratos', 'verduras', 'lacteos', 'despensa');
create type ai_status         as enum ('pendiente', 'procesando', 'listo', 'listo_con_plantilla', 'error');

-- Enums auxiliares usados por las tablas (no listados en §4.4 pero referidos en §4.3)
create type sex               as enum ('masculino', 'femenino');          -- profiles.sex (cálculo metabólico)
create type equipment         as enum ('barra', 'mancuerna', 'maquina', 'cable', 'peso_corporal'); -- exercises.equipment
create type machine_status    as enum ('operativa', 'mantenimiento');     -- machines.status
create type checkin_method    as enum ('qr_puerta', 'recepcion');         -- check_ins.method
create type ai_kind           as enum ('rutina', 'nutricion');            -- ai_generations.kind
create type meal_type         as enum ('desayuno', 'almuerzo', 'cena', 'snack'); -- meals.type
create type plan_source       as enum ('ia', 'plantilla', 'coach');       -- routines/nutrition_plans.source

-- ---------------------------------------------------------------------
-- Función de updated_at: refresca la marca de tiempo en cada UPDATE.
-- Se engancha como trigger a todas las tablas en la migración 0006.
-- ---------------------------------------------------------------------
create or replace function set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------
-- Lectores de los claims del token (§4.6). El "Custom Access Token Hook"
-- (migración 0008) escribe gym_id y user_role dentro del JWT; estas
-- funciones los leen para que las políticas RLS sean legibles y rápidas.
-- ---------------------------------------------------------------------
create or replace function auth_gym_id()
returns uuid
language sql
stable
as $$
  select nullif(auth.jwt() ->> 'gym_id', '')::uuid;
$$;

create or replace function auth_user_role()
returns text
language sql
stable
as $$
  select auth.jwt() ->> 'user_role';
$$;

-- ¿El usuario actual es personal del gimnasio (admin u owner)?
create or replace function auth_is_staff()
returns boolean
language sql
stable
as $$
  select auth_user_role() in ('admin', 'owner');
$$;

comment on function auth_gym_id()    is 'gym_id del usuario, leído del claim del JWT (lo pone el Access Token Hook).';
comment on function auth_user_role() is 'rol del usuario (socio/coach/admin/owner), leído del claim del JWT.';
comment on function auth_is_staff()  is 'true si el rol del token es admin u owner.';
