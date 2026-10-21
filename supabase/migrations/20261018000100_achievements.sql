-- =====================================================================
-- Migración: sistema de logros (achievements)
-- 80 logros con dificultad única 1..80. El servidor calcula el progreso
-- y desbloquea; la app solo lee (nadie puede autodesbloquearse).
-- =====================================================================

create type achievement_category as enum (
  'asistencia',       -- visitas y rachas
  'entrenamiento',    -- sesiones registradas
  'fuerza',           -- subidas de peso y volumen
  'constancia',       -- semanas activas
  'social',           -- perfil, foto, cuestionario, tarjeta
  'nutricion',        -- planes y recetas
  'exploracion',      -- ejercicios y zonas
  'elite'             -- metas de largo plazo
);

create table achievements (
  id          text primary key,
  category    achievement_category not null,
  title       text not null,
  description text not null,
  icon        text not null default 'emoji_events',
  difficulty  int not null unique check (difficulty between 1 and 80),
  threshold   int not null default 1 check (threshold > 0),
  metric      text not null,
  created_at  timestamptz not null default now()
);

create table member_achievements (
  id              uuid primary key default gen_random_uuid(),
  gym_id          uuid not null references gyms (id),
  member_id       uuid not null references profiles (id) on delete cascade,
  achievement_id  text not null references achievements (id),
  unlocked_at     timestamptz not null default now(),
  created_at      timestamptz not null default now(),
  unique (member_id, achievement_id)
);

-- Hechos que no quedan en otras tablas (abrir la tarjeta, consultar recetas).
create table member_achievement_events (
  member_id  uuid not null references profiles (id) on delete cascade,
  gym_id     uuid not null references gyms (id),
  kind       text not null check (kind in ('card_viewed', 'recipe_viewed')),
  ref        text not null default '',
  created_at timestamptz not null default now(),
  primary key (member_id, kind, ref)
);

create index idx_member_achievements_member on member_achievements (member_id, unlocked_at desc);
create index idx_member_achievements_gym    on member_achievements (gym_id);

alter table achievements enable row level security;
alter table member_achievements enable row level security;
alter table member_achievement_events enable row level security;
revoke all on achievements, member_achievements, member_achievement_events from anon, authenticated;
grant select on achievements, member_achievements to authenticated;

create policy achievements_read on achievements for select to authenticated using (true);
create policy ma_read on member_achievements for select to authenticated
  using (can_read_member(member_id, gym_id));

create or replace function public.record_achievement_event(p_member uuid, p_kind text, p_recipe uuid default null)
returns void
language plpgsql security definer set search_path = public, pg_temp as $$
declare g uuid; v_ref text := '';
begin
  g := public.require_member(p_member);
  if p_kind = 'recipe_viewed' then
    if p_recipe is null
       or not exists (select 1 from public.recipe_library where id = p_recipe)
       or exists (select 1 from public.gym_recipe_settings
                  where gym_id = g and recipe_id = p_recipe and not enabled) then
      raise exception 'Receta no disponible' using errcode = '22023';
    end if;
    v_ref := p_recipe::text;
  elsif p_kind is distinct from 'card_viewed' then
    raise exception 'Evento no permitido' using errcode = '22023';
  end if;
  insert into public.member_achievement_events (member_id, gym_id, kind, ref)
  values (p_member, g, p_kind, v_ref)
  on conflict do nothing;
end $$;

-- Una visita = un día civil del gimnasio con entrada (varias entradas el mismo día cuentan una vez).
create or replace function public.member_achievement_metrics(p_member uuid, p_gym uuid)
returns jsonb
language sql stable security definer set search_path = public, pg_temp as $$
with tz as (
  select timezone from public.gyms where id = p_gym
), visits as (
  select c.checked_in_at at time zone tz.timezone as local_ts
  from public.check_ins c, tz
  where c.member_id = p_member and c.gym_id = p_gym
), days as (
  select distinct local_ts::date as d from visits
), day_runs as (
  select count(*) as len
  from (select d, d - (row_number() over (order by d))::int as grp from days) x
  group by grp
), weeks as (
  select d - (extract(isodow from d)::int - 1) as w,
         count(*) as n,
         bool_or(extract(isodow from d) = 6) as sat,
         bool_or(extract(isodow from d) = 7) as sun
  from days group by 1
), week3_runs as (
  select count(*) as len
  from (select (w - date '2000-01-03') / 7 - row_number() over (order by w) as grp
        from weeks where n >= 3) x
  group by grp
), monday_runs as (
  select count(*) as len
  from (select (d - date '2000-01-03') / 7 - row_number() over (order by d) as grp
        from days where extract(isodow from d) = 1) x
  group by grp
), sessions as (
  select s.id, s.started_at, s.routine_day_id
  from public.workout_sessions s
  where s.member_id = p_member and s.gym_id = p_gym
    and exists (select 1 from public.workout_sets ws where ws.session_id = s.id)
), lifts as (
  select ws.session_id, ws.exercise_id, ws.reps, ws.weight_kg, s.started_at
  from public.workout_sets ws join sessions s on s.id = ws.session_id
), session_top as (
  select session_id, exercise_id, min(started_at) as started_at, max(weight_kg) as top
  from lifts group by session_id, exercise_id
), progression as (
  select exercise_id, top,
         max(top) over (partition by exercise_id order by started_at, session_id
                        rows between unbounded preceding and 1 preceding) as previous
  from session_top
), increases as (
  select exercise_id from progression where previous is not null and top > previous
), perfect as (
  select s.id from sessions s
  where exists (select 1 from public.routine_items ri where ri.routine_day_id = s.routine_day_id)
    and not exists (
      select 1 from public.routine_items ri
      where ri.routine_day_id = s.routine_day_id
        and (select count(*) from public.workout_sets ws
             where ws.session_id = s.id and ws.exercise_id = ri.exercise_id
               and ws.reps >= coalesce(ri.reps, 1)) < coalesce(ri.sets, 1))
), routines_done as (
  select r.id from public.routines r
  where r.member_id = p_member and r.gym_id = p_gym
    and exists (select 1 from public.routine_days rd where rd.routine_id = r.id)
    and not exists (
      select 1 from public.routine_days rd
      where rd.routine_id = r.id
        and not exists (select 1 from sessions s where s.routine_day_id = rd.id))
), me as (
  select phone, birth_date, sex, avatar_url, onboarding_done
  from public.profiles where id = p_member
)
select jsonb_build_object(
  'total_checkins',              (select count(*) from days),
  'best_streak',                 coalesce((select max(len) from day_runs), 0),
  'active_weeks',                (select count(*) from weeks where n >= 2),
  'week_visits',                 coalesce((select max(n) from weeks), 0),
  'consecutive_active_weeks_3d', coalesce((select max(len) from week3_runs), 0),
  'consecutive_mondays',         coalesce((select max(len) from monday_runs), 0),
  'weekend_both_days',           (select count(*) from weeks where sat and sun),
  'early_checkin',               (select count(*) from visits where extract(hour from local_ts) < 7),
  'late_checkin',                (select count(*) from visits where extract(hour from local_ts) >= 21),
  'days_since_first_visit',      coalesce((now() at time zone (select timezone from tz))::date
                                          - (select min(d) from days), 0),
  'total_workouts',              (select count(*) from sessions),
  'unique_exercises',            (select count(distinct exercise_id) from lifts),
  'unique_zones',                (select count(distinct e.zone) from lifts
                                  join public.exercises e on e.id = lifts.exercise_id),
  'weight_increases',            (select count(*) from increases),
  'improved_exercises',          (select count(distinct exercise_id) from increases),
  'session_total_kg',            coalesce((select max(v) from (select sum(reps * weight_kg) as v
                                           from lifts group by session_id) x), 0)::int,
  'perfect_routine_days',        (select count(*) from perfect),
  'routines_completed',          (select count(*) from routines_done),
  'profile_complete',            (select (phone is not null and birth_date is not null
                                          and sex is not null)::int from me),
  'has_avatar',                  (select (coalesce(avatar_url, '') <> '')::int from me),
  'onboarding_done',             (select onboarding_done::int from me),
  'total_nutrition_plans',       (select count(*) from public.nutrition_plans
                                  where member_id = p_member and gym_id = p_gym),
  'weight_entries',              (select count(*) from public.member_weight_history
                                  where member_id = p_member and gym_id = p_gym),
  'card_viewed',                 (select count(*) from public.member_achievement_events
                                  where member_id = p_member and kind = 'card_viewed'),
  'recipes_viewed',              (select count(*) from public.member_achievement_events
                                  where member_id = p_member and kind = 'recipe_viewed')
);
$$;

-- Desbloquea lo alcanzado y devuelve el progreso de los 80 logros.
create or replace function public.refresh_my_achievements(p_member uuid)
returns table (achievement_key text, progress int, unlocked_on timestamptz)
language plpgsql security definer set search_path = public, pg_temp as $$
#variable_conflict use_column
declare g uuid; m jsonb; total int;
begin
  g := public.require_member(p_member);
  perform pg_advisory_xact_lock(hashtextextended(p_member::text, 7));
  m := public.member_achievement_metrics(p_member, g);

  insert into public.member_achievements (gym_id, member_id, achievement_id)
  select g, p_member, a.id from public.achievements a
  where a.metric <> 'total_achievements'
    and coalesce((m ->> a.metric)::int, 0) >= a.threshold
  on conflict (member_id, achievement_id) do nothing;

  select count(*) into total
  from public.member_achievements ma
  join public.achievements a on a.id = ma.achievement_id
  where ma.member_id = p_member and a.metric <> 'total_achievements';
  m := m || jsonb_build_object('total_achievements', total);

  insert into public.member_achievements (gym_id, member_id, achievement_id)
  select g, p_member, a.id from public.achievements a
  where a.metric = 'total_achievements' and total >= a.threshold
  on conflict (member_id, achievement_id) do nothing;

  return query
  select a.id, least(coalesce((m ->> a.metric)::int, 0), a.threshold), ma.unlocked_at
  from public.achievements a
  left join public.member_achievements ma
    on ma.achievement_id = a.id and ma.member_id = p_member
  order by a.difficulty;
end $$;

revoke all on function public.member_achievement_metrics(uuid, uuid) from public, anon, authenticated;
revoke all on function public.record_achievement_event(uuid, text, uuid) from public, anon;
revoke all on function public.refresh_my_achievements(uuid) from public, anon;
grant execute on function public.record_achievement_event(uuid, text, uuid) to authenticated;
grant execute on function public.refresh_my_achievements(uuid) to authenticated;

comment on table achievements is 'Catálogo global: 80 logros, dificultad única 1..80.';
comment on table member_achievements is 'Logros desbloqueados. Solo los escribe refresh_my_achievements.';

-- Catálogo: 80 logros, cada uno más difícil que el anterior.
-- Una visita es un día con entrada; una semana activa, 2 o más visitas.
insert into achievements (id, category, title, description, icon, difficulty, threshold, metric) values
('primera-visita',            'asistencia',    'Primera visita',             'Registra tu primera entrada al gym.',                                   'directions_walk',        1,    1, 'total_checkins'),
('onboarding-hecho',          'social',        'Cuestionario completado',    'Completa el cuestionario de salud y objetivos.',                        'assignment_turned_in',   2,    1, 'onboarding_done'),
('primera-tarjeta',           'social',        'Tarjeta digital',            'Abre tu tarjeta digital de socio por primera vez.',                     'badge',                  3,    1, 'card_viewed'),
('primer-entrenamiento',      'entrenamiento', 'Primer entrenamiento',       'Registra tu primera sesión de entrenamiento.',                          'fitness_center',         4,    1, 'total_workouts'),
('foto-perfil',               'social',        'Primera foto de perfil',     'Sube tu foto de perfil.',                                               'photo_camera',           5,    1, 'has_avatar'),
('primer-plan-nutri',         'nutricion',     'Primer plan nutricional',    'Obtén tu primer plan de nutrición.',                                    'restaurant',             6,    1, 'total_nutrition_plans'),
('tres-visitas',              'asistencia',    'Empezando el camino',        'Acumula 3 visitas al gym.',                                             'directions_walk',        7,    3, 'total_checkins'),
('primera-semana',            'constancia',    'Primera semana activa',      'Asiste 2 días o más en una misma semana.',                              'event_available',        8,    1, 'active_weeks'),
('perfil-completo',           'social',        'Perfil completo',            'Agrega tu teléfono, fecha de nacimiento y sexo a tu perfil.',           'person',                 9,    1, 'profile_complete'),
('primer-peso',               'social',        'Primer registro de peso',    'Registra tu peso corporal por primera vez.',                            'monitor_weight',        10,    1, 'weight_entries'),
('primera-subida-peso',       'fuerza',        'Primera subida de peso',     'Supera tu mejor peso anterior en un ejercicio.',                        'arrow_upward',          11,    1, 'weight_increases'),
('tres-ejercicios',           'exploracion',   'Primeros pasos',             'Entrena 3 ejercicios distintos.',                                       'play_arrow',            12,    3, 'unique_exercises'),
('racha-3',                   'asistencia',    'Racha de 3 días',            'Asiste 3 días seguidos.',                                               'local_fire_department', 13,    3, 'best_streak'),
('cinco-entrenamientos',      'entrenamiento', 'Calentando motores',         'Registra 5 sesiones de entrenamiento.',                                 'fitness_center',        14,    5, 'total_workouts'),
('diez-recetas',              'nutricion',     'Explorador culinario',       'Consulta 10 recetas distintas.',                                        'menu_book',             15,   10, 'recipes_viewed'),
('serie-perfecta',            'entrenamiento', 'Serie perfecta',             'Completa todas las series y repeticiones de un día de rutina.',         'done_all',              16,    1, 'perfect_routine_days'),
('diez-visitas',              'asistencia',    'Doble dígito',               'Acumula 10 visitas.',                                                   'star_outline',          17,   10, 'total_checkins'),
('cinco-ejercicios',          'exploracion',   'Variedad inicial',           'Entrena 5 ejercicios distintos.',                                       'explore',               18,    5, 'unique_exercises'),
('semana-4-dias',             'constancia',    'Semana dedicada',            'Asiste 4 días en una misma semana.',                                    'date_range',            19,    4, 'week_visits'),
('racha-5',                   'asistencia',    'Cinco al hilo',              'Asiste 5 días seguidos.',                                               'local_fire_department', 20,    5, 'best_streak'),
('tres-mejoras',              'fuerza',        'Rompiendo marcas',           'Supera tu mejor peso en 3 ejercicios distintos.',                       'trending_up',           21,    3, 'improved_exercises'),
('madrugador',                'asistencia',    'Madrugador',                 'Registra tu entrada antes de las 7:00 a. m.',                           'wb_sunny',              22,    1, 'early_checkin'),
('nocturno',                  'asistencia',    'Guerrero nocturno',          'Registra tu entrada después de las 9:00 p. m.',                         'nightlight',            23,    1, 'late_checkin'),
('fin-de-semana-activo',      'constancia',    'Fin de semana activo',       'Asiste sábado y domingo de la misma semana.',                           'weekend',               24,    1, 'weekend_both_days'),
('diez-entrenamientos',       'entrenamiento', 'Entrando en ritmo',          'Registra 10 sesiones de entrenamiento.',                                'fitness_center',        25,   10, 'total_workouts'),
('racha-7',                   'asistencia',    'Una semana imparable',       'Asiste 7 días seguidos.',                                               'local_fire_department', 26,    7, 'best_streak'),
('cuatro-semanas',            'constancia',    'Un mes de constancia',       'Suma 4 semanas activas.',                                               'event_available',       27,    4, 'active_weeks'),
('kg-total-500',              'fuerza',        '500 kg en una sesión',       'Mueve 500 kg en una sesión (peso × repeticiones).',                     'fitness_center',        28,  500, 'session_total_kg'),
('todas-las-zonas',           'exploracion',   'Full body real',             'Entrena pecho, espalda, hombros, brazos, core y piernas.',              'accessibility_new',     29,    6, 'unique_zones'),
('diez-subidas',              'fuerza',        'Progresión constante',       'Supera tu mejor peso 10 veces.',                                        'arrow_upward',          30,   10, 'weight_increases'),
('veinticinco-visitas',       'asistencia',    '25 y contando',              'Acumula 25 visitas.',                                                   'star',                  31,   25, 'total_checkins'),
('semana-5-dias',             'constancia',    'Semana intensa',             'Asiste 5 días en una misma semana.',                                    'date_range',            32,    5, 'week_visits'),
('diez-ejercicios',           'exploracion',   'Explorador del gym',         'Entrena 10 ejercicios distintos.',                                      'explore',               33,   10, 'unique_exercises'),
('cinco-planes-nutri',        'nutricion',     'Chef de la semana',          'Obtén 5 planes nutricionales.',                                         'restaurant',            34,    5, 'total_nutrition_plans'),
('cinco-perfectas',           'entrenamiento', 'Disciplina total',           'Completa 5 días de rutina perfectos.',                                  'done_all',              35,    5, 'perfect_routine_days'),
('veinticinco-entrenos',      'entrenamiento', 'Máquina de entrenar',        'Registra 25 sesiones de entrenamiento.',                                'speed',                 36,   25, 'total_workouts'),
('dos-meses',                 'constancia',    'Dos meses activo',           'Suma 8 semanas activas.',                                               'calendar_month',        37,    8, 'active_weeks'),
('racha-14',                  'asistencia',    'Dos semanas de fuego',       'Asiste 14 días seguidos.',                                              'whatshot',              38,   14, 'best_streak'),
('cinco-mejoras',             'fuerza',        'Fuerza en expansión',        'Supera tu mejor peso en 5 ejercicios distintos.',                       'trending_up',           39,    5, 'improved_exercises'),
('kg-total-1000',             'fuerza',        'Tonelada en una sesión',     'Mueve 1000 kg en una sola sesión.',                                     'fitness_center',        40, 1000, 'session_total_kg'),
('lunes-sin-falta',           'constancia',    'Lunes sin falta',            'Asiste 4 lunes seguidos.',                                              'event_repeat',          41,    4, 'consecutive_mondays'),
('cincuenta-recetas',         'nutricion',     'Enciclopedia del sabor',     'Consulta 50 recetas distintas.',                                        'menu_book',             42,   50, 'recipes_viewed'),
('cincuenta-visitas',         'asistencia',    'Medio centenar',             'Acumula 50 visitas.',                                                   'star',                  43,   50, 'total_checkins'),
('tres-meses',                'constancia',    'Trimestre completo',         'Suma 12 semanas activas.',                                              'calendar_month',        44,   12, 'active_weeks'),
('veinte-ejercicios',         'exploracion',   'Conocedor del equipo',       'Entrena 20 ejercicios distintos.',                                      'explore',               45,   20, 'unique_exercises'),
('cuatro-sem-seguidas',       'constancia',    'Mes sin fallas',             'Asiste 3 días o más por semana durante 4 semanas seguidas.',            'verified',              46,    4, 'consecutive_active_weeks_3d'),
('cincuenta-entrenos',        'entrenamiento', 'Medio centenar activo',      'Registra 50 sesiones de entrenamiento.',                                'speed',                 47,   50, 'total_workouts'),
('veinticinco-subidas',       'fuerza',        'Imparable',                  'Supera tu mejor peso 25 veces.',                                        'bolt',                  48,   25, 'weight_increases'),
('racha-21',                  'asistencia',    'Tres semanas sin parar',     'Asiste 21 días seguidos.',                                              'whatshot',              49,   21, 'best_streak'),
('semana-6-dias',             'constancia',    'Semana extrema',             'Asiste 6 días en una misma semana.',                                    'date_range',            50,    6, 'week_visits'),
('una-rutina',                'elite',         'Rutina dominada',            'Entrena todos los días de una rutina.',                                 'change_circle',         51,    1, 'routines_completed'),
('kg-total-2000',             'fuerza',        'Dos toneladas',              'Mueve 2000 kg en una sola sesión.',                                     'fitness_center',        52, 2000, 'session_total_kg'),
('diez-mejoras',              'fuerza',        'Coleccionista de récords',   'Supera tu mejor peso en 10 ejercicios distintos.',                      'trending_up',           53,   10, 'improved_exercises'),
('cien-recetas',              'nutricion',     'Master chef del gym',        'Consulta 100 recetas distintas.',                                       'menu_book',             54,  100, 'recipes_viewed'),
('diez-perfectas',            'entrenamiento', 'Perfeccionista',             'Completa 10 días de rutina perfectos.',                                 'done_all',              55,   10, 'perfect_routine_days'),
('seis-meses',                'constancia',    'Medio año de hierro',        'Suma 24 semanas activas.',                                              'calendar_month',        56,   24, 'active_weeks'),
('racha-30',                  'asistencia',    'Un mes entero',              'Asiste 30 días seguidos.',                                              'military_tech',         57,   30, 'best_streak'),
('cien-visitas',              'asistencia',    'Club de los 100',            'Acumula 100 visitas.',                                                  'emoji_events',          58,  100, 'total_checkins'),
('treinta-ejercicios',        'exploracion',   'Enciclopedia viviente',      'Entrena 30 ejercicios distintos.',                                      'auto_stories',          59,   30, 'unique_exercises'),
('cien-entrenos',             'entrenamiento', 'Centurión del gym',          'Registra 100 sesiones de entrenamiento.',                               'shield',                60,  100, 'total_workouts'),
('ocho-sem-seguidas',         'constancia',    'Dos meses sin fallas',       'Asiste 3 días o más por semana durante 8 semanas seguidas.',            'verified',              61,    8, 'consecutive_active_weeks_3d'),
('cincuenta-subidas',         'fuerza',        'Medio siglo de progreso',    'Supera tu mejor peso 50 veces.',                                        'bolt',                  62,   50, 'weight_increases'),
('tres-rutinas',              'elite',         'Evolucionando',              'Entrena todos los días de 3 rutinas.',                                  'change_circle',         63,    3, 'routines_completed'),
('primer-aniversario',        'elite',         'Primer aniversario',         'Cumple 1 año desde tu primera visita.',                                 'cake',                  64,  365, 'days_since_first_visit'),
('kg-total-5000',             'fuerza',        'Cinco toneladas',            'Mueve 5000 kg en una sola sesión.',                                     'whatshot',              65, 5000, 'session_total_kg'),
('doce-meses',                'constancia',    'Un año de constancia',       'Suma 48 semanas activas.',                                              'emoji_events',          66,   48, 'active_weeks'),
('ciento-cincuenta-entrenos', 'entrenamiento', 'Resistencia total',          'Registra 150 sesiones de entrenamiento.',                               'shield',                67,  150, 'total_workouts'),
('veinte-mejoras',            'fuerza',        'Fuerza total',               'Supera tu mejor peso en 20 ejercicios distintos.',                      'diamond',               68,   20, 'improved_exercises'),
('doscientas-visitas',        'asistencia',    'Veterano del gym',           'Acumula 200 visitas.',                                                  'workspace_premium',     69,  200, 'total_checkins'),
('racha-60',                  'asistencia',    'Dos meses de hierro',        'Asiste 60 días seguidos.',                                              'military_tech',         70,   60, 'best_streak'),
('cincuenta-ejercicios',      'exploracion',   'Maestro del catálogo',       'Entrena 50 ejercicios distintos.',                                      'auto_stories',          71,   50, 'unique_exercises'),
('doce-sem-seguidas',         'constancia',    'Trimestre perfecto',         'Asiste 3 días o más por semana durante 12 semanas seguidas.',           'military_tech',         72,   12, 'consecutive_active_weeks_3d'),
('doscientos-entrenos',       'entrenamiento', 'Guerrero incansable',        'Registra 200 sesiones de entrenamiento.',                               'shield',                73,  200, 'total_workouts'),
('cien-subidas',              'fuerza',        'Centenario de fuerza',       'Supera tu mejor peso 100 veces.',                                       'diamond',               74,  100, 'weight_increases'),
('trescientas-visitas',       'asistencia',    'Leyenda de asistencia',      'Acumula 300 visitas.',                                                  'workspace_premium',     75,  300, 'total_checkins'),
('racha-90',                  'elite',         'Tres meses de fuego',        'Asiste 90 días seguidos.',                                              'local_fire_department', 76,   90, 'best_streak'),
('trescientos-entrenos',      'entrenamiento', 'Leyenda del hierro',         'Registra 300 sesiones de entrenamiento.',                               'shield',                77,  300, 'total_workouts'),
('quinientas-visitas',        'asistencia',    'Medio millar',               'Acumula 500 visitas.',                                                  'diamond',               78,  500, 'total_checkins'),
('quinientos-entrenos',       'entrenamiento', 'Inmortal del gym',           'Registra 500 sesiones de entrenamiento.',                               'auto_awesome',          79,  500, 'total_workouts'),
('todos-los-logros',          'elite',         'Logro absoluto',             'Desbloquea los otros 79 logros.',                                       'diamond',               80,   79, 'total_achievements')
on conflict (id) do nothing;
