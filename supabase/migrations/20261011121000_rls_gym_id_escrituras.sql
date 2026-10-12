-- =====================================================================
-- Migración 0011: cerrar escrituras sin verificación de gym_id (§4.6)
--
-- Riesgo corregido: las políticas de escritura de las tablas con `member_id`
-- comprobaban `is_member(member_id)` pero NO `gym_id = auth_gym_id()`. Un socio
-- podía insertar/actualizar una fila PROPIA con el `gym_id` de OTRO gimnasio
-- (el `member_id` es suyo, así que `is_member` pasaba). Esta migración añade la
-- verificación del gym a cada WITH CHECK (y USING, por coherencia).
--
-- Es ADITIVA: solo endurece (AND de una condición más); nunca afloja ni cambia
-- lecturas. Se recrean las políticas de escritura; las de lectura quedan igual.
--
-- NOTA: pendiente de aplicar/validar en dev (requiere Docker/CLI; ver
-- supabase/README.md y supabase/tests/rls_escrituras_test.sql).
-- =====================================================================

-- --- Tablas con member_id directo -------------------------------------
drop policy if exists pantry_write on pantry_items;
create policy pantry_write on pantry_items for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists onb_write on onboarding_responses;
create policy onb_write on onboarding_responses for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists routines_write on routines;
create policy routines_write on routines for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists sessions_write on workout_sessions;
create policy sessions_write on workout_sessions for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists pr_write on personal_records;
create policy pr_write on personal_records for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists nplans_write on nutrition_plans;
create policy nplans_write on nutrition_plans for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists progress_write on progress_entries;
create policy progress_write on progress_entries for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists checkins_write on check_ins;
create policy checkins_write on check_ins for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists photos_all on progress_photos;
create policy photos_all on progress_photos for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists nreads_write on notice_reads;
create policy nreads_write on notice_reads for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists ptokens_all on push_tokens;
create policy ptokens_all on push_tokens for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

drop policy if exists nprefs_all on notification_preferences;
create policy nprefs_all on notification_preferences for all to authenticated
  using (is_member(member_id) and gym_id = auth_gym_id())
  with check (is_member(member_id) and gym_id = auth_gym_id());

-- --- Tablas hijas (se resuelven por el padre): además, el gym_id propio
--     de la fila hija debe ser el del token, para que no se cuele una fila
--     con el gym de otro gimnasio aunque el padre sea del socio. ----------
drop policy if exists rdays_write on routine_days;
create policy rdays_write on routine_days for all to authenticated
  using (gym_id = auth_gym_id() and exists (
    select 1 from routines r where r.id = routine_days.routine_id and is_member(r.member_id)))
  with check (gym_id = auth_gym_id() and exists (
    select 1 from routines r where r.id = routine_days.routine_id and is_member(r.member_id)));

drop policy if exists ritems_write on routine_items;
create policy ritems_write on routine_items for all to authenticated
  using (gym_id = auth_gym_id() and exists (
    select 1 from routine_days d join routines r on r.id = d.routine_id
    where d.id = routine_items.routine_day_id and is_member(r.member_id)))
  with check (gym_id = auth_gym_id() and exists (
    select 1 from routine_days d join routines r on r.id = d.routine_id
    where d.id = routine_items.routine_day_id and is_member(r.member_id)));

drop policy if exists wsets_write on workout_sets;
create policy wsets_write on workout_sets for all to authenticated
  using (gym_id = auth_gym_id() and exists (
    select 1 from workout_sessions s where s.id = workout_sets.session_id and is_member(s.member_id)))
  with check (gym_id = auth_gym_id() and exists (
    select 1 from workout_sessions s where s.id = workout_sets.session_id and is_member(s.member_id)));

drop policy if exists meals_write on meals;
create policy meals_write on meals for all to authenticated
  using (gym_id = auth_gym_id() and exists (
    select 1 from nutrition_plans n where n.id = meals.plan_id and is_member(n.member_id)))
  with check (gym_id = auth_gym_id() and exists (
    select 1 from nutrition_plans n where n.id = meals.plan_id and is_member(n.member_id)));

drop policy if exists mitems_write on meal_items;
create policy mitems_write on meal_items for all to authenticated
  using (gym_id = auth_gym_id() and exists (
    select 1 from meals m join nutrition_plans n on n.id = m.plan_id
    where m.id = meal_items.meal_id and is_member(n.member_id)))
  with check (gym_id = auth_gym_id() and exists (
    select 1 from meals m join nutrition_plans n on n.id = m.plan_id
    where m.id = meal_items.meal_id and is_member(n.member_id)));
