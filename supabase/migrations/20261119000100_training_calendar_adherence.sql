-- Fase 4: calendario de entrenamiento y adherencia. Los descansos planificados
-- son estados válidos; el calendario nunca reescribe sesiones realizadas.

create table public.training_programs (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null references public.gyms(id),
  member_id uuid not null references public.profiles(id) on delete cascade,
  routine_id uuid references public.routines(id) on delete set null,
  title text not null,
  starts_on date not null,
  ends_on date,
  week_label text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_on is null or ends_on >= starts_on)
);

create table public.training_calendar_entries (
  id uuid primary key default gen_random_uuid(),
  gym_id uuid not null references public.gyms(id),
  member_id uuid not null references public.profiles(id) on delete cascade,
  program_id uuid references public.training_programs(id) on delete set null,
  routine_day_id uuid references public.routine_days(id) on delete set null,
  scheduled_for date not null,
  original_scheduled_for date,
  state text not null default 'scheduled'
    check (state in ('scheduled','completed','rescheduled','planned_rest','skipped')),
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (length(note) <= 500)
);

create index idx_training_calendar_member_date
  on public.training_calendar_entries(gym_id, member_id, scheduled_for);

alter table public.training_programs enable row level security;
alter table public.training_calendar_entries enable row level security;

create policy training_programs_member_read on public.training_programs
  for select to authenticated using (
    gym_id = public.auth_gym_id() and (member_id = auth.uid() or public.auth_is_staff())
  );
create policy training_programs_staff_write on public.training_programs
  for all to authenticated using (
    gym_id = public.auth_gym_id() and public.auth_is_staff()
  ) with check (gym_id = public.auth_gym_id() and public.auth_is_staff());
create policy training_calendar_member_read on public.training_calendar_entries
  for select to authenticated using (
    gym_id = public.auth_gym_id() and (member_id = auth.uid() or public.auth_is_staff())
  );

create trigger trg_training_programs_updated_at before update on public.training_programs
  for each row execute function public.set_updated_at();
create trigger trg_training_calendar_updated_at before update on public.training_calendar_entries
  for each row execute function public.set_updated_at();

create or replace function public.reschedule_my_training_entry(
  p_entry uuid,
  p_next_date date,
  p_note text default ''
) returns public.training_calendar_entries
language plpgsql security definer set search_path=public,pg_temp as $$
declare g uuid; entry public.training_calendar_entries;
begin
  g := public.auth_gym_id();
  select * into entry from public.training_calendar_entries
    where id=p_entry and member_id=auth.uid() and gym_id=g for update;
  if entry.id is null then raise exception 'Calendario no autorizado' using errcode='42501'; end if;
  if entry.state in ('completed','planned_rest') then
    raise exception 'No se puede reprogramar una sesión realizada o un descanso planificado' using errcode='22023';
  end if;
  if p_next_date < current_date then raise exception 'No se puede reprogramar hacia el pasado' using errcode='22023'; end if;
  -- Guard conservative recovery: until editorial recovery groups are assigned
  -- to every template, no session may be placed next to another planned one.
  if exists(
    select 1 from public.training_calendar_entries other
    where other.gym_id=g and other.member_id=auth.uid() and other.id<>entry.id
      and other.state in ('scheduled','rescheduled')
      and abs(other.scheduled_for - p_next_date) <= 1
  ) then
    raise exception 'La fecha crea un conflicto de recuperación; elige otro día o consulta al entrenador' using errcode='22023';
  end if;
  update public.training_calendar_entries
    set original_scheduled_for=coalesce(original_scheduled_for, scheduled_for),
        scheduled_for=p_next_date, state='rescheduled', note=left(trim(coalesce(p_note,'')),500)
    where id=entry.id returning * into entry;
  insert into public.audit_log(gym_id,actor_id,action,table_name,row_id)
    values(g,auth.uid(),'reprogramar_sesion_entrenamiento','training_calendar_entries',entry.id);
  return entry;
end $$;

revoke all on function public.reschedule_my_training_entry(uuid,date,text) from public,anon;
grant execute on function public.reschedule_my_training_entry(uuid,date,text) to authenticated;
