-- Comidas: get_weekly_nutrition tarda ~6 s en armar la semana cuando el plan es nuevo
-- (medido en Supabase el 01/12/2026) y el límite de los socios era 8 s: con carga se
-- cortaba y la app mostraba "Ocurrió un error". El cliente ya espera hasta 12 s.
-- shortcut: sube el límite para todas las consultas de socios; quitarlo cuando la
-- semana se arme en menos de 3 s.
alter role authenticated set statement_timeout = '15s';
notify pgrst, 'reload config';
