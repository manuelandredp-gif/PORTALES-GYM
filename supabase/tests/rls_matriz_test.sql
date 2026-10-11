-- =====================================================================
-- Prueba de la matriz RLS (§4.6, §17) — objetivo: 0 fugas entre gimnasios.
-- Se ejecuta con:  supabase test db
-- Monta 2 gimnasios y varios usuarios, inicia sesión como cada uno
-- (simulando el JWT) y verifica qué puede y qué NO puede ver/editar.
-- Todo ocurre en una transacción que se revierte al final.
-- =====================================================================
begin;
create extension if not exists pgtap;
select plan(16);

-- ---------------------------------------------------------------------
-- Helper: "iniciar sesión" como un usuario (fija el claim del JWT y el rol)
-- ---------------------------------------------------------------------
create or replace function _login(uid uuid, gym uuid, rol text)
returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', uid::text, 'gym_id', gym::text, 'user_role', rol)::text, true);
  execute 'set local role authenticated';
end;
$$;

-- ---------------------------------------------------------------------
-- Fixtures (como postgres, que ignora RLS)
-- ---------------------------------------------------------------------
-- Gimnasios
insert into gyms (id, name, slug) values
  ('10000000-0000-0000-0000-000000000001', 'Gym A', 'gym-a'),
  ('20000000-0000-0000-0000-000000000002', 'Gym B', 'gym-b');

-- Usuarios de Auth
insert into auth.users (id, instance_id, aud, role, email) values
  ('1a000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'socioA@test'),
  ('1a000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'adminA@test'),
  ('1a000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'coachA@test'),
  ('2b000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'socioB@test');

-- Perfiles: coachA entrena a socioA; socioB está en el otro gym
insert into profiles (id, gym_id, role, full_name, coach_id) values
  ('1a000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000001', 'coach', 'Coach A', null),
  ('1a000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'admin', 'Admin A', null),
  ('1a000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'socio', 'Socio A',
     '1a000000-0000-0000-0000-000000000003'),
  ('2b000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', 'socio', 'Socio B', null);

-- Ejercicios: 2 en Gym A, 1 en Gym B
insert into exercises (id, gym_id, name, zone, equipment) values
  ('e1000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'Press banca A1', 'pecho', 'barra'),
  ('e1000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'Sentadilla A2', 'piernas', 'barra'),
  ('e2000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', 'Remo B1', 'espalda', 'barra');

-- Rutinas: una por socio
insert into routines (id, gym_id, member_id, title) values
  ('a1000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001',
     '1a000000-0000-0000-0000-000000000001', 'Rutina de Socio A'),
  ('b2000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002',
     '2b000000-0000-0000-0000-000000000001', 'Rutina de Socio B');

-- Foto de progreso de socioA (dato sensible)
insert into progress_photos (gym_id, member_id, taken_on, storage_path) values
  ('10000000-0000-0000-0000-000000000001', '1a000000-0000-0000-0000-000000000001',
     current_date, '10000000-0000-0000-0000-000000000001/1a000000-0000-0000-0000-000000000001/hoy.jpg');

-- =====================================================================
-- SOCIO A (gym A)
-- =====================================================================
select _login('1a000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'socio');

select is((select count(*) from routines)::int, 1, 'socioA solo ve su propia rutina');
select is((select count(*) from routines where id = 'b2000000-0000-0000-0000-000000000001')::int, 0,
          'socioA NO ve la rutina de socioB (otro gym)');
select is((select count(*) from exercises)::int, 2, 'socioA ve solo los ejercicios de su gym');
select is((select count(*) from profiles where id = '2b000000-0000-0000-0000-000000000001')::int, 0,
          'socioA NO ve el perfil de un socio de otro gym');
select is((select count(*) from progress_photos)::int, 1, 'socioA ve su propia foto de progreso');

-- socioA no puede crear una rutina para socioB (viola el WITH CHECK → 42501)
select throws_ok(
  $$ insert into routines (gym_id, member_id, title)
     values ('20000000-0000-0000-0000-000000000002','2b000000-0000-0000-0000-000000000001','Hackeada') $$,
  '42501', null, 'socioA NO puede crear rutina para otro socio');

set local role postgres;

-- =====================================================================
-- SOCIO B (gym B) — no debe ver nada de Gym A
-- =====================================================================
select _login('2b000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', 'socio');

select is((select count(*) from routines)::int, 1, 'socioB solo ve su propia rutina');
select is((select count(*) from exercises)::int, 1, 'socioB ve solo el ejercicio de su gym');
select is((select count(*) from progress_photos)::int, 0, 'socioB NO ve fotos de progreso ajenas');

set local role postgres;

-- =====================================================================
-- ADMIN A (gym A) — ve su gym completo, pero no edita entrenamiento ni fotos
-- =====================================================================
select _login('1a000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'admin');

select is((select count(*) from profiles)::int, 3, 'adminA ve los 3 perfiles de su gym');
select is((select count(*) from profiles where gym_id = '20000000-0000-0000-0000-000000000002')::int, 0,
          'adminA NO ve perfiles de otro gym');
select is((select count(*) from routines)::int, 1, 'adminA ve la rutina del socio de su gym (lectura)');
select is((select count(*) from progress_photos)::int, 0, 'adminA NO ve fotos de progreso (son privadas)');
-- adminA no puede editar la rutina del socio (0 filas afectadas)
select is(
  (with u as (update routines set title = 'EDITADA POR ADMIN'
              where id = 'a1000000-0000-0000-0000-000000000001' returning 1)
   select count(*) from u)::int,
  0, 'adminA NO puede editar la rutina de un socio');

set local role postgres;

-- =====================================================================
-- COACH A — ve solo a su socio asignado
-- =====================================================================
select _login('1a000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000001', 'coach');

select is((select count(*) from routines)::int, 1, 'coachA ve la rutina de su socio asignado');
select is((select count(*) from profiles where id = '2b000000-0000-0000-0000-000000000001')::int, 0,
          'coachA NO ve socios de otro gym');

set local role postgres;

select * from finish();
rollback;
