-- =====================================================================
-- Prueba de ESCRITURAS entre gimnasios (complementa rls_matriz_test.sql).
-- Verifica que la migración 0011 (…121000_rls_gym_id_escrituras) impide que
-- un socio escriba una fila PROPIA con el gym_id de OTRO gimnasio.
-- Ejecutar con:  supabase test db   (requiere Docker Desktop).
-- Toda la prueba corre en una transacción que se revierte al final.
-- =====================================================================
begin;
create extension if not exists pgtap;
select plan(4);

create or replace function _login(uid uuid, gym uuid, rol text)
returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', uid::text, 'gym_id', gym::text, 'user_role', rol)::text, true);
  execute 'set local role authenticated';
end;
$$;

-- Fixtures (como postgres, ignora RLS)
insert into gyms (id, name, slug) values
  ('10000000-0000-0000-0000-000000000001', 'Gym A', 'gym-a'),
  ('20000000-0000-0000-0000-000000000002', 'Gym B', 'gym-b');

insert into auth.users (id, instance_id, aud, role, email) values
  ('1a000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000000',
     'authenticated', 'authenticated', 'socioA@test');

insert into profiles (id, gym_id, role, full_name) values
  ('1a000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'socio', 'Socio A');

-- Sesión como Socio A (gym A)
select _login('1a000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'socio');

-- 1) Fase VII: ni siquiera en su gym escribe la fila directamente; las fotos se
--    registran con register_progress_photo, que comprueba ruta y objeto subido
--    (progress_tracking_test.sql). Rutinas también se guardan por RPC.
select throws_ok(
  $$insert into progress_photos(gym_id,member_id,taken_on,storage_path)
    values('10000000-0000-0000-0000-000000000001','1a000000-0000-0000-0000-000000000001',current_date,
      '10000000-0000-0000-0000-000000000001/1a000000-0000-0000-0000-000000000001/test.jpg')$$,
  '42501',
  null,
  'socioA no escribe fotos directamente, ni en su propio gym');

-- 2) NO puede crear una rutina propia con el gym_id de OTRO gimnasio (RLS 42501).
select throws_ok(
  $$insert into routines (gym_id, member_id, title)
    values ('20000000-0000-0000-0000-000000000002', '1a000000-0000-0000-0000-000000000001', 'Rutina colada')$$,
  '42501',
  null,
  'socioA NO puede crear una rutina con el gym_id de otro gym');

-- 3) NO puede subir una foto de progreso con el gym_id de otro gimnasio.
select throws_ok(
  $$insert into progress_photos (gym_id, member_id, taken_on, storage_path)
    values ('20000000-0000-0000-0000-000000000002', '1a000000-0000-0000-0000-000000000001',
            current_date, 'x/y/z.jpg')$$,
  '42501',
  null,
  'socioA NO puede subir una foto con el gym_id de otro gym');

-- 4) NO puede mover su propia rutina al gym de otro (update del gym_id).
select throws_ok(
  $$update routines set gym_id = '20000000-0000-0000-0000-000000000002'
    where member_id = '1a000000-0000-0000-0000-000000000001'$$,
  '42501',
  null,
  'socioA NO puede cambiar el gym_id de su rutina a otro gym');

select finish();
rollback;
