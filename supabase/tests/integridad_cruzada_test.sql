-- =====================================================================
-- Prueba de la migración 0012 (integridad cruzada + guardia de perfil).
-- Ejecutar con:  supabase test db   (requiere Docker Desktop).
-- Transacción revertida al final.
-- =====================================================================
begin;
create extension if not exists pgtap;
select plan(3);

create or replace function _login(uid uuid, gym uuid, rol text)
returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', uid::text, 'gym_id', gym::text, 'user_role', rol)::text, true);
  execute 'set local role authenticated';
end;
$$;

-- Fixtures (como postgres)
insert into gyms (id, name, slug) values
  ('10000000-0000-0000-0000-000000000001', 'Gym A', 'gym-a'),
  ('20000000-0000-0000-0000-000000000002', 'Gym B', 'gym-b');
insert into auth.users (id, instance_id, aud, role, email) values
  ('1a000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'socioA@test'),
  ('1a000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'coachA@test');
insert into profiles (id, gym_id, role, full_name, member_code) values
  ('1a000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000001', 'coach', 'Coach A', null),
  ('1a000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'socio', 'Socio A', 'PG001');
-- Ejercicio en Gym B y rutina/día en Gym A (para la FK cruzada)
insert into exercises (id, gym_id, name, zone, equipment) values
  ('e2000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002', 'Remo B1', 'espalda', 'barra');
insert into routines (id, gym_id, member_id, title) values
  ('a1000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', '1a000000-0000-0000-0000-000000000001', 'Rutina A');
insert into routine_days (id, gym_id, routine_id, day_index, name) values
  ('d1000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'a1000000-0000-0000-0000-000000000001', 1, 'Push');

-- ---------------------------------------------------------------------
-- (A) Guardia de perfil: el socio no puede reasignarse de coach ni cambiar su código
-- ---------------------------------------------------------------------
select _login('1a000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'socio');

-- El flujo nuevo revoca el grant de columna; se rechaza antes del trigger.
select throws_ok($$update profiles set coach_id='1a000000-0000-0000-0000-000000000003'
 where id='1a000000-0000-0000-0000-000000000001'$$,'42501',null,
 'socioA NO puede asignarse un coach por su cuenta');

-- Intenta cambiar su member_code; el trigger lo ignora → sigue PG001.
select throws_ok($$update profiles set member_code='PG999'
 where id='1a000000-0000-0000-0000-000000000001'$$,'42501',null,
 'socioA NO puede cambiar su member_code por su cuenta');

-- ---------------------------------------------------------------------
-- (B) FK cruzada: un routine_item de Gym A no puede referenciar un ejercicio de Gym B
--     (se prueba como postgres, al margen de RLS: valida la FK compuesta).
-- ---------------------------------------------------------------------
reset role;
select throws_ok(
  $$insert into routine_items (gym_id, routine_day_id, exercise_id, "order")
    values ('10000000-0000-0000-0000-000000000001',
            'd1000000-0000-0000-0000-000000000001',
            'e2000000-0000-0000-0000-000000000001', 1)$$,
  '23503',
  null,
  'un routine_item de Gym A NO puede apuntar a un ejercicio de Gym B (FK compuesta)');

select finish();
rollback;
