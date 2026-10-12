-- =====================================================================
-- Prueba de la preferencia de despensa (función pantry_hits).
-- Ejecutar con: supabase test db (requiere Docker). Transacción revertida.
-- =====================================================================
begin;
create extension if not exists pgtap;
select plan(3);

-- Fixtures: dos alimentos y una receta que usa uno de ellos.
insert into public.food_library(id, source_code, name, food_group, kcal, protein_g, carbs_g, fat_g, source_name, source_url, retrieved_at)
values
  ('f0000000-0000-0000-0000-0000000000a1','X1','Pechuga de pollo','CARNES',165,31,0,3.6,'INS','https://x','2026-10-12'),
  ('f0000000-0000-0000-0000-0000000000a2','X2','Arroz cocido','CEREALES Y DERIVADOS',130,2.4,28,0.3,'INS','https://x','2026-10-12');
insert into public.recipe_library(id, slug, name, meal_types, servings, minutes, instructions, status)
values('ac000000-0000-0000-0000-0000000000a1','pollo-arroz','Pollo con arroz',
  array['almuerzo']::public.meal_type[],1,20,array['Cocina'],'published');
insert into public.recipe_ingredients(recipe_id, food_id, grams) values
  ('ac000000-0000-0000-0000-0000000000a1','f0000000-0000-0000-0000-0000000000a1',150),
  ('ac000000-0000-0000-0000-0000000000a1','f0000000-0000-0000-0000-0000000000a2',200);

-- 1) Coincide por nombre: la despensa con "pollo" cuenta 1 ingrediente.
select is(
  public.pantry_hits('ac000000-0000-0000-0000-0000000000a1', array['pollo']), 1,
  'pantry_hits cuenta 1 cuando la despensa contiene "pollo"');

-- 2) Dos términos que coinciden con ambos ingredientes → 2.
select is(
  public.pantry_hits('ac000000-0000-0000-0000-0000000000a1', array['pollo','arroz']), 2,
  'pantry_hits cuenta 2 cuando la despensa cubre ambos ingredientes');

-- 3) Despensa vacía → 0 (sin preferencia).
select is(
  public.pantry_hits('ac000000-0000-0000-0000-0000000000a1', '{}'::text[]), 0,
  'pantry_hits es 0 con despensa vacía');

select finish();
rollback;
