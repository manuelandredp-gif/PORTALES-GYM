-- =====================================================================
-- Prueba de la administración nutricional por gimnasio (migración 0013 +
-- admin_recipe_setting). Verifica permisos owner/admin, rechazo de coach y
-- aislamiento entre gimnasios. Ejecutar con: supabase test db (requiere Docker).
-- =====================================================================
begin;
create extension if not exists pgtap;
select plan(6);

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
  ('1a000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'adminA@test'),
  ('1a000000-0000-0000-0000-000000000003', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'coachA@test');
insert into profiles (id, gym_id, role, full_name) values
  ('1a000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'admin', 'Admin A'),
  ('1a000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000001', 'coach', 'Coach A');

-- Dos políticas activas y una receta publicada
insert into nutrition_policies (id, version, label, bmr_method, source_urls, notes) values
  ('pol_v1', 1, 'Estándar', 'mifflin_st_jeor', array['https://x'], 'n'),
  ('pol_v2', 2, 'Conservadora', 'mifflin_st_jeor', array['https://x'], 'n');
insert into recipe_library (id, slug, name, meal_types, servings, minutes, instructions, status) values
  ('ec000000-0000-0000-0000-000000000001', 'avena', 'Avena', array['desayuno']::public.meal_type[],
   1, 10, array['Mezclar'], 'published');
-- Gym B ya tiene una política fijada (para comprobar aislamiento).
insert into gym_nutrition_settings (gym_id, policy_id) values
  ('20000000-0000-0000-0000-000000000002', 'pol_v2');

-- ---------------------------------------------------------------------
-- COACH A: no puede fijar política ni habilitar/deshabilitar recetas
-- ---------------------------------------------------------------------
select _login('1a000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000001', 'coach');
select throws_ok(
  $$select public.admin_set_nutrition_policy('pol_v1')$$, '42501', null,
  'coach NO puede fijar la política nutricional');
select throws_ok(
  $$select public.admin_recipe_setting('ec000000-0000-0000-0000-000000000001', false)$$, '42501', null,
  'coach NO puede deshabilitar una receta');

-- ---------------------------------------------------------------------
-- ADMIN A: puede fijar política (válida) y deshabilitar receta; política
-- inválida es rechazada; no toca al Gym B.
-- ---------------------------------------------------------------------
select _login('1a000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'admin');
select lives_ok(
  $$select public.admin_set_nutrition_policy('pol_v1')$$,
  'adminA fija la política de su gimnasio');
select throws_ok(
  $$select public.admin_set_nutrition_policy('no_existe')$$, '22023', null,
  'una política inexistente es rechazada');
select lives_ok(
  $$select public.admin_recipe_setting('ec000000-0000-0000-0000-000000000001', false)$$,
  'adminA deshabilita una receta de su gimnasio');

-- Aislamiento: el Gym B conserva su política (adminA no la cambió).
reset role;
select is(
  (select policy_id from gym_nutrition_settings where gym_id='20000000-0000-0000-0000-000000000002'),
  'pol_v2',
  'la política del Gym B NO cambió al operar adminA sobre el Gym A');

select finish();
rollback;
