-- =====================================================================
-- Semilla mínima para DESARROLLO (dev) — §4.9
-- Carga 1 gimnasio (Portales Gym), sus planes y 2 socios de prueba.
-- Los catálogos reales (ejercicios, alimentos, máquinas) se cargan en la
-- Fase III desde supabase/seed/datos/*.csv.
--
-- Solo para `dev` / local. NO ejecutar en prod.
-- UUIDs y correos fijos para poder iniciar sesión en el emulador.
-- Contraseña de ambos socios de prueba: "portales123"
-- =====================================================================

-- Gimnasio
insert into gyms (id, name, slug, city) values
  ('00000000-0000-0000-0000-0000000000a1', 'Portales Gym', 'portales', 'Tacna')
on conflict (id) do nothing;

-- Planes (Mensual / Trimestral / Anual, del MVP)
insert into membership_plans (id, gym_id, name, duration_days, price_pen) values
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000a1', 'Mensual',    30,  90.00),
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000a1', 'Trimestral', 90, 240.00),
  ('00000000-0000-0000-0000-0000000000b3', '00000000-0000-0000-0000-0000000000a1', 'Anual',     365, 840.00)
on conflict (id) do nothing;

-- Usuarios de Auth de prueba (solo dev). Contraseña: portales123
insert into auth.users (id, instance_id, aud, role, email, encrypted_password,
                        email_confirmed_at, created_at, updated_at,
                        raw_app_meta_data, raw_user_meta_data)
values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-000000000000',
   'authenticated', 'authenticated', 'diego@portales.test',
   crypt('portales123', gen_salt('bf')), now(), now(), now(),
   '{"provider":"email","providers":["email"]}', '{}'),
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-000000000000',
   'authenticated', 'authenticated', 'rosa@portales.test',
   crypt('portales123', gen_salt('bf')), now(), now(), now(),
   '{"provider":"email","providers":["email"]}', '{}')
on conflict (id) do nothing;

-- Perfiles de los 2 socios de prueba
insert into profiles (id, gym_id, role, full_name, member_code, email, onboarding_done) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 'socio', 'Diego Mamani Quispe', '1428', 'diego@portales.test', false),
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000a1', 'admin', 'Rosa Flores Condori', '0001', 'rosa@portales.test',  true)
on conflict (id) do nothing;

-- Membresía vigente del socio Diego
insert into memberships (id, gym_id, member_id, plan_id, starts_on, ends_on, status) values
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000a1',
   '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000b1',
   current_date, current_date + 30, 'activa')
on conflict (id) do nothing;
