-- Avisos del asesor de Supabase (28/11/2026).
-- 1) Funciones sin search_path fijo: un rol podría crear objetos con el mismo
--    nombre en otro esquema y cambiar lo que resuelven.
alter function public.auth_is_staff() set search_path = public, pg_temp;
alter function public.custom_access_token_hook(jsonb) set search_path = public, pg_temp;
alter function public.food_family(text) set search_path = public, pg_temp;
alter function public.is_member(uuid) set search_path = public, pg_temp;
alter function public.set_updated_at() set search_path = public, pg_temp;
alter function public.update_personal_record() set search_path = public, pg_temp;
alter function public.weekly_nutrition_version() set search_path = public, pg_temp;

-- 2) Reglas de acceso: (select …) se calcula una vez por consulta, no una vez por fila.
alter policy member_dashboard_preferences_owner on public.member_dashboard_preferences
  using (member_id = (select auth.uid()) and gym_id = (select public.auth_gym_id()));
alter policy meal_extras_self_read on public.member_meal_extras
  using (member_id = (select auth.uid()) and gym_id = (select public.auth_gym_id()));
alter policy weight_read on public.member_weight_history
  using (member_id = (select auth.uid()) and gym_id = (select public.auth_gym_id()));
alter policy nprefs_read on public.notification_preferences
  using (member_id = (select auth.uid()) and gym_id = (select public.auth_gym_id()));
alter policy draft_read on public.onboarding_drafts
  using (member_id = (select auth.uid()) and gym_id = (select public.auth_gym_id()));
alter policy training_calendar_member_read on public.training_calendar_entries
  using (gym_id = (select public.auth_gym_id())
    and (member_id = (select auth.uid()) or (select public.auth_is_staff())));
alter policy training_calendar_staff_write on public.training_calendar_entries
  using (gym_id = (select public.auth_gym_id()) and (select public.auth_is_staff()))
  with check (gym_id = (select public.auth_gym_id()) and (select public.auth_is_staff()));
alter policy training_programs_member_read on public.training_programs
  using (gym_id = (select public.auth_gym_id())
    and (member_id = (select auth.uid()) or (select public.auth_is_staff())));
alter policy training_programs_staff_write on public.training_programs
  using (gym_id = (select public.auth_gym_id()) and (select public.auth_is_staff()))
  with check (gym_id = (select public.auth_gym_id()) and (select public.auth_is_staff()));
