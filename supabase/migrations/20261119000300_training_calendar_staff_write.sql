-- Permite al personal publicar y mantener las fechas de un programa. Los
-- socios conservan solo lectura y reprogramación mediante RPC propio.
create policy training_calendar_staff_write on public.training_calendar_entries
  for all to authenticated
  using (gym_id = public.auth_gym_id() and public.auth_is_staff())
  with check (gym_id = public.auth_gym_id() and public.auth_is_staff());
