-- Guardas de regresión para las rutas rápidas.  Cada aserción fallaba con la
-- implementación anterior: ésta reconstruía recipe_with_ingredients 28 veces,
-- usaba member_risk_snapshot para un solo socio y no persistía un marcador de
-- actividad de logros.
begin;
create extension if not exists pgtap;
select plan(5);

select ok(
  position('recipe_with_ingredients' in pg_get_functiondef('public.weekly_nutrition_cache_valid(uuid,jsonb)'::regprocedure)) = 0,
  'La validez de semana no reconstruye el JSON de cada receta guardada'
);
select ok(
  position('recommend_recipes' in pg_get_functiondef('public.weekly_nutrition_cache_valid(uuid,jsonb)'::regprocedure)) > 0,
  'La semana aún comprueba el conjunto permitido por tipo de comida'
);
select ok(
  position('nutrition_catalog_state' in pg_get_functiondef('public.weekly_nutrition_cache_valid(uuid,jsonb)'::regprocedure)) > 0
  and position('gym_recipe_settings_state' in pg_get_functiondef('public.weekly_nutrition_cache_valid(uuid,jsonb)'::regprocedure)) > 0,
  'Cambios de receta, ingrediente y configuración invalidan la semana'
);
select ok(
  position('member_risk_snapshot' in pg_get_functiondef('public.list_my_notices(uuid)'::regprocedure)) = 0
  and position('member_risk_level' in pg_get_functiondef('public.list_my_notices(uuid)'::regprocedure)) > 0,
  'Los avisos calculan el riesgo del socio, no el snapshot de todo el gimnasio'
);
select ok(
  exists(select 1 from information_schema.tables where table_schema='public' and table_name='member_achievement_refresh_state')
  and position('member_achievement_activity_marker' in pg_get_functiondef('public.refresh_my_achievements(uuid)'::regprocedure)) > 0,
  'Logros conserva una marca para salir temprano sin actividad nueva'
);
select * from finish();
rollback;
