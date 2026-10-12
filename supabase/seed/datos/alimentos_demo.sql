-- =====================================================================
-- Catálogo de alimentos DEMO (Fase III.2) — datos de EJEMPLO del MVP.
--
-- Procedencia: Maqueta MVP `src/infrastructure/data/foods.json` y
-- `substitutes.json`. Base nutricional: **por la porción indicada** (NO por
-- 100 g). Son valores demostrativos del MVP, NO verificados contra las Tablas
-- Peruanas de Composición de Alimentos (INS 2023). El catálogo real (150–200
-- alimentos con base por 100 g) se cargará cuando se apruebe la fuente.
--
-- Idempotente: UUID fijo + `on conflict (id) do nothing`.
-- Gimnasio dev: Portales Gym (00000000-0000-0000-0000-0000000000a1).
-- Correr tras seed.sql:  psql "$DB_URL" -f supabase/seed/datos/alimentos_demo.sql
--
-- Categoría: clasificación por macro dominante / tipo (el enum food_category no
-- tiene "frutas"; las grasas van a 'despensa').
-- =====================================================================

insert into foods (id, gym_id, name, portion, kcal, protein_g, carbs_g, fat_g, category) values
  ('00000000-0000-0000-0000-0000000f0001', '00000000-0000-0000-0000-0000000000a1', 'Pechuga de pollo', '150 g',       248, 47, 0,  5,  'proteinas'),
  ('00000000-0000-0000-0000-0000000f0002', '00000000-0000-0000-0000-0000000000a1', 'Huevo',            '1 unidad',     78,  6,  1,  5,  'proteinas'),
  ('00000000-0000-0000-0000-0000000f0003', '00000000-0000-0000-0000-0000000000a1', 'Arroz cocido',     '1 taza',       205, 4,  45, 0,  'carbohidratos'),
  ('00000000-0000-0000-0000-0000000f0004', '00000000-0000-0000-0000-0000000000a1', 'Quinua cocida',    '1 taza',       222, 8,  39, 4,  'carbohidratos'),
  ('00000000-0000-0000-0000-0000000f0005', '00000000-0000-0000-0000-0000000000a1', 'Atún en agua',     '1 lata',       128, 29, 0,  1,  'proteinas'),
  ('00000000-0000-0000-0000-0000000f0006', '00000000-0000-0000-0000-0000000000a1', 'Palta',            'media',        160, 2,  9,  15, 'despensa'),
  ('00000000-0000-0000-0000-0000000f0007', '00000000-0000-0000-0000-0000000000a1', 'Plátano',          '1 unidad',     105, 1,  27, 0,  'carbohidratos'),
  ('00000000-0000-0000-0000-0000000f0008', '00000000-0000-0000-0000-0000000000a1', 'Yogur griego',     '200 g',        130, 20, 8,  3,  'lacteos'),
  ('00000000-0000-0000-0000-0000000f0009', '00000000-0000-0000-0000-0000000000a1', 'Lentejas cocidas', '1 taza',       230, 18, 40, 1,  'carbohidratos'),
  ('00000000-0000-0000-0000-0000000f0010', '00000000-0000-0000-0000-0000000000a1', 'Pan integral',     '2 rebanadas',  160, 8,  28, 2,  'carbohidratos'),
  ('00000000-0000-0000-0000-0000000f0011', '00000000-0000-0000-0000-0000000000a1', 'Camote horneado',  '200 g',        180, 4,  41, 0,  'carbohidratos'),
  ('00000000-0000-0000-0000-0000000f0012', '00000000-0000-0000-0000-0000000000a1', 'Maní tostado',     '30 g',         170, 7,  6,  14, 'despensa'),
  ('00000000-0000-0000-0000-0000000f0013', '00000000-0000-0000-0000-0000000000a1', 'Queso fresco',     '80 g',         200, 14, 3,  15, 'lacteos'),
  ('00000000-0000-0000-0000-0000000f0014', '00000000-0000-0000-0000-0000000000a1', 'Avena',            '60 g',         228, 8,  40, 4,  'carbohidratos')
on conflict (id) do nothing;

-- Sustituciones: SOLO los pares del MVP cuyos DOS alimentos existen en este set
-- demo (los sustitutos cuyo alimento no está aquí —pescado, res, pavo, frejoles,
-- garbanzos, fideos, yogur natural, arroz integral…— se omiten hasta el catálogo real).
insert into food_substitutes (id, gym_id, food_id, substitute_food_id, note) values
  -- Pechuga de pollo → Huevo
  ('00000000-0000-0000-0000-0000005b0001', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0001', '00000000-0000-0000-0000-0000000f0002', 'más barato'),
  -- Huevo → Queso fresco / Atún / Yogur griego
  ('00000000-0000-0000-0000-0000005b0002', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0002', '00000000-0000-0000-0000-0000000f0013', 'misma proteína'),
  ('00000000-0000-0000-0000-0000005b0003', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0002', '00000000-0000-0000-0000-0000000f0005', 'más proteína, menos grasa'),
  ('00000000-0000-0000-0000-0000005b0004', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0002', '00000000-0000-0000-0000-0000000f0008', 'más rápido'),
  -- Arroz cocido → Quinua / Camote
  ('00000000-0000-0000-0000-0000005b0005', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0003', '00000000-0000-0000-0000-0000000f0004', 'más proteína'),
  ('00000000-0000-0000-0000-0000005b0006', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0003', '00000000-0000-0000-0000-0000000f0011', 'más fibra'),
  -- Lentejas → Quinua
  ('00000000-0000-0000-0000-0000005b0007', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0009', '00000000-0000-0000-0000-0000000f0004', 'proteína completa'),
  -- Avena → Pan integral
  ('00000000-0000-0000-0000-0000005b0008', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0014', '00000000-0000-0000-0000-0000000f0010', 'mismos carbos'),
  -- Yogur griego → Queso fresco
  ('00000000-0000-0000-0000-0000005b0009', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0008', '00000000-0000-0000-0000-0000000f0013', 'misma proteína'),
  -- Quinua → Camote
  ('00000000-0000-0000-0000-0000005b0010', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0004', '00000000-0000-0000-0000-0000000f0011', 'más fibra'),
  -- Queso fresco → Huevo / Yogur griego
  ('00000000-0000-0000-0000-0000005b0011', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0013', '00000000-0000-0000-0000-0000000f0002', 'misma proteína'),
  ('00000000-0000-0000-0000-0000005b0012', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000f0013', '00000000-0000-0000-0000-0000000f0008', 'menos grasa')
on conflict (food_id, substitute_food_id) do nothing;
