-- =====================================================================
-- Migración 0009: Seguridad por filas (RLS) — §4.6
-- Regla de oro: todo filtra por el gym_id del token. Se prueba con 2
-- gimnasios y 2 socios en supabase/tests/rls_matriz_test.sql (0 fugas).
--
-- Patrón por tabla:
--   <t>_read   → política SELECT con el alcance de lectura.
--   <t>_write  → política FOR ALL (insert/update/delete) con el alcance de escritura.
-- Como las políticas permisivas se combinan con OR, _read amplía lo que
-- _write ya permite leer a su dueño.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Funciones auxiliares de propiedad (SECURITY DEFINER para no recursar RLS)
-- ---------------------------------------------------------------------
create or replace function is_member(p_member uuid)
returns boolean
language sql
stable
as $$
  select p_member = (select auth.uid());
$$;

create or replace function can_read_member(p_member uuid, p_gym uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
       p_member = (select auth.uid())                                   -- es el propio socio
    or (auth_is_staff() and p_gym = auth_gym_id())                      -- admin/owner de su gym
    or exists (                                                         -- coach de ese socio
         select 1 from profiles p
         where p.id = p_member
           and p.coach_id = (select auth.uid())
           and p.gym_id = auth_gym_id()
       );
$$;

-- Función pública para el visitante: una máquina por su qr_code (§4.6)
create or replace function public.machine_by_qr(p_qr text)
returns table (
  id uuid, gym_id uuid, name text, brand_model text, zone body_zone,
  photo_url text, video_url text, instructions text, status machine_status
)
language sql
stable
security definer
set search_path = public
as $$
  select id, gym_id, name, brand_model, zone, photo_url, video_url, instructions, status
  from machines
  where qr_code = p_qr and status = 'operativa';
$$;
grant execute on function public.machine_by_qr(text) to anon, authenticated;

-- ---------------------------------------------------------------------
-- Habilitar RLS en todas las tablas
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array[
    'gyms','profiles','membership_plans','memberships',
    'exercises','machines','machine_exercises','foods','food_substitutes','pantry_items',
    'onboarding_responses','routines','routine_days','routine_items',
    'workout_sessions','workout_sets','personal_records',
    'nutrition_plans','meals','meal_items','progress_entries','progress_photos','check_ins',
    'notices','notice_reads','push_tokens','notification_preferences','ai_generations','audit_log'
  ]
  loop
    execute format('alter table %I enable row level security;', t);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------
-- gyms
-- ---------------------------------------------------------------------
create policy gyms_read   on gyms for select to authenticated using (id = auth_gym_id());
create policy gyms_update on gyms for update to authenticated
  using (id = auth_gym_id() and auth_user_role() = 'owner')
  with check (id = auth_gym_id() and auth_user_role() = 'owner');

-- ---------------------------------------------------------------------
-- profiles (el hook de Auth necesita leerlas; escalada de rol se bloquea
-- por grants de columna más abajo, no por RLS)
-- ---------------------------------------------------------------------
create policy profiles_read on profiles for select to authenticated using (
  id = (select auth.uid())
  or (gym_id = auth_gym_id() and auth_is_staff())
  or (gym_id = auth_gym_id() and auth_user_role() = 'coach' and coach_id = (select auth.uid()))
);
create policy profiles_update on profiles for update to authenticated
  using (id = (select auth.uid()) or (auth_is_staff() and gym_id = auth_gym_id()))
  with check (id = (select auth.uid()) or (auth_is_staff() and gym_id = auth_gym_id()));
-- El hook custom_access_token_hook corre como supabase_auth_admin:
create policy profiles_auth_admin_read on profiles for select to supabase_auth_admin using (true);

-- Nadie (authenticated) cambia su rol o su gym por su cuenta: solo columnas seguras.
-- La asignación de rol/gym/borrado la hacen las Edge Functions (service_role, ignora RLS).
revoke update on profiles from authenticated;
grant  update (full_name, member_code, email, phone, birth_date, sex, avatar_url,
               coach_id, onboarding_done, consent_health_at)
  on profiles to authenticated;

-- ---------------------------------------------------------------------
-- Catálogos: lectura de su gym, escritura solo personal
-- ---------------------------------------------------------------------
create policy mplans_read  on membership_plans for select to authenticated using (gym_id = auth_gym_id());
create policy mplans_write on membership_plans for all    to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id())
  with check (auth_is_staff() and gym_id = auth_gym_id());

create policy exercises_read  on exercises for select to authenticated using (gym_id = auth_gym_id());
create policy exercises_write on exercises for all    to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id())
  with check (auth_is_staff() and gym_id = auth_gym_id());

create policy machines_read  on machines for select to authenticated using (gym_id = auth_gym_id());
create policy machines_write on machines for all    to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id())
  with check (auth_is_staff() and gym_id = auth_gym_id());

create policy mex_read  on machine_exercises for select to authenticated using (gym_id = auth_gym_id());
create policy mex_write on machine_exercises for all    to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id())
  with check (auth_is_staff() and gym_id = auth_gym_id());

create policy foods_read  on foods for select to authenticated using (gym_id = auth_gym_id());
create policy foods_write on foods for all    to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id())
  with check (auth_is_staff() and gym_id = auth_gym_id());

create policy fsub_read  on food_substitutes for select to authenticated using (gym_id = auth_gym_id());
create policy fsub_write on food_substitutes for all    to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id())
  with check (auth_is_staff() and gym_id = auth_gym_id());

-- pantry_items: del socio (el personal puede leer su gym)
create policy pantry_read  on pantry_items for select to authenticated
  using (is_member(member_id) or (auth_is_staff() and gym_id = auth_gym_id()));
create policy pantry_write on pantry_items for all to authenticated
  using (is_member(member_id)) with check (is_member(member_id));

-- ---------------------------------------------------------------------
-- membresías: lectura propia/coach/staff, escritura staff
-- ---------------------------------------------------------------------
create policy memberships_read  on memberships for select to authenticated
  using (can_read_member(member_id, gym_id));
create policy memberships_write on memberships for all to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id())
  with check (auth_is_staff() and gym_id = auth_gym_id());

-- ---------------------------------------------------------------------
-- Tablas del socio con member_id directo: lectura propia/coach/staff,
-- escritura solo del propio socio.
-- ---------------------------------------------------------------------
create policy onb_read  on onboarding_responses for select to authenticated using (can_read_member(member_id, gym_id));
create policy onb_write on onboarding_responses for all    to authenticated using (is_member(member_id)) with check (is_member(member_id));

create policy routines_read  on routines for select to authenticated using (can_read_member(member_id, gym_id));
create policy routines_write on routines for all    to authenticated using (is_member(member_id)) with check (is_member(member_id));

create policy sessions_read  on workout_sessions for select to authenticated using (can_read_member(member_id, gym_id));
create policy sessions_write on workout_sessions for all    to authenticated using (is_member(member_id)) with check (is_member(member_id));

create policy pr_read  on personal_records for select to authenticated using (can_read_member(member_id, gym_id));
create policy pr_write on personal_records for all    to authenticated using (is_member(member_id)) with check (is_member(member_id));

create policy nplans_read  on nutrition_plans for select to authenticated using (can_read_member(member_id, gym_id));
create policy nplans_write on nutrition_plans for all    to authenticated using (is_member(member_id)) with check (is_member(member_id));

create policy progress_read  on progress_entries for select to authenticated using (can_read_member(member_id, gym_id));
create policy progress_write on progress_entries for all    to authenticated using (is_member(member_id)) with check (is_member(member_id));

create policy checkins_read  on check_ins for select to authenticated using (can_read_member(member_id, gym_id));
create policy checkins_write on check_ins for all    to authenticated using (is_member(member_id)) with check (is_member(member_id));

-- progress_photos: SOLO del socio (privadas, ni coach ni staff) — §4.6
create policy photos_all on progress_photos for all to authenticated
  using (is_member(member_id)) with check (is_member(member_id));

-- ---------------------------------------------------------------------
-- Tablas hijas (sin member_id): se resuelven por el padre.
-- ---------------------------------------------------------------------
create policy rdays_read on routine_days for select to authenticated using (
  exists (select 1 from routines r where r.id = routine_days.routine_id and can_read_member(r.member_id, r.gym_id)));
create policy rdays_write on routine_days for all to authenticated
  using (exists (select 1 from routines r where r.id = routine_days.routine_id and is_member(r.member_id)))
  with check (exists (select 1 from routines r where r.id = routine_days.routine_id and is_member(r.member_id)));

create policy ritems_read on routine_items for select to authenticated using (
  exists (select 1 from routine_days d join routines r on r.id = d.routine_id
          where d.id = routine_items.routine_day_id and can_read_member(r.member_id, r.gym_id)));
create policy ritems_write on routine_items for all to authenticated
  using (exists (select 1 from routine_days d join routines r on r.id = d.routine_id
          where d.id = routine_items.routine_day_id and is_member(r.member_id)))
  with check (exists (select 1 from routine_days d join routines r on r.id = d.routine_id
          where d.id = routine_items.routine_day_id and is_member(r.member_id)));

create policy wsets_read on workout_sets for select to authenticated using (
  exists (select 1 from workout_sessions s where s.id = workout_sets.session_id and can_read_member(s.member_id, s.gym_id)));
create policy wsets_write on workout_sets for all to authenticated
  using (exists (select 1 from workout_sessions s where s.id = workout_sets.session_id and is_member(s.member_id)))
  with check (exists (select 1 from workout_sessions s where s.id = workout_sets.session_id and is_member(s.member_id)));

create policy meals_read on meals for select to authenticated using (
  exists (select 1 from nutrition_plans n where n.id = meals.plan_id and can_read_member(n.member_id, n.gym_id)));
create policy meals_write on meals for all to authenticated
  using (exists (select 1 from nutrition_plans n where n.id = meals.plan_id and is_member(n.member_id)))
  with check (exists (select 1 from nutrition_plans n where n.id = meals.plan_id and is_member(n.member_id)));

create policy mitems_read on meal_items for select to authenticated using (
  exists (select 1 from meals m join nutrition_plans n on n.id = m.plan_id
          where m.id = meal_items.meal_id and can_read_member(n.member_id, n.gym_id)));
create policy mitems_write on meal_items for all to authenticated
  using (exists (select 1 from meals m join nutrition_plans n on n.id = m.plan_id
          where m.id = meal_items.meal_id and is_member(n.member_id)))
  with check (exists (select 1 from meals m join nutrition_plans n on n.id = m.plan_id
          where m.id = meal_items.meal_id and is_member(n.member_id)));

-- ---------------------------------------------------------------------
-- Comunicación
-- ---------------------------------------------------------------------
-- notices: el socio ve los ya publicados; coach/staff ven todos los de su gym.
create policy notices_read on notices for select to authenticated using (
  gym_id = auth_gym_id()
  and (auth_user_role() in ('coach','admin','owner') or publish_at <= now()));
create policy notices_write on notices for all to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id())
  with check (auth_is_staff() and gym_id = auth_gym_id());

create policy nreads_read on notice_reads for select to authenticated
  using (is_member(member_id) or (auth_is_staff() and gym_id = auth_gym_id()));
create policy nreads_write on notice_reads for all to authenticated
  using (is_member(member_id)) with check (is_member(member_id));

-- push_tokens / notification_preferences: solo del socio
create policy ptokens_all on push_tokens for all to authenticated
  using (is_member(member_id)) with check (is_member(member_id));
create policy nprefs_all on notification_preferences for all to authenticated
  using (is_member(member_id)) with check (is_member(member_id));

-- ---------------------------------------------------------------------
-- Control: ai_generations (socio lee lo suyo, staff lee costos del gym),
-- audit_log (solo staff lee). Las escrituras las hacen Edge Functions (service_role).
-- ---------------------------------------------------------------------
create policy ai_read on ai_generations for select to authenticated
  using (is_member(member_id) or (auth_is_staff() and gym_id = auth_gym_id()));

create policy audit_read on audit_log for select to authenticated
  using (auth_is_staff() and gym_id = auth_gym_id());
